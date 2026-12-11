import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

/// 직접 그린 체크박스 + 글자. 켜면 상자 안이 가운데에서 원으로 번지듯 채워지고,
/// 체크 표시가 붓으로 긋듯 그려진다. 누를 때 살짝 눌렸다가 튕겨 오른다.
/// 꺼진 상태는 점선 테두리의 빈 상자다.
class StampCheck extends StatefulWidget {
  const StampCheck({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final String label;

  @override
  State<StampCheck> createState() => _StampCheckState();
}

class _StampCheckState extends State<StampCheck>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    value: widget.value ? 1 : 0,
  );
  bool _pressed = false;

  @override
  void didUpdateWidget(StampCheck old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) {
      widget.value ? _c.forward() : _c.reverse();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _setPressed(bool v) {
    if (_pressed != v) setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme.bodyMedium;
    return Semantics(
      checked: widget.value,
      button: true,
      label: widget.label,
      excludeSemantics: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _setPressed(true),
          onTapCancel: () => _setPressed(false),
          onTapUp: (_) => _setPressed(false),
          onTap: () => widget.onChanged(!widget.value),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedScale(
                  scale: _pressed ? 0.86 : 1,
                  duration: const Duration(milliseconds: 160),
                  curve: Curves.easeOutBack,
                  child: AnimatedBuilder(
                    animation: _c,
                    builder: (context, _) => CustomPaint(
                      size: const Size.square(22),
                      painter: _StampPainter(
                        t: _c.value,
                        brand: palette.brand,
                        onBrand: palette.onBrand,
                        border: palette.muted.withValues(alpha: 0.45),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 220),
                  style: (text ?? const TextStyle()).copyWith(
                    color: widget.value ? palette.brand : palette.muted,
                    fontWeight: widget.value
                        ? FontWeight.w600
                        : FontWeight.w400,
                  ),
                  child: Text(widget.label),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StampPainter extends CustomPainter {
  _StampPainter({
    required this.t,
    required this.brand,
    required this.onBrand,
    required this.border,
  });

  /// 0(꺼짐) → 1(켜짐).
  final double t;
  final Color brand;
  final Color onBrand;
  final Color border;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    // 켜질수록 모서리가 둥글어지고, 살짝 기울었다가 바로 선다 (도장 찍듯).
    final radius = Radius.circular(5 + 3 * t);
    final tilt = math.sin(t * math.pi) * -0.12;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(tilt);
    canvas.translate(-size.width / 2, -size.height / 2);
    final box = RRect.fromRectAndRadius(rect.deflate(1), radius);

    // 꺼진 상태의 점선 테두리 (켜질수록 사라진다).
    if (t < 1) {
      final dash = Paint()
        ..color = border.withValues(alpha: border.a * (1 - t))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6;
      final path = Path()..addRRect(box);
      for (final metric in path.computeMetrics()) {
        for (double d = 0; d < metric.length; d += 5) {
          canvas.drawPath(metric.extractPath(d, d + 2.8), dash);
        }
      }
    }

    // 가운데에서 원으로 번지는 채움.
    final fill = Curves.easeOutCubic.transform((t * 1.4).clamp(0, 1));
    if (fill > 0) {
      canvas.save();
      canvas.clipRRect(box);
      final maxR = size.width * 0.75;
      canvas.drawCircle(rect.center, maxR * fill, Paint()..color = brand);
      canvas.restore();
    }

    // 붓으로 긋듯 그려지는 체크.
    final stroke = ((t - 0.35) / 0.65).clamp(0.0, 1.0);
    if (stroke > 0) {
      final w = size.width;
      final check = Path()
        ..moveTo(w * 0.26, w * 0.53)
        ..lineTo(w * 0.44, w * 0.70)
        ..lineTo(w * 0.76, w * 0.32);
      final metric = check.computeMetrics().first;
      canvas.drawPath(
        metric.extractPath(0, metric.length * Curves.easeOut.transform(stroke)),
        Paint()
          ..color = onBrand
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StampPainter old) =>
      old.t != t ||
      old.brand != brand ||
      old.onBrand != onBrand ||
      old.border != border;
}
