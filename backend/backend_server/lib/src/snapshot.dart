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

  Future<Json> snapshot({
    bool reviewPreview = false,
    bool walletOnly = false,
    bool habitsOnly = false,
  }) async {
    // Only platform sessions may receive an account snapshot or issue a key.
    check(deviceId != null, 'unauthorized', 401);
    if (walletOnly) {
      // The unlock path needs neither the account keys nor any historical
      // tickets, day totals, review rows, device selections or analytics.
      final tickets = await Ticket.db.find(
        db,
        where: (t) =>
            t.owner.equals(owner) &
            t.consumedAt.equals(null) &
            ((t.usedAt.equals(null) &
                    (t.validUntil.equals(null) | (t.validUntil > now))) |
                (t.expiresAt > now)),
        orderBy: (t) => t.id.desc(),
        transaction: tx,
      );
      final titles = {for (final task in tasks) task.uid: task.title};
      return {
        'userId': account.authUserId.toString(),
        'email': '',
        'apiId': '',
        'timezone': account.timezone,
        'now': _iso(now),
        'desktopAt': _iso(account.desktopAt),
        'agentReviewerAt': ?_iso(agentReviewerAt),
        'tasks': [],
        'reviews': [],
        'events': [],
        'bonus': bonusSummary(
          tickets.where((t) => t.isAmethyst && t.usedAt == null).firstOrNull,
        ),
        'tickets': [
          for (final t in tickets)
            if (t.usedAt != null || t.availableAt(now))
              ticketJson(t, title: titles[t.taskId]),
        ],
      };
    }
    if (!habitsOnly && account.agentKey == null) {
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
    final pendingPlans = platform != 'mac'
        ? null
        : preview == null
        ? reviews
              .where((r) => r.kind == 'planner' && r.status == 'pending')
              .length
        : preview.total == 0
        ? 0
        : await Review.db.count(
            db,
            where: (r) =>
                r.owner.equals(owner) &
                r.kind.equals('planner') &
                r.status.equals('pending'),
            transaction: tx,
          );
    return {
      'userId': account.authUserId.toString(),
      'email': habitsOnly ? '' : account.email,
      'apiId': habitsOnly ? '' : account.apiId,
      if (!habitsOnly) 'agentKey': account.agentKey,
      if (preview != null) 'pendingCount': preview.total,
      'pendingPlans': ?pendingPlans,
      'timezone': account.timezone,
      'now': _iso(now),
      'desktopAt': _iso(account.desktopAt),
      'agentReviewerAt': ?_iso(agentReviewerAt),
      'tasks': [
        for (final h in days.values)
          {
            ..._taskJson(h.task, h.total),
            ...h.schedule,
            ...history[h.task.uid]!,
          },
      ],
      'bonus': bonusSummary(
        tickets.where((t) => t.isAmethyst && t.usedAt == null).firstOrNull,
      ),
      'tickets': [
        for (final t in tickets)
          if (t.usedAt != null || t.availableAt(now)) ticketJson(t),
      ],
      'reviews': [for (final r in reviews) reviewJson(r)],
      'events': habitsOnly ? [] : _events(tickets),
    };
  }

  Future<Json> analytics() async {
    final tickets = await Ticket.db.find(
      db,
      where: (t) => t.owner.equals(owner),
      orderBy: (t) => t.id.desc(),
      transaction: tx,
    );
    return {'events': _events(tickets), 'now': _iso(now)};
  }

  Future<Json> preferences() async {
    if (account.agentKey == null) {
      account.agentKey = uid();
      await Account.db.updateRow(db, account, transaction: tx);
    }
    return {
      'email': account.email,
      'apiId': account.apiId,
      'agentKey': account.agentKey,
      'now': _iso(now),
    };
  }
}

// Derive events from the ledger so undoing an unspent planner reward
// also removes its earnings from analytics.
List<Json> _events(List<Ticket> tickets) => [
  for (final t in tickets) ...[
    if (t.usedAt != null && t.seconds > 0) _event(t, true),
    if (t.isAmethyst)
      for (final credit in t.bonusCredits!.entries)
        {
          ..._event(t, false),
          'id': '${t.uid}:earned:${credit.key}',
          'seconds': credit.value,
          'at': credit.key,
        }
    // A forged ticket transfers existing earnings. The input
    // tickets stay in the ledger and still earn habit bonuses.
    else if (t.taskId != 'forge')
      _event(t, false),
  ],
];

String? _iso(DateTime? at) => at?.toUtc().toIso8601String();

Json ticketJson(Ticket t, {String? title}) => {
  'id': t.uid,
  'taskId': t.taskId,
  'taskTitle': ?(t.taskTitle ?? title),
  'seconds': t.seconds,
  'isAmethyst': t.isAmethyst,
  'centiseconds': ?t.bonusCentiseconds,
  if (t.paused) 'paused': true,
  'day': t.day,
  'earnedAt': _iso(t.earnedAt),
  'platform': t.platform,
  'usedAt': _iso(t.usedAt),
  'expiresAt': _iso(t.expiresAt),
  'validUntil': ?_iso(t.deadline),
  'usedOn': t.usedOn,
  'target': t.target,
  'targets': t.targets,
};

Json _event(Ticket t, bool used) => {
  'id': '${t.uid}:${used ? 'used' : 'earned'}',
  'ticketId': t.uid,
  'taskId': t.taskId,
  'taskTitle': ?t.taskTitle,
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
  'shields': t.shields,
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
