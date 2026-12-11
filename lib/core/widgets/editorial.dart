import 'package:flutter/material.dart';

import '../icons.dart';
import '../layout/responsive.dart';
import '../theme.dart';
import 'glow.dart';
import 'pressable.dart';

/// 묶음 머리글: 옅은 번호("01") · 제목 · 남은 폭을 채우는 가는 선 · "더보기" 알약.
class SectionHead extends StatelessWidget {
  const SectionHead({
    super.key,
    this.index = 0,
    required this.title,
    this.onMore,
    this.trailing,
  });

  /// 묶음 순서 (1부터). 화면에는 보이지 않는다.
  final int index;
  final String title;
  final VoidCallback? onMore;

  /// 더보기 대신 놓는 위젯.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final gutter = textGutter(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Flexible(
            flex: 0,
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 20,
                letterSpacing: -0.5,
                height: 1.25,
                color: palette.ink,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Container(
              height: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    palette.ink.withValues(alpha: 0.14),
                    palette.ink.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 10), trailing!],
          if (onMore != null) ...[
            const SizedBox(width: 10),
            MoreCapsule(onTap: onMore!),
          ],
        ],
      ),
    );
  }
}

/// "더보기" 알약: 가는 테두리 안에 글자와 동그란 화살표. 올리면 화살표 동그라미가 조금 짙어진다.
class MoreCapsule extends StatelessWidget {
  const MoreCapsule({super.key, required this.onTap, this.label = '더보기'});

  final VoidCallback onTap;
  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Pressable(
      onTap: onTap,
      lift: 1,
      builder: (context, hovered) => AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(99),
          color: palette.surface,
          border: Border.all(
            color: palette.ink.withValues(alpha: hovered ? 0.2 : 0.10),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(fontSize: 12.5, color: palette.ink, height: 1.2),
            ),
            const SizedBox(width: 6),
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: palette.ink.withValues(alpha: hovered ? 0.12 : 0.06),
              ),
              child: Icon(AppIcons.arrowRight, size: 12, color: palette.ink),
            ),
          ],
        ),
      ),
    );
  }
}

/// 둥근 캡슐 검색칸: 평소에는 가는 회색 테두리, 입력 중에는 그라데이션 테두리와 아이콘.
/// 글자가 있으면 오른쪽에 지우기 동그라미가 나온다.
class SearchCapsule extends StatefulWidget {
  const SearchCapsule({
    super.key,
    required this.hint,
    required this.onChanged,
    this.initial = '',
  });

  final String hint;
  final String initial;
  final ValueChanged<String> onChanged;

  @override
  State<SearchCapsule> createState() => _SearchCapsuleState();
}

class _SearchCapsuleState extends State<SearchCapsule> {
  late final _controller = TextEditingController(text: widget.initial);
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final on = _focus.hasFocus;
    const none = InputBorder.none;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.all(1.5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(99),
        gradient: on ? AppDepth.brand(context) : null,
        color: on ? null : palette.ink.withValues(alpha: 0.10),
        boxShadow: on ? AppDepth.glow(context, strength: 0.35) : null,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(99),
        ),
        child: SizedBox(
          height: 50,
          child: Row(
            children: [
              const SizedBox(width: 18),
              on
                  ? const GradientIcon(AppIcons.magnifyingGlass, size: 18)
                  : Icon(
                      AppIcons.magnifyingGlass,
                      size: 18,
                      color: palette.ink.withValues(alpha: 0.5),
                    ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _controller,
                  focusNode: _focus,
                  onChanged: (v) {
                    setState(() {});
                    widget.onChanged(v);
                  },
                  textInputAction: TextInputAction.search,
                  style: TextStyle(fontSize: 15, color: palette.ink),
                  decoration: InputDecoration(
                    isCollapsed: true,
                    filled: false,
                    constraints: const BoxConstraints(),
                    contentPadding: EdgeInsets.zero,
                    border: none,
                    enabledBorder: none,
                    focusedBorder: none,
                    disabledBorder: none,
                    hintText: widget.hint,
                    hintStyle: TextStyle(
                      fontSize: 15,
                      color: palette.ink.withValues(alpha: 0.35),
                    ),
                  ),
                ),
              ),
              if (_controller.text.isNotEmpty)
                Pressable(
                  onTap: () {
                    _controller.clear();
                    setState(() {});
                    widget.onChanged('');
                  },
                  lift: 0,
                  semanticLabel: '지우기',
                  builder: (context, hovered) => Container(
                    width: 26,
                    height: 26,
                    margin: const EdgeInsets.only(left: 8),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: palette.ink.withValues(
                        alpha: hovered ? 0.14 : 0.07,
                      ),
                    ),
                    child: Icon(AppIcons.x, size: 14, color: palette.ink),
                  ),
                ),
              const SizedBox(width: 12),
            ],
          ),
        ),
      ),
    );
  }
}

/// 정렬 칩 줄: 고른 칩은 그라데이션 알약에 흰 글자, 나머지는 옅은 글자. 넘치면 좌우로 민다.
class SortChips extends StatelessWidget {
  const SortChips({
    super.key,
    required this.labels,
    required this.selected,
    required this.onSelect,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Pressable(
              onTap: () => onSelect(i),
              lift: 0,
              builder: (context, hovered) {
                final on = i == selected;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(99),
                    gradient: on ? AppDepth.brand(context) : null,
                    color: on
                        ? null
                        : palette.ink.withValues(alpha: hovered ? 0.08 : 0.04),
                    boxShadow: on
                        ? AppDepth.glow(context, strength: 0.4)
                        : null,
                  ),
                  child: Text(
                    labels[i],
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.2,
                      color: on
                          ? Colors.white
                          : palette.ink.withValues(alpha: 0.65),
                    ),
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

/// 목록 위의 도구 줄: 검색 캡슐과 그 아래 정렬 칩. 글 여백 안에 놓인다.
class ListToolbar extends StatelessWidget {
  const ListToolbar({super.key, required this.search, required this.sort});

  final Widget search;
  final Widget sort;

  @override
  Widget build(BuildContext context) => Gutter(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [search, const SizedBox(height: 14), sort],
    ),
  );
}
