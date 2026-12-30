part of 'service.dart';

// validUntil controls when a ticket can be redeemed. expiresAt controls an
// already running session. In particular, the latter never shortens a session
// that started just before its ticket would have expired.
extension _TicketLife on Ticket {
  DateTime? get deadline =>
      isAmethyst ? null : validUntil ?? earnedAt.add(const Duration(hours: 48));

  bool availableAt(DateTime at) =>
      usedAt == null && consumedAt == null && (deadline?.isAfter(at) ?? true);

  void requireAvailable(DateTime at) {
    check(usedAt == null && consumedAt == null, 'already_used', 409);
    check(availableAt(at), 'expired_ticket', 409);
  }

  // Match TicketMetal.nearest. For tiny custom rewards the last second
  // must survive, even when the copper fee is larger than the ticket.
  int get forgeFee => switch (seconds) {
    < 240 => min(15, seconds - 1),
    < 450 => 30,
    < 750 => 60,
    < 1350 => 90,
    _ => 180,
  };
}

extension _Forge on _Request {
  // Both session timers and validity dates must fit a four-digit year on
  // all clients. This also prevents repeated multipliers overflowing Int64.
  Duration get _maximumDuration => DateTime.utc(9999, 12, 31).difference(now);

  String? get activeForge {
    final until = game['forgeUntil'] as String?;
    return until != null && DateTime.parse(until).isAfter(now)
        ? game['forge'] as String?
        : null;
  }

  Set<String> _selection(String field, int minimum, int maximum) {
    final ids = body[field];
    if (ids is! List ||
        ids.length < minimum ||
        ids.length > maximum ||
        ids.any((id) => id is! String || !_uuid.hasMatch(id))) {
      throw const Failure('invalid_selection');
    }
    final unique = ids.cast<String>().toSet();
    check(unique.length == ids.length, 'invalid_selection');
    return unique;
  }

  Future<List<Ticket>> _selectedTickets(int minimum, int maximum) async {
    final ids = _selection('ticketIds', minimum, maximum);
    final tickets = await Ticket.db.find(
      db,
      where: (t) => t.owner.equals(owner) & t.uid.inSet(ids),
      transaction: tx,
    );
    check(tickets.length == ids.length, 'unknown_ticket', 404);
    for (final ticket in tickets) {
      check(!ticket.isAmethyst, 'bonus_not_allowed');
      ticket.requireAvailable(now);
    }
    return tickets;
  }

  Future<void> forge() async {
    final inputs = await _selectedTickets(2, 10000);
    final mode = activeForge;
    final factor = switch (mode) {
      'legend' => 1,
      'gold' => 0,
      _ => -1,
    };
    var seconds = 0;
    var gross = 0;
    var weighted = BigInt.zero;
    for (final input in inputs) {
      gross += input.seconds;
      seconds += input.seconds + factor * input.forgeFee;
      weighted +=
          BigInt.from(input.deadline!.difference(now).inMicroseconds) *
          BigInt.from(input.seconds);
      input.consumedAt = now;
    }
    // Use the original, pre-fee duration as the weight. Accumulated
    // microseconds times seconds can exceed Int64 for long-lived items.
    final life = weighted * BigInt.from(6) ~/ BigInt.from(5 * gross);
    check(
      life <= BigInt.from(_maximumDuration.inMicroseconds) &&
          seconds <= _maximumDuration.inSeconds,
      'invalid_duration',
    );
    check(body['expectedSeconds'] == seconds, 'forge_changed', 409);
    await Ticket.db.update(db, inputs, transaction: tx);
    await Ticket.db.insertRow(
      db,
      Ticket(
        owner: owner,
        uid: uid(),
        taskId: 'forge',
        seconds: seconds,
        day: today,
        earnedAt: now,
        validUntil: now.add(Duration(microseconds: life.toInt())),
        platform: platform,
        targets: {},
      ),
      transaction: tx,
    );
    track('forge');
    if (mode != null) track(mode);
    recordBest('merge', inputs.length);
    recordBest('pair30', inputs.where((t) => t.seconds == 1800).length);
  }

  Future<void> grantTicket(int seconds) => issueTickets('drop', today, seconds);

  Future<void> pauseBonus() async {
    final active = await _ticket();
    check(active.isAmethyst, 'bonus_required');
    check(active.usedOn == platform, 'wrong_platform', 403);
    final end = active.expiresAt;
    if (end == null || !end.isAfter(now)) {
      throw const Failure('timer_ended', 409);
    }
    final current = await amethystTicket();
    final balance = current?.bonusCentiseconds ?? 0;
    // The API intentionally accepts a pause in the last 20 seconds. Round
    // the refund down to a centisecond so repeated pauses cannot mint time.
    final refund = end.difference(now).inMicroseconds ~/ 10000;
    active.expiresAt = now;
    active.bonusCentiseconds = active.bonusCentiseconds! - refund;
    // Only count seconds that actually left the whole-second wallet. The
    // original credit history stays with the redeemed ticket.
    active.seconds -= (balance + refund) ~/ 100 - balance ~/ 100;
    await Ticket.db.updateRow(db, active, transaction: tx);
    await depositAmethyst(
      refund,
      current: current,
      transfer: true,
      paused: true,
    );
  }

  Future<void> applyModifier(String item) async {
    switch (item) {
      case 'boost1':
      case 'boost2':
      case 'boost3':
      case 'boost5':
        final target = byId(_selection('habitIds', 1, 1).single);
        final lowest = tasks.map((t) => t.streakPercent).reduce(min);
        check(target.streakPercent <= lowest + 5, 'streak_too_high', 409);
        target.streakPercent += int.parse(item.substring(5));
        await Task.db.updateRow(db, target, transaction: tx);
        track('boost');
        if (item == 'boost5') track('boost5');
      case 'shieldBronze':
      case 'shieldSilver':
      case 'shieldGold':
      case 'shieldDiamond':
        final all = item == 'shieldGold' || item == 'shieldDiamond';
        final count = item == 'shieldSilver' ? 3 : 1;
        final targets = all
            ? tasks
            : _selection('habitIds', count, count).map(byId).toList();
        check(targets.isNotEmpty, 'invalid_selection');
        for (final target in targets) {
          target.shields += item == 'shieldDiamond' ? 2 : 1;
        }
        await Task.db.update(db, targets, transaction: tx);
      case 'next2':
      case 'next3':
      case 'next5':
        check(game['nextBonus'] == null, 'bonus_pending', 409);
        game['nextBonusDay'] = today;
        game['nextBonus'] = int.parse(item.substring(4));
        if (item == 'next5') track('next5');
      case 'forgeGold':
      case 'forgeLegend':
        check(activeForge == null, 'forge_active', 409);
        game['forge'] = item == 'forgeGold' ? 'gold' : 'legend';
        game['forgeUntil'] = _iso(now.add(const Duration(hours: 24)));
      case 'current150':
      case 'current200':
      case 'current300':
        final current = await amethystTicket();
        final balance = current?.bonusCentiseconds ?? 0;
        check(balance > 0, 'bonus_empty', 409);
        check(body['expectedCentiseconds'] == balance, 'bonus_changed', 409);
        final percent = int.parse(item.substring(7));
        final newBalance = (balance * percent + 50) ~/ 100;
        check(
          newBalance <= _maximumDuration.inMicroseconds ~/ 10000,
          'invalid_duration',
        );
        await depositAmethyst(newBalance - balance, current: current);
      case 'convert':
        final ticket = (await _selectedTickets(1, 1)).single;
        final current = await amethystTicket();
        final balance = current?.bonusCentiseconds ?? 0;
        if (body.containsKey('expectedCentiseconds')) {
          check(body['expectedCentiseconds'] == balance, 'bonus_changed', 409);
        }
        check(
          balance + ticket.seconds * 100 <=
              _maximumDuration.inMicroseconds ~/ 10000,
          'invalid_duration',
        );
        ticket.consumedAt = now;
        await Ticket.db.updateRow(db, ticket, transaction: tx);
        await depositAmethyst(
          ticket.seconds * 100,
          current: current,
          transfer: true,
        );
      case 'extend1x48':
      case 'extend3x48':
      case 'extend1x168':
      case 'extend3x168':
        final count = item.startsWith('extend3') ? 3 : 1;
        final tickets = await _selectedTickets(count, count);
        final delta = Duration(hours: item.endsWith('168') ? 168 : 48);
        for (final ticket in tickets) {
          final extended = ticket.deadline!.add(delta);
          check(extended.year <= 9999, 'invalid_duration');
          ticket.validUntil = extended;
        }
        await Ticket.db.update(db, tickets, transaction: tx);
        track('extend', tickets.length);
      default:
        throw const Failure('invalid_modifier');
    }
  }
}
