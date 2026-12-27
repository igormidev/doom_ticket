part of 'service.dart';

extension _Ledger on _Request {
  Future<void> create() async {
    final kind = body.oneOf('kind', {
      'api',
      'photo',
      'video',
      'usage',
      'place',
    });
    final unit = body.number('unitSeconds', 0, 86400, fallback: 0);
    final goal = body.number('goalSeconds', 0, 86400, fallback: 0);
    final question = body.text(
      'question',
      2048,
      required: kind == 'photo' || kind == 'video',
    );
    if (kind == 'photo' || kind == 'video') requireReviewer();
    if (kind == 'video') requireMac();
    if (kind == 'place') requireIPhone();
    if (kind == 'photo') check(unit == 0, 'fixed_only');
    if (kind == 'usage' && unit == 0) check(goal > 0, 'goal_required');
    final apps = body['apps'] ?? <String, dynamic>{};
    if (apps is! Json) throw const Failure('invalid_apps');
    final selected = appIds(apps[platform] ?? []);
    if (kind == 'usage') check(selected.isNotEmpty, 'apps_required');
    final task = await Task.db.insertRow(
      db,
      Task(
        owner: owner,
        uid: uid(),
        title: body.text('title', 120, required: true),
        description: body.text('description', 2048),
        kind: kind,
        question: question,
        unitSeconds: unit,
        goalSeconds: kind == 'usage' && unit == 0 ? goal : 0,
        dailyLimit: body.number('dailyLimit', 1, unit == 0 ? 100 : 86400),
        rewardSeconds: body.number('rewardSeconds', 1, 1800),
        latitude: kind == 'place' ? body.decimal('latitude', -90, 90) : null,
        longitude: kind == 'place'
            ? body.decimal('longitude', -180, 180)
            : null,
        radius: kind == 'place' ? body.decimal('radius', 10, 10000) : null,
        macApps: kind == 'usage' && platform == 'mac' ? selected : [],
        iosApps: kind == 'usage' && platform == 'ios' ? selected : [],
        createdAt: now,
      ),
      transaction: tx,
    );
    tasks.add(task);
  }

  Future<void> edit(String action) async {
    final t = task;
    switch (action) {
      case 'apps':
        check(t.kind == 'usage', 'wrong_kind');
        final selected = appIds(body['apps']);
        if (platform == 'mac') {
          t.macApps = selected;
        } else {
          t.iosApps = selected;
        }
      case 'reward':
        t.nextReward = body.number('rewardSeconds', 1, 1800);
        t.effectiveAt = now.add(const Duration(hours: 24));
      case 'cancel':
        t.nextReward = null;
        t.effectiveAt = null;
    }
    await Task.db.updateRow(db, t, transaction: tx);
  }

  Future<DayTotal> counter(Task task, String day) async {
    final old = await DayTotal.db.findFirstRow(
      db,
      where: (r) =>
          r.owner.equals(owner) & r.day.equals(day) & r.taskId.equals(task.uid),
      transaction: tx,
    );
    return old ??
        await DayTotal.db.insertRow(
          db,
          DayTotal(owner: owner, day: day, taskId: task.uid),
          transaction: tx,
        );
  }

  Future<void> save(DayTotal total) async {
    await DayTotal.db.updateRow(db, total, transaction: tx);
  }

  Future<void> issue(Task t, String day, int seconds, {String? source}) async {
    if (seconds <= 0) return;
    final batch = <Ticket>[];
    for (var left = seconds; left > 0; left -= 1800) {
      batch.add(
        Ticket(
          owner: owner,
          uid: uid(),
          taskId: t.uid,
          seconds: min(left, 1800),
          earnedAt: now,
          day: day,
          platform: source ?? platform,
          targets: {},
        ),
      );
    }
    await Ticket.db.insert(db, batch, transaction: tx);
  }

  /// Carry fractions instead of rounding each small interval in isolation.
  /// The remainder is expressed in numerator units against t.unitSeconds.
  Future<int> credit(Task t, DayTotal total, int seconds) async {
    final numerator = total.carry + seconds * t.rewardSeconds;
    final award = min(numerator ~/ t.unitSeconds, t.dailyLimit - total.done);
    total.carry = numerator % t.unitSeconds;
    total.done += award;
    await issue(t, total.day, award);
    return award;
  }

  Future<void> fixed(Task t, DayTotal total, [int count = 1]) async {
    check(total.done + count <= t.dailyLimit, 'daily_limit', 409);
    total.done += count;
    for (var i = 0; i < count; i++) {
      await issue(t, total.day, t.rewardSeconds);
    }
  }

  Future<Json> apiReward(String action) async {
    final t = task;
    check(
      t.kind == 'api' && (t.unitSeconds == 0) == (action == 'complete'),
      'wrong_kind',
    );
    final total = await counter(t, today);
    check(total.done < t.dailyLimit, 'daily_limit', 409);
    int amount;
    if (action == 'duration') {
      amount = await credit(t, total, body.number('seconds', 1, 86400));
    } else {
      amount = t.rewardSeconds;
      await fixed(t, total);
    }
    await save(total);
    return {
      'done': total.done,
      'remaining': t.dailyLimit - total.done,
      'awardedSeconds': amount,
    };
  }

  Future<void> usage() async {
    final t = task;
    check(t.kind == 'usage', 'wrong_kind');
    check(
      (platform == 'mac' ? t.macApps : t.iosApps).isNotEmpty,
      'apps_required',
    );
    final day = body.text('day', 10);
    check(day == today || day == yesterday, 'invalid_day');
    final seconds = body.number('seconds', 0, 90000);
    final total = await counter(t, day);
    final previous = platform == 'mac' ? total.macSeconds : total.iosSeconds;
    if (seconds <= previous) return;
    if (platform == 'mac') {
      total.macSeconds = seconds;
    } else {
      total.iosSeconds = seconds;
    }
    if (t.unitSeconds != 0) {
      await credit(t, total, seconds - previous);
    } else {
      final reached = (total.macSeconds + total.iosSeconds) ~/ t.goalSeconds;
      await fixed(t, total, min(reached, t.dailyLimit) - total.done);
    }
    await save(total);
  }

  Future<void> place() async {
    requireIPhone();
    final t = task;
    check(t.kind == 'place', 'wrong_kind');
    final action = body.oneOf('action', {'check', 'start', 'tick', 'stop'});
    final distance = _metres(
      t.latitude!,
      t.longitude!,
      body.decimal('latitude', -90, 90),
      body.decimal('longitude', -180, 180),
    );
    final inside = distance <= t.radius!;
    final total = await counter(t, today);
    if (action == 'check' || action == 'start') {
      check(inside, 'outside', 409);
      check(total.done < t.dailyLimit, 'daily_limit', 409);
      if (action == 'check') {
        check(t.unitSeconds == 0, 'wrong_kind');
        await fixed(t, total);
        await save(total);
        return;
      }
      check(t.unitSeconds > 0, 'wrong_kind');
      check(t.startedAt == null, 'already_started', 409);
      t.startedAt = t.lastFix = now;
      t.verifiedMs = 0;
    } else {
      check(t.lastFix != null && t.startedAt != null, 'not_started', 409);
      final last = t.lastFix!;
      final gap = now.difference(last).inMilliseconds;
      // Only interpolate two consecutive in-bounds fixes. If the app is
      // suspended, a later fix cannot certify a long gap retroactively.
      if (inside && gap > 0 && gap <= 120000) t.verifiedMs += gap;
      final day = dayOf(tz.TZDateTime.from(last, zone));
      if (action == 'stop' || !inside || day != today) {
        final bucket = day == today ? total : await counter(t, day);
        await credit(t, bucket, t.verifiedMs ~/ 1000);
        await save(bucket);
        t.startedAt = t.lastFix = null;
        t.verifiedMs = 0;
        if (inside && action == 'tick' && day != today) {
          t.startedAt = t.lastFix = now;
        }
      } else {
        t.lastFix = now;
      }
    }
    await Task.db.updateRow(db, t, transaction: tx);
  }

  Future<void> use() async {
    final ticket = await _ticket();
    check(ticket.usedAt == null, 'already_used', 409);
    final current = await Ticket.db.findFirstRow(
      db,
      where: (s) =>
          s.owner.equals(owner) &
          s.usedOn.equals(platform) &
          (s.expiresAt > now),
      transaction: tx,
    );
    check(current == null, 'active_ticket', 409);
    ticket.usedAt = now;
    ticket.usedOn = platform;
    ticket.expiresAt = now.add(Duration(seconds: ticket.seconds));
    if (body['target'] != null) ticket.target = body.text('target', 256);
    await Ticket.db.updateRow(db, ticket, transaction: tx);
  }

  Future<Ticket> _ticket() async {
    final found = await Ticket.db.findFirstRow(
      db,
      where: (s) => s.owner.equals(owner) & s.uid.equals(body.key('ticketId')),
      transaction: tx,
    );
    return found ?? (throw const Failure('unknown_ticket', 404));
  }

  Future<void> activity() async {
    final ticket = await _ticket();
    check(ticket.usedOn == platform, 'wrong_platform', 403);
    final targets = body['targets'];
    if (targets is! Json || targets.length > 200) {
      throw const Failure('invalid_targets');
    }
    final updated = {...ticket.targets};
    for (final name in targets.keys) {
      check(
        name.trim().isNotEmpty &&
            name.length <= 256 &&
            !name.contains('\u0000'),
        'invalid_target',
      );
      updated[name] = max(
        updated[name] ?? 0,
        targets.number(name, 0, ticket.seconds),
      );
    }
    final elapsed = min(
      ticket.seconds,
      now.difference(ticket.usedAt!).inSeconds + 1,
    );
    check(
      updated.length <= 200 &&
          updated.values.fold<int>(0, (a, b) => a + b) <= elapsed,
      'invalid_duration',
    );
    ticket.targets = updated;
    await Ticket.db.updateRow(db, ticket, transaction: tx);
  }
}

double _metres(double a, double b, double c, double d) {
  const rad = pi / 180;
  final hav =
      pow(sin((c - a) * rad / 2), 2) +
      cos(a * rad) * cos(c * rad) * pow(sin((d - b) * rad / 2), 2);
  return 12742000 * asin(sqrt(hav.clamp(0, 1)));
}
