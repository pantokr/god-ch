import 'package:flutter/material.dart';

import '../icons.dart';
import '../theme.dart';
import 'glow.dart';

/// 소속 표시: 인디고 테두리의 각진 표 + 사람들 아이콘. 앱 어디서나 소속은 이 모양이다 (직급은 이름 앞 아이콘 [MemberMark]).
class AffiliationChip extends StatelessWidget {
  const AffiliationChip(this.name, {super.key, this.compact = false});

  final String name;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return DecoratedBox(
      // 스플래시 로고처럼 밝은 면에 그라데이션: 옅은 그라데이션 바탕 + 흰 테두리 + 그라데이션 글자.
      decoration: BoxDecoration(
        gradient: AppDepth.brandSoft(context),
        border: Border.all(color: palette.surface.withValues(alpha: 0.9)),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 6 : 9,
          vertical: compact ? 1.5 : 3.5,
        ),
        child: GradientMask(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 아주 좁은 자리(격자 카드의 이름 옆)에서도 넘치지 않게 아이콘도 줄어들 수 있다.
              Flexible(child: Icon(AppIcons.users, size: compact ? 11 : 13)),
              const SizedBox(width: 4),
              Flexible(
                flex: 6,
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: compact ? 11 : 12.5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 소속들을 소속 모양([AffiliationChip])으로 나란히 보인다. 하나씩 차례로 살짝 커지며 떠오른다.
/// [names]가 비어 있으면 "전체"(교회 전체 공개) 하나가 보인다.
class AffiliationChips extends StatelessWidget {
  const AffiliationChips(this.names, {super.key});

  final List<String> names;

  @override
  Widget build(BuildContext context) {
    final shown = names.isEmpty ? const ['전체'] : names;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (var i = 0; i < shown.length; i++)
          TweenAnimationBuilder<double>(
            key: ValueKey('${shown[i]}/$i'),
            tween: Tween(begin: 0, end: 1),
            duration: Duration(milliseconds: 260 + 80 * i),
            curve: Curves.easeOutBack,
            builder: (context, t, child) => Opacity(
              opacity: t.clamp(0.0, 1.0),
              child: Transform.scale(scale: 0.8 + 0.2 * t, child: child),
            ),
            child: AffiliationChip(shown[i]),
          ),
      ],
    );
  }
}

/// 소속을 고르는 칩 (여러 개 고를 수 있다): 고르면 인디고로 차오르며 체크가 나타난다.
class AffiliationChoiceChip extends StatelessWidget {
  const AffiliationChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: selected
                ? palette.brand.withValues(alpha: 0.14)
                : Colors.transparent,
            border: Border.all(
              color: selected ? palette.brand : palette.border,
              width: selected ? 1.6 : 1,
            ),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedSize(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                child: selected
                    ? Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Icon(
                          AppIcons.check,
                          size: 15,
                          color: palette.brand,
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected ? palette.brand : palette.ink,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
