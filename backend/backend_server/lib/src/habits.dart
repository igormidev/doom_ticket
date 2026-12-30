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

const _quotaKeys = {'dailyQuota', 'weeklyQuota', 'monthlyQuota'};
const _habitFields = {'weekdays', 'period', 'quota', ..._quotaKeys};
typedef _ReviewDay = ({int held, int paid, int seconds});

extension _QuotaMode on Task {
  bool get byDay => unitSeconds > 0 && (kind == 'usage' || legacyDayQuota);

  // An explicit daily quota may allow unpaid completions after the ticket
  // budget is exhausted. A zero ticket budget never implies unlimited work.
  int get fixedCapacity =>
      dailyQuota > 0 ? dailyQuota : (dailyLimit > 0 ? dailyLimit : 100);
}

class _Progress {
  int done = 0;
  int held = 0;

  void add(_Progress other) {
    done += other.done;
    held += other.held;
  }

  bool reached(int quota) => quota > 0 && done >= quota;
  int room(int quota) => max(0, quota - done - held);
}

class _HabitDay {
  final Task task;
  final DayTotal? total;
  final Map<String, DayTotal> counters;
  final Map<String, _ReviewDay> reviews;
  final String? visitDay;
  final bool scheduled, carried, waiting;
  final _Progress daily, weekly, monthly;

  const _HabitDay(
    this.task,
    this.total,
    this.counters,
    this.reviews,
    this.visitDay,
    this.scheduled,
    this.carried,
    this.waiting,
    this.daily,
    this.weekly,
    this.monthly,
  );

  bool get _periodFull =>
      weekly.reached(task.weeklyQuota) || monthly.reached(task.monthlyQuota);
  // The completion that fills the last slot belongs to an eligible day,
  // even though the habit is already hidden from the remaining work.
  bool get quotaRest => daily.done == 0 && _periodFull;
  bool get _continuing => task.byDay && daily.done > 0;
  bool get _fixed => task.unitSeconds == 0;
  int get _paid => total?.done ?? 0;
  bool get _budgetFull =>
      _fixed ? daily.done >= task.fixedCapacity : _paid >= task.dailyLimit;

  // Preserve the old all-week list, which also shows habits at their ticket
  // cap. Reaching a personal target never consumes a slot or a ticket.
  bool get available =>
      scheduled &&
      !_periodFull &&
      !daily.reached(task.dailyQuota) &&
      (task.weekdayMask == 127 || !_budgetFull) &&
      !(_fixed && task.dailyLimit == 0 && _budgetFull);

  int get slots {
    if (_continuing) return 1;
    var left = _fixed
        ? daily.room(task.fixedCapacity)
        : task.dailyQuota > 0
        ? daily.room(task.dailyQuota)
        : 86400;
    if (task.weeklyQuota > 0) left = min(left, weekly.room(task.weeklyQuota));
    if (task.monthlyQuota > 0) {
      left = min(left, monthly.room(task.monthlyQuota));
    }
    return left;
  }

  bool get canRecord =>
      scheduled && !waiting && slots > 0 && (_fixed || _paid < task.dailyLimit);
  int get remaining => !canRecord
      ? 0
      : _fixed
      ? slots
      : task.dailyLimit - _paid;

  void requireOpen() {
    check(scheduled, 'not_scheduled', 409);
    check(!_periodFull || _continuing, 'period_limit', 409);
    check(!daily.reached(task.dailyQuota) || _continuing, 'daily_limit', 409);
    if (_fixed) {
      check(!_budgetFull, 'daily_limit', 409);
      if (task.dailyQuota == 0 && task.dailyLimit > 0) {
        check(_paid < task.dailyLimit, 'daily_limit', 409);
      }
    } else {
      check(_paid < task.dailyLimit, 'daily_limit', 409);
    }
    check(!waiting && slots > 0, 'review_pending', 409);
  }

  int activitySeconds(DayTotal day) =>
      day.macSeconds +
      day.iosSeconds +
      (reviews[day.day]?.seconds ?? 0) +
      (visitDay == day.day ? task.verifiedMs ~/ 1000 : 0);

  // A Screen Time report can arrive even on a day off. Keep raw activity
  // in history, but use the same eligibility for goals and reward missions.
  // Replays must respect the schedule frozen at settlement.
  bool passiveOnRest(AmethystDay? record) =>
      task.kind == 'usage' &&
      daily.done == 0 &&
      _paid == 0 &&
      (record == null ? !dueForStreak : record.outcome == 'rest');

  int get rawProgress => _fixed
      ? daily.done
      : total == null
      ? 0
      : activitySeconds(total!);

  int get targetProgress => passiveOnRest(null) ? 0 : rawProgress;

  Json get progress => {
    'icon': task.icon,
    'streakPercent': task.streakPercent,
    'dailyTarget': task.dailyTarget,
    'dailyTargetProgress': targetProgress,
    'dailyTargetReached':
        task.dailyTarget != null && targetProgress >= task.dailyTarget!,
    'dailyQuota': task.dailyQuota,
    'weeklyQuota': task.weeklyQuota,
    'monthlyQuota': task.monthlyQuota,
    'dailyDone': daily.done,
    'weeklyDone': weekly.done,
    'monthlyDone': monthly.done,
    'quotaUnit': task.byDay ? 'day' : 'completion',
    'period': task.quotaPeriod ?? 'week',
    'quota': task.quotaCount,
    'periodDone': task.quotaPeriod == 'month' ? monthly.done : weekly.done,
    'canRecord': canRecord,
    'availableToday': available,
    'quotaRest': quotaRest,
    'remaining': remaining,
  };

  Json get schedule => {
    ...progress,
    'weekdays': [
      for (var i = 1; i <= 7; i++)
        if (task.weekdayMask & (1 << (i - 1)) != 0) i,
    ],
    'carried': carried && available,
  };

  // Deliberately exclude coordinates, selections, prompts and account keys.
  Json get summary => {
    'id': task.uid,
    'title': task.title,
    'description': task.description,
    'kind': task.kind,
    'rewardSeconds': task.rewardSeconds,
    'unitSeconds': task.unitSeconds,
    'dailyLimit': task.dailyLimit,
    'done': _paid,
    if (task.nextReward != null) 'pending': _pendingRate(task),
    ...schedule,
  };
}

extension _Habits on _Request {
  void configureIcon(Task t) {
    if (!body.containsKey('icon')) return;
    final icon = body['icon'];
    if (icon is! String || (icon.isNotEmpty && !habitIcons.contains(icon))) {
      throw const Failure('invalid_icon');
    }
    t.icon = icon.isEmpty ? null : icon;
  }

  // The display target is independent of scheduling, quota mode and rates.
  // Changing it must not alter a running visit or restart a pending increase.
  void configureTarget(Task t) {
    if (!body.containsKey('dailyTarget')) return;
    final value = body.number(
      'dailyTarget',
      0,
      t.unitSeconds > 0 ? 86400 : 100,
      fallback: 0,
    );
    t.dailyTarget = value == 0 ? null : value;
  }

  void configureHabit(Task t) {
    final mask = body.containsKey('weekdays')
        ? _weekdayMask(body['weekdays'])
        : t.weekdayMask;
    final multiple = _quotaKeys.any(body.containsKey);
    final legacy = body.containsKey('period') || body.containsKey('quota');
    check(!multiple || !legacy, 'invalid_fields');
    if (multiple) {
      // Automatic time reports describe a continuous day. New explicit
      // quotas on discrete timed habits switch from days to sessions.
      final maxPerDay = t.kind == 'usage' && t.unitSeconds > 0 ? 1 : 100;
      if (body.containsKey('dailyQuota')) {
        t.dailyQuota = body.number('dailyQuota', 0, maxPerDay);
      }
      if (body.containsKey('weeklyQuota')) {
        t.weeklyQuota = body.number('weeklyQuota', 0, 7 * maxPerDay);
      }
      if (body.containsKey('monthlyQuota')) {
        t.monthlyQuota = body.number('monthlyQuota', 0, 31 * maxPerDay);
      }
      t.legacyDayQuota = false;
      // Older clients display a single period. Keep their selected period
      // if both are active, otherwise project the one enabled period.
      if (t.weeklyQuota == 0 && t.monthlyQuota > 0) t.quotaPeriod = 'month';
      if (t.monthlyQuota == 0 && t.weeklyQuota > 0) t.quotaPeriod = 'week';
      t.quotaCount = t.quotaPeriod == 'month' ? t.monthlyQuota : t.weeklyQuota;
    } else if (legacy) {
      final period = body.containsKey('period')
          ? body.oneOf('period', {'week', 'month'})
          : t.quotaPeriod ?? 'week';
      final maxDays = period == 'week' ? 7 : 31;
      final maximum = maxDays * (t.unitSeconds > 0 ? 1 : 100);
      final count = body.containsKey('quota')
          ? body.number('quota', 0, maximum)
          : t.quotaCount;
      check(count <= maximum, 'invalid_quota');
      final simultaneous =
          (t.weeklyQuota > 0 && t.monthlyQuota > 0) || period == t.quotaPeriod;
      if (!simultaneous || period == 'week') {
        t.weeklyQuota = period == 'week' ? count : 0;
      }
      if (!simultaneous || period == 'month') {
        t.monthlyQuota = period == 'month' ? count : 0;
      }
      t.quotaPeriod = period;
      t.quotaCount = count;
      if (t.id == null && t.unitSeconds > 0) t.legacyDayQuota = true;
    }
    if (mask != t.weekdayMask) {
      t.scheduleFrom = now;
      t.weekdayMask = mask;
    }
    t.quotaPeriod ??= 'week';
  }

  Future<Json> createHabit() async {
    check(platform == 'agent', 'unauthorized', 401);
    final t = await create();
    return (await habitDay(t, today)).summary;
  }

  Future<Json> updateHabit() async {
    check(platform == 'agent', 'unauthorized', 401);
    const fields = {
      'weekdays',
      ..._quotaKeys,
      'icon',
      'dailyTarget',
      'dailyLimit',
      'rewardSeconds',
      'unitSeconds',
    };
    final changes = body.keys.toSet()
      ..removeAll({'agentKey', 'requestId', 'taskId'});
    check(changes.isNotEmpty && fields.containsAll(changes), 'invalid_fields');
    final t = task;
    if (changes.any(_habitFields.contains)) {
      check(t.startedAt == null, 'visit_active', 409);
      configureHabit(t);
    }
    configureIcon(t);
    configureTarget(t);
    await configureReward(t, partial: true);
    await Task.db.updateRow(db, t, transaction: tx);
    return (await habitDay(t, today)).summary;
  }

  Future<List<Json>> habitsToday({bool includeHidden = false}) async {
    final days = await habitDays(today);
    return [
      for (final h in days.values)
        if (includeHidden || h.available) h.summary,
    ];
  }

  Future<_HabitDay> habitDay(Task t, String day) async =>
      (await habitDays(day, only: t))[t.uid]!;

  // At most six days back to the selected weekday, plus its entire month,
  // and one day forward for late usage reports from yesterday.
  Future<Map<String, _HabitDay>> habitDays(
    String day, {
    Task? only,
    int lookback = 37,
  }) async {
    final date = DateTime.parse('${day}T00:00:00Z');
    final first = dayOf(date.subtract(Duration(days: lookback)));
    final last = dayOf(date.add(_day));
    final counters = await DayTotal.db.find(
      db,
      where: (d) {
        final window =
            d.owner.equals(owner) & (d.day >= first) & (d.day <= last);
        return only == null ? window : window & d.taskId.equals(only.uid);
      },
      transaction: tx,
    );
    final byTask = <String, Map<String, DayTotal>>{};
    for (final d in counters) {
      (byTask[d.taskId] ??= {})[d.day] = d;
    }
    final reviews = <String, Map<String, _ReviewDay>>{};
    final relevant = only == null ? tasks : [only];
    if (relevant.any((t) => t.kind == 'photo' || t.kind == 'video')) {
      // A single bounded query supplies quota reservations, settled history
      // and verified video duration for both native and agent clients.
      final rows = await db.db.unsafeQuery(
        '''
        SELECT "taskId", day,
               COUNT(*) FILTER (WHERE "completedAt" IS NULL),
               COALESCE(SUM(reserved) FILTER (WHERE status = 'approved'), 0)::bigint,
               COALESCE(SUM(seconds) FILTER (WHERE status = 'approved'), 0)::bigint
        FROM dt_review
        WHERE owner = @owner AND day BETWEEN @first AND @last
          AND kind IN ('photo', 'video')
          AND ("completedAt" IS NULL OR status = 'approved')
          ${only == null ? '' : 'AND "taskId" = @taskId'}
        GROUP BY "taskId", day
      ''',
        parameters: QueryParameters.named({
          'owner': owner,
          'first': first,
          'last': last,
          if (only != null) 'taskId': only.uid,
        }),
        transaction: tx,
      );
      for (final row in rows) {
        final daily = reviews[row[0] as String] ??= {};
        daily[row[1] as String] = (
          held: row[2] as int,
          paid: row[3] as int,
          seconds: row[4] as int,
        );
      }
    }
    return {
      for (final t in relevant)
        t.uid: _evaluateHabit(
          t,
          date,
          byTask[t.uid] ?? {},
          reviews[t.uid] ?? {},
        ),
    };
  }

  _HabitDay _evaluateHabit(
    Task t,
    DateTime date,
    Map<String, DayTotal> counters,
    Map<String, _ReviewDay> reviews, {
    bool settling = false,
  }) {
    final day = dayOf(date);
    final week = _periodStart(date, 'week');
    final month = _periodStart(date, 'month');
    var occurrence = date;
    while (t.weekdayMask & (1 << (occurrence.weekday - 1)) == 0) {
      occurrence = occurrence.subtract(const Duration(days: 1));
    }
    final start = dayOf(
      tz.TZDateTime.from(t.scheduleFrom ?? t.createdAt, zone),
    );
    final anchor = dayOf(occurrence);
    final anchorWeek = _periodStart(occurrence, 'week');
    final anchorMonth = _periodStart(occurrence, 'month');
    var due = t.weekdayMask == 127 || anchor.compareTo(start) >= 0;
    final daily = _Progress(), weekly = _Progress(), monthly = _Progress();
    final priorWeek = _Progress(), priorMonth = _Progress();
    var waiting = false;
    final next = date.add(const Duration(days: 1));
    for (final d in counters.values) {
      // Later completions must not consume an earlier day's quota.
      if (settling && d.day.compareTo(day) > 0) continue;
      final pending = reviews[d.day]?.held ?? 0;
      if (d.completions == 0 && pending == 0) continue;
      final count = _Progress()
        ..done = t.byDay ? min(1, d.completions) : d.completions
        ..held = t.byDay ? (d.completions == 0 ? min(1, pending) : 0) : pending;
      if (d.day == day) daily.add(count);
      final actual = DateTime.parse('${d.day}T00:00:00Z');
      final bucketWeek = _periodStart(actual, 'week');
      final bucketMonth = _periodStart(actual, 'month');
      if (bucketWeek == week) {
        weekly.add(count);
      } else if (bucketWeek == anchorWeek) {
        priorWeek.add(count);
      }
      if (bucketMonth == month) {
        monthly.add(count);
      } else if (bucketMonth == anchorMonth) {
        priorMonth.add(count);
      }
      if (d.day.compareTo(anchor) >= 0 && d.day.compareTo(day) < 0) {
        if (count.done > 0) due = false;
        if (count.held > 0) waiting = true;
      }
      // A late report cannot also earn for a day already credited as
      // a carry-over on the subsequent day.
      if (d.day == dayOf(next) &&
          t.weekdayMask & (1 << (next.weekday - 1)) == 0) {
        due = false;
      }
    }
    if (priorWeek.reached(t.weeklyQuota) ||
        priorMonth.reached(t.monthlyQuota)) {
      due = false;
    }
    final fix = t.lastFix;
    return _HabitDay(
      t,
      counters[day],
      counters,
      reviews,
      fix == null ? null : dayOf(tz.TZDateTime.from(fix, zone)),
      due,
      anchor != day,
      waiting,
      daily,
      weekly,
      monthly,
    );
  }
}
