part of 'service.dart';

const _agentReviews = {'reviewsList', 'reviewInspect', 'reviewDecide'};
const _remoteReviewKinds = {'photo', 'planner'};
const _reviewableStates = {'pending', 'error'};

extension _AgentReviews on _Request {
  // A key exists even for accounts without an agent. Only a real queue
  // lookup indicates availability. Rotation clears this separate heartbeat.
  DateTime? get agentReviewerAt {
    if (_game == null && account.game == null) return null;
    final value = game['agentReviewerAt'];
    return value is String ? DateTime.tryParse(value) : null;
  }

  void validateReviewFields(String action) {
    final allowed = switch (action) {
      'reviewsList' => const {'agentKey', 'page', 'pageSize'},
      'reviewInspect' => const {'agentKey', 'reviewId'},
      'reviewDecide' => const {
        'agentKey',
        'reviewId',
        'inspectionId',
        'requestId',
        'status',
        'message',
      },
      _ => throw const Failure('not_found', 404),
    };
    check(body.keys.every(allowed.contains), 'invalid_fields');
  }

  Json _reviewSummary(Review r) => {
    'reviewId': r.uid,
    'taskId': r.taskId,
    'kind': r.kind,
    'title': r.submittedTitle ?? byId(r.taskId).title,
    'createdAt': _iso(r.createdAt),
    'day': r.day,
    'seconds': r.seconds,
    'hasImage': r.kind == 'photo' || r.hasImage,
    'status': r.status,
  };

  // Only legacy photos can be missing the frozen submission prompt.
  Future<void> _loadLegacyTasks(List<Review> rows) async {
    final ids = {
      for (final r in rows)
        if (r.submittedTitle == null ||
            r.submittedQuestion == null ||
            r.submittedDescription == null)
          r.taskId,
    };
    if (ids.isNotEmpty) {
      tasks = await Task.db.find(
        db,
        where: (t) => t.owner.equals(owner) & t.uid.inSet(ids),
        transaction: tx,
      );
    }
  }

  Future<Json> listAgentReviews() async {
    final page = body.number('page', 0, 100000000, fallback: 0);
    final size = body.number('pageSize', 1, 50, fallback: 20);
    Expression eligible(ReviewTable r) =>
        r.owner.equals(owner) &
        r.kind.inSet(_remoteReviewKinds) &
        r.completedAt.equals(null) &
        r.status.inSet(_reviewableStates);
    final total = await Review.db.count(db, where: eligible, transaction: tx);
    final rows = page * size >= total
        ? <Review>[]
        : await Review.db.find(
            db,
            where: eligible,
            orderBy: (r) => r.id,
            limit: size,
            offset: page * size,
            transaction: tx,
          );
    await _loadLegacyTasks(rows);
    return {
      'reviews': [for (final row in rows) _reviewSummary(row)],
      'total': total,
    };
  }

  Future<Review> _reviewForAgent() async {
    final id = body.key('reviewId');
    final row = await Review.db.findFirstRow(
      db,
      where: (r) =>
          r.owner.equals(owner) &
          r.uid.equals(id) &
          r.kind.inSet(_remoteReviewKinds),
      transaction: tx,
    );
    if (row == null) throw const Failure('unknown_review', 404);
    check(
      row.completedAt == null && _reviewableStates.contains(row.status),
      'review_unavailable',
      409,
    );
    return row;
  }

  String _inspectionHash(Review r, String id) =>
      hash('agent-review:${account.agentKey}:${r.uid}:$id');

  Future<Json> inspectReview() async {
    final row = await _reviewForAgent();
    await _loadLegacyTasks([row]);
    final image = row.kind == 'photo' || row.hasImage
        ? await _readReviewPhoto(db, tx, owner, {
            'reviewId': row.uid,
            'thumbnail': false,
          })
        : null;
    check(
      image != null || row.evidence?.trim().isNotEmpty == true,
      'evidence_required',
      409,
    );
    final slot = row.kind == 'planner'
        ? await _resolveSlot(row.taskId, 'id')
        : null;

    // This is not a worker lock. The row remains pending/retryable, so a
    // desktop claim can supersede the token immediately. The agent never
    // receives the Mac's lease, even if it inspected the same row earlier.
    final inspectionId = secret();
    row.leaseHash = _inspectionHash(row, inspectionId);
    row.leaseUntil = now.add(const Duration(minutes: 15));
    row.deviceId = null;
    await Review.db.updateRow(db, row, transaction: tx);
    return {
      ..._reviewSummary(row),
      'description': row.submittedDescription ?? byId(row.taskId).description,
      'question': row.submittedQuestion ?? byId(row.taskId).question,
      'timezone': account.timezone,
      'unitSeconds': slot?.series.unitSeconds ?? 0,
      'rewardSeconds': slot?.series.rewardSeconds ?? row.rewardSeconds,
      if (slot != null) 'occurrenceDay': _ymd(slot.day),
      if (row.seconds > 0) 'minutes': row.seconds ~/ 60,
      'evidence': ?row.evidence,
      'image': ?image,
      'inspectionId': inspectionId,
      'expiresAt': _iso(row.leaseUntil),
    };
  }

  Future<Json> decideAgentReview() async {
    final row = await _reviewForAgent();
    final inspectionId = body.text('inspectionId', 128);
    check(
      inspectionId.isNotEmpty &&
          row.deviceId == null &&
          row.leaseUntil?.isAfter(now) == true &&
          row.leaseHash == _inspectionHash(row, inspectionId),
      'invalid_inspection',
      409,
    );
    final status = body.oneOf('status', {'approved', 'rejected'});
    await _finishReview(row, status);
    return {
      'reviewId': row.uid,
      'taskId': row.taskId,
      'kind': row.kind,
      'day': row.day,
      'status': status,
      'awardedSeconds': status == 'approved' ? row.rewardSeconds : 0,
    };
  }
}
