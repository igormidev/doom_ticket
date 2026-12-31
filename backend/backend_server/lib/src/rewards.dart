part of 'service.dart';

const _rewardWrites = {'openChest', 'modifier', 'forge', 'pauseBonus'};

// Intervals are integer and half open. One server-side draw per grant.
const rewardWeights = {
  'boost1': 7984,
  'boost2': 2769,
  'boost3': 1279,
  'boost5': 832,
  'shieldBronze': 3514,
  'shieldSilver': 2024,
  'shieldGold': 1279,
  'shieldDiamond': 832,
  'next2': 6494,
  'next3': 2769,
  'next5': 416,
  'ticket3': 10219,
  'ticket5': 7239,
  'ticket10': 4259,
  'ticket15': 2769,
  'ticket30': 1279,
  'forgeGold': 4259,
  'forgeLegend': 2024,
  'current150': 2769,
  'current200': 1726,
  'current300': 1130,
  'convert': 1577,
  'extend1x48': 7239,
  'extend3x48': 2769,
  'extend1x168': 2471,
  'extend3x168': 1279,
};
final int totalWeight = rewardWeights.values.reduce((a, b) => a + b);
final _dropRandom = Random.secure();
String _drawItem() => itemAt(_dropRandom.nextInt(totalWeight));

String itemAt(int draw) {
  RangeError.checkValueInInterval(draw, 0, totalWeight - 1);
  for (final e in rewardWeights.entries) {
    if (draw < e.value) return e.key;
    draw -= e.value;
  }
  throw StateError('Invalid drop table');
}

// Stage threshold -> number of individually claimable chests.
const badgeTracks = <String, Map<int, int>>{
  'login': {3: 1, 7: 2, 21: 3, 30: 3, 45: 5},
  'streak': {3: 2, 5: 3, 10: 2, 15: 2, 20: 2, 21: 2, 25: 3},
  'streak2': {3: 2, 5: 2, 10: 3, 21: 3},
  'streak3': {3: 2, 5: 2, 10: 3, 21: 3},
  'forge': {1: 2, 3: 1, 5: 2, 10: 2, 20: 3},
  'gold': {1: 3, 2: 2, 3: 2, 5: 2},
  'legend': {1: 2, 2: 3, 3: 3},
  'merge': {3: 2, 5: 3, 7: 4},
  'pair30': {2: 1},
  'habits': {1: 1, 2: 2, 3: 3, 5: 4},
  'plans': {1: 1, 2: 2, 3: 2, 5: 3, 10: 3, 20: 4, 30: 5, 50: 5},
  'place': {1: 1},
  'photo': {1: 1},
  'video': {1: 2},
  'usage': {1: 2},
  'insights': {1: 1},
  'blocked': {5: 1, 8: 2},
  'opened': {1: 1, 5: 2, 10: 3, 25: 4, 50: 5, 100: 6},
  'shields': {2: 1, 3: 2, 5: 3},
  'shields2': {2: 1, 3: 2, 5: 3},
  'shields3': {2: 2, 3: 3, 5: 3},
  'boost': {1: 1, 2: 1, 3: 2, 5: 3, 10: 3, 25: 4, 50: 5},
  'boost5': {1: 2},
  'next5': {1: 2},
  'extend': {5: 1, 10: 1, 20: 2, 40: 2, 75: 2, 100: 3, 150: 3},
  'planDays': {3: 1, 5: 1, 10: 2, 15: 2},
};
const _trail = [3, 6, 10, 15, 20, 21];

extension _Rewards on _Request {
  Json group(String name) => game[name] ??= <String, dynamic>{};
  int best(String key) => group('stats')[key] ?? 0;
  void recordBest(String key, int value) {
    if (value > best(key)) group('stats')[key] = value;
  }

  void track(String key, [int delta = 1]) => recordBest(key, best(key) + delta);

  Future<ChestGrant> _pendingChest() async {
    final key = body.text('id', 160, required: true);
    final grant = await ChestGrant.db.findFirstRow(
      db,
      where: (g) => g.owner.equals(owner) & g.key.equals(key),
      transaction: tx,
    );
    if (grant == null || grant.openedAt != null) {
      throw const Failure('chest_unavailable', 409);
    }
    return grant;
  }

  Future<Json> prepareChest() async {
    final grant = await _pendingChest();
    // A game response always assigns the prize before advertising a chest.
    // A legacy key from an older deployment may require a fresh game sync.
    check(grant.item != null, 'chest_unavailable', 409);
    return {'item': grant.item};
  }

  Future<Json> openChest() async {
    final grant = await _pendingChest();
    // Older clients can still open a pre-upgrade grant without a game sync.
    final item = grant.item ?? _drawItem();
    grant.openedAt = now;
    grant.item = item;
    await ChestGrant.db.updateRow(db, grant, transaction: tx);
    track('opened');
    if (item.startsWith('ticket')) {
      await grantTicket(int.parse(item.substring(6)) * 60);
    } else {
      for (final name in ['inventory', 'unseen']) {
        final counts = group(name);
        counts[item] = (counts[item] as int? ?? 0) + 1;
      }
      game['version'] = (game['version'] as int? ?? 0) + 1;
    }
    return {'item': item};
  }

  Future<void> consumeItem() async {
    final item = body.oneOf('item', rewardWeights.keys.toSet());
    final bag = group('inventory');
    final n = bag[item] as int? ?? 0;
    check(n > 0 && !item.startsWith('ticket'), 'item_unavailable', 409);
    final before = {for (final t in tasks) t.uid: t.streakPercent};
    await applyModifier(item);
    if (n == 1) {
      bag.remove(item);
    } else {
      bag[item] = n - 1;
    }
    final unseen = group('unseen');
    if ((unseen[item] ?? 0) >= n) {
      if (n == 1) {
        unseen.remove(item);
      } else {
        unseen[item] = n - 1;
      }
    }
    _rank('shields', tasks.map((t) => t.shields));
    _rank('streak', tasks.map((t) => t.streakPercent));
    if (item.startsWith('boost')) {
      final grants = _Grants(this);
      for (final t in tasks) {
        grants.streak(t.uid, today, before[t.uid]!, t.streakPercent);
      }
      await grants.flush();
    }
  }

  void _rank(String key, Iterable<int> values) {
    final ranked = values.toList()..sort((a, b) => b.compareTo(a));
    for (var i = 0; i < min(3, ranked.length); i++) {
      recordBest(i == 0 ? key : '$key${i + 1}', ranked[i]);
    }
  }

  Future<void> _planStats() async {
    final rows = await db.db.unsafeQuery(
      '''
      SELECT ("createdAt" AT TIME ZONE 'UTC' AT TIME ZONE @zone)::date::text, COUNT(*)
      FROM dt_plan_series WHERE owner = @owner GROUP BY 1 ORDER BY 1
    ''',
      parameters: QueryParameters.named({
        'owner': owner,
        'zone': account.timezone,
      }),
      transaction: tx,
    );
    DateTime? previous;
    var run = 0, total = 0;
    for (final row in rows) {
      final date = _civil(row[0] as String);
      run = previous?.add(_day) == date ? run + 1 : 1;
      recordBest('planDays', run);
      total += row[1] as int;
      previous = date;
    }
    recordBest('plans', total);
    game['plansKnown'] = true;
  }

  void _visit() {
    if (game['visit'] == today) return;
    final chain = game['visit'] == yesterday ? (game['chain'] as int) + 1 : 1;
    recordBest('login', chain);
    game['visit'] = today;
    game['chain'] = chain;
    final pool = [
      'habitDone',
      'habitRepeat',
      'habitLimit',
      if (tasks.any((t) => t.dailyTarget != null)) 'habitGoal',
      if (tasks.any((t) => t.unitSeconds > 0)) 'habitTime',
    ]..shuffle(Random.secure());
    game['daily'] = <String, dynamic>{
      'free': 1,
      for (final id in pool.take(3))
        id: switch (id) {
          'habitTime' => 5,
          'habitRepeat' => tasks.length > 1 ? 2 : 1,
          _ => 1,
        },
    };
  }

  Map<String, int> _dailyScores(
    Iterable<_HabitDay> days,
    String day, {
    _Grants? grants,
    Map<int, AmethystDay>? frozen,
  }) {
    final scores = {
      'free': 1,
      'habitDone': 0,
      'habitRepeat': 0,
      'habitGoal': 0,
      'habitLimit': 0,
      'habitTime': 0,
    };
    var activity = 0;
    for (final h in days) {
      final t = h.task;
      final fixed = t.unitSeconds == 0;
      final record = frozen?[t.id];
      if (frozen != null && record == null) continue;
      final target = record == null ? t.dailyTarget : record.dailyTarget;
      final limit =
          record?.chestLimit ??
          (fixed && t.dailyQuota > 0
              ? t.dailyQuota
              : record?.dailyLimit ?? t.dailyLimit);
      final paid = h.reviews[day]?.paid ?? h.total?.done ?? 0;
      if (h.passiveOnRest(record)) continue;
      final progress = h.rawProgress;
      final met = target != null && progress >= target;
      final capped = limit > 0 && (fixed ? h.daily.done : paid) >= limit;
      final same = target == _limitInUnits(t, limit);
      if (met) {
        scores['habitGoal'] = scores['habitGoal']! + 1;
        grants?.habit(t.uid, day, 'goal', target);
      }
      if (capped) {
        scores['habitLimit'] = scores['habitLimit']! + 1;
        if (!same) grants?.habit(t.uid, day, 'limit', limit);
      }
      if (h.daily.done > 0 || paid > 0) {
        scores['habitDone'] = scores['habitDone']! + 1;
        scores['habitRepeat'] = scores['habitRepeat']! + max(1, h.daily.done);
      }
      if (!fixed) activity += progress;
    }
    scores['habitTime'] = activity ~/ 60;
    return scores;
  }

  // Settle an earned mission even if the last log came from another client
  // after the app closed. The free grant keeps the original random selection
  // after rollover, including after the player has opened that chest.
  Future<void> settleMissions(
    String day,
    Iterable<_HabitDay> days, {
    bool replay = false,
  }) async {
    Json missions;
    if (game['visit'] == day) {
      missions = group('daily');
    } else {
      final daily = await ChestGrant.db.findFirstRow(
        db,
        where: (g) => g.owner.equals(owner) & g.key.equals('$day/free/1/0'),
        transaction: tx,
      );
      if (daily?.missions == null) return;
      missions = jsonDecode(daily!.missions!) as Json;
    }
    Map<int, AmethystDay>? frozen;
    if (replay) {
      final ids = days.map((h) => h.task.id!).toSet();
      final records = await AmethystDay.db.find(
        db,
        where: (d) => d.task.inSet(ids) & d.day.equals(day),
        transaction: tx,
      );
      frozen = {for (final d in records) d.task: d};
    }
    final scores = _dailyScores(days, day, frozen: frozen);
    final grants = _Grants(this);
    for (final entry in missions.entries) {
      if (entry.key == 'free') continue;
      final target = entry.value as int;
      if ((scores[entry.key] ?? 0) >= target) {
        grants.add(entry.key, target, 0, day: day);
      }
    }
    await grants.flush();
  }

  Future<Json> rewards({bool visit = false}) async {
    check(deviceId != null, 'unauthorized', 401);
    if (visit) _visit();
    final grants = _Grants(this);
    final days = await habitDays(today);
    if (game['plansKnown'] != true) await _planStats();
    recordBest('habits', tasks.length);
    _rank('shields', tasks.map((t) => t.shields));
    _rank('streak', tasks.map((t) => t.streakPercent));
    await grants.history(days);
    final scores = _dailyScores(days.values, today, grants: grants);
    for (final h in days.values) {
      final t = h.task;
      recordBest(t.kind, 1);
      if (t.streakPercent >= 21 && game['visit'] == today) {
        grants.habit(t.uid, today, 'streak', 21);
      }
    }
    final tracks = <String, Map<int, int>>{
      if (game['visit'] == today)
        for (final e in group('daily').entries) e.key: {e.value as int: 1},
      ...badgeTracks,
    };
    // Persist only the last completed threshold per permanent objective.
    // Polling an unchanged dashboard should not reinsert the entire catalog.
    final awarded = group('awarded');
    for (final entry in tracks.entries) {
      final daily = !badgeTracks.containsKey(entry.key);
      final value = scores[entry.key] ?? best(entry.key);
      for (final stage in entry.value.entries) {
        if (value < stage.key) break;
        if (!daily) {
          if (stage.key <= (awarded[entry.key] as int? ?? 0)) continue;
          awarded[entry.key] = stage.key;
        }
        for (var i = 0; i < stage.value; i++) {
          grants.add(entry.key, stage.key, i, day: daily ? today : null);
        }
      }
    }
    await grants.flush();
    final pending = await ChestGrant.db.find(
      db,
      where: (g) => g.owner.equals(owner) & g.openedAt.equals(null),
      orderBy: (g) => g.id,
      transaction: tx,
    );
    // Existing unclaimed chests predate the private draw at grant time.
    // Backfill them once under the same account lock as normal issuance.
    final legacy = pending.where((g) => g.item == null).toList();
    if (legacy.isNotEmpty) {
      for (final grant in legacy) {
        grant.item = _drawItem();
      }
      await ChestGrant.db.update(
        db,
        legacy,
        columns: (g) => [g.item],
        transaction: tx,
      );
    }
    final remaining = <(String, int), int>{};
    final outstanding = <String>{};
    for (final g in pending) {
      if (g.habitId != null && g.day == today) outstanding.add(g.key);
      if (g.habitId != null || (g.day != null && g.day != today)) continue;
      final k = (g.source, g.target);
      remaining[k] = (remaining[k] ?? 0) + 1;
    }
    final until = DateTime.tryParse(game['forgeUntil'] ?? '');
    return {
      ...dateInfo,
      'day': today,
      'claimedHabits': grants.claimedToday(outstanding),
      'objectives': [
        for (final e in tracks.entries)
          {
            'id': e.key,
            'value': scores[e.key] ?? best(e.key),
            'daily': !badgeTracks.containsKey(e.key),
            'stages': [
              for (final s in e.value.entries)
                {
                  'target': s.key,
                  'count': s.value,
                  'claimed': (scores[e.key] ?? best(e.key)) < s.key
                      ? 0
                      : s.value - (remaining[(e.key, s.key)] ?? 0),
                },
            ],
          },
      ],
      'chests': [
        for (final g in pending)
          {
            'id': g.key,
            'source': g.source,
            'target': g.target,
            'day': ?g.day,
            'habitId': ?g.habitId,
          },
      ],
      'inventory': group('inventory'),
      'unseen': group('unseen'),
      'unseenVersion': game['version'] ?? 0,
      'nextBonus': ?game['nextBonus'],
      if (until != null && until.isAfter(now)) ...{
        'forge': game['forge'],
        'forgeUntil': _iso(until),
      },
    };
  }
}

int _limitInUnits(Task t, int limit) =>
    t.unitSeconds == 0 || t.rewardSeconds <= 0
    ? limit
    : (limit * t.unitSeconds / t.rewardSeconds).ceil();

// A grant remains in the ledger after it is opened. Its unique key also
// protects against repeated syncs, target edits, late review and replays.
class _Grants {
  final _Request r;
  _Grants(this.r);
  final _rows = <String, Json>{};
  void add(String source, int target, int index, {String? day, String? habit}) {
    final key = habit == null
        ? '${day ?? "badge"}/$source/$target/$index'
        : '$day/$habit/$source/${source == "streak" ? target : 0}';
    _rows[key] = {
      'key': key,
      'item': _drawItem(),
      'source': source,
      'target': target,
      'day': day,
      'habitId': habit,
      if (source == 'free') 'missions': jsonEncode(r.group('daily')),
    };
  }

  void habit(String id, String day, String source, int value) =>
      add(source, value, 0, day: day, habit: id);

  // Daily candidates were inserted before reading the pending ledger.
  // Only the server can distinguish a collected chest from a delayed sync.
  Map<String, List<String>> claimedToday(Set<String> outstanding) {
    final claimed = <String, List<String>>{};
    for (final row in _rows.values) {
      final id = row['habitId'] as String?;
      if (id == null ||
          row['day'] != r.today ||
          row['source'] == 'streak' ||
          outstanding.contains(row['key'])) {
        continue;
      }
      (claimed[id] ??= []).add(row['source'] as String);
    }
    return claimed;
  }

  void streak(String id, String day, int prior, int percent) {
    for (final level in _trail) {
      if (prior < level && percent >= level) habit(id, day, 'streak', level);
    }
  }

  Future<void> history(Map<String, _HabitDay> days) async {
    if (days.isEmpty) return;
    final ids = {for (final h in days.values) h.task.id!: h.task};
    // Revisit settled days once on upgrade to recover any previously
    // missed boost thresholds, without changing historical balances.
    final cursor = r.game['trailHistory'] == 1
        ? r.game['historyFrom'] as String?
        : null;
    if (cursor != null && cursor.compareTo(r.today) >= 0) return;
    final records = await AmethystDay.db.find(
      r.db,
      where: (d) {
        final mine = d.task.inSet(ids.keys.toSet());
        return cursor == null ? mine : mine & (d.day >= cursor);
      },
      orderBy: (d) => d.day,
      transaction: r.tx,
    );
    // Include boosts applied after settlement up to the next day's opening.
    final opening = {for (final t in ids.values) t.id!: t.streakPercent};
    final peaks = <AmethystDay, int>{};
    for (final d in records.reversed) {
      final t = ids[d.task]!;
      final effective = r.dayOf(_civil(d.day).add(_day));
      final peak = peaks[d] = max(d.percent, opening[d.task]!);
      opening[d.task] = d.prior;
      for (final level in _trail) {
        if (d.percent >= 21 && level == 21) {
          habit(t.uid, effective, 'streak', 21);
          continue;
        }
        if (level > peak || level <= min(d.prior, d.percent)) continue;
        habit(t.uid, effective, 'streak', level);
      }
    }
    final rates = <int, int>{};
    String? previous;
    for (final d in records) {
      final t = ids[d.task]!;
      if (previous != null && previous != d.day) {
        r._rank('streak', rates.values);
      }
      rates[d.task] = peaks[d]!;
      previous = d.day;
      if (d.targetDone ?? (d.dailyTarget != null && d.outcome == 'full')) {
        habit(t.uid, d.day, 'goal', d.dailyTarget!);
      }
      final limit =
          d.chestLimit ??
          (t.unitSeconds == 0 && t.dailyQuota > 0
              ? t.dailyQuota
              : d.dailyLimit);
      final paid = t.unitSeconds == 0
          ? days[t.uid]!.counters[d.day]?.completions ?? 0
          : d.gross;
      if (d.limitDone ??
          (d.chestLimit == null &&
              limit > 0 &&
              paid >= limit &&
              d.dailyTarget != _limitInUnits(t, limit))) {
        habit(t.uid, d.day, 'limit', limit);
      }
    }
    r._rank('streak', rates.values);
    // Pre-Amethyst users also have dated completions and verified activity.
    if (r.game['historyFrom'] == null) {
      final old = await DayTotal.db.find(
        r.db,
        where: (d) =>
            d.owner.equals(r.owner) &
            (d.day < _amethystStart) &
            (d.day < r.today),
        transaction: r.tx,
      );
      // A video submission reserves reward seconds before it is reviewed.
      // Only approvals are evidence, even outside the live 37-day window.
      final approved = <(String, String), (int, int)>{};
      if (old.any((d) => days[d.taskId]?.task.kind == 'video')) {
        final rows = await r.db.db.unsafeQuery(
          '''
          SELECT "taskId", day, SUM(seconds)::bigint, SUM(reserved)::bigint
          FROM dt_review
          WHERE owner = @owner AND kind = 'video' AND status = 'approved' AND day < @start
          GROUP BY "taskId", day
        ''',
          parameters: QueryParameters.named({
            'owner': r.owner,
            'start': _amethystStart,
          }),
          transaction: r.tx,
        );
        for (final row in rows) {
          approved[(row[0] as String, row[1] as String)] = (
            row[2] as int,
            row[3] as int,
          );
        }
      }
      for (final d in old) {
        final h = days[d.taskId];
        if (h == null) continue;
        final t = h.task;
        final fixed = t.unitSeconds == 0;
        final limit = fixed && t.dailyQuota > 0 ? t.dailyQuota : t.dailyLimit;
        final (activity, paid) = t.kind == 'video'
            ? approved[(d.taskId, d.day)] ?? (0, 0)
            : (h.activitySeconds(d), d.done);
        if (t.dailyTarget != null &&
            (fixed ? d.completions : activity) >= t.dailyTarget!) {
          habit(t.uid, d.day, 'goal', t.dailyTarget!);
        }
        if (limit > 0 &&
            (fixed ? d.completions : paid) >= limit &&
            t.dailyTarget != _limitInUnits(t, limit)) {
          habit(t.uid, d.day, 'limit', limit);
        }
      }
    }
    r.game['historyFrom'] = r.today;
    r.game['trailHistory'] = 1;
  }

  Future<void> flush() async {
    if (_rows.isEmpty) return;
    await r.db.db.unsafeExecute(
      '''
      INSERT INTO dt_chest_grant (owner,key,source,target,day,"habitId",missions,item)
      SELECT @owner, key, source, target, day, "habitId", missions, item
      FROM jsonb_to_recordset(CAST(@rows AS jsonb)) AS g(key text, source text, target bigint, day text, "habitId" text, missions text, item text)
      -- A correction can move a milestone in either direction, even to a
      -- future sync. Keep the first draw until an actual unprotected reset.
      -- A grant dated D reflects the close of D-1, plus any boosts on D.
      WHERE g.source <> 'streak' OR g.target = 21 OR NOT EXISTS (
        SELECT 1 FROM dt_chest_grant previous
        WHERE previous.owner = @owner AND previous.source = 'streak'
          AND previous."habitId" = g."habitId" AND previous.target = g.target
          AND NOT EXISTS (
            SELECT 1 FROM dt_amethyst_day d JOIN dt_task t ON t.id = d.task
            WHERE t.owner = @owner AND t.uid = g."habitId"
              AND d.day >= LEAST(previous.day, g.day)
              AND d.day < GREATEST(previous.day, g.day)
              AND d.outcome = 'missed' AND (d.prior = 0 OR d."priorShields" = 0)
          )
      )
      ON CONFLICT (owner,key) DO NOTHING
    ''',
      parameters: QueryParameters.named({
        'owner': r.owner,
        'rows': jsonEncode(_rows.values.toList()),
      }),
      transaction: r.tx,
    );
  }
}
