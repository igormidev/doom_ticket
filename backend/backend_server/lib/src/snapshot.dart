part of 'service.dart';

extension _Snapshot on _Request {
  Future<Map<String, DayTotal>> todayByTask() async {
    final counters = await DayTotal.db.find(
      db,
      where: (d) => d.owner.equals(owner) & d.day.equals(today),
      transaction: tx,
    );
    return {for (final r in counters) r.taskId: r};
  }

  Future<Json> apiList() async {
    final days = await todayByTask();
    return {
      'day': today,
      'timezone': account.timezone,
      'tasks': [
        for (final t in tasks.where((t) => t.kind == 'api'))
          {
            'id': t.uid,
            'title': t.title,
            'description': t.description,
            'type': t.unitSeconds == 0 ? 'complete' : 'duration',
            'rewardSeconds': t.rewardSeconds,
            'unitSeconds': t.unitSeconds,
            'dailyLimit': t.dailyLimit,
            'done': days[t.uid]?.done ?? 0,
            'remaining': max(0, t.dailyLimit - (days[t.uid]?.done ?? 0)),
          },
      ],
    };
  }

  Future<Json> snapshot() async {
    final days = await todayByTask();
    final tickets = await Ticket.db.find(
      db,
      where: (r) => r.owner.equals(owner),
      orderBy: (r) => r.id.desc(),
      transaction: tx,
    );
    final reviews = await Review.db.find(
      db,
      where: (r) => r.owner.equals(owner),
      orderBy: (r) => r.id,
      transaction: tx,
    );
    return {
      'userId': account.authUserId.toString(),
      'email': account.email,
      'apiId': account.apiId,
      'timezone': account.timezone,
      'now': _iso(now), 'desktopAt': _iso(account.desktopAt),
      'tasks': [for (final t in tasks) _taskJson(t, days[t.uid])],
      'tickets': [
        for (final t in tickets)
          {
            'id': t.uid,
            'taskId': t.taskId,
            'seconds': t.seconds,
            'day': t.day,
            'earnedAt': _iso(t.earnedAt),
            'platform': t.platform,
            'usedAt': _iso(t.usedAt),
            'expiresAt': _iso(t.expiresAt),
            'usedOn': t.usedOn,
            'target': t.target,
            'targets': t.targets,
          },
      ],
      'reviews': [
        for (final r in reviews)
          {
            'id': r.uid,
            'taskId': r.taskId,
            'kind': r.kind,
            'createdAt': _iso(r.createdAt),
            'platform': r.platform,
            'seconds': r.seconds,
            'status': r.status,
            'message': r.message,
            'model': r.model,
            'completedAt': _iso(r.completedAt),
            if (platform == 'mac') 'logPath': r.logPath,
          },
      ],
      // The ticket ledger is append-only except for one redemption timestamp
      // and cumulative target observations. Project events from that ledger.
      'events': [
        for (final t in tickets) ...[
          if (t.usedAt != null) _event(t, true),
          _event(t, false),
        ],
      ],
    };
  }
}

String? _iso(DateTime? at) => at?.toUtc().toIso8601String();

Json _event(Ticket t, bool used) => {
  'id': '${t.uid}:${used ? 'used' : 'earned'}',
  'ticketId': t.uid,
  'taskId': t.taskId,
  'kind': used ? 'used' : 'earned',
  'seconds': t.seconds,
  'at': _iso(used ? t.usedAt : t.earnedAt),
  'platform': used ? t.usedOn : t.platform,
  if (used) 'target': t.target,
};

Json _taskJson(Task t, DayTotal? d) => {
  'id': t.uid,
  'title': t.title,
  'description': t.description,
  'kind': t.kind,
  'rewardSeconds': t.rewardSeconds,
  'unitSeconds': t.unitSeconds,
  'dailyLimit': t.dailyLimit,
  'goalSeconds': t.goalSeconds,
  'question': t.question,
  'latitude': t.latitude,
  'longitude': t.longitude,
  'radius': t.radius,
  'apps': {'mac': t.macApps, 'ios': t.iosApps},
  'done': d?.done ?? 0,
  'startedAt': _iso(t.startedAt),
  'progressSeconds': t.kind == 'place'
      ? t.verifiedMs ~/ 1000
      : (d?.macSeconds ?? 0) + (d?.iosSeconds ?? 0),
  if (t.nextReward != null)
    'pending': {
      'rewardSeconds': t.nextReward,
      'unitSeconds': t.nextUnitSeconds ?? t.unitSeconds,
      'at': _iso(t.effectiveAt),
    },
};
