part of 'service.dart';

// Existing accounts begin with the first eligible local day, even if the app
// stays closed for several days after the feature becomes available.
const _amethystStart = '2026-12-28';

extension _AmethystTicket on Ticket {
  bool get isAmethyst => bonusCentiseconds != null;
}

extension _AmethystEligibility on _HabitDay {
  // An unfulfilled carry-over is not a second missed weekday. Count only
  // quota usage and reservations from earlier dates when deciding whether
  // work was possible at the beginning of this day.
  bool get dueForStreak {
    bool hadRoom(_Progress period, int quota) =>
        quota == 0 ||
        period.done + period.held - daily.done - daily.held < quota;
    return scheduled &&
        !carried &&
        hadRoom(weekly, task.weeklyQuota) &&
        hadRoom(monthly, task.monthlyQuota);
  }
}

extension _AmethystDay on AmethystDay {
  bool get protected => outcome == 'missed' && prior > 0 && priorShields > 0;

  int get shieldsAfter => priorShields - (protected ? 1 : 0);

  int get percent => switch (outcome) {
    'full' => prior < 21 ? prior + 1 : prior,
    'missed' => protected ? prior : 0,
    _ => prior,
  };

  // A whole earned second times a percentage point is one centisecond.
  int get earned => gross * percent * multiplier;

  void evaluate(_HabitDay h) {
    // An explicit quota can differ from the ticket budget. Freeze both
    // the threshold and whether it shares a chest with the original goal.
    final fixed = h.task.unitSeconds == 0;
    if (chestLimit == null) {
      chestLimit = fixed && h.task.dailyQuota > 0
          ? h.task.dailyQuota
          : dailyLimit;
      if (chestLimit! > 0 &&
          _limitInUnits(h.task, chestLimit!) != dailyTarget) {
        limitDone = false;
      }
    }
    // Usage reports also store raw time on quota-blocked days. Those
    // seconds cannot earn a streak. A completed carry-over still counts.
    if (outcome == 'rest' && gross == 0 && h.daily.done == 0) return;
    final activity = h.total == null ? 0 : h.activitySeconds(h.total!);
    final progress = fixed ? h.daily.done : activity;
    // Timed targets count activity, but a timed budget counts earned seconds.
    // Do not use reserved rewards as evidence of approved work.
    targetDone = dailyTarget == null ? null : progress >= dailyTarget!;
    if (limitDone != null) {
      limitDone = (fixed ? h.daily.done : gross) >= chestLimit!;
    }
    // Streaks still use the frozen reward limit if no target was set.
    final full =
        targetDone ??
        (dailyLimit > 0 && (fixed ? h.daily.done : gross) >= dailyLimit);
    if (full) {
      outcome = 'full';
    } else if (gross > 0 || activity > 0 || h.daily.done > 0) {
      outcome = 'partial';
    }
  }
}

extension _Amethyst on _Request {
  Json bonusSummary(Ticket? ticket) => {
    'day': account.bonusDay,
    'previousCentiseconds': account.bonusPrevious,
    'earnedCentiseconds': account.bonusEarned,
    'balanceCentiseconds': ticket?.bonusCentiseconds ?? 0,
  };

  Future<Ticket?> amethystTicket() => Ticket.db.findFirstRow(
    db,
    where: (t) =>
        t.owner.equals(owner) &
        t.bonusCentiseconds.notEquals(null) &
        t.usedAt.equals(null),
    transaction: tx,
  );

  // All operations run under dispatch's account row lock. The same wallet
  // survives successive top-ups. A spent ticket stays immutable in history.
  Future<void> depositAmethyst(
    int amount, {
    Ticket? current,
    bool transfer = false,
    bool paused = false,
  }) async {
    if (amount <= 0) return;
    final ticket =
        current ??
        Ticket(
          owner: owner,
          uid: uid(),
          taskId: 'amethyst',
          platform: 'amethyst',
          seconds: 0,
          bonusCentiseconds: 0,
          bonusCredits: {},
          earnedAt: now,
          day: today,
          targets: {},
        );
    final oldSeconds = ticket.seconds;
    if (paused) ticket.paused = true;
    ticket.bonusCentiseconds = ticket.bonusCentiseconds! + amount;
    ticket.seconds = ticket.bonusCentiseconds! ~/ 100;
    // Analytics records only newly available seconds at their credit time.
    // Carrying the fraction forward after redemption never earns it twice.
    if (!transfer && ticket.seconds > oldSeconds) {
      final at = _iso(now)!;
      final credits = ticket.bonusCredits!;
      credits[at] = (credits[at] ?? 0) + ticket.seconds - oldSeconds;
    }
    if (ticket.id == null) {
      await Ticket.db.insertRow(db, ticket, transaction: tx);
    } else {
      await Ticket.db.updateRow(db, ticket, transaction: tx);
    }
  }

  // A real habit ID is required. Neither planner occurrence IDs nor the
  // wallet itself can generate bonus. Spent tickets still count in full.
  Future<Map<(String, String), int>> _grossByHabit(
    String first,
    String last,
  ) async {
    final rows = await db.db.unsafeQuery(
      '''
      SELECT t."taskId", t.day, SUM(t.seconds)::bigint
      FROM dt_ticket t JOIN dt_task h ON h.uid = t."taskId" AND h.owner = t.owner
      WHERE t.owner = @owner AND t.day BETWEEN @first AND @last
      GROUP BY t."taskId", t.day
      ''',
      parameters: QueryParameters.named({
        'owner': owner,
        'first': first,
        'last': last,
      }),
      transaction: tx,
    );
    return {
      for (final row in rows)
        (row[0] as String, row[1] as String): row[2] as int,
    };
  }

  Future<void> settleAmethyst() async {
    final last = account.bonusDay;
    if (last != null && last.compareTo(today) >= 0) return;
    final current = await amethystTicket();
    // A boost belongs to one local earning day. A sync after a long
    // absence must not multiply every day in the catch-up window.
    final boostedDay = game.remove('nextBonusDay');
    final multiplier = game.remove('nextBonus') as int? ?? 1;
    account.bonusDay = today;
    account.bonusPrevious = current?.bonusCentiseconds ?? 0;
    account.bonusEarned = 0;

    if (tasks.isNotEmpty) {
      final created = {
        for (final t in tasks)
          t.uid: dayOf(tz.TZDateTime.from(t.createdAt, zone)),
      };
      final previous = {
        for (final t in tasks) t.uid: (t.streakPercent, t.shields),
      };
      final start =
          last ??
          (yesterday.compareTo(_amethystStart) < 0
              ? yesterday
              : _amethystStart);
      final oldest = created.values.reduce(
        (a, b) => a.compareTo(b) < 0 ? a : b,
      );
      var first = _civil(start.compareTo(oldest) > 0 ? start : oldest);
      final end = _civil(today);
      // Read a month at a time, including earlier counters for quotas and
      // carry-over. No per-habit database calls or scans of old tickets.
      while (first.isBefore(end)) {
        final size = min(31, end.difference(first).inDays);
        final through = dayOf(first.add(Duration(days: size - 1)));
        final gross = await _grossByHabit(dayOf(first), through);
        final days = await habitDays(through, lookback: 37 + size - 1);
        final records = <AmethystDay>[];
        for (var i = 0; i < size; i++, first = first.add(_day)) {
          final day = dayOf(first);
          final visited = game['visit'] == day ? <_HabitDay>[] : null;
          for (final h in days.values) {
            final t = h.task;
            if (day.compareTo(created[t.uid]!) < 0) continue;
            final actual = _evaluateHabit(
              t,
              first,
              h.counters,
              h.reviews,
              settling: true,
            );
            visited?.add(actual);
            final record = AmethystDay(
              task: t.id!,
              day: day,
              dailyTarget: t.dailyTarget,
              dailyLimit: t.dailyLimit,
              prior: t.streakPercent,
              priorShields: t.shields,
              multiplier: day == boostedDay ? multiplier : 1,
              outcome: actual.dueForStreak ? 'missed' : 'rest',
              gross: gross[(t.uid, day)] ?? 0,
            )..evaluate(actual);
            t.streakPercent = record.percent;
            t.shields = record.shieldsAfter;
            account.bonusEarned += record.earned;
            records.add(record);
          }
          if (visited != null) await settleMissions(day, visited);
        }
        if (records.isNotEmpty) {
          await AmethystDay.db.insert(db, records, transaction: tx);
        }
      }
      final changed = tasks
          .where((t) => (t.streakPercent, t.shields) != previous[t.uid])
          .toList();
      if (changed.isNotEmpty) {
        await Task.db.update(db, changed, transaction: tx);
      }
    }
    await depositAmethyst(account.bonusEarned, current: current);
    await Account.db.updateRow(db, account, transaction: tx);
  }

  // Yesterday's Screen Time upload, a visit ending after midnight, or a
  // delayed approval can add work to an already settled day. Re-evaluate
  // using that day's frozen target and budget, then replay later outcomes.
  Future<void> reconcileAmethyst(Task task, String day) async {
    if (day.compareTo(today) >= 0) return;
    final records = await AmethystDay.db.find(
      db,
      where: (d) => d.task.equals(task.id) & (d.day >= day),
      orderBy: (d) => d.day,
      transaction: tx,
    );
    if (records.isEmpty || records.first.day != day) return;
    final cursor = game['historyFrom'] as String?;
    if (cursor != null && cursor.compareTo(day) > 0) {
      game['historyFrom'] = day;
    }
    final original = records.first;
    final days = await habitDays(day);
    final actual = days[task.uid]!;
    await settleMissions(day, days.values, replay: true);
    final gross = await _grossByHabit(day, day);
    // A user may have applied a boost or extra shields between two
    // settlements, or after the most recent one. Carry those grants
    // forward at their original date. Replaying a missed day can refund
    // a consumed shield, which then protects the next eligible day.
    var percentDelta = 0;
    var shieldDelta = 0;
    var additional = 0;
    for (final d in records) {
      final was = d.earned;
      final oldPercent = d.percent;
      final oldShields = d.shieldsAfter;
      if (d == original) {
        d.gross = gross[(task.uid, day)] ?? 0;
        d.evaluate(actual);
      }
      d.prior += percentDelta;
      d.priorShields += shieldDelta;
      percentDelta = d.percent - oldPercent;
      shieldDelta = d.shieldsAfter - oldShields;
      additional += d.earned - was;
    }
    await AmethystDay.db.update(db, records, transaction: tx);
    if (percentDelta != 0 || shieldDelta != 0) {
      task.streakPercent += percentDelta;
      task.shields += shieldDelta;
      await Task.db.updateRow(db, task, transaction: tx);
    }
    if (additional > 0) {
      account.bonusEarned += additional;
      await depositAmethyst(additional, current: await amethystTicket());
      await Account.db.updateRow(db, account, transaction: tx);
    }
  }
}
