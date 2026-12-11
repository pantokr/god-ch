import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_scope.dart';
import '../../../app/routes.dart';
import '../../../core/format.dart';
import '../../../core/icons.dart';
import '../../../core/layout/confirm_dialog.dart';
import '../../../core/layout/sub_page.dart';
import '../../../core/mvvm/view_model_builder.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/role_chips.dart';
import '../../../core/widgets/thumbnail_avatar.dart';
import '../../../core/widgets/toast.dart';
import '../../../core/widgets/trash_icon.dart';
import '../../../data/models/affiliation.dart';
import '../../../data/models/church_content.dart';
import '../../../data/models/devotion_plan.dart';
import '../../../data/models/member.dart';
import '../../home/view/content_widgets.dart';
import '../../people/view/person_popup.dart';
import '../view_model/devotion_plan_view_model.dart';
import 'bible_page.dart' show DevotionCard;
import 'devotion_form.dart';
import 'devotion_plan_form.dart';
import 'plan_compose_page.dart';
import 'plan_widgets.dart';
import 'devotion_tone.dart';

/// 주소 `/churches/:cid/devotion-plan/:id`: 묵상 모임 상세.
/// 모임 정보와 참여, 내 진척(둥근 퍼센트 · 칸마다 하나 · 책별 막대), 고른 칸의 읽기와 묵상, 참여자 진척, 모임의 묵상 글.
/// 내용 구성 전에는 커리큘럼 없이 묵상 글만 올린다.
class DevotionPlanPage extends StatelessWidget {
  const DevotionPlanPage({super.key, required this.me, required this.id});

  final Member me;
  final String id;

  @override
  Widget build(BuildContext context) {
    final back = Routes.section(me.churchId, ChurchSection.bible);
    return ViewModelBuilder<DevotionPlanViewModel>(
      key: ValueKey('plan/$id'),
      create: (context) => DevotionPlanViewModel(
        AppScope.read(context).devotionPlans,
        AppScope.read(context).contents,
        me.churchId,
        id,
        me: me,
        affiliations: AppScope.read(context).affiliations
            .affiliations(me.churchId),
      ),
      builder: (context, vm) => StreamBuilder<DevotionPlan?>(
        stream: vm.plan,
        builder: (context, snap) {
          final p = snap.data;
          if (p == null || !p.visibleTo(me)) {
            return SubPage(
              title: '묵상 모임',
              fallbackLocation: back,
              child: snap.connectionState == ConnectionState.waiting
                  ? const Padding(
                      padding: EdgeInsets.all(48),
                      child: Center(child: AppLoader()),
                    )
                  : const EmptyHint('볼 수 없는 모임입니다'),
            );
          }
          return SubPage(
            title: p.title,
            fallbackLocation: back,
            actions: [
              if (vm.canManage(p)) ...[
                TextButton.icon(
                  icon: const Icon(AppIcons.pencilSimple, size: 18),
                  label: const Text('수정'),
                  onPressed: () =>
                      showDevotionPlanForm(context, me: me, initial: p),
                ),
                TextButton.icon(
                  icon: const Icon(AppIcons.listView, size: 18),
                  label: const Text('내용 구성'),
                  onPressed: () => _compose(context, vm, p),
                ),
                TextButton.icon(
                  style: TrashIcon.textStyle(context),
                  icon: const TrashIcon(),
                  label: const Text('삭제'),
                  onPressed: () => _delete(context, vm, p, back),
                ),
              ],
            ],
            child: _Body(
              vm: vm,
              plan: p,
              progress: vm.progress,
              myDone:
                  vm.progress.where((x) => x.uid == me.id).firstOrNull?.done ??
                  const <int>{},
            ),
          );
        },
      ),
    );
  }

  Future<void> _compose(
    BuildContext context,
    DevotionPlanViewModel vm,
    DevotionPlan p,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showPlanCompose(
      context,
      churchId: me.churchId,
      plan: p,
      locked: vm.locked,
    );
    if (ok == true) showToastOn(messenger, '저장되었습니다');
  }

  Future<void> _delete(
    BuildContext context,
    DevotionPlanViewModel vm,
    DevotionPlan p,
    String back,
  ) async {
    final router = GoRouter.of(context);
    final ok = await confirmChange(
      context,
      title: '모임 삭제',
      body: '"${p.title}"을(를) 삭제할까요?',
      confirmLabel: '삭제',
      danger: true,
    );
    if (!ok) return;
    if (await vm.deletePlan(p)) {
      router.canPop() ? router.pop() : router.go(back);
    }
  }
}

class _Body extends StatelessWidget {
  const _Body({
    required this.vm,
    required this.plan,
    required this.progress,
    required this.myDone,
  });

  final DevotionPlanViewModel vm;
  final DevotionPlan plan;
  final List<DevotionProgress> progress;
  final Set<int> myDone;

  Member get me => vm.me;

  @override
  Widget build(BuildContext context) {
    final p = plan;
    final selected = p.composing
        ? 0
        : vm.selected ?? (p.current ?? 0).clamp(0, p.count - 1);
    final joined = p.joinedBy(me.id);
    return StreamBuilder<List<Affiliation>>(
      stream: vm.affiliations,
      builder: (context, affs) {
        final names = {
          for (final a in affs.data ?? const <Affiliation>[]) a.id: a.name,
        };
        return StreamBuilder<List<ChurchContent>>(
          stream: vm.posts,
          builder: (context, postsSnap) {
            final posts = postsSnap.data ?? const <ChurchContent>[];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _InfoCard(vm: vm, plan: p, names: names),
                if (p.composing) ...[
                  const SizedBox(height: 12),
                  const _Card(
                    icon: AppIcons.calendarCheck,
                    label: '커리큘럼',
                    child: EmptyHint('구성 전'),
                  ),
                ] else ...[
                  if (joined || myDone.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _MyProgressCard(plan: p, done: myDone),
                  ],
                  const SizedBox(height: 12),
                  _Card(
                    icon: AppIcons.calendarCheck,
                    label: '커리큘럼',
                    child: DayGrid(
                      plan: p,
                      done: myDone,
                      selected: selected,
                      onSelect: vm.select,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _DayCard(
                    vm: vm,
                    plan: p,
                    day: selected,
                    joined: joined,
                    posts: [
                      for (final c in posts)
                        if (c.day == selected) c,
                    ],
                    mineDone: myDone.contains(selected),
                  ),
                  const SizedBox(height: 12),
                  _Card(
                    icon: AppIcons.bookOpen,
                    label: '책별 진척',
                    child: BookProgressList(plan: p, done: myDone),
                  ),
                ],
                const SizedBox(height: 12),
                _ParticipantsCard(plan: p, progress: progress, me: me),
                const SizedBox(height: 12),
                _Card(
                  icon: AppIcons.sparkles,
                  label: '묵상 ${posts.length}',
                  padded: false,
                  // 구성 전에는 칸 없이 쓴다.
                  trailing: joined && p.composing
                      ? TextButton.icon(
                          onPressed: vm.busy
                              ? null
                              : () => writeDevotion(context, vm, p, -1),
                          icon: const Icon(AppIcons.pencilSimple, size: 16),
                          label: const Text('묵상 쓰기'),
                        )
                      : null,
                  child: posts.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                          child: EmptyHint('묵상 없음'),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final c in posts.take(30))
                              DevotionCard(
                                content: c,
                                me: me,
                                settings: vm.settings,
                                plan: p,
                                gutter: 12,
                              ),
                          ],
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

/// 카드 한 장의 틀: 이름표 줄과 내용.
class _Card extends StatelessWidget {
  const _Card({
    required this.icon,
    required this.label,
    required this.child,
    this.trailing,
    this.padded = true,
  });

  final IconData icon;
  final String label;
  final Widget child;
  final Widget? trailing;
  final bool padded;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: EdgeInsets.fromLTRB(0, 18, 0, padded ? 18 : 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                children: [
                  Icon(icon, size: 18, color: palette.devotion),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      label,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  ?trailing,
                ],
              ),
            ),
            const SizedBox(height: 14),
            padded
                ? Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: child,
                  )
                : child,
          ],
        ),
      ),
    );
  }
}

/// 모임 정보: 공개 소속 · 기간 · 소개 · 참여 인원과 참여 버튼.
class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.vm, required this.plan, required this.names});

  final DevotionPlanViewModel vm;
  final DevotionPlan plan;
  final Map<String, String> names;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final p = plan;
    final joined = p.joinedBy(vm.me.id);
    final muted = TextStyle(color: palette.muted, fontSize: 13.5);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AffiliationChips(p.affiliationNames(names)),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(AppIcons.calendar, size: 15, color: palette.muted),
                const SizedBox(width: 6),
                Expanded(child: Text(planPeriod(p), style: muted)),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(AppIcons.listView, size: 15, color: palette.muted),
                const SizedBox(width: 6),
                Expanded(child: Text(p.typeLabel, style: muted)),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(AppIcons.users, size: 15, color: palette.muted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${p.participantIds.length}명 · ${p.creatorName}',
                    style: muted,
                  ),
                ),
              ],
            ),
            if (p.description.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(p.description, style: TextStyle(color: palette.ink)),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: joined
                  ? OutlinedButton(
                      onPressed: vm.busy ? null : () => _leave(context),
                      child: const Text('참여 취소'),
                    )
                  : FilledButton(
                      // 분량이 끝나도 칸이 더해질 수 있어 참여는 늘 열려 있다.
                      onPressed: vm.busy ? null : () => vm.setJoined(p, true),
                      child: const Text('참여'),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _leave(BuildContext context) async {
    final ok = await confirmChange(
      context,
      title: '참여 취소',
      body: '진척 기록은 남습니다.',
      confirmLabel: '참여 취소',
    );
    if (ok) await vm.setJoined(plan, false);
  }
}

/// 내 진척: 둥근 퍼센트와 숫자들 (채운 날 · 이어서 채운 날 · 밀린 날).
class _MyProgressCard extends StatelessWidget {
  const _MyProgressCard({required this.plan, required this.done});

  final DevotionPlan plan;
  final Set<int> done;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final p = plan;
    final filled = done.where((d) => d < p.count).length;
    final today = (p.current ?? -1).clamp(-1, p.count - 1);
    final behind = [
      for (var d = 0; d <= today; d++)
        if (!done.contains(d)) d,
    ].length;
    Widget stat(String value, String label, IconData icon) => Expanded(
      child: Column(
        children: [
          Icon(icon, size: 18, color: palette.devotion),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: palette.ink,
            ),
          ),
          Text(label, style: TextStyle(fontSize: 12, color: palette.muted)),
        ],
      ),
    );
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            ProgressRing(
              value: DevotionProgress(uid: '', done: done).ratio(p.count),
              caption: '$filled/${p.count}',
              size: 104,
            ),
            const SizedBox(width: 16),
            stat('$filled', '완료', AppIcons.checkCircle),
            if (p.scheduled) ...[
              stat('${planStreak(p, done)}', '연속', AppIcons.flame),
              stat('$behind', '밀림', AppIcons.calendarBlank),
            ] else
              stat('${p.count - filled}', '남음', AppIcons.calendarBlank),
          ],
        ),
      ),
    );
  }
}

/// 고른 날: 날짜 · 읽기 범위, 묵상 쓰기 버튼, 그날 올라온 묵상.
class _DayCard extends StatelessWidget {
  const _DayCard({
    required this.vm,
    required this.plan,
    required this.day,
    required this.joined,
    required this.posts,
    required this.mineDone,
  });

  final DevotionPlanViewModel vm;
  final DevotionPlan plan;
  final int day;
  final bool joined;
  final List<ChurchContent> posts;
  final bool mineDone;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final p = plan;
    final future = p.isFuture(day);
    return _Card(
      icon: AppIcons.bookOpen,
      label: !p.scheduled
          ? p.itemName(day)
          : p.unit == PlanUnit.week
          ? '${p.itemName(day)} · ${fmtDate(p.dateOf(day))} ~ ${fmtDate(p.lastDateOf(day))}'
          : '${p.itemName(day)} · ${fmtDate(p.dateOf(day))}',
      padded: false,
      trailing: mineDone
          ? Icon(AppIcons.checkCircleFill, size: 20, color: palette.devotion)
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Text(
              p.labelOf(day),
              style: TextStyle(fontSize: 18, color: palette.ink),
            ),
          ),
          if (joined) ...[
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: FilledButton.icon(
                onPressed: future || vm.busy
                    ? null
                    : () => writeDevotion(context, vm, p, day),
                icon: const Icon(AppIcons.pencilSimple, size: 16),
                label: Text(future ? '예정' : '묵상 쓰기'),
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (posts.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(18, 0, 18, 12),
              child: EmptyHint('묵상 없음'),
            )
          else
            for (final c in posts)
              DevotionCard(
                content: c,
                me: vm.me,
                settings: vm.settings,
                plan: p,
                gutter: 12,
              ),
        ],
      ),
    );
  }
}

/// [day]번째 칸(-1이면 칸 없이)의 묵상을 쓰고 올린다.
Future<void> writeDevotion(
  BuildContext context,
  DevotionPlanViewModel vm,
  DevotionPlan plan,
  int day,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final item = day < 0 ? null : plan.itemName(day);
  final result = await showDevotionForm(
    context,
    churchId: vm.churchId,
    heading: item == null
        ? plan.title
        : '${plan.title} · $item · ${plan.labelOf(day)}',
    initialVerse: day < 0 ? '' : plan.firstVerseOf(day),
  );
  if (result == null) return;
  final ok = await vm.post(
    day: day,
    title: result.title,
    body: result.body,
    meditation: result.meditation,
    extras: result.extras,
    authorHidden: result.authorHidden,
  );
  if (ok) {
    showToastOn(messenger, item == null ? '올렸습니다' : '$item 완료');
  } else if (vm.error != null) {
    showToastOn(messenger, vm.error!);
  }
}

/// 참여자 진척: 진척이 높은 순, 사진 · 이름 · 막대 · 퍼센트.
class _ParticipantsCard extends StatelessWidget {
  const _ParticipantsCard({
    required this.plan,
    required this.progress,
    required this.me,
  });

  final DevotionPlan plan;
  final List<DevotionProgress> progress;
  final Member me;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final byUid = {for (final x in progress) x.uid: x};
    // 참여자 + 그만두었어도 기록이 있는 사람.
    final rows = [
      for (final uid in {...plan.participantIds, ...byUid.keys})
        byUid[uid] ?? DevotionProgress(uid: uid),
    ]..sort((a, b) => b.ratio(plan.count).compareTo(a.ratio(plan.count)));
    return _Card(
      icon: AppIcons.users,
      label: '참여자 ${plan.participantIds.length}',
      child: rows.isEmpty
          ? Text('참여자 없음', style: TextStyle(color: palette.muted))
          : Column(
              children: [
                for (final (i, x) in rows.indexed)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 22,
                          child: Text(
                            '${i + 1}',
                            style: TextStyle(
                              color: i < 3 ? palette.devotion : palette.muted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        PersonTap(
                          churchId: me.churchId,
                          uid: x.uid,
                          name: x.name,
                          photoUrl: x.photoUrl,
                          child: ThumbnailAvatar(
                            name: x.name.isEmpty ? '?' : x.name,
                            url: x.photoUrl,
                            radius: 15,
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 72,
                          child: Text(
                            x.name.isEmpty ? '참여자' : x.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: plan.joinedBy(x.uid)
                                  ? palette.ink
                                  : palette.muted,
                            ),
                          ),
                        ),
                        Expanded(
                          child: plan.composing
                              ? const SizedBox.shrink()
                              : ProgressBar(x.ratio(plan.count)),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 40,
                          child: Text(
                            '${(x.ratio(plan.count) * 100).round()}%',
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              color: palette.muted,
                              fontSize: 12.5,
                            ),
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
