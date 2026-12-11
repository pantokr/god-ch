import 'package:flutter/material.dart';

import '../../../core/theme.dart';

/// 말씀묵상 화면의 잔잔한 포인트색 (세이지 그레이): 앱의 보라 · 자홍 포인트 대신 쓴다.
/// 말씀 카드의 종이색과 어울리게 채도를 낮췄다. 그라데이션 · 빛 번짐 없이 단색으로만 쓴다.
extension DevotionTone on AppPalette {
  bool get _dark => surface.computeLuminance() < 0.4;

  /// 글자 · 아이콘 · 채운 칸 · 진척 막대.
  Color get devotion =>
      _dark ? const Color(0xFFA3BDB5) : const Color(0xFF6E8A82);
}
