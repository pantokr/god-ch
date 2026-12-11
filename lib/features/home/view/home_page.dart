import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_scope.dart';
import '../../../app/routes.dart';
import '../../../core/icons.dart';
import '../../../core/layout/page_frame.dart';
import '../../../core/layout/responsive.dart';
import '../../../core/mvvm/view_model_builder.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/refresh_scope.dart';
import '../../../data/models/affiliation.dart';
import '../../../data/models/church_content.dart';
import '../../../data/models/devotion_plan.dart';
import '../../../data/models/meeting.dart';
import '../../../data/models/member.dart';
import '../../../data/models/prayer.dart';
import '../../../data/models/prayer_settings.dart';
import '../../bible/view/bible_page.dart' show DevotionCard;
import '../../meetings/view/meeting_format.dart';
import '../../meetings/view/notice_strip.dart';
import '../../prayers/view/prayer_board_page.dart' show PrayerTile;
import '../view_model/home_view_model.dart';
import 'content_widgets.dart';

/// 홈 (하단 탭 첫 칸): 공지 배너, 인기 모임(가로로 넘기는 카드), 최신 중보기도, 최신 말씀묵상.
/// 묶음마다 제목 오른쪽의 "더보기"로 그 탭에 간다.
class HomePage extends StatelessWidget {
  const HomePage({super.key, required this.me});

  final Member me;

  @override
  Widget build(BuildContext context) {
    return RefreshScope(
      builder: (context, generation, refresh) =>
          ViewModelBuilder<HomeViewModel>(
            key: ValueKey('home/${me.churchId}/$generation'),
            create: (context) {
              final scope = AppScope.read(context);
              return HomeViewModel(
                meetings: scope.meetings,
                prayers: scope.prayers,
                contents: scope.contents,
                plans: scope.devotionPlans,
                me: me,
                affiliations: scope.affiliations.affiliations(me.churchId),
              );
            },
            builder: (context, vm) => SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 32),
              child: PageFrame(
                child: StreamBuilder<List<Affiliation>>(
                  stream: vm.affiliations,
                  builder: (context, affSnap) {
                    final names = {
                      for (final a in affSnap.data ?? const <Affiliation>[])
                        a.id: a.name,
                    };
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        NoticeStrip(me: me),
                        _Section(
                          title: '인기 모임',
                          icon: AppIcons.flame,
                          onMore: () => context.go(
                            Routes.section(me.churchId, ChurchSection.meetings),
                          ),
                          child: _HotMeetings(vm: vm),
                        ),
                        if (!me.isOperatorView)
                          _Section(
                            title: '최신 중보기도',
                            icon: AppIcons.handHeart,
                            onMore: () => context.go(
                              Routes.section(me.churchId, ChurchSection.prayer),
                            ),
                            child: _LatestPrayers(vm: vm, names: names),
                          ),
                        _Section(
                          title: '최신 말씀묵상',
                          icon: AppIcons.bookOpen,
                          onMore: () => context.go(
                            Routes.section(me.churchId, ChurchSection.bible),
                          ),
                          child: _LatestDevotions(vm: vm, names: names),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
    );
  }
}

/// 묶음 하나: 제목 줄(아이콘 · 제목 · 더보기)과 내용.
class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.icon,
    required this.onMore,
    required this.child,
  });

  final String title;
  final IconData icon;
  final VoidCallback onMore;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final gutter = textGutter(context);
    return Padding(
      padding: const EdgeInsets.only(top: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(gutter, 0, gutter - 8, 8),
            child: Row(
              children: [
                Icon(icon, size: 20, color: palette.accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                TextButton(
                  onPressed: onMore,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('더보기', style: TextStyle(color: palette.muted)),
                      Icon(AppIcons.caretRight, size: 16, color: palette.muted),
                    ],
                  ),
                ),
              ],
            ),
          ),
          child,
        ],
      ),
    );
  }
}

Widget _loading() => const Padding(
  padding: EdgeInsets.all(24),
  child: Center(child: AppLoader()),
);

Widget _empty(BuildContext context, String text) => Padding(
  padding: EdgeInsets.symmetric(horizontal: textGutter(context)),
  child: EmptyHint(text),
);

class _HotMeetings extends StatelessWidget {
  const _HotMeetings({required this.vm});

  final HomeViewModel vm;

  @override
  Widget build(BuildContext context) {
    final gutter = textGutter(context);
    return StreamBuilder<List<Meeting>>(
      stream: vm.hotMeetings,
      builder: (context, snap) {
        final list = snap.data;
        if (list == null) return _loading();
        if (list.isEmpty) return _empty(context, '진행 중인 모임 없음');
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: gutter),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, m) in list.indexed) ...[
                  if (i > 0) const SizedBox(width: 12),
                  _MeetingCard(meeting: m, me: vm.me, rank: i + 1),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// 인기 모임 카드: 썸네일(순위 알약) · 제목 · 일시 · 인원.
class _MeetingCard extends StatelessWidget {
  const _MeetingCard({
    required this.meeting,
    required this.me,
    required this.rank,
  });

  final Meeting meeting;
  final Member me;
  final int rank;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final m = meeting;
    final small = TextStyle(fontSize: 12.5, color: palette.muted);
    return SizedBox(
      width: 220,
      child: InkWell(
        onTap: () => context.push(Routes.meeting(me.churchId, m.id)),
        borderRadius: BorderRadius.circular(AppRadius.control),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.control),
              child: AspectRatio(
                aspectRatio: meetingThumbRatio,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    MeetingThumb(m),
                    Positioned(
                      left: 8,
                      top: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              AppIcons.flame,
                              size: 12,
                              color: palette.accent,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              '$rank',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.black87,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              m.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 15, color: palette.ink),
            ),
            const SizedBox(height: 4),
            Text(meetingWhenOf(m), maxLines: 1, style: small),
            const SizedBox(height: 2),
            Row(
              children: [
                Icon(AppIcons.users, size: 13, color: palette.muted),
                const SizedBox(width: 4),
                Text(
                  m.capacity > 0 ? '${m.joined}/${m.capacity}' : '${m.joined}',
                  style: small,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LatestPrayers extends StatelessWidget {
  const _LatestPrayers({required this.vm, required this.names});

  final HomeViewModel vm;
  final Map<String, String> names;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Prayer>>(
      stream: vm.latestPrayers,
      builder: (context, snap) {
        final list = snap.data;
        if (list == null) return _loading();
        if (list.isEmpty) return _empty(context, '중보기도 없음');
        return StreamBuilder<PrayerSettings>(
          stream: vm.prayerSettings,
          initialData: PrayerSettings.standard,
          builder: (context, set) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final p in list)
                PrayerTile(
                  prayer: p,
                  me: vm.me,
                  affiliationNames: names,
                  settings: set.data ?? PrayerSettings.standard,
                ),
            ],
          ),
        );
      },
    );
  }
}

class _LatestDevotions extends StatelessWidget {
  const _LatestDevotions({required this.vm, required this.names});

  final HomeViewModel vm;
  final Map<String, String> names;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<DevotionPlan>>(
      stream: vm.plans,
      builder: (context, plansSnap) {
        final plans = {
          for (final p in plansSnap.data ?? const <DevotionPlan>[]) p.id: p,
        };
        return StreamBuilder<List<ChurchContent>>(
          stream: vm.latestDevotions,
          builder: (context, snap) {
            final list = snap.data;
            if (list == null) return _loading();
            if (list.isEmpty) return _empty(context, '묵상 없음');
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final c in list)
                  DevotionCard(
                    content: c,
                    me: vm.me,
                    settings: vm.devotionSettings,
                    plan: plans[c.planId],
                    affiliationNames: names,
                  ),
              ],
            );
          },
        );
      },
    );
  }
}
