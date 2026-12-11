import 'package:flutter/material.dart';

import '../theme.dart';

/// 누를 수 있는 면: 마우스를 올리면 살짝 떠오르고, 누르는 동안 살짝 작아진다. 키보드(엔터 · 스페이스)로도 누른다.
/// 머티리얼 물결(InkWell) 대신 쓴다. [builder]는 떠오른 상태를 받아 그림자 등을 바꾼다.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.onTap,
    required this.builder,
    this.lift = 3,
    this.semanticLabel,
  });

  final VoidCallback? onTap;
  final Widget Function(BuildContext context, bool hovered) builder;

  /// 올렸을 때 떠오르는 높이.
  final double lift;
  final String? semanticLabel;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _hover = false;
  bool _focus = false;
  bool _down = false;

  void _set({bool? hover, bool? focus, bool? down}) {
    if (!mounted) return;
    setState(() {
      _hover = hover ?? _hover;
      _focus = focus ?? _focus;
      _down = down ?? _down;
    });
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final up = enabled && (_hover || _focus);
    return Semantics(
      button: enabled,
      label: widget.semanticLabel,
      child: FocusableActionDetector(
        enabled: enabled,
        mouseCursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
        onShowHoverHighlight: (v) => _set(hover: v),
        onShowFocusHighlight: (v) => _set(focus: v),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onTap?.call();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onTapDown: enabled ? (_) => _set(down: true) : null,
          onTapUp: enabled ? (_) => _set(down: false) : null,
          onTapCancel: enabled ? () => _set(down: false) : null,
          child: AnimatedScale(
            scale: _down ? 0.985 : 1,
            duration: const Duration(milliseconds: 120),
            curve: Curves.easeOut,
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: up ? -widget.lift : 0),
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              builder: (context, dy, child) =>
                  Transform.translate(offset: Offset(0, dy), child: child),
              child: widget.builder(context, up),
            ),
          ),
        ),
      ),
    );
  }
}

/// 빈 목록 표시: 점선 테두리의 둥근 칸 가운데 아이콘과 짧은 글자.
class SoftEmpty extends StatelessWidget {
  const SoftEmpty(this.text, {super.key, required this.icon});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return CustomPaint(
      painter: _DashedRRectPainter(
        color: palette.ink.withValues(alpha: 0.16),
        radius: 22,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: AppDepth.brandSoft(context),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Icon(icon, size: 22, color: palette.brand),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.ink.withValues(alpha: 0.55),
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashedRRectPainter extends CustomPainter {
  _DashedRRectPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(0.5),
          Radius.circular(radius),
        ),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 10) {
        canvas.drawPath(metric.extractPath(d, d + 5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRRectPainter old) =>
      old.color != color || old.radius != radius;
}
