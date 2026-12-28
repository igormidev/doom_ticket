part of 'service.dart';

const _missingPhoto = Failure('missing_photo', 404);
const _photoByteLimit = 1048576;
const _photoPixelLimit = 16000000;

Future<Uint8List> _readReviewPhoto(
  Session session,
  Transaction tx,
  int owner,
  Json body,
) async {
  check(body['thumbnail'] is bool, 'invalid_thumbnail');
  final id = body.key('reviewId');
  final review = await Review.db.findFirstRow(
    session,
    where: (r) =>
        r.owner.equals(owner) &
        r.uid.equals(id) &
        r.kind.inSet({'photo', 'planner'}) &
        r.completedAt.equals(null) &
        r.status.inSet({'pending', 'running', 'error'}),
    transaction: tx,
  );
  if (review == null) throw _missingPhoto;
  final photo = await Photo.db.findFirstRow(
    session,
    where: (p) => p.owner.equals(owner) & p.reviewId.equals(id),
    transaction: tx,
  );
  if (photo == null ||
      photo.jpeg.lengthInBytes < 2 ||
      photo.jpeg.lengthInBytes > _photoByteLimit ||
      photo.jpeg.getUint16(0) != 0xffd8) {
    throw _missingPhoto;
  }
  return Uint8List.sublistView(photo.jpeg);
}

Future<Json> _photoResponse(Uint8List jpeg, bool thumbnail) async {
  final image = thumbnail
      ? await Isolate.run(() => _thumbnail(jpeg))
      : base64Encode(jpeg);
  if (image == null) throw _missingPhoto;
  return {'image': image};
}

String? _thumbnail(Uint8List jpeg) {
  const edge = 192;
  try {
    final size = img.JpegDecoder().startDecode(jpeg);
    if (size == null ||
        size.width < 1 ||
        size.height < 1 ||
        size.width * size.height > _photoPixelLimit) {
      return null;
    }
    // Discard unneeded high frequencies during JPEG decoding, before
    // allocating the decoded pixels. The decoder applies EXIF orientation.
    final longest = max(size.width, size.height);
    final scale = [8, 4, 2, 1].firstWhere((s) => s == 1 || longest >= edge * s);
    final source = img.JpegDecoder(
      scale: scale,
      maxPixels: _photoPixelLimit,
    ).decode(jpeg);
    if (source == null) return null;
    source.exif = img.ExifData();
    source.iccProfile = null;
    final ratio = edge / max(source.width, source.height);
    final preview = ratio >= 1
        ? source
        : img.copyResize(
            source,
            width: max(1, (source.width * ratio).round()),
            height: max(1, (source.height * ratio).round()),
            interpolation: img.Interpolation.average,
          );
    return base64Encode(img.encodeJpg(preview, quality: 82));
  } on img.ImageException {
    return null;
  }
}
