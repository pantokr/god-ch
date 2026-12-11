import 'package:flutter/material.dart';

import '../layout/responsive.dart';
import '../theme.dart';
import 'glow.dart';
import 'pressable.dart';

/// 중보기도 · 말씀묵상 목록이 함께 쓰는 심플 카드: 둥근 흰 면 하나에 가는 테두리와 옅은 그림자.
/// 위 줄에 글쓴이(사진 · 이름과 그 옆의 NEW)와 오른쪽 위 모서리의 글의 소속,
/// 그 아래 머리글([kicker]) · 제목([title]), 맨 아래 줄에 왼쪽 작성 시각 · 오른쪽 숫자([stats]). 본문(내용)은 싣지 않는다.
/// 격자(반 너비)도 같은 배치이고, 숫자는 카드 맨 아래에 붙인다.
/// 누르면 살짝 작아지고, 마우스를 올리면 떠오르며 그림자가 짙어진다.
class CasualCard extends StatelessWidget {
  const CasualCard({
    super.key,
    required this.leading,
    required this.name,
    required this.title,
    required this.stats,
    required this.onTap,
    this.date = '',
    this.fresh = false,
    this.grid = false,
    this.fill,
    this.gutter,
    this.accent,
    this.tag,
    this.kicker,
  });

  /// 공개 소속 말풍선 등 작은 표시.
  final Widget? tag;

  /// 제목 위의 작은 머리글 (말씀묵상 책 이름).
  final Widget? kicker;

  /// 사진 · 아이콘을 지름에 맞춰 만든다.
  final Widget Function(double diameter) leading;

  /// 글쓴이 이름. 비어 있으면 보이지 않는다.
  final String name;

  /// 글의 제목 (중보기도 제목 · 말씀 구절). 줄 수와 글자 모양은 쓰는 쪽이 정한다.
  final Widget title;

  /// 올린 시각 글자 (`fmtPosted`). 비어 있으면 보이지 않는다.
  final String date;
  final Widget stats;
  final VoidCallback onTap;
  final bool fresh;
  final bool grid;

  /// 카드 면 색 (개인 설정의 카드 색). 없으면 면 색(흰색)이다.
  final Color? fill;

  /// 카드 좌우 바깥 여백. 없으면 글 여백(`textGutter`)이고, 격자에서는 0을 준다.
  final double? gutter;

  /// 그림자에 옅게 비치는 포인트 색. 없으면 앱의 주 포인트 색이다.
  final Color? accent;

  /// 카드 모서리.
  static const radius = 20.0;

  @override
  Widget build(BuildContext context) {
    final side = gutter ?? textGutter(context);
    final palette = context.palette;
    final point = accent ?? palette.brand;
    return Padding(
      padding: EdgeInsets.fromLTRB(side, 0, side, grid ? 0 : 12),
      child: Pressable(
        onTap: onTap,
        builder: (context, hovered) => CardSurface(
          fill: fill ?? palette.surface,
          tint: point,
          hovered: hovered,
          radius: grid ? 18 : radius,
          child: _content(context),
        ),
      ),
    );
  }

  Widget _content(BuildContext context) {
    final palette = context.palette;
    // 격자(반 너비)에서는 날짜 자리를 넉넉히 두도록 점만 보인다.
    final newMark = fresh ? _NewMark(compact: grid) : null;
    final nameText = name.isEmpty
        ? null
        : Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.ink,
              fontSize: grid ? 13.5 : 14.5,
              height: 1.3,
            ),
          );
    final dateText = date.isEmpty
        ? null
        : Text(
            date,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.ink.withValues(alpha: 0.45),
              fontSize: 12,
              height: 1.3,
            ),
          );
    // 이름 줄 · 날짜 줄은 높이를 고정하고, 아바타 지름을 두 줄 높이의 합과 같게 한다
    // (아바타 위아래 끝이 이름 줄 위 · 날짜 줄 아래와 맞는다). 글씨 배율에 따라 함께 커진다.
    // 소속 말풍선은 이름 옆이 아니라 카드의 오른쪽 위 모서리에 둔다.
    // 위 줄: 아바타 · 이름(바로 옆에 NEW) · 오른쪽 위 모서리의 소속 말풍선. 아바타와 이름은 가운데를 맞춘다.
    // 작성 시각은 이름 아래가 아니라 맨 아래 줄 왼쪽(오른쪽의 숫자와 같은 줄)에 둔다.
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final d = (grid ? 28.0 : 32.0) * scale;
    final avatar = SizedBox(
      width: d,
      height: d,
      child: ClipOval(child: leading(d)),
    );
    final nameRow = Row(
      children: [
        if (nameText != null) Flexible(child: nameText),
        if (nameText != null && newMark != null) const SizedBox(width: 6),
        ?newMark,
      ],
    );
    final header = SizedBox(
      height: d,
      child: Row(
        children: [
          avatar,
          SizedBox(width: grid ? 8 : 10),
          Expanded(child: nameRow),
          if (tag != null) ...[
            SizedBox(width: grid ? 6 : 10),
            // 이름이 밀리지 않게 말풍선 폭에 한도를 둔다 (넘치면 말풍선 안에서 말줄임).
            // 좁으면 이름과 남는 폭을 나눠 가진다.
            // 남는 폭 안에서 오른쪽 끝에 붙인다 (Align이 없으면 말풍선 뒤가 비어 가운데쯤 뜬다).
            Flexible(
              child: Align(
                alignment: Alignment.centerRight,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: grid ? 96 : 160),
                  child: tag!,
                ),
              ),
            ),
          ],
        ],
      ),
    );
    return Padding(
      padding: grid
          ? const EdgeInsets.fromLTRB(14, 14, 14, 12)
          : const EdgeInsets.fromLTRB(18, 16, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          SizedBox(height: grid ? 12 : 14),
          if (kicker != null) ...[kicker!, const SizedBox(height: 4)],
          title,
          // 격자는 같은 줄의 카드 높이가 같아서 숫자를 맨 아래로 민다.
          if (grid) const Spacer(),
          SizedBox(height: grid ? 10 : 12),
          // 맨 아래 줄: 왼쪽 작성 시각, 오른쪽 숫자.
          Row(
            children: [
              if (dateText != null)
                Expanded(child: dateText)
              else
                const Spacer(),
              const SizedBox(width: 8),
              // 좁으면 숫자가 줄어든다 (숫자에 폭을 더 준다).
              Flexible(
                flex: 2,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FittedBox(fit: BoxFit.scaleDown, child: stats),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 이름과 그 바로 옆의 소속 말풍선: 중보기도 · 말씀묵상 카드와 글 상세의 작성자 줄이 같은 모양으로 쓴다.
/// 폭이 모자라면 이름과 말풍선이 반씩 나눠 말줄임한다.
class NameWithTag extends StatelessWidget {
  const NameWithTag({super.key, this.name, this.tag});

  /// 이름 글자 (말줄임이 되는 한 줄 위젯).
  final Widget? name;

  /// 소속 말풍선.
  final Widget? tag;

  /// 카드의 이름 줄 높이 (글씨 배율 1 기준): 말풍선이 있어도 없어도 같다.
  static const rowHeight = 26.0;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (name != null) Flexible(child: name!),
      if (name != null && tag != null) const SizedBox(width: 6),
      if (tag != null) Flexible(child: tag!),
    ],
  );
}

/// 카드 면: 둥근 모서리, 가는 무채색 테두리, 옅은 그림자 (다크 모드는 그림자 없이 테두리만).
/// 마우스를 올리면 그림자가 조금 짙어진다.
class CardSurface extends StatelessWidget {
  const CardSurface({
    super.key,
    required this.fill,
    required this.child,
    this.tint,
    this.hovered = false,
    this.radius = 20,
  });

  /// 면 색.
  final Color fill;

  /// 그림자에 옅게 비치는 색. 없으면 무채색 그림자.
  final Color? tint;
  final bool hovered;
  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final shadow = tint ?? Colors.black;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: dark
              ? palette.border
              : palette.ink.withValues(alpha: hovered ? 0.08 : 0.05),
        ),
        boxShadow: dark
            ? null
            : [
                BoxShadow(
                  color: shadow.withValues(alpha: hovered ? 0.10 : 0.045),
                  blurRadius: hovered ? 26 : 18,
                  offset: Offset(0, hovered ? 8 : 4),
                ),
              ],
      ),
      child: child,
    );
  }
}

/// 안 읽은 새 글 표시: 빛나는 그라데이션 점과 "NEW".
class _NewMark extends StatelessWidget {
  const _NewMark({this.compact = false});

  /// 점만 보인다 (좁은 격자 카드).
  final bool compact;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Semantics(
        label: compact ? 'NEW' : null,
        child: Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: AppDepth.brand(context),
            boxShadow: AppDepth.glow(context, strength: 0.6),
          ),
        ),
      ),
      if (!compact) const SizedBox(width: 5),
      if (!compact)
        const GradientText(
          'NEW',
          style: TextStyle(
            fontSize: 10.5,
            letterSpacing: 1.1,
            height: 1.2,
            fontWeight: FontWeight.w500,
          ),
        ),
    ],
  );
}

/// 카드 안의 작은 꼬리표 (말씀 "외 2" · 모임 이름 등): 가는 테두리 알약.
class CardTag extends StatelessWidget {
  const CardTag(this.label, {super.key, this.color});

  final String label;

  /// 없으면 앱의 그라데이션 꼬리표.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color;
    if (c == null) return GradientPill(label, fontSize: 11.5, dense: true);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: c.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 11.5, color: c, height: 1.2),
      ),
    );
  }
}
