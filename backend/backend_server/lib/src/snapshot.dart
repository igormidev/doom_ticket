part of 'service.dart';

extension _Snapshot on _Request {
  Future<Json> apiList() async {
    final days = await habitDays(today);
    return {
      'day': today,
      'timezone': account.timezone,
      'tasks': [
        for (final h in days.values)
          if (h.task.kind == 'api' && h.available)
            {
              ...h.summary,
              'type': h.task.unitSeconds == 0 ? 'complete' : 'duration',
            },
      ],
    };
  }

  Future<Json> snapshot({bool reviewPreview = false}) async {
    // Only platform sessions may receive an account snapshot or issue a key.
    check(deviceId != null, 'unauthorized', 401);
    if (account.agentKey == null) {
      account.agentKey = uid();
      await Account.db.updateRow(db, account, transaction: tx);
    }
    final days = await habitDays(today);
    final tickets = await Ticket.db.find(
      db,
      where: (r) => r.owner.equals(owner),
      orderBy: (r) => r.id.desc(),
      transaction: tx,
    );
    final preview = reviewPreview
        ? await reviewSlice(0, 5, preview: true)
        : null;
    final reviews =
        preview?.rows ??
        await Review.db.find(
          db,
          where: (r) => r.owner.equals(owner),
          orderBy: (r) => r.id,
          transaction: tx,
        );
    final history = await habitHistory(days, tickets);
    return {
      'userId': account.authUserId.toString(),
      'email': account.email,
      'apiId': account.apiId,
      'agentKey': account.agentKey,
      if (preview != null) 'pendingCount': preview.total,
      'timezone': account.timezone,
      'now': _iso(now), 'desktopAt': _iso(account.desktopAt),
      'tasks': [
        for (final h in days.values)
          {
            ..._taskJson(h.task, h.total),
            ...h.schedule,
            ...history[h.task.uid]!,
          },
      ],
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
      'reviews': [for (final r in reviews) reviewJson(r)],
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
  if (t.nextReward != null) 'pending': _pendingRate(t),
};

Json _pendingRate(Task t) => {
  'rewardSeconds': t.nextReward,
  'unitSeconds': t.nextUnitSeconds ?? t.unitSeconds,
  'at': _iso(t.effectiveAt),
};
