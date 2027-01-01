part of 'service.dart';

extension _Ledger on _Request {
  Future<Task> create() async {
    final agent = platform == 'agent';
    if (agent) {
      check(!body.containsKey('kind') || body['kind'] == 'api', 'wrong_kind');
    }
    final kind = agent
        ? 'api'
        : body.oneOf('kind', {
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
    if (kind == 'photo' || kind == 'video') {
      requireReviewer(video: kind == 'video');
    }
    if (kind == 'video') requireMac();
    if (kind == 'place') requireIPhone();
    if (kind == 'photo') check(unit == 0, 'fixed_only');
    if (kind == 'usage' && unit == 0) check(goal > 0, 'goal_required');
    final apps = body['apps'] ?? <String, dynamic>{};
    if (apps is! Json) throw const Failure('invalid_apps');
    final selected = appIds(apps[platform] ?? []);
    if (kind == 'usage') check(selected.isNotEmpty, 'apps_required');
    final draft = Task(
      owner: owner,
      uid: uid(),
      title: body.text('title', 120, required: true),
      description: body.text('description', 2048),
      kind: kind,
      question: question,
      unitSeconds: unit,
      goalSeconds: kind == 'usage' && unit == 0 ? goal : 0,
      dailyLimit: body.number(
        'dailyLimit',
        unit == 0 ? 0 : 1,
        unit == 0 ? 100 : 86400,
        fallback: agent ? 1 : null,
      ),
      rewardSeconds: body.number(
        'rewardSeconds',
        1,
        1800,
        fallback: kind == 'api' ? (unit == 0 ? 180 : 20) : null,
      ),
      latitude: kind == 'place' ? body.decimal('latitude', -90, 90) : null,
      longitude: kind == 'place' ? body.decimal('longitude', -180, 180) : null,
      radius: kind == 'place' ? body.decimal('radius', 10, 10000) : null,
      macApps: kind == 'usage' && platform == 'mac' ? selected : [],
      iosApps: kind == 'usage' && platform == 'ios' ? selected : [],
      createdAt: now,
    );
    configureIcon(draft);
    configureHabit(draft);
    configureTarget(draft);
    final task = await Task.db.insertRow(db, draft, transaction: tx);
    tasks.add(task);
    return task;
  }

  Future<void> editTask() async {
    final t = task;
    const location = {'latitude', 'longitude', 'radius'};
    const editable = {
      'title',
      'description',
      'icon',
      'dailyTarget',
      'dailyLimit',
      'question',
      ...location,
      ..._habitFields,
    };
    final fields = body.keys.toSet()
      ..removeAll({'platform', 'taskId', 'requestId'});
    check(fields.isNotEmpty && editable.containsAll(fields), 'invalid_fields');
    if (body.containsKey('requestId')) {
      check(body['requestId'] != null, 'invalid_requestId');
    }
    if (fields.any(_habitFields.contains)) {
      check(t.startedAt == null, 'visit_active', 409);
      configureHabit(t);
    }
    configureIcon(t);
    configureTarget(t);
    if (fields.contains('dailyLimit')) {
      await configureReward(t, partial: true);
    }

    final review = t.kind == 'photo' || t.kind == 'video';
    if (fields.contains('question')) check(review, 'wrong_kind');
    final title = fields.contains('title')
        ? body.text('title', 120, required: true)
        : t.title;
    final question = fields.contains('question')
        ? body.text('question', 2048, required: true)
        : t.question;
    var description = t.description;
    if (fields.contains('description')) {
      check(body['description'] is String, 'invalid_description');
      description = body.text('description', 2048);
    }
    if (fields.any(location.contains)) {
      check(t.kind == 'place', 'wrong_kind');
      check(fields.containsAll(location), 'invalid_fields');
      final latitude = body.decimal('latitude', -90, 90);
      final longitude = body.decimal('longitude', -180, 180);
      final radius = body.decimal('radius', 10, 10000);
      final moved =
          latitude != t.latitude ||
          longitude != t.longitude ||
          radius != t.radius;
      check(!moved || t.startedAt == null, 'visit_active', 409);
      t.latitude = latitude;
      t.longitude = longitude;
      t.radius = radius;
    }
    if (review &&
        (title != t.title ||
            description != t.description ||
            question != t.question)) {
      await preserveReviewPrompts(t);
    }
    t.title = title;
    t.description = description;
    t.question = question;
    await Task.db.updateRow(db, t, transaction: tx);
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
        await configureReward(t);
      case 'cancel':
        _clearPending(t);
    }
    await Task.db.updateRow(db, t, transaction: tx);
  }

  Future<void> configureReward(Task t, {bool partial = false}) async {
    final timed = t.unitSeconds > 0;
    final limit = body.containsKey('dailyLimit')
        ? body.number('dailyLimit', timed ? 1 : 0, timed ? 86400 : 100)
        : t.dailyLimit;
    if (!partial ||
        body.containsKey('rewardSeconds') ||
        body.containsKey('unitSeconds')) {
      final reward = partial && !body.containsKey('rewardSeconds')
          ? t.rewardSeconds
          : body.number('rewardSeconds', 1, 1800);
      final unit = body.containsKey('unitSeconds')
          ? body.number('unitSeconds', timed ? 1 : 0, timed ? 86400 : 0)
          : t.unitSeconds;
      // Always compare against the active rate, never a previous proposal.
      final increase = timed
          ? reward * t.unitSeconds > t.rewardSeconds * unit
          : reward > t.rewardSeconds;
      if (!increase) {
        await applyRate(t, reward, unit);
      } else if (reward != t.nextReward ||
          unit != (t.nextUnitSeconds ?? t.unitSeconds)) {
        t.nextReward = reward;
        t.nextUnitSeconds = unit;
        t.effectiveAt = now.add(const Duration(hours: 24));
      }
    }
    t.dailyLimit = limit;
  }

  void _clearPending(Task t) {
    t.nextReward = null;
    t.nextUnitSeconds = null;
    t.effectiveAt = null;
  }

  Future<void> applyRate(Task t, int reward, int unit) async {
    _clearPending(t);
    if (t.rewardSeconds == reward && t.unitSeconds == unit) return;
    // A visit settles only on departure or a day change. Freeze work already
    // verified at its old rate, keeping the full progress visible meanwhile.
    final fix = t.lastFix;
    final visitDay = fix == null ? null : dayOf(tz.TZDateTime.from(fix, zone));
    final verified = t.verifiedMs ~/ 1000;
    if (visitDay != null && verified > t.pricedSeconds) {
      final total = await counter(t, visitDay);
      final part = _price(t, total, verified - t.pricedSeconds);
      t.pricedReward = min(
        t.pricedReward + part,
        max(0, t.dailyLimit - total.done),
      );
      t.pricedSeconds = verified;
      await save(total);
    }
    if (unit != t.unitSeconds) {
      // Carry represents a fraction of a reward second. Rescale only days
      // that can still receive reports, rounding down to prevent inflation.
      final days = {today, yesterday, ?visitDay};
      final totals = await DayTotal.db.find(
        db,
        where: (d) =>
            d.owner.equals(owner) &
            d.taskId.equals(t.uid) &
            d.day.inSet(days) &
            (d.carry > 0),
        transaction: tx,
      );
      for (final total in totals) {
        total.carry = total.carry * unit ~/ t.unitSeconds;
        await save(total);
      }
    }
    t.rewardSeconds = reward;
    t.unitSeconds = unit;
  }

  Future<void> deleteTask() async {
    check(body['confirm'] == true, 'confirmation_required');
    final t = task;
    final removed = await Review.db.deleteWhere(
      db,
      where: (r) => r.owner.equals(owner) & r.taskId.equals(t.uid),
      transaction: tx,
    );
    if (removed.isNotEmpty) {
      final ids = removed.map((r) => r.uid).toSet();
      await Photo.db.deleteWhere(
        db,
        where: (p) => p.owner.equals(owner) & p.reviewId.inSet(ids),
        transaction: tx,
        noReturn: true,
      );
    }
    await DayTotal.db.deleteWhere(
      db,
      where: (d) => d.owner.equals(owner) & d.taskId.equals(t.uid),
      transaction: tx,
      noReturn: true,
    );
    // Public automation receipts use the task UUID as their namespace.
    // Keep device request hashes so retries cannot recreate this task.
    if (t.kind == 'api') {
      await Receipt.db.deleteWhere(
        db,
        where: (r) => r.owner.equals(owner) & r.requestKey.like('${t.uid}:%'),
        transaction: tx,
        noReturn: true,
      );
    }
    await Task.db.deleteRow(db, t, transaction: tx);
    tasks.remove(t);
    (game['prepaidBonus'] as Json?)?.remove(t.uid);
    // Tickets contain their own immutable award and remain redeemable.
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

  Future<void> issue(Task t, String day, int seconds, {String? source}) =>
      issueTickets(t.uid, day, seconds, source: source);

  Future<void> issueTickets(
    String taskId,
    String day,
    int seconds, {
    String? source,
    String? title,
  }) async {
    if (seconds <= 0) return;
    final batch = <Ticket>[];
    for (var left = seconds; left > 0; left -= 1800) {
      batch.add(
        Ticket(
          owner: owner,
          uid: uid(),
          taskId: taskId,
          taskTitle: title,
          seconds: min(left, 1800),
          earnedAt: now,
          validUntil: now.add(const Duration(hours: 48)),
          day: day,
          platform: source ?? (platform == 'agent' ? 'api' : platform),
          targets: {},
        ),
      );
    }
    await Ticket.db.insert(db, batch, transaction: tx);
  }

  /// Carry fractions instead of rounding each small interval in isolation.
  /// The remainder is expressed in numerator units against t.unitSeconds.
  int _price(Task t, DayTotal total, int seconds) {
    final numerator = total.carry + seconds * t.rewardSeconds;
    total.carry = numerator % t.unitSeconds;
    return numerator ~/ t.unitSeconds;
  }

  Future<int> credit(
    Task t,
    DayTotal total,
    int seconds, {
    int priced = 0,
  }) async {
    final remaining = max(0, t.dailyLimit - total.done);
    if (remaining == 0) return 0;
    final award = min(_price(t, total, seconds) + priced, remaining);
    total.done += award;
    await issue(t, total.day, award);
    return award;
  }

  Future<int> fixed(Task t, DayTotal total, [int count = 1]) async {
    if (count <= 0) return 0;
    check(total.completions + count <= t.fixedCapacity, 'daily_limit', 409);
    final paid = min(count, max(0, t.dailyLimit - total.done));
    total.completions += count;
    total.done += paid;
    for (var i = 0; i < paid; i++) {
      await issue(t, total.day, t.rewardSeconds);
    }
    return paid * t.rewardSeconds;
  }

  Future<Json> apiReward(String action) async {
    final t = task;
    check(t.kind == 'api', 'wrong_kind');
    if (action == 'habitLog' || action == 'habitCheck') {
      check(
        body.containsKey('seconds') == (t.unitSeconds > 0),
        'invalid_seconds',
      );
    } else {
      check((t.unitSeconds == 0) == (action == 'complete'), 'wrong_kind');
    }
    final schedule = await habitDay(t, today);
    schedule.requireOpen();
    final total = await counter(t, today);
    int amount;
    if (t.unitSeconds > 0) {
      final seconds = body.number('seconds', 1, 86400);
      amount = await credit(t, total, seconds);
      // API habits have no Screen Time reports. Keep the actual duration in
      // the daily time counters, separate from the capped reward and carry.
      if (platform == 'ios') {
        total.iosSeconds += seconds;
      } else {
        total.macSeconds += seconds;
      }
      if (!t.byDay || amount > 0) total.completions++;
    } else {
      amount = await fixed(t, total);
    }
    await save(total);
    return {
      ...(await habitDay(t, today)).progress,
      'done': total.done,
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
    final schedule = await habitDay(t, day);
    // Automatic reports can arrive while a habit is between occurrences.
    // Ignore them without blocking the device's other usage uploads.
    if (!schedule.scheduled) return;
    final total = await counter(t, day);
    final previous = platform == 'mac' ? total.macSeconds : total.iosSeconds;
    if (seconds <= previous) return;
    if (platform == 'mac') {
      total.macSeconds = seconds;
    } else {
      total.iosSeconds = seconds;
    }
    if (schedule.canRecord && t.unitSeconds != 0) {
      final amount = await credit(t, total, seconds - previous);
      if (amount > 0) total.completions = 1;
    } else if (schedule.canRecord) {
      final reached = (total.macSeconds + total.iosSeconds) ~/ t.goalSeconds;
      await fixed(t, total, min(schedule.slots, reached - total.completions));
    }
    await save(total);
    await reconcileAmethyst(t, day);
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
      (await habitDay(t, today)).requireOpen();
      check(inside, 'outside', 409);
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
        final verified = t.verifiedMs ~/ 1000;
        if (verified > 0) {
          // A budget reduction during the visit can block settlement. Keep
          // verified activity in history even if no further credit is allowed.
          bucket.iosSeconds += verified;
          if ((await habitDay(t, day)).canRecord) {
            final amount = await credit(
              t,
              bucket,
              verified - t.pricedSeconds,
              priced: t.pricedReward,
            );
            if (!t.byDay || amount > 0) bucket.completions++;
          }
          await save(bucket);
        }
        t.startedAt = t.lastFix = null;
        t.verifiedMs = 0;
        t.pricedSeconds = t.pricedReward = 0;
        if (verified > 0) await reconcileAmethyst(t, day);
        if (inside &&
            action == 'tick' &&
            day != today &&
            (await habitDay(t, today)).canRecord) {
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
    ticket.requireAvailable(now);
    if (ticket.isAmethyst) {
      check(ticket.seconds >= (ticket.paused ? 1 : 60), 'bonus_minimum', 409);
      if (body.containsKey('expectedSeconds')) {
        check(body['expectedSeconds'] == ticket.seconds, 'bonus_changed', 409);
      }
    }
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
    final remainder = (ticket.bonusCentiseconds ?? 0) % 100;
    if (ticket.isAmethyst) ticket.bonusCentiseconds = ticket.seconds * 100;
    await Ticket.db.updateRow(db, ticket, transaction: tx);
    // The device grants whole seconds. Leave every fraction in the wallet.
    if (remainder > 0) await depositAmethyst(remainder);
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
