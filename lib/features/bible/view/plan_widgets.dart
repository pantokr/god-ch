import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../core/format.dart';
import '../../../core/icons.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/affiliation_bubble.dart';
import '../../../core/widgets/pressable.dart';
import '../../../data/bible_books.dart';
import '../../../data/bible_reference.dart' show useBookAbbreviation;
import '../../../data/models/devotion_plan.dart';
import 'devotion_tone.dart';

/// 묵상 모임의 기간 표기: "12.01 ~ 02.27 · 90일", "12.01 ~ 02.22 · 12주", "기간 없음 · 20칸",
/// 구성 전이면 "구성 전".
String planPeriod(DevotionPlan p) => p.composing
    ? '구성 전'
    : switch (p.unit) {
        PlanUnit.day =>
          '${fmtDate(p.startDate)} ~ ${fmtDate(p.endDate)} · ${p.count}일',
        PlanUnit.week =>
          '${fmtDate(p.startDate)} ~ ${fmtDate(p.endDate)} · ${p.count}주',
        PlanUnit.book => '기간 없음 · ${p.count}칸',
      };

/// 오늘(또는 끝난 모임은 마지막 칸) 기준으로 [done]에서 이어서 채운 칸 수. 성경별은 0.
int planStreak(DevotionPlan p, Set<int> done, {DateTime? now}) {
  final at = p.itemAt(now ?? DateTime.now());
  if (at == null) return 0;
  var d = at.clamp(-1, p.count - 1);
  // 오늘 아직 안 썼으면 어제부터 센다.
  if (d >= 0 && !done.contains(d)) d--;
  var n = 0;
  while (d >= 0 && done.contains(d)) {
    n++;
    d--;
  }
  return n;
}

/// 가운데에 퍼센트가 있는 둥근 진척 표시.
class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.value,
    this.size = 96,
    this.stroke = 10,
    this.caption,
  });

  /// 0~1.
  final double value;
  final double size;
  final double stroke;

  /// 퍼센트 아래의 작은 글자 (예: "23/90일").
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: value.clamp(0, 1)),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => CircularProgressIndicator(
              value: v,
              strokeWidth: stroke,
              strokeCap: StrokeCap.round,
              backgroundColor: palette.devotion.withValues(alpha: 0.12),
              color: palette.devotion,
            ),
          ),
          // 글씨를 크게 해도 원 안(테두리 안쪽)에 들어가게 줄인다.
          Padding(
            padding: EdgeInsets.all(stroke + 4),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${(value * 100).round()}%',
                    style: TextStyle(
                      fontSize: size * 0.22,
                      fontWeight: FontWeight.w600,
                      color: palette.ink,
                    ),
                  ),
                  if (caption != null)
                    Text(
                      caption!,
                      style: TextStyle(
                        fontSize: size * 0.11,
                        color: palette.muted,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 가는 막대 진척 (0~1).
class ProgressBar extends StatelessWidget {
  const ProgressBar(this.value, {super.key, this.height = 8, this.color});

  final double value;
  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.palette.devotion;
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.clamp(0, 1)),
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => LinearProgressIndicator(
          value: v,
          minHeight: height,
          backgroundColor: c.withValues(alpha: 0.12),
          color: c,
        ),
      ),
    );
  }
}

/// 커리큘럼 진척 칸: 칸마다 하나. 채운 칸은 색이 차고, 오늘 칸은 테두리, 고른 칸은 진한 테두리다.
/// 칸이 많으면(60칸 넘게) 번호 없이 작은 칸으로 줄인다.
class DayGrid extends StatelessWidget {
  const DayGrid({
    super.key,
    required this.plan,
    required this.done,
    required this.selected,
    required this.onSelect,
  });

  final DevotionPlan plan;
  final Set<int> done;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final today = plan.current;
    final big = plan.count <= 60;
    final cell = big ? 34.0 : 16.0;
    return Wrap(
      spacing: big ? 6 : 4,
      runSpacing: big ? 6 : 4,
      children: [
        for (var d = 0; d < plan.count; d++)
          Tooltip(
            message: plan.scheduled
                ? '${plan.itemName(d)} · ${fmtDate(plan.dateOf(d))}\n${plan.labelOf(d)}'
                : '${plan.itemName(d)}\n${plan.labelOf(d)}',
            waitDuration: const Duration(milliseconds: 400),
            child: InkWell(
              onTap: () => onSelect(d),
              borderRadius: BorderRadius.circular(big ? 9 : 4),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: cell,
                height: cell,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: done.contains(d)
                      ? palette.devotion
                      : today != null && d < today
                      ? palette.border.withValues(alpha: 0.5)
                      : palette.surface,
                  borderRadius: BorderRadius.circular(big ? 9 : 4),
                  border: Border.all(
                    color: d == selected
                        ? palette.ink
                        : d == today
                        ? palette.devotion
                        : palette.border,
                    width: d == selected || d == today ? 2 : 1,
                  ),
                ),
                child: big
                    ? Text(
                        '${d + 1}',
                        style: TextStyle(
                          fontSize: 12,
                          color: done.contains(d)
                              ? palette.onBrand
                              : palette.muted,
                        ),
                      )
                    : null,
              ),
            ),
          ),
      ],
    );
  }
}

/// 책별 진척: 읽기표에 든 책마다 "창세기 12/50장"과 막대.
class BookProgressList extends StatelessWidget {
  const BookProgressList({super.key, required this.plan, required this.done});

  final DevotionPlan plan;
  final Set<int> done;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final total = plan.chaptersByBook;
    final read = plan.chaptersByBookOf(done.where((d) => d < plan.count));
    final name = TextStyle(color: palette.ink, fontSize: 14);
    final count = TextStyle(color: palette.muted, fontSize: 12.5);
    // 책 이름 · 장 수 칸은 가장 긴 글자에 맞춰 넓어진다 (말줄임 없이 다 보인다). 막대는 남는 폭.
    return Table(
      columnWidths: const {
        0: IntrinsicColumnWidth(),
        1: FlexColumnWidth(),
        2: IntrinsicColumnWidth(),
      },
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        for (final e in total.entries)
          TableRow(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 5, 12, 5),
                child: Text(
                  useBookAbbreviation
                      ? bibleBookAbbreviations[e.key]
                      : bibleBooks[e.key],
                  softWrap: false,
                  style: name,
                ),
              ),
              ProgressBar((read[e.key] ?? 0) / e.value),
              Padding(
                padding: const EdgeInsets.only(left: 10),
                child: Text(
                  '${read[e.key] ?? 0}/${e.value}장',
                  softWrap: false,
                  textAlign: TextAlign.right,
                  style: count,
                ),
              ),
            ],
          ),
      ],
    );
  }
}

/// 묵상 모임 목록의 카드: 포인트색 아이콘 · 공개 소속 말풍선 · 제목 · 기간 · 오늘 읽기 · 참여 인원, 참여 중이면 내 진척 막대.
/// 형태 이름(구성 전 · 성경별 등)은 싣지 않는다.
class PlanCard extends StatelessWidget {
  const PlanCard({
    super.key,
    required this.churchId,
    required this.plan,
    required this.affiliationNames,
    required this.viewerId,
    this.myDone = const {},
    this.width = 260,
  });

  final String churchId;
  final DevotionPlan plan;
  final Map<String, String> affiliationNames;
  final String viewerId;

  /// 내 진척 (참여 중이 아니면 비어 있다).
  final Set<int> myDone;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final p = plan;
    final joined = p.joinedBy(viewerId);
    final today = p.current;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final soft = palette.ink.withValues(alpha: 0.5);
    // 진행 중인 기간형 모임: 오늘의 칸이 있다.
    final live = !p.composing && today != null && today >= 0 && !p.pastLast;
    final done = myDone.where((d) => d < p.count).length;
    final ratio = DevotionProgress(uid: viewerId, done: myDone).ratio(p.count);
    // 모임마다 아주 조금 다른 모양: 포인트색에 섞는 기운.
    final accent = PlanLook.of(p.id).accent(palette.devotion);
    // 기간 줄: 기간형은 날짜, 아니면 소개(없으면 만든 사람). 형태 이름(구성 전 · 성경별 등)은 싣지 않는다.
    final sub = p.scheduled
        ? (p.composing
              ? '${fmtDate(p.startDate)} 시작'
              : '${fmtDate(p.startDate)} ~ ${fmtDate(p.endDate)}')
        : (p.description.trim().isNotEmpty
              ? p.description.trim().split('\n').first
              : p.creatorName);
    // 오늘 줄: 오늘의 칸(이름 · 범위), 날짜 없는 모임은 내가 다음에 쓸 칸. 해당이 없으면 빈 자리.
    final next = p.scheduled || p.composing
        ? null
        : List<int>.generate(
            p.count,
            (i) => i,
          ).where((i) => !myDone.contains(i)).firstOrNull;
    final (String lead, String line) = live
        ? (p.itemName(today), p.labelOf(today))
        : today != null && today < 0 && !p.composing
        ? ('D-${p.daysToStart}', p.labelOf(0))
        : p.pastLast
        ? ('', '다음 분량 없음')
        : next != null
        ? (p.itemName(next), p.labelOf(next))
        : ('', '');
    final showBar = joined && !p.composing;
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return SizedBox(
      width: width,
      child: Pressable(
        onTap: () => context.push(Routes.devotionPlan(churchId, p.id)),
        builder: (context, hovered) => AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: dark
                  ? palette.border
                  : palette.ink.withValues(alpha: hovered ? 0.08 : 0.05),
            ),
            boxShadow: dark
                ? null
                : [
                    BoxShadow(
                      color: accent.withValues(alpha: hovered ? 0.14 : 0.07),
                      blurRadius: hovered ? 26 : 18,
                      offset: Offset(0, hovered ? 10 : 6),
                    ),
                  ],
          ),
          // 모든 카드가 같은 자리 배치다: 아이콘 · 소속 / 제목 / 기간 / 오늘 / 진척 막대 / 인원 · 진척 수.
          // 내용이 없거나 짧아도 줄은 빠지지 않는다 (한 줄 고정, 없는 칸은 빈 자리).
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // 머리: 모임 포인트색 아이콘 · 공개 소속 (줄 높이 고정).
                SizedBox(
                  height: 34 * scale,
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: dark ? 0.22 : 0.12),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(AppIcons.bookOpen, size: 17, color: accent),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: AffiliationBubble(
                            p.affiliationNames(affiliationNames),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  p.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.3,
                    color: palette.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: soft),
                ),
                const SizedBox(height: 12),
                // 오늘 줄: 칸 이름(포인트색) · 범위. 비어도 한 줄 자리를 지킨다.
                SizedBox(
                  height: 20 * scale,
                  child: Row(
                    children: [
                      if (lead.isNotEmpty) ...[
                        Text(
                          lead,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: live ? accent : soft,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: Text(
                          line,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: live ? palette.ink : soft,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // 참여하지 않은 모임은 막대 자리를 비워 둔다.
                Opacity(
                  opacity: showBar ? 1 : 0,
                  child: _GlowBar(showBar ? ratio : 0, color: accent),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(AppIcons.users, size: 13, color: soft),
                    const SizedBox(width: 4),
                    Text(
                      '${p.participantIds.length}명',
                      maxLines: 1,
                      style: TextStyle(fontSize: 12, color: soft),
                    ),
                    const Spacer(),
                    Text(
                      showBar
                          ? '$done/${p.count}'
                          : joined
                          ? '참여 중'
                          : '',
                      maxLines: 1,
                      style: TextStyle(fontSize: 12, color: soft),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 묵상 모임 카드의 진척 막대: 옅은 무채색 홈 위로 잔잔한 단색이 차오른다.
class _GlowBar extends StatelessWidget {
  const _GlowBar(this.value, {this.color});

  final double value;

  /// 채움 색 (없으면 말씀묵상 포인트색).
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.clamp(0, 1)),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      // LayoutBuilder를 쓰지 않는다: 카드 줄이 IntrinsicHeight로 높이를 맞추는데,
      // LayoutBuilder는 고유 크기를 줄 수 없어 화면 그리기가 깨진다.
      builder: (context, v, _) => SizedBox(
        height: 10,
        child: Stack(
          alignment: Alignment.centerLeft,
          children: [
            Container(
              height: 6,
              decoration: BoxDecoration(
                color: palette.ink.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            if (v > 0)
              FractionallySizedBox(
                widthFactor: v,
                child: Container(
                  height: 6,
                  constraints: const BoxConstraints(minWidth: 6),
                  decoration: BoxDecoration(
                    color: color ?? palette.devotion,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 묵상 모임마다의 아주 작은 차이: 포인트색에 섞는 기운 하나.
/// 모임 문서 ID로 정해지므로 같은 모임은 어디서나 같은 모양이다.
class PlanLook {
  const PlanLook._(this.tint);

  /// 섞을 기운 (세이지 · 청록 · 올리브 · 슬레이트 · 흙빛 · 이끼). 채도가 낮은 색만 둔다.
  final Color tint;

  static const _tints = [
    Color(0xFF6E8A82),
    Color(0xFF5B8A8C),
    Color(0xFF85895E),
    Color(0xFF6C7C92),
    Color(0xFF94786A),
    Color(0xFF6F8C64),
  ];

  static PlanLook of(String id) {
    var h = 17;
    for (final c in id.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return PlanLook._(_tints[h % _tints.length]);
  }

  /// 기본 포인트색에 기운을 살짝(30%) 섞은 색.
  Color accent(Color base) => Color.lerp(base, tint, 0.3)!;
}
