import 'package:flutter/material.dart';

import '../icons.dart';
import '../layout/responsive.dart';
import '../theme.dart';
import 'glow.dart';

/// 중보기도 · 말씀묵상 목록이 함께 쓰는 캐주얼 카드. 내용(본문)은 싣지 않고 누가 · 무엇 · 얼마나만 보인다.
/// 모양은 "말씀 카드" 한 가지다: 흰 면에 넉넉히 둥근 모서리, 포인트 색을 옅게 두른 가는 테두리와
/// 부드러운 그림자, 오른쪽 위에 포인트 색이 옅게 번진다.
/// - 리스트: 위 줄에 사진 · 이름 · 날짜 (신규면 NEW 알약, 오른쪽 끝에 이동 화살표),
///   아래에 [title]을 카드 너비 그대로 크게, 맨 아래 오른쪽에 [stats].
/// - 격자: 반 너비 카드라서 같은 순서로 쌓고, [stats]는 카드 맨 아래에 붙는다.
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
  });

  /// 이름 줄 오른쪽(격자에서는 이름 · 날짜 아래)에 붙는 작은 표시 (공개 소속 말풍선 등).
  final Widget? tag;

  /// 사진 · 아이콘을 지름에 맞춰 만든다.
  final Widget Function(double diameter) leading;

  /// 글쓴이 이름. 사진 옆 위 줄에 놓인다. 비어 있으면 보이지 않는다.
  final String name;

  /// 글의 제목 (중보기도 제목 · 말씀 구절). 줄 수와 글자 모양은 쓰는 쪽이 정한다.
  final Widget title;

  /// 올린 시각 글자 (`fmtPosted`). 비어 있으면 보이지 않는다.
  final String date;
  final Widget stats;
  final VoidCallback onTap;
  final bool fresh;
  final bool grid;

  /// 카드 바탕색 (개인 설정의 카드 색). 없으면 면 색(흰색)이다.
  final Color? fill;

  /// 카드 좌우 바깥 여백. 없으면 글 여백(`textGutter`)이고, 격자에서는 0을 준다.
  final double? gutter;

  /// 테두리 · 번짐에 쓰는 포인트 색. 없으면 앱의 주 포인트 색이다.
  final Color? accent;

  /// 사진 지름.
  double get _avatar => grid ? 40 : 44;

  /// 카드 모서리.
  static const radius = 20.0;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final tile = fill ?? palette.surface;
    final point = accent ?? palette.brand;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(color: point.withValues(alpha: dark ? 0.26 : 0.16)),
    );
    final side = gutter ?? textGutter(context);

    final avatar = SizedBox(
      width: _avatar,
      height: _avatar,
      child: ClipOval(child: leading(_avatar)),
    );

    final newPill = fresh ? const _NewPill() : null;

    final nameText = name.isEmpty
        ? null
        : Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: palette.ink, fontSize: grid ? 14 : 15),
          );
    final dateText = date.isEmpty
        ? null
        : Text(
            date,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.muted.withValues(alpha: 0.6),
              fontSize: 12.5,
            ),
          );

    // 사진 옆: 이름(위) · 날짜(아래). 이름이 없으면 날짜만.
    final byline = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        ?nameText,
        if (nameText != null && dateText != null) const SizedBox(height: 2),
        ?dateText,
        // 반 너비 카드는 이름 줄이 좁아서 NEW 알약이 이름 · 날짜 아래로 내려온다.
        if (grid && newPill != null) ...[const SizedBox(height: 4), newPill],
        if (grid && tag != null) ...[const SizedBox(height: 6), tag!],
      ],
    );

    final header = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        avatar,
        SizedBox(width: grid ? 10 : 12),
        Expanded(child: byline),
        if (!grid && tag != null) ...[
          const SizedBox(width: 8),
          Flexible(child: tag!),
        ],
        if (!grid && newPill != null) ...[const SizedBox(width: 8), newPill],
        if (!grid) ...[
          const SizedBox(width: 4),
          Icon(
            AppIcons.caretRight,
            size: 20,
            color: palette.muted.withValues(alpha: 0.4),
          ),
        ],
      ],
    );

    final statsRow = Align(
      alignment: Alignment.centerRight,
      child: FittedBox(fit: BoxFit.scaleDown, child: stats),
    );

    final Widget body = Padding(
      padding: grid
          ? const EdgeInsets.fromLTRB(16, 16, 16, 14)
          : const EdgeInsets.fromLTRB(18, 16, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          SizedBox(height: grid ? 12 : 14),
          title,
          // 격자는 같은 줄의 카드 높이가 같아서 숫자를 맨 아래로 민다.
          if (grid) const Spacer(),
          const SizedBox(height: 12),
          statsRow,
        ],
      ),
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(side, 0, side, 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          boxShadow: AppShadow.soft(context),
        ),
        child: Material(
          color: tile,
          shape: shape,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Stack(
              children: [
                // 오른쪽 위의 옅은 포인트 색 번짐.
                Positioned(
                  right: -48,
                  top: -56,
                  child: IgnorePointer(
                    child: Container(
                      width: 170,
                      height: 170,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            point.withValues(alpha: dark ? 0.20 : 0.12),
                            point.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                body,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 안 읽은 새 글 표시.
class _NewPill extends StatelessWidget {
  const _NewPill();

  @override
  // 스플래시 로고와 같은 그라데이션 면에 흰 글자.
  Widget build(BuildContext context) =>
      const GradientPill('NEW', fontSize: 10.5, solid: true, dense: true);
}

/// 카드 안의 작은 알약 라벨 (말씀 "외 2" 등): 포인트 색을 옅게 깐 바탕에 같은 색 글자.
class CardTag extends StatelessWidget {
  const CardTag(this.label, {super.key, this.color});

  final String label;

  /// 없으면 앱의 주 포인트 색.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    // 색을 따로 주지 않으면 앱의 그라데이션 꼬리표.
    final c = color;
    if (c == null) return GradientPill(label, fontSize: 11.5, dense: true);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11.5, color: c, height: 1.2),
      ),
    );
  }
}
