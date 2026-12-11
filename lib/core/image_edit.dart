import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// 이미지 편집 화면에서 고른 값들. 적용 순서는 회전 → 반전 → 자르기 → 크기 줄이기다.
/// (편집 화면의 미리보기도 같은 순서로 보여 준다.)
@immutable
class ImageEdits {
  const ImageEdits({
    this.quarterTurns = 0,
    this.flipX = false,
    this.flipY = false,
    this.cropLeft = 0,
    this.cropTop = 0,
    this.cropRight = 1,
    this.cropBottom = 1,
    this.maxSide,
  });

  /// 시계 방향 90도 회전 횟수 (0~3).
  final int quarterTurns;

  /// 좌우 반전 · 상하 반전. 회전한 뒤의 화면 기준이다.
  final bool flipX;
  final bool flipY;

  /// 남길 영역. 회전 · 반전한 뒤의 이미지에서 0~1 비율로 잰다.
  final double cropLeft;
  final double cropTop;
  final double cropRight;
  final double cropBottom;

  /// 긴 변을 이 길이(px)까지 줄인다. null이면 줄이지 않는다.
  final int? maxSide;

  bool get _fullCrop =>
      cropLeft <= 0.001 &&
      cropTop <= 0.001 &&
      cropRight >= 0.999 &&
      cropBottom >= 0.999;

  /// 아무것도 바꾸지 않았으면 true (원본을 그대로 쓴다).
  bool get isIdentity =>
      quarterTurns % 4 == 0 && !flipX && !flipY && _fullCrop && maxSide == null;
}

/// 편집 결과. [fileName]의 확장자는 실제 형식(jpg · png)에 맞춰 바뀐다.
class EditedImage {
  const EditedImage(this.fileName, this.bytes);
  final String fileName;
  final Uint8List bytes;
}

/// 고친 이미지의 JPEG 품질. 올리는 쪽에서 다시 줄이므로 여기서는 높게 둔다.
const editedJpegQuality = 90;

/// [bytes]에 [edits]를 적용한다. 무거운 일이라 따로 돌린다 (웹에서는 같은 흐름에서 돈다).
/// 이미지를 읽지 못하면 null.
Future<EditedImage?> applyImageEdits(
  String fileName,
  Uint8List bytes,
  ImageEdits edits,
) async {
  if (edits.isIdentity) return EditedImage(fileName, bytes);
  final out = await compute(_apply, (bytes, edits));
  if (out == null) return null;
  final base = fileName.contains('.')
      ? fileName.substring(0, fileName.lastIndexOf('.'))
      : (fileName.isEmpty ? 'image' : fileName);
  return EditedImage('$base.${out.$2}', out.$1);
}

/// 편집 적용 본체 (따로 돌리기 위해 바깥 함수다). 테스트에서도 쓴다.
@visibleForTesting
(Uint8List, String)? applyImageEditsSync(Uint8List bytes, ImageEdits e) =>
    _apply((bytes, e));

(Uint8List, String)? _apply((Uint8List, ImageEdits) job) {
  final (bytes, e) = job;
  var im = img.decodeImage(bytes);
  if (im == null) return null;
  // 휴대폰 사진의 방향 정보(EXIF)를 먼저 픽셀에 반영한다 (미리보기도 그 방향으로 보인다).
  im = img.bakeOrientation(im);
  final turns = e.quarterTurns % 4;
  if (turns != 0) im = img.copyRotate(im, angle: 90 * turns);
  if (e.flipX) im = img.flipHorizontal(im);
  if (e.flipY) im = img.flipVertical(im);
  if (!e._fullCrop) {
    final w = im.width, h = im.height;
    final x = (e.cropLeft * w).round().clamp(0, w - 1);
    final y = (e.cropTop * h).round().clamp(0, h - 1);
    final cw = ((e.cropRight - e.cropLeft) * w).round().clamp(1, w - x);
    final ch = ((e.cropBottom - e.cropTop) * h).round().clamp(1, h - y);
    im = img.copyCrop(im, x: x, y: y, width: cw, height: ch);
  }
  final max = e.maxSide;
  if (max != null && (im.width > max || im.height > max)) {
    im = im.width >= im.height
        ? img.copyResize(
            im,
            width: max,
            interpolation: img.Interpolation.average,
          )
        : img.copyResize(
            im,
            height: max,
            interpolation: img.Interpolation.average,
          );
  }
  // 투명한 부분이 있으면 PNG로 남긴다 (JPEG는 투명이 검게 된다).
  if (im.hasAlpha) return (Uint8List.fromList(img.encodePng(im)), 'png');
  return (
    Uint8List.fromList(img.encodeJpg(im, quality: editedJpegQuality)),
    'jpg',
  );
}
