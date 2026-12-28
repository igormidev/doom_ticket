part of 'service.dart';

// A UTC midnight here is a calendar label, not an instant in the user's day.
// Add days to the label, then resolve each boundary in the account timezone.
// This avoids losing an hour or a date on DST transitions.
DateTime _civil(Object? input, [String field = 'day']) {
  if (input is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(input)) {
    throw Failure('invalid_$field');
  }
  final parsed = DateTime.tryParse('${input}T00:00:00Z');
  if (parsed == null || parsed.year < 1 || _ymd(parsed) != input) {
    throw Failure('invalid_$field');
  }
  return parsed;
}

String _ymd(DateTime day) => day.toIso8601String().split('T').first;
const _day = Duration(days: 1);

List<int> _numbers(Object? input, String name, int maximum) {
  if (input is! List || input.isEmpty || input.length > maximum) {
    throw Failure('invalid_$name');
  }
  final result = <int>{};
  for (final day in input) {
    if (day is! int || day < 1 || day > maximum || !result.add(day)) {
      throw Failure('invalid_$name');
    }
  }
  return result.toList()..sort();
}

extension _Recurrence on _Request {
  DateTime _wall(DateTime day, [String? time]) => tz.TZDateTime(
    zone,
    day.year,
    day.month,
    day.day,
    time == null ? 0 : int.parse(time.substring(0, 2)),
    time == null ? 0 : int.parse(time.substring(3)),
  ).toUtc();

  PlanSeries _newSeries() {
    final schedule = body.containsKey('schedule')
        ? body['schedule']
        : {
            'mode': 'dates',
            'dates': [today],
          };
    if (schedule is! Json) throw const Failure('invalid_schedule');
    const options = {
      'daily': null,
      'weekly': 'weekdays',
      'monthly': 'monthDays',
      'dates': 'dates',
    };
    final mode = schedule['mode'];
    if (mode is! String ||
        !options.containsKey(mode) ||
        schedule.keys.any((key) => key != 'mode' && key != options[mode])) {
      throw const Failure('invalid_schedule');
    }
    final dates = <String>[];
    if (mode == 'dates') {
      final values = schedule['dates'];
      if (values is! List || values.isEmpty || values.length > 366) {
        throw const Failure('invalid_dates');
      }
      for (final raw in values) {
        final date = _ymd(_civil(raw, 'dates'));
        check(
          date.compareTo(today) >= 0 && !dates.contains(date),
          'invalid_dates',
        );
        dates.add(date);
      }
      dates.sort();
    }
    final time = body['dueTime'];
    if (time != null &&
        (time is! String ||
            !RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d$').hasMatch(time))) {
      throw const Failure('invalid_dueTime');
    }
    final days = body['dueDays'] != null
        ? body.number('dueDays', 0, 3650)
        : time == null
        ? null
        : 0;
    final unit = body.containsKey('unitSeconds')
        ? body.number('unitSeconds', 0, 60)
        : 0;
    check(unit == 0 || unit == 60, 'invalid_unitSeconds');
    final series = PlanSeries(
      owner: owner,
      uid: uid(),
      title: body.text('title', 120, required: true),
      description: body.text('description', 2048, required: true),
      question: body.text('question', 2048, required: true),
      rewardSeconds: platform == 'agent' || body.containsKey('rewardSeconds')
          ? body.number('rewardSeconds', 1, 1800)
          : 300,
      unitSeconds: unit,
      createdAt: now,
      firstDay: today,
      mode: mode,
      weekdays: mode == 'weekly'
          ? _numbers(schedule['weekdays'], 'weekdays', 7)
          : [],
      monthDays: mode == 'monthly'
          ? _numbers(schedule['monthDays'], 'monthDays', 31)
          : [],
      dates: dates,
      carry: body.containsKey('carry')
          ? body.oneOf('carry', {'day', 'replace', 'stack'})
          : 'stack',
      dueDays: days,
      dueTime: time as String?,
    );
    final first = _scheduled(series, _civil(today));
    if (first == null) throw const Failure('invalid_dates');
    series.firstDay = _ymd(first);
    final deadline = _deadline(series, first);
    if (deadline != null) {
      check(deadline.isAfter(_start(series, first)), 'invalid_dueTime');
      if (dates.isNotEmpty) {
        check(
          _deadline(series, _civil(dates.last))!.year <= 9999,
          'invalid_dueDays',
        );
      }
    }
    return series;
  }

  // Find a scheduled day directly. At most seven weekday checks or three
  // months suffice, even for a recurrence decades away or a skipped 31st.
  DateTime? _scheduled(PlanSeries s, DateTime from, {bool previous = false}) {
    final first = _civil(s.firstDay);
    final stop = s.stoppedAt == null
        ? null
        : _civil(dayOf(tz.TZDateTime.from(s.stoppedAt!, zone)));
    if (previous && stop != null && from.isAfter(stop)) from = stop;
    if (!previous && from.isBefore(first)) from = first;
    if (from.isBefore(first) || stop != null && from.isAfter(stop)) return null;
    final direction = previous ? -1 : 1;
    DateTime? found;
    switch (s.mode) {
      case 'daily':
        found = from;
      case 'weekly':
        for (var i = 0; i < 7; i++) {
          final day = from.add(Duration(days: i * direction));
          if (s.weekdays.contains(day.weekday)) {
            found = day;
            break;
          }
        }
      case 'monthly':
        final days = previous ? s.monthDays.reversed : s.monthDays;
        for (var i = 0; i < 3 && found == null; i++) {
          final month = DateTime.utc(from.year, from.month + i * direction);
          for (final number in days) {
            final candidate = DateTime.utc(month.year, month.month, number);
            if (candidate.month != month.month ||
                candidate.compareTo(from) * direction < 0) {
              continue;
            }
            found = candidate;
            break;
          }
        }
      case 'dates':
        final key = _ymd(from);
        final values = previous ? s.dates.reversed : s.dates;
        for (final date in values) {
          if (date.compareTo(key) * direction >= 0) {
            found = _civil(date);
            break;
          }
        }
    }
    if (found == null ||
        found.year > 9999 ||
        found.isBefore(first) ||
        stop != null && found.isAfter(stop)) {
      return null;
    }
    return found;
  }

  DateTime _start(PlanSeries s, DateTime day) {
    final midnight = _wall(day);
    return s.createdAt.isAfter(midnight) ? s.createdAt : midnight;
  }

  DateTime? _deadline(PlanSeries s, DateTime day) {
    final days = s.dueDays;
    if (days == null) return null;
    return _wall(
      day.add(Duration(days: days + (s.dueTime == null ? 1 : 0))),
      s.dueTime,
    );
  }

  DateTime? _expires(PlanSeries s, DateTime day, DateTime? deadline) {
    final rollover = switch (s.carry) {
      'day' => day.add(_day),
      'replace' => _scheduled(s, day.add(_day)),
      _ => null,
    };
    if (rollover == null) return deadline;
    final boundary = _wall(rollover);
    return deadline == null || boundary.isBefore(deadline)
        ? boundary
        : deadline;
  }

  Json _occurrence(
    PlanSeries series,
    DateTime day,
    PlanOutcome? outcome, [
    Review? review,
  ]) {
    final start = _start(series, day);
    final deadline = _deadline(series, day);
    final expires = _expires(series, day, deadline);
    final expired = expires != null && !expires.isAfter(now);
    // A refusal preserves the audit trail but doesn't close the occurrence.
    final closed = outcome?.status == 'rejected' ? null : outcome;
    return {
      'id': '${series.uid}:${_ymd(day)}',
      'seriesId': series.uid,
      'title': series.title,
      'description': series.description,
      'question': series.criterion,
      'rewardSeconds': series.rewardSeconds,
      'unitSeconds': series.unitSeconds,
      'awardedSeconds': outcome?.awardedSeconds ?? 0,
      if (outcome?.minutes != null) 'minutes': outcome!.minutes,
      if (platform != 'agent' && review != null) ...{
        'reviewId': review.uid,
        'reviewStatus': review.status,
        if (review.message.isNotEmpty) 'reviewMessage': review.message,
      },
      'createdAt': _iso(series.createdAt),
      'start': _iso(start),
      'deadline': _iso(deadline),
      'expiresAt': _iso(expires),
      'end': _iso(closed?.endedAt ?? (expired ? expires : null)),
      'status':
          closed?.status ??
          (expired
              ? 'failed'
              : start.isAfter(now)
              ? 'scheduled'
              : 'open'),
      'schedule': {
        'mode': series.mode,
        if (series.weekdays.isNotEmpty) 'weekdays': series.weekdays,
        if (series.monthDays.isNotEmpty) 'monthDays': series.monthDays,
        if (series.dates.isNotEmpty) 'dates': series.dates,
      },
      'carry': series.carry,
      'dueDays': series.dueDays,
      'dueTime': series.dueTime,
      'stopped': series.stoppedAt != null,
    };
  }
}

extension _PlanTerms on PlanSeries {
  // Tasks created before review criteria existed still have a usable goal.
  String get criterion =>
      question ?? (description.isEmpty ? title : description);
}
