import 'package:flutter/material.dart';

import '../theme.dart';

/// 스플래시 로고와 같은 밝은 바탕 + 포인트 그라데이션(파랑 → 보라 → 분홍)을 작은 요소에 입히는 도구들.
/// 말풍선 · 꼬리표 · 배지 · 넘김 점처럼 작은 요소가 단색 보라 대신 이것을 쓴다.
///
/// - [GradientPill]: 옅은 그라데이션 바탕 + 그라데이션 글자 (꼬리표 · 말풍선). [GradientPill.solid]는 진한 그라데이션 면 + 흰 글자 + 빛 번짐.
/// - [GradientText] · [GradientIcon]: 글자 · 아이콘을 그라데이션으로 칠한다.
/// - [GradientDots]: 배너 · 넘김의 지금 장 표시.

/// 글자 · 아이콘을 포인트 그라데이션으로 칠한다.
class GradientMask extends StatelessWidget {
  const GradientMask({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final g = AppDepth.brand(context);
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (rect) => g.createShader(rect),
      child: child,
    );
  }
}

/// 포인트 그라데이션 글자.
class GradientText extends StatelessWidget {
  const GradientText(this.text, {super.key, this.style, this.maxLines});

  final String text;
  final TextStyle? style;
  final int? maxLines;

  @override
  Widget build(BuildContext context) => GradientMask(
    child: Text(
      text,
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
      // 칠하는 색은 마스크가 정한다. 글자색은 불투명하기만 하면 된다.
      style: (style ?? const TextStyle()).copyWith(color: Colors.white),
    ),
  );
}

/// 포인트 그라데이션 아이콘.
class GradientIcon extends StatelessWidget {
  const GradientIcon(this.icon, {super.key, this.size});

  final IconData icon;
  final double? size;

  @override
  Widget build(BuildContext context) => GradientMask(
    child: Icon(icon, size: size, color: Colors.white),
  );
}

/// 그라데이션 꼬리표 (말풍선 · 배지).
/// 기본은 밝은 면: 아주 옅은 그라데이션 바탕에 가는 흰 테두리, 글자 · 아이콘은 진한 그라데이션.
/// [solid]이면 진한 그라데이션 면에 흰 글자와 은은한 빛 번짐 (참여 완료처럼 눈에 띄어야 할 때).
class GradientPill extends StatelessWidget {
  const GradientPill(
    this.label, {
    super.key,
    this.icon,
    this.fontSize = 12,
    this.solid = false,
    this.dense = false,
  });

  final String label;
  final IconData? icon;
  final double fontSize;
  final bool solid;

  /// 위아래 여백을 줄인다 (줄 안에 끼워 넣을 때).
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final style = TextStyle(fontSize: fontSize, height: 1.25);
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: fontSize + 1, color: Colors.white),
          const SizedBox(width: 4),
        ],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style.copyWith(color: Colors.white),
          ),
        ),
      ],
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: solid ? AppDepth.brand(context) : AppDepth.brandSoft(context),
        borderRadius: BorderRadius.circular(99),
        border: solid
            ? null
            : Border.all(
                color: Colors.white.withValues(alpha: dark ? 0.08 : 0.9),
              ),
        boxShadow: solid ? AppDepth.glow(context, strength: 0.45) : null,
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: fontSize * 0.75,
          vertical: dense ? 1.5 : 3.5,
        ),
        // 밝은 면은 글자를 그라데이션으로, 진한 면은 흰 글자 그대로.
        child: solid ? content : GradientMask(child: content),
      ),
    );
  }
}

/// 배너 · 넘김의 지금 장 표시: 지금 장은 그라데이션 캡슐에 은은한 빛, 나머지는 옅은 라벤더 점.
/// 누르면 그 장으로 간다.
class GradientDots extends StatelessWidget {
  const GradientDots({
    super.key,
    required this.count,
    required this.page,
    this.onTap,
  });

  final int count;
  final int page;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap == null ? null : () => onTap!(i),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                width: i == page ? 22 : 7,
                height: 7,
                decoration: BoxDecoration(
                  gradient: i == page ? AppDepth.brand(context) : null,
                  color: i == page
                      ? null
                      : palette.brand.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(99),
                  boxShadow: i == page
                      ? AppDepth.glow(context, strength: 0.35)
                      : null,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
