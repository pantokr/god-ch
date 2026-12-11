import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 기본 프로필 일러스트 12가지 (직접 그린 동물 얼굴). 사진 대신 고를 수 있고, 가입할 때 하나가 무작위로 정해진다.
/// 프로필 사진 주소 자리(`photoUrl`)에 `avatar:번호`로 저장한다 (규칙은 글자 길이만 본다).
abstract final class DefaultAvatars {
  /// 일러스트 수.
  static const count = 12;

  /// 저장할 때 붙이는 머리말.
  static const _prefix = 'avatar:';

  /// 일러스트 이름 (고르는 창의 읽기용 이름).
  static const names = [
    '곰',
    '고양이',
    '토끼',
    '강아지',
    '병아리',
    '양',
    '여우',
    '판다',
    '펭귄',
    '개구리',
    '부엉이',
    '햄스터',
  ];

  /// [index]번 일러스트의 저장 값.
  static String code(int index) => '$_prefix$index';

  /// 무작위 일러스트의 저장 값 (가입할 때).
  static String random([math.Random? rng]) =>
      code((rng ?? math.Random()).nextInt(count));

  /// 저장 값이 일러스트면 그 번호, 아니면 null.
  static int? indexOf(String? value) {
    if (value == null || !value.startsWith(_prefix)) return null;
    final i = int.tryParse(value.substring(_prefix.length));
    return i != null && i >= 0 && i < count ? i : null;
  }

  /// 사진도 일러스트도 없는 옛 계정의 일러스트: 이름으로 정해 어디서나 같은 그림이 나온다.
  static int fallbackFor(String seed) {
    var h = 7;
    for (final c in seed.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return h % count;
  }
}

/// 기본 일러스트 한 장 (정사각형, 둥글게 자르는 것은 쓰는 쪽이 한다).
class DefaultAvatar extends StatelessWidget {
  const DefaultAvatar({super.key, required this.index, this.size});

  final int index;

  /// 없으면 주어진 공간을 채운다.
  final double? size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _AvatarPainter(index % DefaultAvatars.count),
        size: size == null ? Size.zero : Size.square(size!),
      ),
    );
  }
}

class _AvatarPainter extends CustomPainter {
  _AvatarPainter(this.index);

  final int index;

  static const _ink = Color(0xFF2B2B33);
  static const _cheek = Color(0x66FF8A8A);
  static const _white = Color(0xFFFFFFFF);

  /// 일러스트마다의 바탕색 (옅은 파스텔).
  static const _bg = [
    Color(0xFFF7E6D3), // 곰
    Color(0xFFFFE9D6), // 고양이
    Color(0xFFDCEAF8), // 토끼
    Color(0xFFF3E7DA), // 강아지
    Color(0xFFDFF1E2), // 병아리
    Color(0xFFE9E3F6), // 양
    Color(0xFFFCE3D6), // 여우
    Color(0xFFE2F0E6), // 판다
    Color(0xFFD7EEF6), // 펭귄
    Color(0xFFFFF1CF), // 개구리
    Color(0xFFF2E8DD), // 부엉이
    Color(0xFFFBE4EA), // 햄스터
  ];

  Paint _fill(Color c) => Paint()
    ..color = c
    ..isAntiAlias = true;

  Paint _stroke(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  void _eyes(Canvas c, double y, double dx, {double r = 3.6}) {
    for (final x in [50 - dx, 50 + dx]) {
      c.drawCircle(Offset(x, y), r, _fill(_ink));
      c.drawCircle(Offset(x + r * 0.35, y - r * 0.35), r * 0.32, _fill(_white));
    }
  }

  void _cheeks(Canvas c, double y, double dx, {double w = 9, double h = 5}) {
    for (final x in [50 - dx, 50 + dx]) {
      c.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: w, height: h),
        _fill(_cheek),
      );
    }
  }

  /// 작은 "ω" 입.
  void _mouth(Canvas c, double y, {double w = 4.5}) {
    final p = Path()
      ..moveTo(50 - w * 2, y)
      ..quadraticBezierTo(50 - w, y + w * 1.1, 50, y)
      ..quadraticBezierTo(50 + w, y + w * 1.1, 50 + w * 2, y);
    c.drawPath(p, _stroke(_ink, 1.8));
  }

  void _oval(Canvas c, double cx, double cy, double w, double h, Color col) =>
      c.drawOval(
        Rect.fromCenter(center: Offset(cx, cy), width: w, height: h),
        _fill(col),
      );

  void _rotatedOval(
    Canvas c,
    double cx,
    double cy,
    double w,
    double h,
    double angle,
    Color col,
  ) {
    c.save();
    c.translate(cx, cy);
    c.rotate(angle);
    c.drawOval(
      Rect.fromCenter(center: Offset.zero, width: w, height: h),
      _fill(col),
    );
    c.restore();
  }

  Path _tri(Offset a, Offset b, Offset d) => Path()
    ..moveTo(a.dx, a.dy)
    ..lineTo(b.dx, b.dy)
    ..lineTo(d.dx, d.dy)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    if (s <= 0) return;
    canvas.save();
    canvas.translate((size.width - s) / 2, (size.height - s) / 2);
    canvas.scale(s / 100);
    canvas.drawRect(const Rect.fromLTWH(0, 0, 100, 100), _fill(_bg[index]));
    switch (index) {
      case 0:
        _bear(canvas);
      case 1:
        _cat(canvas);
      case 2:
        _rabbit(canvas);
      case 3:
        _dog(canvas);
      case 4:
        _chick(canvas);
      case 5:
        _sheep(canvas);
      case 6:
        _fox(canvas);
      case 7:
        _panda(canvas);
      case 8:
        _penguin(canvas);
      case 9:
        _frog(canvas);
      case 10:
        _owl(canvas);
      default:
        _hamster(canvas);
    }
    canvas.restore();
  }

  void _bear(Canvas c) {
    const fur = Color(0xFFB07A4F);
    const light = Color(0xFFE8C39E);
    for (final x in [27.0, 73.0]) {
      c.drawCircle(Offset(x, 33), 11, _fill(fur));
      c.drawCircle(Offset(x, 33), 6, _fill(light));
    }
    c.drawCircle(const Offset(50, 57), 30, _fill(fur));
    _oval(c, 50, 67, 28, 20, light);
    _oval(c, 50, 62, 9, 6, _ink);
    _eyes(c, 52, 12);
    _cheeks(c, 63, 20);
    c.drawLine(const Offset(50, 64), const Offset(50, 68), _stroke(_ink, 1.6));
    _mouth(c, 68, w: 3.2);
  }

  void _cat(Canvas c) {
    const fur = Color(0xFFF2A65A);
    const inner = Color(0xFFFFC9A8);
    c.drawPath(
      _tri(const Offset(24, 46), const Offset(28, 16), const Offset(46, 32)),
      _fill(fur),
    );
    c.drawPath(
      _tri(const Offset(76, 46), const Offset(72, 16), const Offset(54, 32)),
      _fill(fur),
    );
    c.drawPath(
      _tri(const Offset(29, 38), const Offset(31, 23), const Offset(40, 31)),
      _fill(inner),
    );
    c.drawPath(
      _tri(const Offset(71, 38), const Offset(69, 23), const Offset(60, 31)),
      _fill(inner),
    );
    _oval(c, 50, 58, 62, 54, fur);
    // 이마 줄무늬.
    for (final dx in [-6.0, 0.0, 6.0]) {
      c.drawLine(
        Offset(50 + dx, 33),
        Offset(50 + dx, 39),
        _stroke(const Color(0xFFD9822F), 2.4),
      );
    }
    _eyes(c, 54, 12);
    _cheeks(c, 64, 19);
    c.drawPath(
      _tri(
        const Offset(46.5, 60),
        const Offset(53.5, 60),
        const Offset(50, 64),
      ),
      _fill(const Color(0xFFE8697A)),
    );
    _mouth(c, 64.5, w: 3);
    final whisker = _stroke(_ink.withValues(alpha: 0.55), 1.2);
    for (final side in [-1.0, 1.0]) {
      c.drawLine(
        Offset(50 + side * 15, 61),
        Offset(50 + side * 29, 58),
        whisker,
      );
      c.drawLine(
        Offset(50 + side * 15, 64),
        Offset(50 + side * 29, 65),
        whisker,
      );
    }
  }

  void _rabbit(Canvas c) {
    const fur = Color(0xFFFFFFFF);
    const inner = Color(0xFFFFC2CF);
    _rotatedOval(c, 38, 26, 13, 38, -0.15, fur);
    _rotatedOval(c, 62, 26, 13, 38, 0.15, fur);
    _rotatedOval(c, 38, 27, 6, 26, -0.15, inner);
    _rotatedOval(c, 62, 27, 6, 26, 0.15, inner);
    c.drawCircle(const Offset(50, 60), 28, _fill(fur));
    _eyes(c, 57, 11);
    _cheeks(c, 66, 18);
    _oval(c, 50, 64, 6, 4.5, const Color(0xFFE8697A));
    _mouth(c, 67, w: 2.8);
  }

  void _dog(Canvas c) {
    const fur = Color(0xFFEBCDA6);
    const ear = Color(0xFF8D6446);
    c.drawCircle(const Offset(50, 56), 29, _fill(fur));
    _rotatedOval(c, 22, 52, 16, 32, 0.35, ear);
    _rotatedOval(c, 78, 52, 16, 32, -0.35, ear);
    // 한쪽 눈 얼룩.
    _oval(c, 61, 50, 16, 14, const Color(0xFFC79A6E));
    _oval(c, 50, 67, 24, 16, const Color(0xFFF7E6CF));
    _eyes(c, 51, 11);
    _oval(c, 50, 62, 10, 7, _ink);
    c.drawLine(const Offset(50, 65), const Offset(50, 68), _stroke(_ink, 1.6));
    _mouth(c, 68, w: 3.2);
    // 혀.
    final tongue = Path()
      ..moveTo(47, 70)
      ..lineTo(53, 70)
      ..quadraticBezierTo(53.5, 77, 50, 77)
      ..quadraticBezierTo(46.5, 77, 47, 70)
      ..close();
    c.drawPath(tongue, _fill(const Color(0xFFF08A9A)));
  }

  void _chick(Canvas c) {
    const body = Color(0xFFFFD54F);
    // 머리 위 깃털.
    final tuft = _stroke(const Color(0xFFF2B630), 3);
    c.drawLine(const Offset(50, 30), const Offset(47, 20), tuft);
    c.drawLine(const Offset(50, 30), const Offset(54, 21), tuft);
    c.drawCircle(const Offset(50, 58), 30, _fill(body));
    // 날개.
    _rotatedOval(c, 22, 66, 12, 22, 0.5, const Color(0xFFF7C33A));
    _rotatedOval(c, 78, 66, 12, 22, -0.5, const Color(0xFFF7C33A));
    _eyes(c, 53, 11);
    _cheeks(c, 63, 18);
    c.drawPath(
      _tri(const Offset(44, 60), const Offset(56, 60), const Offset(50, 67)),
      _fill(const Color(0xFFF08A3C)),
    );
  }

  void _sheep(Canvas c) {
    const wool = Color(0xFFFFFFFF);
    const face = Color(0xFFF3D9C4);
    for (final o in const [
      Offset(30, 38),
      Offset(42, 30),
      Offset(58, 30),
      Offset(70, 38),
      Offset(26, 54),
      Offset(74, 54),
      Offset(32, 70),
      Offset(68, 70),
      Offset(50, 78),
    ]) {
      c.drawCircle(o, 12, _fill(wool));
    }
    _rotatedOval(c, 26, 52, 10, 18, 1.1, const Color(0xFFE2BFA4));
    _rotatedOval(c, 74, 52, 10, 18, -1.1, const Color(0xFFE2BFA4));
    _oval(c, 50, 58, 38, 42, face);
    // 앞머리 털.
    for (final o in const [Offset(41, 39), Offset(50, 36), Offset(59, 39)]) {
      c.drawCircle(o, 7.5, _fill(wool));
    }
    _eyes(c, 56, 9, r: 3.2);
    _cheeks(c, 65, 14, w: 7, h: 4);
    _mouth(c, 66, w: 2.8);
  }

  void _fox(Canvas c) {
    const fur = Color(0xFFF08A4B);
    const dark = Color(0xFF4A3328);
    c.drawPath(
      _tri(const Offset(22, 44), const Offset(24, 14), const Offset(46, 30)),
      _fill(fur),
    );
    c.drawPath(
      _tri(const Offset(78, 44), const Offset(76, 14), const Offset(54, 30)),
      _fill(fur),
    );
    c.drawPath(
      _tri(const Offset(27, 34), const Offset(28, 21), const Offset(38, 29)),
      _fill(dark),
    );
    c.drawPath(
      _tri(const Offset(73, 34), const Offset(72, 21), const Offset(62, 29)),
      _fill(dark),
    );
    // 얼굴: 아래로 뾰족한 모양.
    final head = Path()
      ..moveTo(20, 46)
      ..quadraticBezierTo(22, 28, 50, 28)
      ..quadraticBezierTo(78, 28, 80, 46)
      ..quadraticBezierTo(78, 70, 50, 82)
      ..quadraticBezierTo(22, 70, 20, 46)
      ..close();
    c.drawPath(head, _fill(fur));
    final mask = Path()
      ..moveTo(24, 54)
      ..quadraticBezierTo(38, 54, 50, 66)
      ..quadraticBezierTo(62, 54, 76, 54)
      ..quadraticBezierTo(72, 72, 50, 82)
      ..quadraticBezierTo(28, 72, 24, 54)
      ..close();
    c.drawPath(mask, _fill(_white));
    _eyes(c, 50, 13, r: 3.4);
    _oval(c, 50, 70, 8, 6, _ink);
    _cheeks(c, 62, 20, w: 7, h: 4);
  }

  void _panda(Canvas c) {
    const black = Color(0xFF2E2E36);
    for (final x in [28.0, 72.0]) {
      c.drawCircle(Offset(x, 34), 11, _fill(black));
    }
    c.drawCircle(const Offset(50, 57), 30, _fill(_white));
    _rotatedOval(c, 38, 54, 13, 17, 0.6, black);
    _rotatedOval(c, 62, 54, 13, 17, -0.6, black);
    for (final x in [39.0, 61.0]) {
      c.drawCircle(Offset(x, 53), 3, _fill(_white));
      c.drawCircle(Offset(x, 53), 1.6, _fill(black));
    }
    _oval(c, 50, 65, 8, 5.5, black);
    _cheeks(c, 66, 20);
    _mouth(c, 69, w: 3);
  }

  void _penguin(Canvas c) {
    const navy = Color(0xFF2F3B52);
    c.drawCircle(const Offset(50, 56), 31, _fill(navy));
    // 하얀 얼굴 (하트 모양으로 두 원을 겹친다).
    c.drawCircle(const Offset(41, 58), 15, _fill(_white));
    c.drawCircle(const Offset(59, 58), 15, _fill(_white));
    _oval(c, 50, 68, 30, 20, _white);
    _eyes(c, 56, 9, r: 3.4);
    _cheeks(c, 66, 16, w: 7, h: 4);
    final beak = Path()
      ..moveTo(44, 63)
      ..lineTo(56, 63)
      ..quadraticBezierTo(50, 71, 44, 63)
      ..close();
    c.drawPath(beak, _fill(const Color(0xFFF5A03A)));
  }

  void _frog(Canvas c) {
    const green = Color(0xFF8BC97A);
    // 눈 언덕.
    for (final x in [34.0, 66.0]) {
      c.drawCircle(Offset(x, 36), 13, _fill(green));
    }
    _oval(c, 50, 60, 68, 46, green);
    for (final x in [34.0, 66.0]) {
      c.drawCircle(Offset(x, 36), 8.5, _fill(_white));
      c.drawCircle(Offset(x, 37), 4.2, _fill(_ink));
      c.drawCircle(Offset(x + 1.5, 35.5), 1.4, _fill(_white));
    }
    _cheeks(c, 64, 22, w: 10, h: 6);
    final smile = Path()
      ..moveTo(36, 62)
      ..quadraticBezierTo(50, 74, 64, 62);
    c.drawPath(smile, _stroke(_ink, 2));
    for (final x in [46.0, 54.0]) {
      c.drawCircle(Offset(x, 55), 1.2, _fill(_ink.withValues(alpha: 0.6)));
    }
  }

  void _owl(Canvas c) {
    const fur = Color(0xFF9C7B5B);
    const disc = Color(0xFFF3E3CF);
    c.drawPath(
      _tri(const Offset(24, 40), const Offset(26, 18), const Offset(40, 32)),
      _fill(fur),
    );
    c.drawPath(
      _tri(const Offset(76, 40), const Offset(74, 18), const Offset(60, 32)),
      _fill(fur),
    );
    _oval(c, 50, 58, 62, 58, fur);
    // 배 깃털 무늬.
    _oval(c, 50, 74, 30, 18, const Color(0xFFC9A985));
    for (final x in [36.0, 64.0]) {
      c.drawCircle(Offset(x, 50), 12, _fill(disc));
      c.drawCircle(Offset(x, 51), 5.5, _fill(_ink));
      c.drawCircle(Offset(x + 2, 49), 1.8, _fill(_white));
    }
    c.drawPath(
      _tri(const Offset(46, 58), const Offset(54, 58), const Offset(50, 66)),
      _fill(const Color(0xFFF5A03A)),
    );
  }

  void _hamster(Canvas c) {
    const fur = Color(0xFFF4C08A);
    const inner = Color(0xFFFFB3C1);
    for (final x in [29.0, 71.0]) {
      c.drawCircle(Offset(x, 34), 9, _fill(fur));
      c.drawCircle(Offset(x, 34), 5, _fill(inner));
    }
    _oval(c, 50, 58, 64, 56, fur);
    // 하얀 볼과 입가.
    final low = Path()
      ..moveTo(19, 60)
      ..quadraticBezierTo(34, 50, 50, 58)
      ..quadraticBezierTo(66, 50, 81, 60)
      ..quadraticBezierTo(76, 84, 50, 86)
      ..quadraticBezierTo(24, 84, 19, 60)
      ..close();
    c.drawPath(low, _fill(const Color(0xFFFFF5EA)));
    _eyes(c, 51, 13, r: 3.2);
    _cheeks(c, 66, 21, w: 11, h: 7);
    _oval(c, 50, 61, 5, 3.5, const Color(0xFFE8697A));
    _mouth(c, 64, w: 2.6);
  }

  @override
  bool shouldRepaint(_AvatarPainter old) => old.index != index;
}
