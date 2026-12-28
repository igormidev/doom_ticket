part of 'service.dart';

typedef _Slot = ({PlanSeries series, DateTime day});

extension on _Slot {
  String get id => '${series.uid}:${_ymd(day)}';
}

extension _Planner on _Request {
  void _only(Set<String> fields) {
    const envelope = {'requestId', 'agentKey', 'platform'};
    check(
      body.keys.every((key) => fields.contains(key) || envelope.contains(key)),
      'invalid_fields',
    );
  }

  Future<_Slot> _slot(String field) => _resolveSlot(body.key(field), field);

  Future<_Slot> _resolveSlot(String id, String field) async {
    final parts = id.split(':');
    check(parts.length == 2 && _uuid.hasMatch(parts.first), 'invalid_$field');
    final day = _civil(parts.last, field);
    final series = await PlanSeries.db.findFirstRow(
      db,
      where: (s) => s.owner.equals(owner) & s.uid.equals(parts.first),
      transaction: tx,
    );
    if (series == null || _scheduled(series, day) != day) {
      throw field == 'cursor'
          ? const Failure('invalid_cursor')
          : const Failure('unknown_item', 404);
    }
    return (series: series, day: day);
  }

  Future<PlanOutcome?> _outcome(_Slot slot) => PlanOutcome.db.findFirstRow(
    db,
    where: (o) =>
        o.owner.equals(owner) &
        o.series.equals(slot.series.id!) &
        o.day.equals(_ymd(slot.day)),
    transaction: tx,
  );

  Future<Json> changePlan(String action) async {
    if (action == 'plannerCreate') {
      _only({
        'title',
        'description',
        'question',
        'rewardSeconds',
        'unitSeconds',
        'schedule',
        'carry',
        'dueDays',
        'dueTime',
      });
      final series = await PlanSeries.db.insertRow(
        db,
        _newSeries(),
        transaction: tx,
      );
      return {
        ...dateInfo,
        'item': _occurrence(series, _civil(series.firstDay), null),
      };
    }
    final slot = await _slot('id');
    final s = slot.series;
    if (action == 'plannerStop') {
      _only({'id'});
      s.stoppedAt ??= now;
      await PlanSeries.db.updateRow(db, s, transaction: tx);
      return {...dateInfo, 'stopped': true};
    }
    final status = body.oneOf('status', {
      'completed',
      'open',
      'dismissed',
      'failed',
    });
    final completing = status == 'completed';
    final agent = platform == 'agent';
    _only({
      'id',
      'status',
      if (completing) ...{
        if (agent) 'verified' else ...{'evidence', 'image'},
        if (s.unitSeconds > 0) 'minutes',
      },
    });
    final existing = await _outcome(slot);
    final expires = _expires(s, slot.day, _deadline(s, slot.day));
    check(expires == null || expires.isAfter(now), 'expired', 409);
    final future = _start(s, slot.day).isAfter(now);
    check(
      !future ||
          status == 'dismissed' ||
          (status == 'open' && existing != null),
      'not_started',
      409,
    );
    check(existing?.status != 'reviewing', 'review_pending', 409);
    if (status == 'open') {
      if (existing != null && existing.status != 'rejected') {
        if (existing.awardedSeconds > 0) {
          await _revokePlanReward(slot, existing);
        }
        await PlanOutcome.db.deleteRow(db, existing, transaction: tx);
        return _detail(slot, null);
      }
      return _detail(slot, existing);
    }
    if (agent && completing) {
      check(body['verified'] == true, 'verification_required');
    }
    final minutes = completing && s.unitSeconds > 0
        ? body.number('minutes', 1, 1440)
        : null;
    if (existing != null && existing.status != 'rejected') {
      check(
        existing.status == status && existing.minutes == minutes,
        'already_closed',
        409,
      );
      return _detail(slot, existing);
    }
    final outcome = PlanOutcome(
      id: existing?.id,
      owner: owner,
      series: s.id!,
      day: _ymd(slot.day),
      status: status,
      endedAt: now,
      minutes: minutes,
    );
    if (completing) {
      final award = s.rewardSeconds * (minutes ?? 1);
      if (agent) {
        outcome.awardedSeconds = award;
        await issueTickets(slot.id, today, award, title: s.title);
      } else {
        final review = await _submitPlanReview(slot, minutes, award);
        outcome.status = 'reviewing';
        outcome.reviewId = review.uid;
      }
    }
    if (existing == null) {
      await PlanOutcome.db.insertRow(db, outcome, transaction: tx);
    } else {
      await PlanOutcome.db.updateRow(db, outcome, transaction: tx);
    }
    return _detail(slot, outcome);
  }

  // A plan occurrence is the stable source of all the tickets in its award.
  // Never undo part of a multi-ticket reward, or undo a redemption.
  Future<void> _revokePlanReward(_Slot slot, PlanOutcome outcome) async {
    final tickets = await Ticket.db.find(
      db,
      where: (t) => t.owner.equals(owner) & t.taskId.equals(slot.id),
      transaction: tx,
    );
    check(
      tickets.every((t) => t.usedAt == null) &&
          tickets.fold<int>(0, (sum, t) => sum + t.seconds) ==
              outcome.awardedSeconds,
      'reward_used',
      409,
    );
    await Ticket.db.delete(db, tickets, transaction: tx);
  }

  Future<Review> _submitPlanReview(_Slot slot, int? minutes, int award) async {
    final proof = body.text('evidence', 2048);
    final hasImage = body['image'] != null;
    check(minutes == null || hasImage, 'image_required');
    check(proof.isNotEmpty || hasImage, 'evidence_required');
    final s = slot.series;
    final review = Review(
      owner: owner,
      uid: uid(),
      taskId: slot.id,
      kind: 'planner',
      createdAt: now,
      day: today,
      platform: platform,
      seconds: (minutes ?? 0) * 60,
      reserved: 0,
      rewardSeconds: award,
      submittedTitle: s.title,
      submittedDescription: s.description,
      submittedQuestion: s.criterion,
      evidence: proof.isEmpty ? null : proof,
      hasImage: hasImage,
      status: 'pending',
      message: '',
    );
    if (hasImage) await storePhoto(review.uid);
    return Review.db.insertRow(db, review, transaction: tx);
  }

  Future<void> settlePlan(Review review) async {
    final slot = await _resolveSlot(review.taskId, 'id');
    final outcome = await _outcome(slot);
    if (outcome == null ||
        outcome.status != 'reviewing' ||
        outcome.reviewId != review.uid) {
      throw const Failure('invalid_lease', 409);
    }
    // A timely submission remains eligible even if the Mac was offline past
    // the deadline. Keep the submission timestamp as the actual end.
    if (review.status == 'approved') {
      outcome.status = 'completed';
      outcome.awardedSeconds = review.rewardSeconds;
      await issueTickets(
        slot.id,
        review.day,
        review.rewardSeconds,
        title: slot.series.title,
        source: review.platform,
      );
    } else {
      outcome.status = 'rejected';
    }
    await PlanOutcome.db.updateRow(db, outcome, transaction: tx);
    review.evidence = null;
    review.hasImage = false;
  }

  Future<Map<String, Review>> _planReviews(
    Iterable<PlanOutcome> outcomes,
  ) async {
    if (platform == 'agent') return {};
    final ids = outcomes.map((row) => row.reviewId).whereType<String>().toSet();
    if (ids.isEmpty) return {};
    final rows = await Review.db.find(
      db,
      where: (r) => r.owner.equals(owner) & r.uid.inSet(ids),
      transaction: tx,
    );
    return {for (final row in rows) row.uid: row};
  }

  Future<Json> _detail(_Slot slot, PlanOutcome? outcome) async {
    final reviews = await _planReviews([?outcome]);
    return {
      ...dateInfo,
      'item': _occurrence(
        slot.series,
        slot.day,
        outcome,
        reviews[outcome?.reviewId],
      ),
    };
  }

  Future<Json> readPlan(String action) async {
    if (action == 'plannerGet') {
      _only({'id'});
      final slot = await _slot('id');
      return _detail(slot, await _outcome(slot));
    }
    _only({'cursor', if (action == 'plannerWindow') 'day'});
    final middle = _civil(body.containsKey('day') ? body['day'] : today);
    final (start, end) = switch (action) {
      'plannerPast' => (-6, -1),
      'plannerFuture' => (1, 6),
      'plannerWindow' => (-6, 6),
      _ => (0, 0),
    };
    final first = middle.add(Duration(days: start));
    final last = middle.add(Duration(days: end));
    return _window(
      first,
      last.year > 9999 ? DateTime.utc(9999, 12, 31) : last,
      startsOnly: action == 'plannerFuture',
    );
  }

  // An occurrence is identified by the series UUID and its civil date.
  // Future occurrences and automatic failures never require background jobs
  // or rows for intervening days. Only explicit decisions are persisted.
  Iterable<_Slot> _slots(
    List<PlanSeries> batch,
    DateTime first,
    DateTime last,
    _Slot? cursor,
    bool startsOnly,
  ) sync* {
    for (final s in batch) {
      DateTime start;
      // Upcoming means new starts only, even with years of stack carry.
      // Other views show every interval intersecting their date range.
      if (startsOnly || s.carry == 'day') {
        start = first;
      } else if (s.carry == 'replace') {
        start = _scheduled(s, first, previous: true) ?? first;
      } else if (s.dueDays != null) {
        start = first.subtract(Duration(days: s.dueDays!));
      } else {
        start = _civil(s.firstDay);
      }
      if (cursor != null &&
          s.id == cursor.series.id &&
          start.isBefore(cursor.day)) {
        start = cursor.day;
      }
      var day = _scheduled(s, start);
      while (day != null && !day.isAfter(last)) {
        yield (series: s, day: day);
        day = _scheduled(s, day.add(_day));
      }
    }
  }

  Future<Map<(int, String), PlanOutcome>> _outcomes(List<_Slot> batch) async {
    final keys = <int, Set<String>>{};
    for (final item in batch) {
      (keys[item.series.id!] ??= {}).add(_ymd(item.day));
    }
    final rows = await PlanOutcome.db.find(
      db,
      where: (o) {
        final selected = keys.entries
            .map(
              (entry) => o.series.equals(entry.key) & o.day.inSet(entry.value),
            )
            .reduce((a, b) => a | b);
        return o.owner.equals(owner) & selected;
      },
      transaction: tx,
    );
    return {for (final r in rows) (r.series, r.day): r};
  }

  Future<Json> _window(
    DateTime first,
    DateTime last, {
    required bool startsOnly,
  }) async {
    // Keyset pages remain stable as new series are added. Bound both SQL
    // batches and work per page even with years of already closed stacks.
    final cursor = body['cursor'] == null ? null : await _slot('cursor');
    if (cursor != null) check(!cursor.day.isAfter(last), 'invalid_cursor');
    final lower = _wall(first);
    final items = <Json>[];
    final page = {...dateInfo, 'items': items};
    var seriesID = cursor?.series.id ?? 0;
    var examined = 0;
    while (true) {
      final rows = await PlanSeries.db.find(
        db,
        where: (s) {
          final range =
              s.owner.equals(owner) &
              (s.id >= seriesID) &
              (s.firstDay <= _ymd(last));
          return startsOnly ? range & s.stoppedAt.equals(null) : range;
        },
        orderBy: (s) => s.id,
        limit: 64,
        transaction: tx,
      );
      if (rows.isEmpty) break;
      seriesID = rows.last.id! + 1;
      final slots = _slots(rows, first, last, cursor, startsOnly).iterator;
      while (true) {
        final candidates = <_Slot>[];
        while (candidates.length < 512 && slots.moveNext()) {
          candidates.add(slots.current);
        }
        if (candidates.isEmpty) break;
        final outcomes = await _outcomes(candidates);
        final reviews = await _planReviews(outcomes.values);
        for (final slot in candidates) {
          final s = slot.series;
          final day = slot.day;
          final key = _ymd(day);
          final outcome = outcomes[(s.id!, key)];
          if (++examined > 4096) {
            return {...page, 'nextCursor': '${s.uid}:$key'};
          }
          // The upper bound is the last eligible start day. A terminal
          // event at midnight belongs to the previous day, not the next.
          if (day.isBefore(first)) {
            final end = outcome != null && outcome.status != 'rejected'
                ? outcome.endedAt
                : _expires(s, day, _deadline(s, day));
            if (end != null && !end.isAfter(lower)) continue;
          }
          if (items.length >= 500) {
            return {...page, 'nextCursor': '${s.uid}:$key'};
          }
          items.add(_occurrence(s, day, outcome, reviews[outcome?.reviewId]));
        }
      }
      if (rows.length < 64) break;
    }
    return page;
  }
}
