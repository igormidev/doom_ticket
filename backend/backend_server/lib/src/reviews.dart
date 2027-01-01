part of 'service.dart';

extension _Reviews on _Request {
  // Pre-migration reviews have no snapshot. Freeze the original prompt
  // before the first edit, including running jobs and retryable photo errors.
  Future<void> preserveReviewPrompts(Task t) async {
    await Review.db.updateWhere(
      db,
      columnValues: (r) => [
        r.submittedTitle(t.title),
        r.submittedDescription(t.description),
        r.submittedQuestion(t.question),
      ],
      where: (r) =>
          r.owner.equals(owner) &
          r.taskId.equals(t.uid) &
          r.completedAt.equals(null) &
          r.submittedTitle.equals(null) &
          r.submittedDescription.equals(null) &
          r.submittedQuestion.equals(null),
      transaction: tx,
      noReturn: true,
    );
  }

  Json _leaseFields(Review review, String? lease) => {
    'reviewId': review.uid,
    'taskId': review.taskId,
    'lease': lease,
    if (review.kind == 'planner') ...{
      'kind': 'planner',
      'seconds': review.seconds,
      if (review.evidence != null) 'evidence': review.evidence,
    },
    'title': review.submittedTitle ?? byId(review.taskId).title,
    'description':
        review.submittedDescription ?? byId(review.taskId).description,
    'question': review.submittedQuestion ?? byId(review.taskId).question,
  };

  Future<Json> submit({required bool video}) async {
    final t = task;
    if (video) requireMac();
    requireReviewer(video: video);
    check(t.kind == (video ? 'video' : 'photo'), 'wrong_kind');
    (await habitDay(t, today)).requireOpen();
    final total = await counter(t, today);
    final remaining = max(0, t.dailyLimit - total.done);
    final duration = video ? body.number('seconds', 1, 86400) : 0;
    final int reserve;
    final int award;
    if (t.unitSeconds == 0) {
      reserve = min(1, remaining);
      award = reserve * t.rewardSeconds;
    } else {
      reserve = min(remaining, (duration * t.rewardSeconds) ~/ t.unitSeconds);
      check(reserve > 0, 'too_short');
      award = reserve;
    }
    // Freeze the rate and day while the Mac is offline. Later changes to a
    // task cannot inflate the reward of evidence already submitted.
    total.done += reserve;
    await save(total);
    final review = Review(
      owner: owner,
      uid: uid(),
      taskId: t.uid,
      kind: t.kind,
      createdAt: now,
      day: today,
      platform: platform,
      seconds: duration,
      reserved: reserve,
      rewardSeconds: award,
      submittedTitle: t.title,
      submittedDescription: t.description,
      submittedQuestion: t.question,
      status: 'pending',
      message: '',
    );
    final lease = video ? _lease(review) : null;
    if (!video) await storePhoto(review.uid);
    await Review.db.insertRow(db, review, transaction: tx);
    return _leaseFields(review, lease);
  }

  Future<void> storePhoto(String reviewId) async {
    final Uint8List image;
    try {
      image = base64Decode(body.text('image', 1398104, required: true));
    } on FormatException {
      throw const Failure('invalid_image');
    }
    check(image.length <= _photoByteLimit, 'invalid_image');
    try {
      final size = img.JpegDecoder().startDecode(image);
      check(
        size != null &&
            size.width > 0 &&
            size.height > 0 &&
            size.width * size.height <= _photoPixelLimit,
        'invalid_image',
      );
    } on img.ImageException {
      throw const Failure('invalid_image');
    }
    await Photo.db.insertRow(
      db,
      Photo(
        owner: owner,
        reviewId: reviewId,
        jpeg: ByteData.sublistView(image),
      ),
      transaction: tx,
    );
  }

  String _lease(Review review) {
    final nonce = secret();
    review.status = 'running';
    review.message = '';
    review.logPath = null;
    review.leaseHash = hash(nonce);
    review.leaseUntil = now.add(const Duration(minutes: 15));
    review.deviceId = deviceId;
    return nonce;
  }

  Future<void> _release(Review r) async {
    final total = await counter(byId(r.taskId), r.day);
    total.done -= r.reserved;
    await save(total);
  }

  Future<void> expireLeases({bool remoteOnly = false}) async {
    final expired = await Review.db.find(
      db,
      where: (r) {
        final expired =
            r.owner.equals(owner) &
            r.status.equals('running') &
            (r.leaseUntil <= now);
        return remoteOnly
            ? expired & r.kind.inSet(_remoteReviewKinds)
            : expired;
      },
      transaction: tx,
    );
    for (final r in expired) {
      r.leaseHash = null;
      r.leaseUntil = null;
      if (r.kind == 'video') {
        r.status = 'error';
        r.message = 'video_expired';
        r.completedAt = now;
        r.lastRunAt = now;
        await _release(r);
      } else {
        r.status = 'pending';
      }
      await Review.db.updateRow(db, r, transaction: tx);
    }
  }

  Future<Json> claim() async {
    requireMac();
    // reviewId alone retries an error for older Macs. An explicit selection
    // can only claim that one pending item, never a fallback from the FIFO.
    check(
      !body.containsKey('selected') || body['selected'] is bool,
      'invalid_selected',
    );
    final selected = body['selected'] == true;
    final target = selected || body['reviewId'] != null
        ? body.key('reviewId')
        : null;
    check(!selected || body['plannerOnly'] != true, 'invalid_fields');
    // Older Mac builds can only judge habit photos.
    final kinds = {
      if (body['plannerOnly'] != true) 'photo',
      if (body['planner'] == true) 'planner',
    };
    check(kinds.isNotEmpty, 'invalid_fields');
    final busy = await Review.db.findFirstRow(
      db,
      where: (r) =>
          r.owner.equals(owner) &
          r.kind.inSet({'photo', 'planner'}) &
          r.status.equals('running'),
      transaction: tx,
    );
    if (busy != null) {
      check(!selected, 'review_busy', 409);
      return {};
    }
    final r = await Review.db.findFirstRow(
      db,
      where: (r) =>
          r.owner.equals(owner) &
          r.kind.inSet(kinds) &
          (target == null
              ? r.status.equals('pending')
              : (r.status.equals(selected ? 'pending' : 'error') &
                    r.uid.equals(target))),
      orderBy: (r) => r.id,
      transaction: tx,
    );
    if (r == null) return {};
    final needsPhoto = r.kind == 'photo' || r.hasImage;
    final photo = !needsPhoto
        ? null
        : await Photo.db.findFirstRow(
            db,
            where: (p) => p.owner.equals(owner) & p.reviewId.equals(r.uid),
            transaction: tx,
          );
    if (needsPhoto && photo == null) throw const Failure('missing_photo', 409);
    final lease = _lease(r);
    await Review.db.updateRow(db, r, transaction: tx);
    return {
      ..._leaseFields(r, lease),
      if (photo != null)
        'image': base64Encode(Uint8List.sublistView(photo.jpeg)),
    };
  }

  Future<void> decide() async {
    requireMac();
    final r = await Review.db.findFirstRow(
      db,
      where: (r) => r.owner.equals(owner) & r.uid.equals(body.key('reviewId')),
      transaction: tx,
    );
    if (r == null) throw const Failure('unknown_review', 404);
    check(
      r.status == 'running' &&
          r.deviceId == deviceId &&
          r.leaseHash == hash(body.text('lease', 128)) &&
          r.leaseUntil!.isAfter(now),
      'invalid_lease',
      409,
    );
    final status = body.oneOf('status', {'approved', 'rejected', 'error'});
    await _finishReview(r, status);
  }

  // Both reviewers settle the original submission under the account lock.
  Future<void> _finishReview(Review r, String status) async {
    r.status = status;
    // Keep completedAt null for retryable errors. Their photos and reserved
    // habit slots stay available until a conclusive decision.
    r.lastRunAt = now;
    r.message = body.text(
      'message',
      4096,
      required: platform == 'agent' || status != 'approved',
    );
    r.leaseHash = null;
    r.leaseUntil = null;
    if (platform == 'agent') {
      r.logPath = null;
      r.model = 'agent';
    } else {
      if (body['logPath'] != null) r.logPath = body.text('logPath', 2048);
      if (body['model'] != null) r.model = body.text('model', 128);
    }
    if (status != 'error' || r.kind == 'video') {
      r.completedAt = now;
      if (r.kind == 'planner') {
        await settlePlan(r);
      } else if (status == 'approved') {
        final t = byId(r.taskId);
        final total = await counter(t, r.day);
        total.completions++;
        await save(total);
        await issue(t, r.day, r.rewardSeconds, source: r.platform);
      } else {
        await _release(r);
      }
      if (r.kind == 'photo' || r.kind == 'planner') {
        await Photo.db.deleteWhere(
          db,
          where: (p) => p.owner.equals(owner) & p.reviewId.equals(r.uid),
          transaction: tx,
        );
      }
    }
    await Review.db.updateRow(db, r, transaction: tx);
    if (status == 'approved' && r.kind != 'planner') {
      await reconcileAmethyst(byId(r.taskId), r.day);
    }
  }
}
