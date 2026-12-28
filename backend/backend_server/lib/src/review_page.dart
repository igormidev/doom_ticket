part of 'service.dart';

extension _ReviewPage on _Request {
  Future<Json> reviewPage() async {
    final page = body.number('page', 0, 100000000, fallback: 0);
    final size = body.number('pageSize', 1, 100, fallback: 20);
    final slice = await reviewSlice(page * size, size);
    return {
      'reviews': [for (final row in slice.rows) reviewJson(row)],
      'total': slice.total,
    };
  }

  /// A running claim must stay visible to the Mac. Then show oldest pending
  /// jobs and retryable errors before the newest finished reviews.
  Future<({List<Review> rows, int total})> reviewSlice(
    int offset,
    int size, {
    bool preview = false,
  }) async {
    final rows = <Review>[];
    var total = 0;
    for (final group in [
      {'running'},
      {'pending'},
      if (!preview) {'error'},
      if (!preview) {'approved', 'rejected'},
    ]) {
      final count = await Review.db.count(
        db,
        where: (r) => r.owner.equals(owner) & r.status.inSet(group),
        transaction: tx,
      );
      total += count;
      if (offset < count && rows.length < size) {
        rows.addAll(
          await Review.db.find(
            db,
            where: (r) => r.owner.equals(owner) & r.status.inSet(group),
            orderBy: (r) => group.contains('approved') ? r.id.desc() : r.id,
            limit: size - rows.length,
            offset: offset,
            transaction: tx,
          ),
        );
      }
      offset = max(0, offset - count);
    }
    return (rows: rows, total: total);
  }

  Json reviewJson(Review r) => {
    'id': r.uid,
    'taskId': r.taskId,
    'kind': r.kind,
    if (r.kind == 'planner') 'title': r.submittedTitle,
    'hasImage': (r.kind == 'photo' || r.hasImage) && r.completedAt == null,
    'createdAt': _iso(r.createdAt),
    'platform': r.platform,
    'seconds': r.seconds,
    'status': r.status,
    'message': r.message,
    'model': r.model,
    'completedAt': _iso(r.completedAt),
    if (platform == 'mac') 'logPath': r.logPath,
  };
}
