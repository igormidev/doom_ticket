part of 'service.dart';

// Civil dates are represented at UTC midnight only for calendar arithmetic.
// The account timezone determines which date a real timestamp belongs to.
DateTime _periodStart(DateTime date, String? period) => period == 'month'
    ? DateTime.utc(date.year, date.month)
    : date.subtract(Duration(days: date.weekday - 1));

int _weekdayMask(Object? input) {
  if (input is! List || input.isEmpty || input.length > 7) {
    throw const Failure('invalid_weekdays');
  }
  var mask = 0;
  for (final day in input) {
    if (day is! int || day < 1 || day > 7 || mask & (1 << (day - 1)) != 0) {
      throw const Failure('invalid_weekdays');
    }
    mask |= 1 << (day - 1);
  }
  return mask;
}

class _HabitDay {
  final Task task;
  final DayTotal? total;
  final bool scheduled;
  final bool carried;
  final int periodDone;
  final int occupied;
  final bool waiting;
  final int earnedToday;

  const _HabitDay(
    this.task,
    this.total,
    this.scheduled,
    this.carried,
    this.periodDone,
    this.occupied,
    this.waiting,
    this.earnedToday,
  );

  bool get capped => task.quotaCount > 0 && periodDone >= task.quotaCount;

  bool get available =>
      scheduled &&
      !capped &&
      (task.weekdayMask == 127 || earnedToday < task.dailyLimit);

  // A timed day counts once. The rest of today's verified time can still
  // accrue against its daily limit, even if this was the last eligible day.
  bool get continuing => task.unitSeconds > 0 && earnedToday > 0;

  int get slots => task.quotaCount == 0 || continuing
      ? task.dailyLimit
      : max(0, task.quotaCount - occupied);

  bool get canRecord => scheduled && !waiting && slots > 0;

  void requireOpen() {
    check(scheduled, 'not_scheduled', 409);
    check(!capped || continuing, 'period_limit', 409);
    check(!waiting && slots > 0, 'review_pending', 409);
  }

  Json get schedule => {
    'weekdays': [
      for (var i = 1; i <= 7; i++)
        if (task.weekdayMask & (1 << (i - 1)) != 0) i,
    ],
    'period': task.quotaPeriod ?? 'week',
    'quota': task.quotaCount,
    'periodDone': periodDone,
    'availableToday': available,
    'carried': carried && available,
  };

  // Deliberately exclude coordinates, selections, prompts and account keys.
  Json get summary {
    final done = total?.done ?? 0;
    final left = max(0, task.dailyLimit - done);
    return {
      'id': task.uid,
      'title': task.title,
      'description': task.description,
      'kind': task.kind,
      'rewardSeconds': task.rewardSeconds,
      'unitSeconds': task.unitSeconds,
      'dailyLimit': task.dailyLimit,
      'done': done,
      'remaining': !canRecord
          ? 0
          : task.unitSeconds > 0
          ? left
          : min(left, slots),
      ...schedule,
    };
  }
}

extension _Habits on _Request {
  void configureHabit(Task t) {
    final mask = body.containsKey('weekdays')
        ? _weekdayMask(body['weekdays'])
        : t.weekdayMask;
    final period = body.containsKey('period')
        ? body.oneOf('period', {'week', 'month'})
        : t.quotaPeriod ?? 'week';
    final maxDays = period == 'week' ? 7 : 31;
    final maximum = maxDays * (t.unitSeconds > 0 ? 1 : 100);
    if (body.containsKey('quota')) {
      t.quotaCount = body.number('quota', 0, maximum);
    }
    check(t.quotaCount <= maximum, 'invalid_quota');
    if (mask != t.weekdayMask) {
      // Never carry a missed occurrence from before this schedule existed.
      t.scheduleFrom = now;
      t.weekdayMask = mask;
    }
    t.quotaPeriod = period;
  }

  Future<Json> createHabit() async {
    check(platform == 'agent', 'unauthorized', 401);
    final t = await create();
    return (await habitDay(t, today)).summary;
  }

  Future<List<Json>> habitsToday() async {
    final days = await habitDays(today);
    return [
      for (final h in days.values)
        if (h.available) h.summary,
    ];
  }

  Future<_HabitDay> habitDay(Task t, String day) async =>
      (await habitDays(day, only: t))[t.uid]!;

  // Bounded even for accounts with years of history. The oldest possible
  // occurrence is six days old. Include its whole period and any later
  // reports in that period, since Screen Time can backfill yesterday.
  Future<Map<String, _HabitDay>> habitDays(String day, {Task? only}) async {
    final date = DateTime.parse('${day}T00:00:00Z');
    final dates = {
      for (var i = -1; i <= 37; i++) dayOf(date.subtract(Duration(days: i))),
    };
    final counters = await DayTotal.db.find(
      db,
      where: (d) {
        final window = d.owner.equals(owner) & d.day.inSet(dates);
        return only == null ? window : window & d.taskId.equals(only.uid);
      },
      transaction: tx,
    );
    final byTask = <String, Map<String, DayTotal>>{};
    for (final d in counters) {
      (byTask[d.taskId] ??= {})[d.day] = d;
    }
    final holds = <String, Map<String, int>>{};
    final relevant = only == null ? tasks : [only];
    if (relevant.any((t) => t.kind == 'photo' || t.kind == 'video')) {
      final pending = await Review.db.find(
        db,
        where: (r) =>
            r.owner.equals(owner) &
            r.day.inSet(dates) &
            r.completedAt.equals(null),
        transaction: tx,
      );
      for (final r in pending) {
        final daily = holds[r.taskId] ??= {};
        daily[r.day] = (daily[r.day] ?? 0) + r.reserved;
      }
    }
    return {
      for (final t in relevant)
        t.uid: _evaluateHabit(t, date, byTask[t.uid] ?? {}, holds[t.uid] ?? {}),
    };
  }

  _HabitDay _evaluateHabit(
    Task t,
    DateTime date,
    Map<String, DayTotal> counters,
    Map<String, int> holds,
  ) {
    final day = dayOf(date);
    final period = _periodStart(date, t.quotaPeriod);
    var occurrence = date;
    while (t.weekdayMask & (1 << (occurrence.weekday - 1)) == 0) {
      occurrence = occurrence.subtract(const Duration(days: 1));
    }
    final start = dayOf(
      tz.TZDateTime.from(t.scheduleFrom ?? t.createdAt, zone),
    );
    final anchor = dayOf(occurrence);
    final anchorPeriod = _periodStart(occurrence, t.quotaPeriod);
    var due = t.weekdayMask == 127 || anchor.compareTo(start) >= 0;
    var periodDone = 0;
    var occupied = 0;
    var oldPeriodDone = 0;
    var waiting = false;
    final next = date.add(const Duration(days: 1));
    for (final d in counters.values) {
      if (d.done == 0) continue;
      final actual = max(0, d.done - (holds[d.day] ?? 0));
      final count = t.unitSeconds > 0 ? min(1, actual) : actual;
      final slot = t.unitSeconds > 0 ? 1 : d.done;
      final bucket = _periodStart(
        DateTime.parse('${d.day}T00:00:00Z'),
        t.quotaPeriod,
      );
      if (bucket == period) {
        periodDone += count;
        occupied += slot;
      } else if (bucket == anchorPeriod) {
        oldPeriodDone += count;
      }
      if (d.day.compareTo(anchor) >= 0 && d.day.compareTo(day) < 0) {
        if (actual > 0) due = false;
        if (actual == 0) waiting = true;
      }
      // A late usage report for yesterday must not redeem an occurrence
      // that already earned credit as a carry-over today.
      if (d.day == dayOf(next) &&
          t.weekdayMask & (1 << (next.weekday - 1)) == 0) {
        due = false;
      }
    }
    // A weekday suppressed by last week's/month's quota wasn't missed.
    if (t.quotaCount > 0 && oldPeriodDone >= t.quotaCount) due = false;
    return _HabitDay(
      t,
      counters[day],
      due,
      anchor != day,
      periodDone,
      occupied,
      waiting,
      max(0, (counters[day]?.done ?? 0) - (holds[day] ?? 0)),
    );
  }
}
