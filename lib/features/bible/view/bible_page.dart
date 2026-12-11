import '../../../core/widgets/anonymous_author.dart';
import '../../../core/widgets/casual_card.dart';
import '../../../data/bible_reference.dart' show splitVerseTitle;
import '../../../core/widgets/toast.dart';
import '../../../core/layout/responsive.dart';
import '../../../core/widgets/toggle_chip.dart';
import '../../../core/widgets/app_loader.dart';

import 'package:flutter/material.dart';

import '../../people/view/person_popup.dart';

import 'package:go_router/go_router.dart';

import '../../../app/app_scope.dart';
import '../../../app/routes.dart';
import '../../../core/format.dart';
import '../../../core/icons.dart';
import '../../../core/layout/page_frame.dart';
import '../../../core/mvvm/view_model_builder.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/create_fab.dart';
import '../../../core/widgets/refresh_scope.dart';
import '../../../core/widgets/read_status_bar.dart';
import '../../../core/widgets/sort_pad.dart';
import '../../../core/widgets/stat_icons.dart';
import '../../../core/widgets/thumbnail_avatar.dart';
import '../../../data/models/permission.dart';
import '../../../data/models/affiliation.dart';
import '../../../data/models/church_content.dart';
import '../../../data/models/tab_access.dart';
import '../../../data/models/devotion_settings.dart';
import '../../../data/models/member.dart';
import '../../home/view/content_widgets.dart';
import '../../home/view/feature_gate.dart';
import '../view_model/devotions_view_model.dart';
import '../../../core/widgets/affiliation_bubble.dart';
import '../../../data/models/devotion_plan.dart';
import 'devotion_plan_form.dart';
import 'plan_widgets.dart';

/// 말씀묵상: 내게 열린 묵상 모임(가로로 넘기는 카드)과, 그 모임들에 올라온 묵상 전부.
/// 소속은 고르지 않는다: 교인은 내 소속에 공개된 모임의 글을 모두 보고, 카드의 말풍선으로 공개 소속을 안다.
/// 묵상은 모임 상세의 읽기표에서 날마다 쓴다. 모임은 묵상 모임 관리 권한이 있는 사람이 만든다.
class BiblePage extends StatelessWidget {
  const BiblePage({super.key, required this.me});

  final Member me;

  @override
  Widget build(BuildContext context) {
    return FeatureGate(
      feature: PageFeature.word,
      me: me,
      builder: (context) => RefreshScope(
        builder: (context, generation, refresh) =>
            ViewModelBuilder<DevotionsViewModel>(
              key: ValueKey('bible/${me.churchId}/$generation'),
              create: (context) =>
                  DevotionsViewModel(
                    AppScope.read(context).contents,
                    AppScope.read(context).devotionPlans,
                    me.churchId,
                    me: me,
                    affiliations: AppScope.read(context).affiliations
                        .affiliations(me.churchId),
                  )..initDefaults(
                    sort: AppScope.read(context).preferences.sortOf('bible'),
                  ),
              builder: (context, vm) => Stack(
                fit: StackFit.expand,
                children: [
                  SelectionArea(
                    child: SingleChildScrollView(
                      // 오른쪽 아래 버튼에 마지막 줄이 가리지 않게 아래를 비운다.
                      padding: const EdgeInsets.only(
                        bottom: CreateFab.clearance,
                      ),
                      child: PageFrame(
                        child: StreamBuilder<List<Affiliation>>(
                          stream: vm.affiliations,
                          builder: (context, affSnap) {
                            final names = {
                              for (final a
                                  in affSnap.data ?? const <Affiliation>[])
                                a.id: a.name,
                            };
                            return StreamBuilder<List<DevotionPlan>>(
                              stream: vm.plans,
                              builder: (context, planSnap) => Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  // 검색 필드는 탭 설명 위에 있다.
                                  _SearchField(vm: vm),
                                  const SizedBox(height: PageTitle.searchGap),
                                  _PlanStrip(
                                    me: me,
                                    plans: planSnap.data,
                                    names: names,
                                  ),
                                  const SizedBox(height: 16),
                                  _Feed(
                                    vm: vm,
                                    me: me,
                                    plans: {
                                      for (final p
                                          in planSnap.data ??
                                              const <DevotionPlan>[])
                                        p.id: p,
                                    },
                                    names: names,
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                  if (me.can(Permission.devotionPlan))
                    Positioned(
                      right: 16,
                      bottom: 16 + MediaQuery.paddingOf(context).bottom,
                      child: CreateFab(
                        label: '묵상 모임 만들기',
                        onTap: () => _add(context),
                      ),
                    ),
                ],
              ),
            ),
      ),
    );
  }

  Future<void> _add(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDevotionPlanForm(context, me: me);
    if (ok == true) showToastOn(messenger, '추가되었습니다');
  }
}

/// 묵상 모임 줄: 참여 중인 모임이 앞에, 가로로 넘기는 카드.
class _PlanStrip extends StatelessWidget {
  Widget _planCard(BuildContext context, DevotionPlan p) {
    if (!p.joinedBy(me.id)) {
      return PlanCard(
        churchId: me.churchId,
        plan: p,
        affiliationNames: names,
        viewerId: me.id,
      );
    }
    // 참여 중인 모임은 내 진척 막대를 보인다.
    return StreamBuilder<List<DevotionProgress>>(
      stream: AppScope.read(context).devotionPlans.progress(me.churchId, p.id),
      builder: (context, snap) => PlanCard(
        churchId: me.churchId,
        plan: p,
        affiliationNames: names,
        viewerId: me.id,
        myDone:
            snap.data?.where((x) => x.uid == me.id).firstOrNull?.done ??
            const {},
      ),
    );
  }

  const _PlanStrip({
    required this.me,
    required this.plans,
    required this.names,
  });

  final Member me;
  final List<DevotionPlan>? plans;
  final Map<String, String> names;

  @override
  Widget build(BuildContext context) {
    final list = plans;
    final palette = context.palette;
    final gutter = textGutter(context);
    final header = Padding(
      padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 10),
      child: Text('묵상 모임', style: Theme.of(context).textTheme.titleMedium),
    );
    if (list == null) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: AppLoader()),
      );
    }
    if (list.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          Padding(
            padding: EdgeInsets.symmetric(horizontal: gutter),
            child: const EmptyHint('묵상 모임 없음'),
          ),
        ],
      );
    }
    // 참여 중 · 진행 중이 앞, 끝난 모임은 뒤.
    final sorted = [...list]
      ..sort((a, b) {
        int rank(DevotionPlan p) =>
            (p.joinedBy(me.id) ? 0 : 2) +
            (p.ended ? 4 : 0) +
            (p.started ? 0 : 1);
        return rank(a).compareTo(rank(b));
      });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        // 높이는 카드 내용(글씨 크기)에 맞춘다.
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: gutter, vertical: 2),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, p) in sorted.indexed) ...[
                  if (i > 0) const SizedBox(width: 12),
                  _planCard(context, p),
                ],
              ],
            ),
          ),
        ),
        Divider(height: 32, color: palette.border),
      ],
    );
  }
}

/// 모임들에 올라온 묵상: 최근 글쓴이, 정렬, 카드 목록.
class _Feed extends StatelessWidget {
  const _Feed({
    required this.vm,
    required this.me,
    required this.plans,
    required this.names,
  });

  final DevotionsViewModel vm;
  final Member me;
  final Map<String, DevotionPlan> plans;
  final Map<String, String> names;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<ChurchContent>>(
      stream: vm.items,
      builder: (context, snap) {
        if (snap.hasError) {
          return EmptyHint('불러오지 못했습니다\n${snap.error}');
        }
        final all = snap.data;
        if (all == null) {
          return const Padding(
            padding: EdgeInsets.all(48),
            child: Center(child: AppLoader()),
          );
        }
        final items = vm.apply(all, plans: plans);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _RecentAuthors(
              visible: vm.settings.showAuthor,
              viewerId: me.id,
              staff: me.isStaff,
              authors: DevotionsViewModel.recentAuthors(all),
            ),
            BleedBox(
              padding: const EdgeInsets.only(top: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SortStrip(
                    leading: kHideReadEnabled
                        ? ToggleChip(
                            label: '읽음 제외',
                            on: vm.hideRead,
                            onTap: vm.toggleHideRead,
                          )
                        : null,
                    options: [
                      for (final s in DevotionSort.values)
                        PadOption(
                          s.label,
                          selected: vm.sort == s,
                          onTap: () => vm.setSort(s),
                        ),
                    ],
                  ),
                  SortBody(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (items.isEmpty)
                          EmptyHint(all.isEmpty ? '묵상 없음' : '검색 결과 없음')
                        else
                          for (final c in items)
                            DevotionCard(
                              content: c,
                              me: me,
                              settings: vm.settings,
                              plan: plans[c.planId],
                              affiliationNames: names,
                            ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// 최근 글을 쓴 사람들: "7일간 [프로필 사진들] 의 사람들이 묵상했습니다" 한 줄.
/// 사진은 작게 겹쳐 놓고 5명을 넘으면 "+N"으로 줄인다.
class _RecentAuthors extends StatelessWidget {
  const _RecentAuthors({
    required this.authors,
    required this.viewerId,
    required this.staff,
    this.visible = true,
  });

  /// 글쓴이가 가려진 글(작성자 비공개)을 사진 대신 익명으로 보이기 위한 보는 사람.
  final String viewerId;
  final bool staff;

  /// 최근 7일 안에 글을 쓴 사람들 (최신 글 순서, 중복 없음).
  final List<ChurchContent> authors;

  /// 글쓴이 공개 설정이 꺼져 있으면 숨긴다.
  final bool visible;

  /// 프로필 사진으로 보이는 최대 인원. 넘으면 나머지는 "+N"으로 줄인다.
  static const maxShown = 5;

  static const _radius = 13.0;
  static const _ring = 1.5;
  static const _step = 20.0;

  @override
  Widget build(BuildContext context) {
    if (!visible || authors.isEmpty) return const SizedBox.shrink();
    final palette = context.palette;
    const size = (_radius + _ring) * 2;
    final shown = authors.take(maxShown).toList();
    final more = authors.length - shown.length;
    final count = shown.length + (more > 0 ? 1 : 0);
    final text = TextStyle(color: palette.ink, fontSize: 14);
    Widget ring(Widget child) => DecoratedBox(
      decoration: BoxDecoration(shape: BoxShape.circle, color: palette.surface),
      child: Padding(padding: const EdgeInsets.all(_ring), child: child),
    );
    // 목록 카드와 같은 여백 · 모서리의 둥근 띠: 민트를 옅게 깐 면에 같은 색의 가는 테두리.
    final dark = Theme.of(context).brightness == Brightness.dark;
    final mint = Pastel.hue(2);
    final gutter = textGutter(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(gutter, 8, gutter, 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Color.alphaBlend(
            mint.withValues(alpha: dark ? 0.16 : 0.12),
            palette.surface,
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: mint.withValues(alpha: dark ? 0.35 : 0.3)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Text('7일간', style: text),
              const SizedBox(width: 8),
              SizedBox(
                width: (count - 1) * _step + size,
                height: size,
                child: Stack(
                  children: [
                    for (var i = 0; i < shown.length; i++)
                      Positioned(
                        left: i * _step,
                        child: Tooltip(
                          message:
                              shown[i].hidesAuthorFrom(viewerId, staff: staff)
                              ? anonymousName
                              : shown[i].authorName,
                          child: ring(
                            shown[i].hidesAuthorFrom(viewerId, staff: staff)
                                ? const AnonymousAvatar(radius: _radius)
                                : ThumbnailAvatar(
                                    name: shown[i].authorName,
                                    url: shown[i].authorPhotoUrl,
                                    radius: _radius,
                                  ),
                          ),
                        ),
                      ),
                    if (more > 0)
                      Positioned(
                        left: shown.length * _step,
                        child: Tooltip(
                          message: '이번 주 글쓴이 $more명 더',
                          child: ring(
                            CircleAvatar(
                              radius: _radius,
                              backgroundColor: mint.withValues(alpha: 0.35),
                              child: Text(
                                '+$more',
                                style: TextStyle(
                                  color: palette.ink,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  '의 사람들이 묵상했습니다',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 말씀묵상 카드 하나 (캐주얼): 본문 · 묵상은 싣지 않고 권 · 장 · 절만 크게 보인다.
/// 책 이름이 제목이고 아래에 "3장 16절" 알약이 붙는다. 글쓴이 · 날짜는 아래 왼쪽, 좋아요 · 댓글 · 조회수는 오른쪽이다.
class DevotionCard extends StatelessWidget {
  const DevotionCard({
    super.key,
    required this.content,
    required this.me,
    required this.settings,
    this.affiliationNames = const {},
    this.plan,
    this.gutter,
    this.grid = false,
    this.alwaysStats = false,
    this.showFresh = true,
  });

  /// 글이 속한 묵상 모임. 있으면 모임 이름 · 날 표시와 공개 소속 말풍선이 붙는다.
  final DevotionPlan? plan;

  /// 신규 표시를 붙이는가 (내 활동에서는 끈다).
  final bool showFresh;

  /// 설정과 상관없이 댓글 · 반응 · 조회수를 0이어도 모두 보인다 (내 활동).
  final bool alwaysStats;
  final ChurchContent content;
  final Member me;
  final DevotionSettings settings;

  /// 소속 아이디 → 이름. 비어 있으면 공개 소속 말풍선을 보이지 않는다 (모임 상세 안에서는 필요 없다).
  final Map<String, String> affiliationNames;

  /// 카드 좌우 바깥 여백. 없으면 글 여백(`textGutter`)이고, 격자에서는 0이다.
  final double? gutter;

  /// 격자형 카드인가: 반 너비라서 위 아래로 쌓는다.
  final bool grid;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    // 글을 열면(개인 설정에 기록) 신규 표시가 바로 사라지도록, 설정이 바뀔 때 다시 그린다.
    listenable: AppScope.read(context).preferences,
    builder: (context, _) => _card(context),
  );

  Widget _card(BuildContext context) {
    final palette = context.palette;
    final c = content;
    // 앱 개발자는 교인이 아니라 읽음 표시가 없다.
    final read =
        !me.isOperatorView &&
        (c.readBy.contains(me.id) ||
            AppScope.read(context).preferences
                .seen('d/${me.churchId}/${c.id}'));
    // 7일 안에 올라온 안 읽은 글만 "신규". 내가 쓴 글은 표시가 필요 없다 (한 번 열어 읽으면 사라진다).
    final fresh =
        !me.isOperatorView && !read && ReadStatusBar.isFresh(c.createdAt);
    final showBar =
        showFresh && kReadBarEnabled && c.authorId != me.id && fresh;
    // 책 이름과 장 · 절. 읽을 수 없는 제목은 통째로 제목에 둔다. 말씀이 여러 벌이면 "외 N".
    final split = splitVerseTitle(c.title);
    // 말씀이 여러 벌이면 구절 아래 줄에 작게 "외 N".
    final more = c.extras.isEmpty ? '' : '외 ${c.extras.length}';
    final showAuthor = c.authorName.isNotEmpty && settings.showAuthor;
    final hidden = c.hidesAuthorFrom(me.id, staff: me.isStaff);
    final hasComments =
        alwaysStats || settings.allowReflections || settings.reflectionsPublic;
    Widget stats({int? comments}) => StatIcons(
      locked: c.isPrivate,
      horizontal: true,
      showViews: alwaysStats || settings.showViews,
      showLikeCount: alwaysStats || settings.showLikeCount,
      views: c.views,
      likes: c.likes,
      liked: c.likedBy.contains(me.id),
      comments: comments,
    );
    final plan = this.plan;
    final bubble = plan == null || affiliationNames.isEmpty
        ? null
        : AffiliationBubble(plan.affiliationNames(affiliationNames));
    return CasualCard(
      grid: grid,
      gutter: gutter,
      fresh: showBar,
      tag: bubble,
      // 말씀묵상은 주 포인트 색(인디고)으로 테두리 · 번짐을 둔다.
      accent: palette.brand,
      // 개인 설정: 말씀묵상 카드 색.
      fill: AppScope.read(context).preferences
          .tintOf('bible')
          .colorFor(Theme.of(context).brightness),
      onTap: () => context.push(Routes.devotion(me.churchId, c.id)),
      // 글쓴이의 사진. 글쓴이를 보이지 않는 교회 설정이면 사람 아이콘이다.
      leading: (d) => !showAuthor
          ? ColoredBox(
              color: palette.brand.withValues(alpha: 0.12),
              child: SizedBox(
                width: d,
                height: d,
                child: Icon(AppIcons.user, color: palette.brand),
              ),
            )
          : hidden
          ? AnonymousAvatar(radius: d / 2)
          : PersonTap(
              churchId: me.churchId,
              uid: c.authorId,
              name: c.authorName,
              photoUrl: c.authorPhotoUrl,
              child: ThumbnailAvatar(
                name: c.authorName,
                url: c.authorPhotoUrl,
                radius: d / 2,
              ),
            ),
      // 글쓴이 이름은 사진 옆 위 줄에, 구절(창세기 1장 1절)은 그 아래 카드 너비 그대로. 굵은 글씨는 쓰지 않는다.
      // 구절 앞에는 펼친 책 표시, 말씀이 여러 벌이면 아래에 "외 N" 알약.
      name: showAuthor ? c.authorLabel(me.id, staff: me.isStaff) : '',
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.only(top: grid ? 3 : 4),
                child: Icon(
                  AppIcons.bookOpen,
                  size: grid ? 15 : 17,
                  color: palette.brand,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  split == null ? c.title : '${split.$1} ${split.$2}',
                  // 중보기도 제목(PrayerTile)과 같은 줄 수 · 크기 · 굵기.
                  maxLines: grid ? 5 : 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: grid ? 15 : 17,
                    fontWeight: FontWeight.w400,
                    height: 1.4,
                    color: palette.ink,
                  ),
                ),
              ),
            ],
          ),
          if (more.isNotEmpty || plan != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (plan != null)
                    CardTag(
                      '${plan.title} · ${c.day + 1}일차',
                      color: palette.accent,
                    ),
                  if (more.isNotEmpty) CardTag(more),
                ],
              ),
            ),
        ],
      ),
      // 중보기도 카드와 같은 표기(개인 설정의 일시 표기) · 같은 자리(아래 왼쪽).
      date: fmtPosted(c.createdAt ?? c.date),
      // 댓글 수: 댓글이 꺼져 있거나, 비공개이고 교역자가 아니면 읽을 수 없어 뺀다.
      stats: hasComments
          ? StreamBuilder<int>(
              stream: settings.reflectionsPublic || me.isStaff
                  ? AppScope.read(context).reflections.count(me.churchId, c.id)
                  : Stream<int>.value(0),
              builder: (context, n) => stats(
                comments:
                    alwaysStats || settings.reflectionsPublic || me.isStaff
                    ? (n.data ?? 0)
                    : null,
              ),
            )
          : stats(),
    );
  }
}

/// 말씀묵상 검색 필드: 탭 설명 위에 놓인다.
class _SearchField extends StatefulWidget {
  const _SearchField({required this.vm});

  final DevotionsViewModel vm;

  @override
  State<_SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<_SearchField> {
  late final _search = TextEditingController(text: widget.vm.query);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.vm;
    return PadSearchField(
      child: TextField(
        controller: _search,
        onChanged: vm.setQuery,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: '말씀묵상 내용을 입력하세요',
          isDense: true,
          suffixIcon: vm.query.isEmpty
              ? const Icon(AppIcons.magnifyingGlass, size: 18)
              : IconButton(
                  icon: const Icon(AppIcons.x, size: 18),
                  onPressed: () {
                    _search.clear();
                    vm.setQuery('');
                  },
                ),
        ),
      ),
    );
  }
}
