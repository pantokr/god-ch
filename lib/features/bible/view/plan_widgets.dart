import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../core/format.dart';
import '../../../core/icons.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/affiliation_bubble.dart';
import '../../../data/bible_books.dart';
import '../../../data/bible_reference.dart' show useBookAbbreviation;
import '../../../data/models/devotion_plan.dart';

/// 묵상 모임의 기간 표기: "12.01 ~ 02.27 · 90일".
String planPeriod(DevotionPlan p) =>
    '${fmtDate(p.startDate)} ~ ${fmtDate(p.endDate)} · ${p.days}일';

/// 오늘(또는 끝난 모임은 마지막 날) 기준으로 [done]에서 이어서 채운 날 수.
int planStreak(DevotionPlan p, Set<int> done, {DateTime? now}) {
  var d = p.dayAt(now ?? DateTime.now()).clamp(-1, p.days - 1);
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
              backgroundColor: palette.brand.withValues(alpha: 0.12),
              color: palette.brand,
            ),
          ),
          Center(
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
    final c = color ?? context.palette.brand;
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

/// 읽기표 진척 칸: 날마다 한 칸. 채운 날은 색이 차고, 오늘은 테두리, 고른 날은 진한 테두리다.
/// 날이 많으면(60일 넘게) 번호 없이 작은 칸으로 줄인다.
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
    final today = plan.dayAt(DateTime.now());
    final big = plan.days <= 60;
    final cell = big ? 34.0 : 16.0;
    return Wrap(
      spacing: big ? 6 : 4,
      runSpacing: big ? 6 : 4,
      children: [
        for (var d = 0; d < plan.days; d++)
          Tooltip(
            message:
                '${d + 1}일차 · ${fmtDate(plan.dateOf(d))}\n${plan.labelOf(d)}',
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
                      ? palette.brand
                      : d < today
                      ? palette.border.withValues(alpha: 0.5)
                      : palette.surface,
                  borderRadius: BorderRadius.circular(big ? 9 : 4),
                  border: Border.all(
                    color: d == selected
                        ? palette.ink
                        : d == today
                        ? palette.accent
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
    final read = plan.chaptersByBookOf(done.where((d) => d < plan.days));
    return Column(
      children: [
        for (final e in total.entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                SizedBox(
                  width: 92,
                  child: Text(
                    useBookAbbreviation
                        ? bibleBookAbbreviations[e.key]
                        : bibleBooks[e.key],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: palette.ink, fontSize: 14),
                  ),
                ),
                Expanded(child: ProgressBar((read[e.key] ?? 0) / e.value)),
                const SizedBox(width: 10),
                SizedBox(
                  width: 64,
                  child: Text(
                    '${read[e.key] ?? 0}/${e.value}장',
                    textAlign: TextAlign.right,
                    style: TextStyle(color: palette.muted, fontSize: 12.5),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// 묵상 모임 목록의 카드: 제목 · 공개 소속 말풍선 · 기간 · 참여 인원, 참여 중이면 내 진척 막대와 오늘 읽기.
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
    final today = p.dayAt(DateTime.now());
    final status = !p.started
        ? 'D-${-today}'
        : p.ended
        ? '완료'
        : '${today + 1}일차';
    return SizedBox(
      width: width,
      child: Card(
        clipBehavior: Clip.antiAlias,
        margin: EdgeInsets.zero,
        child: InkWell(
          onTap: () => context.push(Routes.devotionPlan(churchId, p.id)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: AffiliationBubble(
                        p.affiliationNames(affiliationNames),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      status,
                      style: TextStyle(
                        fontSize: 12,
                        color: p.ended ? palette.muted : palette.accent,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  p.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: palette.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  planPeriod(p),
                  style: TextStyle(fontSize: 12.5, color: palette.muted),
                ),
                const SizedBox(height: 10),
                if (joined) ...[
                  Row(
                    children: [
                      Expanded(
                        child: ProgressBar(
                          DevotionProgress(
                            uid: viewerId,
                            done: myDone,
                          ).ratio(p.days),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${myDone.where((d) => d < p.days).length}/${p.days}',
                        style: TextStyle(fontSize: 12, color: palette.muted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
                Row(
                  children: [
                    Icon(AppIcons.users, size: 14, color: palette.muted),
                    const SizedBox(width: 4),
                    Text(
                      '${p.participantIds.length}명',
                      style: TextStyle(fontSize: 12.5, color: palette.muted),
                    ),
                    if (p.started && !p.ended) ...[
                      const SizedBox(width: 10),
                      Icon(AppIcons.bookOpen, size: 14, color: palette.muted),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          p.labelOf(today),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: palette.muted,
                          ),
                        ),
                      ),
                    ],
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
