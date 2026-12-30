part of 'service.dart';

extension _HabitHistory on _Request {
  // Snapshots already load the day totals used by the quota engine, covering
  // 37 days back. Reuse them and send only days with activity to the apps.
  Future<Map<String, Json>> habitHistory(
    Map<String, _HabitDay> days,
    List<Ticket> tickets,
  ) async {
    final first = dayOf(DateTime.utc(local.year, local.month, local.day - 29));
    // Count settled goals since the last unprotected absence. A booster
    // changes the percentage, never the day number. The count can pass 21.
    final streaks = <int, int>{};
    if (days.values.any((h) => h.task.streakPercent > 0)) {
      final rows = await db.db.unsafeQuery(
        '''
        SELECT task, COUNT(*) FROM (
          SELECT d.task, d.day, d.outcome,
            MAX(d.day) FILTER (WHERE d.outcome = 'missed'
              AND (d.prior = 0 OR d."priorShields" = 0))
              OVER (PARTITION BY d.task) AS last_reset
          FROM dt_amethyst_day d JOIN dt_task t ON d.task = t.id
          WHERE t.owner = @owner AND t."streakPercent" > 0
        ) s
        WHERE outcome = 'full' AND (last_reset IS NULL OR day > last_reset)
        GROUP BY task
        ''',
        parameters: QueryParameters.named({'owner': owner}),
        transaction: tx,
      );
      for (final row in rows) {
        streaks[row[0] as int] = row[1] as int;
      }
    }
    final result = <String, Json>{};
    final checkOlder = <String, String>{};
    for (final h in days.values) {
      final t = h.task;
      final created = dayOf(tz.TZDateTime.from(t.createdAt, zone));
      final history = <Json>[];
      for (final d in h.counters.values) {
        if (d.day.compareTo(created) < 0 ||
            d.day.compareTo(first) < 0 ||
            d.day.compareTo(today) > 0) {
          continue;
        }
        final review = h.reviews[d.day];
        final seconds = h.activitySeconds(d);
        final started = h.visitDay == d.day || seconds > 0 || d.carry > 0;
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
        'streakDays': streaks[t.id] ?? 0,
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
