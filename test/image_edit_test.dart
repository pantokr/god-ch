import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:god_ch/core/image_edit.dart';
import 'package:god_ch/core/image_ratio.dart';
import 'package:god_ch/features/meetings/data/meeting_repository.dart';
import 'package:god_ch/features/meetings/view/meeting_format.dart';
import 'package:image/image.dart' as img;

/// 가로 3 × 세로 2 PNG. 왼쪽 위만 빨강이고 나머지는 파랑이다.
Uint8List _sample() {
  final im = img.Image(width: 3, height: 2);
  img.fill(im, color: img.ColorRgb8(0, 0, 255));
  im.setPixelRgb(0, 0, 255, 0, 0);
  return Uint8List.fromList(img.encodePng(im));
}

img.Image _run(ImageEdits e) {
  final out = applyImageEditsSync(_sample(), e)!;
  return img.decodeImage(out.$1)!;
}

bool _red(img.Image im, int x, int y) {
  final p = im.getPixel(x, y);
  return p.r > 200 && p.b < 60;
}

void main() {
  test('바꾼 게 없으면 원본 그대로', () async {
    final bytes = _sample();
    final out = await applyImageEdits('a.png', bytes, const ImageEdits());
    expect(identical(out!.bytes, bytes), isTrue);
    expect(out.fileName, 'a.png');
  });

  test('오른쪽 회전은 화면(RotatedBox)과 같은 시계 방향', () {
    final im = _run(const ImageEdits(quarterTurns: 1));
    expect((im.width, im.height), (2, 3));
    // 왼쪽 위 점이 시계 방향으로 돌면 오른쪽 위로 간다.
    expect(_red(im, 1, 0), isTrue);
  });

  test('좌우 · 상하 반전', () {
    expect(_red(_run(const ImageEdits(flipX: true)), 2, 0), isTrue);
    expect(_red(_run(const ImageEdits(flipY: true)), 0, 1), isTrue);
  });

  test('회전 뒤 자르기와 크기 줄이기', () {
    final im = _run(
      const ImageEdits(quarterTurns: 1, cropLeft: 0.5, cropBottom: 1 / 3),
    );
    expect((im.width, im.height), (1, 1));
    expect(_red(im, 0, 0), isTrue);

    final big = img.Image(width: 400, height: 200);
    final out = applyImageEditsSync(
      Uint8List.fromList(img.encodePng(big)),
      const ImageEdits(maxSide: 100),
    )!;
    final small = img.decodeImage(out.$1)!;
    expect((small.width, small.height), (100, 50));
  });

  test('모임 썸네일을 올리는 비율이 화면의 비율과 같다', () {
    expect(MeetingRepository.imageRatio, meetingThumbRatio);
  });

  test('썸네일은 앱 어디서나 같은 비율이다 (숫자로 따로 적은 비율이 없다)', () {
    expect(meetingThumbRatio, ImageRatio.cover);
    expect(MeetingRepository.imageRatio, ImageRatio.cover);
    // 화면 코드에 aspectRatio 숫자를 직접 적지 않고 ImageRatio · meetingThumbRatio를 쓴다.
    final literal = RegExp(r'aspectRatio:\s*[0-9]');
    final offenders = [
      for (final f in Directory('lib').listSync(recursive: true))
        if (f is File &&
            f.path.endsWith('.dart') &&
            !f.path.contains('image_edit') &&
            !f.path.contains('image_editor') &&
            literal.hasMatch(f.readAsStringSync()))
          f.path,
    ];
    expect(offenders, isEmpty);
  });
}
