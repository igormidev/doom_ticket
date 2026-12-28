part of 'service.dart';

extension _HabitHistory on _Request {
  // Snapshots already load the day totals used by the quota engine, covering
  // 37 days back. Reuse them and send only days with activity to the apps.
  Future<Map<String, Json>> habitHistory(
    Map<String, _HabitDay> days,
    List<Ticket> tickets,
  ) async {
    final first = dayOf(DateTime.utc(local.year, local.month, local.day - 29));
    final result = <String, Json>{};
    final approved = <(String, String), ({int paid, int seconds})>{};
    if (days.values.any(
      (h) =>
          (h.task.kind == 'photo' || h.task.kind == 'video') &&
          h.counters.values.any(
            (d) => d.day.compareTo(first) >= 0 && d.completions > 0,
          ),
    )) {
      // DayTotal.done includes pending reservations. Only settled reviews
      // count, with the duration and day of submission even on compact pages.
      final rows = await db.db.unsafeQuery(
        '''
        SELECT "taskId", day, SUM(reserved)::bigint, SUM(seconds)::bigint
        FROM dt_review
        WHERE owner = @owner AND status = 'approved' AND day BETWEEN @first AND @today
        GROUP BY "taskId", day
      ''',
        parameters: QueryParameters.named({
          'owner': owner,
          'first': first,
          'today': today,
        }),
        transaction: tx,
      );
      for (final row in rows) {
        approved[(row[0] as String, row[1] as String)] = (
          paid: row[2] as int,
          seconds: row[3] as int,
        );
      }
    }

    final checkOlder = <String, String>{};
    for (final h in days.values) {
      final t = h.task;
      final created = dayOf(tz.TZDateTime.from(t.createdAt, zone));
      final fix = t.lastFix;
      final active = fix == null ? null : dayOf(tz.TZDateTime.from(fix, zone));
      final history = <Json>[];
      for (final d in h.counters.values) {
        if (d.day.compareTo(created) < 0 ||
            d.day.compareTo(first) < 0 ||
            d.day.compareTo(today) > 0) {
          continue;
        }
        final review = approved[(t.uid, d.day)];
        final seconds =
            d.macSeconds +
            d.iosSeconds +
            (review?.seconds ?? 0) +
            (active == d.day ? t.verifiedMs ~/ 1000 : 0);
        final started = active == d.day || seconds > 0 || d.carry > 0;
        if (d.completions == 0 && !started) continue;
        history.add({
          'day': d.day,
          'completions': t.byDay ? min(1, d.completions) : d.completions,
          'done': review?.paid ?? d.done,
          'progressSeconds': seconds,
          'started': started,
        });
      }
      history.sort((a, b) => (a['day'] as String).compareTo(b['day']));
      result[t.uid] = {
        'createdDay': created,
        'historyDay': today,
        'hasHistory': history.isNotEmpty,
        'history': history,
      };
      if (history.isEmpty && created.compareTo(first) < 0) {
        checkOlder[t.uid] = created;
      }
    }

    // The snapshot already includes all issued tickets. Usually this
    // answers the lifetime question without touching older counters.
    for (final ticket in tickets) {
      if (checkOlder.isEmpty) break;
      final created = checkOlder[ticket.taskId];
      if (created != null &&
          ticket.day.compareTo(created) >= 0 &&
          ticket.day.compareTo(today) <= 0) {
        result[ticket.taskId]!['hasHistory'] = true;
        checkOlder.remove(ticket.taskId);
      }
    }

    // An older unpaid completion must still reveal the week strip. Fetch
    // one date per habit, never its entire archive or one query per habit.
    if (checkOlder.isNotEmpty) {
      final older = await db.db.unsafeQuery(
        '''
        SELECT "taskId", MAX(day) FROM dt_day_total
        WHERE owner = @owner AND day < @first AND
              (completions > 0 OR "macSeconds" > 0 OR "iosSeconds" > 0 OR carry > 0)
        GROUP BY "taskId"
      ''',
        parameters: QueryParameters.named({'owner': owner, 'first': first}),
        transaction: tx,
      );
      for (final row in older) {
        final id = row[0] as String;
        final created = checkOlder[id];
        if (created != null && (row[1] as String).compareTo(created) >= 0) {
          result[id]!['hasHistory'] = true;
        }
      }
    }
    return result;
  }
}
