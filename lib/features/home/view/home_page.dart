import 'dart:math' as math;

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
import '../../../core/format.dart';
import '../../../core/widgets/casual_card.dart' show CardSurface;
import '../../../core/widgets/editorial.dart';
import '../../../core/widgets/refresh_scope.dart';
import '../../../core/widgets/pressable.dart';
import '../../../data/models/affiliation.dart';
import '../../../data/models/app_notification.dart';
import '../../../data/models/devotion_plan.dart';
import '../../../data/models/meeting.dart';
import '../../../data/models/member.dart';
import '../../../data/models/notice.dart';
import '../../../data/models/prayer.dart';
import '../../../data/models/prayer_settings.dart';
import '../../bible/view/devotion_tone.dart';
import '../../meetings/view/meetings_page.dart' show MeetingCoverCard;
import '../../meetings/view/notice_strip.dart';
import '../../prayers/view/prayer_board_page.dart' show PrayerTile;
import '../view_model/home_view_model.dart';

/// 홈 (하단 탭 첫 칸): 맨 위 공지 히어로, 그 위로 올라오는 면에 날짜 머리 · 오늘의 묵상 · 인기 모임 · 최신 중보기도 · 최신 말씀묵상.
/// 묶음마다 번호 머리글 오른쪽의 "더보기"로 그 탭에 간다. 묶음 안의 카드는 가로로 넘긴다.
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
                plans: scope.devotionPlans,
                notifications: scope.notifications,
                me: me,
                affiliations: scope.affiliations.affiliations(me.churchId),
              );
            },
            builder: (context, vm) => NoticeFeed(
              me: me,
              builder: (context, notices) => _RisingHome(
                notices: notices,
                churchId: me.churchId,
                content: StreamBuilder<List<Affiliation>>(
                  stream: vm.affiliations,
                  builder: (context, affSnap) {
                    final names = {
                      for (final a in affSnap.data ?? const <Affiliation>[])
                        a.id: a.name,
                    };
                    var index = 0;
                    // 중요한 순서: 내게 온 소식(확인하지 않은 댓글, 최대 3개) → 내 할 일(오늘의 묵상) → 함께 기도할 것 → 참여할 일정.
                    // 묶음마다 하나씩만 보이고, 더 보려면 그 탭으로 간다.
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // 맨 위: 내 글에 달린 확인하지 않은 댓글 (있을 때만, 최대 3개).
                        if (!me.isOperatorView) _UnreadComments(vm: vm),
                        _Hero(me: me),
                        _TodayDevotion(vm: vm),
                        if (!me.isOperatorView) ...[
                          const SizedBox(height: 20),
                          SectionHead(
                            index: ++index,
                            title: '기도해 주세요',
                            onMore: () => context.go(
                              Routes.section(me.churchId, ChurchSection.prayer),
                            ),
                          ),
                          _NewPrayer(vm: vm, names: names),
                        ],
                        const SizedBox(height: 28),
                        SectionHead(
                          index: ++index,
                          title: '뜨는 일정',
                          onMore: () => context.go(
                            Routes.section(me.churchId, ChurchSection.meetings),
                          ),
                        ),
                        _HomeMeetings(vm: vm),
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

/// 홈 스크롤: 맨 위에 공지 히어로([NoticeHero])가 깔리고, 나머지 내용은 둥근 위 모서리의 면에 담겨
/// 히어로 아래쪽을 덮은 채 시작한다. 내리면 면이 히어로 위로 올라오고, 히어로는 절반 속도로 밀리며 어두워진다
/// (당겨 내리면 히어로가 늘어난다). 처음 열 때 면이 아래에서 떠오른다.
/// 공지가 없으면 히어로 없이 내용만, 공지를 받기 전에는 히어로 자리를 옅은 면으로 잡아 둔다.
class _RisingHome extends StatefulWidget {
  const _RisingHome({
    required this.notices,
    required this.churchId,
    required this.content,
  });

  final List<Notice>? notices;
  final String churchId;
  final Widget content;

  @override
  State<_RisingHome> createState() => _RisingHomeState();
}

class _RisingHomeState extends State<_RisingHome> {
  /// 면이 히어로 아래쪽을 덮는 높이.
  static const _overlap = 28.0;

  final _scroll = ScrollController();

  // 히어로가 생기거나 없어져 틀이 바뀌어도 내용이 다시 만들어지지 않게 (스트림 재구독 · 깜빡임 방지).
  final _contentKey = GlobalKey();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final notices = widget.notices;
    final hasHero = notices == null || notices.isNotEmpty;
    final narrow = MediaQuery.sizeOf(context).width < kNarrow;
    final content = KeyedSubtree(key: _contentKey, child: widget.content);
    return SingleChildScrollView(
      controller: _scroll,
      padding: const EdgeInsets.only(bottom: 32),
      child: PageFrame(
        verticalPadding: hasHero && narrow ? 0 : 20,
        child: !hasHero
            ? _Rise(child: content)
            : LayoutBuilder(
                builder: (context, box) {
                  final h = NoticeHero.heightFor(context, box.maxWidth);
                  final hero = notices == null
                      ? ColoredBox(
                          color: context.palette.ink.withValues(alpha: 0.05),
                        )
                      : NoticeHero(
                          notices: notices,
                          churchId: widget.churchId,
                          overlap: _overlap,
                          radius: narrow ? 0 : 24,
                        );
                  return Stack(
                    children: [
                      AnimatedBuilder(
                        animation: _scroll,
                        builder: (context, child) {
                          final off = _scroll.hasClients ? _scroll.offset : 0.0;
                          if (off < 0) {
                            // 당겨 내리면 화면 위에 붙은 채 아래로 늘어난다.
                            return Transform.translate(
                              offset: Offset(0, off),
                              child: Transform.scale(
                                scale: 1 - off / h,
                                alignment: Alignment.topCenter,
                                child: child,
                              ),
                            );
                          }
                          final t = (off / h).clamp(0.0, 1.0);
                          return Transform.translate(
                            offset: Offset(0, off * 0.5),
                            child: Stack(
                              children: [
                                child!,
                                Positioned.fill(
                                  child: IgnorePointer(
                                    child: ColoredBox(
                                      color: Colors.black.withValues(
                                        alpha: 0.45 * t,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                        child: SizedBox(
                          height: h,
                          width: double.infinity,
                          child: hero,
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.only(top: h - _overlap),
                        child: _Rise(child: _Sheet(child: content)),
                      ),
                    ],
                  );
                },
              ),
      ),
    );
  }
}

/// 히어로 위로 올라오는 면: 둥근 위 모서리, 위로 번지는 옅은 그림자, 가운데 손잡이.
class _Sheet extends StatelessWidget {
  const _Sheet({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.4 : 0.1),
            blurRadius: 24,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: context.palette.ink.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            child,
          ],
        ),
      ),
    );
  }
}

/// 처음 열 때 아래에서 떠오르며 나타난다.
class _Rise extends StatelessWidget {
  const _Rise({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 1, end: 0),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (context, v, child) => Transform.translate(
        offset: Offset(0, 80 * v),
        child: Opacity(opacity: 1 - v, child: child),
      ),
      child: child,
    );
  }
}

/// 홈 머리: 오늘 날짜(작게)와 내 이름(크게).
class _Hero extends StatelessWidget {
  const _Hero({required this.me});

  final Member me;

  static const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final now = DateTime.now();
    final gutter = textGutter(context);
    final date = '${now.month}월 ${now.day}일 ${_weekdays[now.weekday - 1]}요일';
    return Padding(
      padding: EdgeInsets.fromLTRB(gutter, 8, gutter, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            date,
            style: TextStyle(
              fontSize: 13,
              letterSpacing: 0.6,
              color: palette.ink.withValues(alpha: 0.5),
            ),
          ),
          const SizedBox(height: 6),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: me.name.isEmpty ? '오늘' : me.name,
                  style: TextStyle(color: palette.ink),
                ),
                if (me.name.isNotEmpty)
                  TextSpan(
                    text: ' 님',
                    style: TextStyle(
                      color: palette.ink.withValues(alpha: 0.35),
                    ),
                  ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 30,
              height: 1.2,
              letterSpacing: -1,
            ),
          ),
        ],
      ),
    );
  }
}

/// 오늘의 묵상: 내가 참여한 진행 중인 모임 하나의 카드 (오늘 읽을 범위 · 내 할 일 · 진척 고리).
/// 여럿이면 첫 모임을 보이고 "외 N개"로 말씀묵상 탭에 간다. 없으면 아무것도 그리지 않는다.
class _TodayDevotion extends StatelessWidget {
  const _TodayDevotion({required this.vm});

  final HomeViewModel vm;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<DevotionPlan>>(
      stream: vm.plans,
      builder: (context, snap) {
        final plans = HomeViewModel.todayPlans(snap.data ?? const [], vm.me.id);
        if (plans.isEmpty) return const SizedBox.shrink();
        final p = plans.first;
        return Gutter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: StreamBuilder<Set<int>>(
              stream: vm.myDone(p.id),
              builder: (context, done) => _TodayCard(
                plan: p,
                done: done.data ?? const {},
                churchId: vm.me.churchId,
                others: plans.length - 1,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _TodayCard extends StatelessWidget {
  const _TodayCard({
    required this.plan,
    required this.done,
    required this.churchId,
    this.others = 0,
  });

  final DevotionPlan plan;
  final Set<int> done;
  final String churchId;

  /// 함께 진행 중인 다른 모임 수.
  final int others;

  @override
  Widget build(BuildContext context) {
    final p = plan;
    final today = p.current!;
    final wrote = done.contains(today);
    final filled = done.where((d) => d < p.count).length;
    // 내 할 일: 오늘까지 써야 하는데 아직 안 쓴 칸 (오늘 칸 포함).
    final owed = HomeViewModel.owed(p, done);
    const white = Colors.white;
    return Pressable(
      onTap: () => context.push(Routes.devotionPlan(churchId, p.id)),
      builder: (context, hovered) => AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        // 말씀묵상 화면과 같은 세이지 단색 (그라데이션 · 빛 번짐 없이 옅은 그림자만).
        decoration: BoxDecoration(
          color: context.palette.devotion,
          borderRadius: BorderRadius.circular(26),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: hovered ? 0.12 : 0.07),
              blurRadius: hovered ? 22 : 14,
              offset: Offset(0, hovered ? 8 : 5),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: Stack(
            children: [
              Positioned.fill(child: CustomPaint(painter: _AuroraPainter())),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 20, 20, 20),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '오늘의 묵상 · ${p.itemName(today)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              letterSpacing: 0.4,
                              color: white.withValues(alpha: 0.8),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            p.labelOf(today),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 22,
                              height: 1.25,
                              letterSpacing: -0.6,
                              color: white,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            others > 0 ? '${p.title} 외 $others개' : p.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color: white.withValues(alpha: 0.85),
                            ),
                          ),
                          const SizedBox(height: 14),
                          // 내 할 일: 밀린 칸까지 합친 남은 칸 수 (다 채웠으면 완료 표시).
                          Row(
                            children: [
                              Icon(
                                owed > 0 ? AppIcons.flame : AppIcons.check,
                                size: 14,
                                color: white,
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  owed > 0 ? '할 일 $owed칸' : '할 일 없음',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    height: 1.2,
                                    color: white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
                            decoration: BoxDecoration(
                              color: white.withValues(
                                alpha: hovered ? 0.28 : 0.2,
                              ),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  wrote ? '오늘 완료' : '묵상 쓰기',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    height: 1.2,
                                    color: white,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  wrote ? AppIcons.check : AppIcons.arrowRight,
                                  size: 14,
                                  color: white,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    _Ring(
                      value: p.count == 0 ? 0 : filled / p.count,
                      caption: '$filled/${p.count}',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 단색 카드 위의 아주 흐릿한 흰 빛 덩어리들.
class _AuroraPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    void blob(Offset c, double r, double a) => canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = Colors.white.withValues(alpha: a)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.6),
    );
    blob(Offset(size.width * 0.92, size.height * 0.05), 70, 0.12);
    blob(Offset(size.width * 0.15, size.height * 1.05), 60, 0.07);
  }

  @override
  bool shouldRepaint(_AuroraPainter old) => false;
}

/// 흰 진척 고리: 옅은 흰 홈 위로 흰 호가 차오르고, 가운데에 퍼센트와 칸 수.
class _Ring extends StatelessWidget {
  const _Ring({required this.value, required this.caption});

  final double value;
  final String caption;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.clamp(0, 1)),
      duration: const Duration(milliseconds: 800),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => SizedBox(
        width: 78,
        height: 78,
        child: CustomPaint(
          painter: _RingPainter(v),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${(v * 100).round()}%',
                  style: const TextStyle(
                    fontSize: 17,
                    height: 1.1,
                    color: Colors.white,
                  ),
                ),
                Text(
                  caption,
                  style: TextStyle(
                    fontSize: 10.5,
                    height: 1.3,
                    color: Colors.white.withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.value);

  final double value;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 6.0;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    if (value > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * value,
        false,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = stroke,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value;
}

Widget _loading() => const Padding(
  padding: EdgeInsets.all(24),
  child: Center(child: AppLoader()),
);

Widget _empty(BuildContext context, String text, IconData icon) => Padding(
  padding: EdgeInsets.symmetric(horizontal: textGutter(context)),
  child: SoftEmpty(text, icon: icon),
);

/// 홈 맨 위: 내 중보기도 · 말씀묵상 글에 달린 확인하지 않은 댓글 (최신순, 최대 3개).
/// 하나도 없으면 아무것도 그리지 않는다.
class _UnreadComments extends StatelessWidget {
  const _UnreadComments({required this.vm});

  final HomeViewModel vm;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<AppNotification>>(
      stream: vm.unreadComments,
      builder: (context, snap) {
        final list = snap.data ?? const <AppNotification>[];
        if (list.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final n in list)
                _CommentPreview(key: ValueKey(n.id), vm: vm, n: n),
            ],
          ),
        );
      },
    );
  }
}

/// 확인하지 않은 댓글 한 건: 말풍선 동그라미 · "새 댓글 · 언제" · 글 제목 · 댓글 내용 · 포인트 색 점.
/// 누르면 읽음으로 하고(목록에서 빠진다) 그 글을 연다.
class _CommentPreview extends StatelessWidget {
  const _CommentPreview({super.key, required this.vm, required this.n});

  final AppNotification n;

  final HomeViewModel vm;

  void _open(BuildContext context, AppNotification n) {
    vm.markRead(n);
    if (!n.hasTarget) return;
    final (kind, id) = n.target;
    final churchId = vm.me.churchId;
    context.push(switch (kind) {
      'prayer' => Routes.prayer(churchId, id),
      'devotion' => Routes.devotion(churchId, id),
      _ => Routes.meeting(churchId, id),
    });
  }

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder: (context) {
        final palette = context.palette;
        final soft = palette.ink.withValues(alpha: 0.5);
        final post = n.titleParts?.$2 ?? n.title;
        return Gutter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Pressable(
              onTap: () => _open(context, n),
              lift: 2,
              builder: (context, hovered) => CardSurface(
                fill: palette.surface,
                hovered: hovered,
                radius: 20,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: palette.brand.withValues(alpha: 0.10),
                        ),
                        child: Icon(
                          AppIcons.messageCircle,
                          size: 19,
                          color: palette.brand,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  '새 댓글',
                                  style: TextStyle(
                                    fontSize: 12,
                                    height: 1.3,
                                    color: palette.brand,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    fmtPosted(n.createdAt),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      height: 1.3,
                                      color: soft,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              post,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                height: 1.3,
                                letterSpacing: -0.3,
                                color: palette.ink,
                              ),
                            ),
                            Text(
                              n.body,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.35,
                                color: soft,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      if (!n.read)
                        Container(
                          width: 8,
                          height: 8,
                          margin: const EdgeInsets.only(right: 8),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: palette.brand,
                          ),
                        ),
                      Icon(AppIcons.arrowRight, size: 16, color: soft),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 새 중보기도 한 편 (내 글을 뺀 가장 최근 글): 중보기도 탭과 같은 목록 카드.
class _NewPrayer extends StatelessWidget {
  const _NewPrayer({required this.vm, required this.names});

  final HomeViewModel vm;
  final Map<String, String> names;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Prayer?>(
      stream: vm.latestPrayer,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return _loading();
        }
        final p = snap.data;
        if (p == null) {
          return _empty(context, '새 중보기도 없음', AppIcons.handHeart);
        }
        return StreamBuilder<PrayerSettings>(
          stream: vm.prayerSettings,
          initialData: PrayerSettings.standard,
          builder: (context, set) => PrayerTile(
            prayer: p,
            me: vm.me,
            affiliationNames: names,
            settings: set.data ?? PrayerSettings.standard,
          ),
        );
      },
    );
  }
}

/// 뜨는 일정 두 칸: 새로 올라온 일정과 참여자가 많은 일정 (모임 일정 탭과 같은 카드).
/// 두 칸은 위의 이름표로 구별한다: 새 일정은 인디고 옅은 알약 + 반짝임, 참여 많은은 코랄로 채운 알약 + 불꽃.
class _HomeMeetings extends StatelessWidget {
  const _HomeMeetings({required this.vm});

  final HomeViewModel vm;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<HomeMeetings>(
      stream: vm.meetings,
      builder: (context, snap) {
        final data = snap.data;
        if (data == null) return _loading();
        if (data.fresh == null) {
          return _empty(context, '진행 중인 모임 없음', AppIcons.calendar);
        }
        Widget slot(Widget label, Meeting? m) => Expanded(
          child: m == null
              ? const SizedBox.shrink()
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(alignment: Alignment.centerLeft, child: label),
                    const SizedBox(height: 8),
                    MeetingCoverCard(meeting: m, me: vm.me),
                  ],
                ),
        );
        return Gutter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                slot(
                  const _SlotLabel('새 일정', AppIcons.sparkles, hot: false),
                  data.fresh,
                ),
                const SizedBox(width: 12),
                slot(
                  const _SlotLabel('참여 많은', AppIcons.flame, hot: true),
                  data.popular,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// 일정 칸 위의 이름표 알약. [hot]이면 코랄로 채우고 흰 글자, 아니면 인디고 옅은 바탕에 인디고 글자.
class _SlotLabel extends StatelessWidget {
  const _SlotLabel(this.text, this.icon, {required this.hot});

  final String text;
  final IconData icon;
  final bool hot;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final ink = hot ? Colors.white : palette.brand;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 4, 10, 4),
      decoration: BoxDecoration(
        color: hot ? palette.accent : palette.brand.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: ink),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.2,
                fontWeight: FontWeight.w700,
                color: ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
