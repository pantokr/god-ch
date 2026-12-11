import '../../../core/icons.dart';

import 'package:flutter/material.dart';

import '../../people/view/people_affiliation_select.dart';

import 'package:go_router/go_router.dart';

import '../../../app/app_scope.dart';

import '../../../app/list_style_controller.dart';
import '../../../app/routes.dart';
import '../../../core/exit_guard.dart';
import '../../../core/layout/sidebar_scaffold.dart';
import '../../../core/mvvm/view_model_builder.dart';
import '../../../core/screen_style.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/member_mark.dart';
import '../../../data/models/affiliation.dart';
import '../../../data/models/member.dart';
import '../../../data/models/permission.dart';
import '../../../data/models/position.dart';
import '../../admin/view_model/pending_members_view_model.dart';
import '../../prayers/view/postit_card.dart';
import '../../home/view_model/affiliation_choice.dart';
import '../../notifications/view/notifications_button.dart';
import '../../meetings/view_model/notice_view_models.dart';
import 'church_scope.dart';
import 'edge_bible_ad.dart';

/// 교회 안의 화면 틀: 왼쪽 메뉴(좁은 화면에서는 서랍) + 본문([child]) + 오른쪽 얇은 계정 띠.
/// 왼쪽 메뉴는 기도제목 · 모임 · 성경과 관리 메뉴다.
/// 메뉴를 바꾸면 주소가 바뀌므로 브라우저 뒤로가기로 이전 메뉴에 돌아갈 수 있다.
class ChurchShell extends StatelessWidget {
  const ChurchShell({
    super.key,
    required this.me,
    required this.section,
    required this.userName,
    required this.onSignOut,
    required this.child,
    required this.affiliationChoice,
  });

  final Member me;

  /// 지금 보고 있는 메뉴 (주소에서 읽는다).
  final ChurchSection section;

  final String userName;
  final VoidCallback onSignOut;
  final Widget child;

  /// 기도 · 성경 화면에서 지금 고른 소속.
  final AffiliationChoice affiliationChoice;

  /// 개인 설정에서 화면별 보기(색 · 글씨 · 글꼴)를 고르는 화면의 이름표. 해당 없으면 null.
  String? get _screenKey => switch (section) {
    ChurchSection.prayer => 'prayer',
    ChurchSection.bible => 'bible',
    _ => null,
  };

  static const _labels = {
    ChurchSection.home: '홈',
    ChurchSection.prayer: '중보기도',
    ChurchSection.meetings: '모임 일정',
    ChurchSection.bible: '말씀묵상',
    ChurchSection.mine: '내 활동',
    ChurchSection.people: '우리 소속',
    ChurchSection.calendar: '달력',
    ChurchSection.preferences: '개인 설정',
    ChurchSection.myMeetings: '내 일정 관리',
    ChurchSection.allMeetings: '전체 일정 조회',
    ChurchSection.prayerSettings: '중보기도 설정',
    ChurchSection.devotionSettings: '말씀묵상 설정',
    ChurchSection.meetingSettings: '모임 일정 설정',
    ChurchSection.notices: '공지사항 관리',
    ChurchSection.positions: '직급 권한',
    ChurchSection.members: '회원 관리',
    ChurchSection.join: '입장 관리',
    ChurchSection.info: '교회 정보',
    ChurchSection.memberLog: '입장 · 탈퇴 기록',
    ChurchSection.affiliations: '소속 관리',
  };

  static const _icons = {
    ChurchSection.home: (AppIcons.house, AppIcons.houseFill),
    ChurchSection.prayer: (AppIcons.handHeart, AppIcons.handHeartFill),
    ChurchSection.meetings: (AppIcons.usersRound, AppIcons.usersRoundFill),
    ChurchSection.bible: (AppIcons.bookOpen, AppIcons.bookOpenFill),
    ChurchSection.mine: (AppIcons.user, AppIcons.userFill),
    ChurchSection.people: (AppIcons.network, AppIcons.networkFill),
    ChurchSection.calendar: (AppIcons.calendar, AppIcons.calendar),
    ChurchSection.preferences: (AppIcons.sliders, AppIcons.sliders),
    ChurchSection.myMeetings: (
      AppIcons.calendarCheck,
      AppIcons.calendarCheckFill,
    ),
    ChurchSection.allMeetings: (
      AppIcons.calendarSearch,
      AppIcons.calendarSearchFill,
    ),
    ChurchSection.prayerSettings: (
      AppIcons.handHelping,
      AppIcons.handHelpingFill,
    ),
    ChurchSection.devotionSettings: (
      AppIcons.bookMarked,
      AppIcons.bookMarkedFill,
    ),
    ChurchSection.meetingSettings: (
      AppIcons.calendarCog,
      AppIcons.calendarCogFill,
    ),
    ChurchSection.notices: (AppIcons.megaphone, AppIcons.megaphone),
    ChurchSection.positions: (AppIcons.shieldCheck, AppIcons.shieldCheckFill),
    ChurchSection.members: (AppIcons.users, AppIcons.usersFill),
    ChurchSection.join: (AppIcons.key, AppIcons.keyFill),
    ChurchSection.info: (AppIcons.building, AppIcons.buildingFill),
    ChurchSection.memberLog: (AppIcons.history, AppIcons.history),
    ChurchSection.affiliations: (AppIcons.layers, AppIcons.layersFill),
  };

  /// 모든 교인에게 보이는 메뉴(서랍에서만 들어간다): 우리 소속 · 달력.
  static const _everyone = [
    ChurchSection.mine,
    ChurchSection.people,
    ChurchSection.calendar,
    ChurchSection.preferences,
  ];

  /// 교역자 이상에게 보이는 메뉴: 인원 · 입장 · 소속 (조회와 교역자 업무).
  static const _staffOnly = [
    ChurchSection.members,
    ChurchSection.join,
    ChurchSection.affiliations,
  ];

  /// 교회 관리자에게만 보이는 메뉴: 앱을 고치는 일 (기도 설정 · 교회 정보).
  static const _adminOnly = [
    ChurchSection.prayerSettings,
    ChurchSection.devotionSettings,
    ChurchSection.meetingSettings,
    ChurchSection.positions,
    ChurchSection.info,
    ChurchSection.memberLog,
  ];

  /// 하단 탭의 이름 (서랍의 이름과 다르다): 모임 화면은 "일정"으로 부른다.
  static const _tabLabels = {
    ChurchSection.home: '홈',
    ChurchSection.meetings: '모임 일정',
    ChurchSection.prayer: '중보기도',
    ChurchSection.bible: '말씀묵상',
  };

  /// 하단 탭 한 칸. 지금 보는 곳이 선택된다.
  SidebarItem _tab(BuildContext context, ChurchSection s) => SidebarItem(
    label: _tabLabels[s]!,
    icon: _icons[s]!.$1,
    selectedIcon: _icons[s]!.$2,
    selected: s == section,
    onTap: () => context.go(Routes.section(me.churchId, s)),
  );

  SidebarItem _item(BuildContext context, ChurchSection s, {int badge = 0}) =>
      SidebarItem(
        label: _labels[s]!,
        icon: _icons[s]!.$1,
        selectedIcon: _icons[s]!.$2,
        selected: s == section,
        onTap: () => context.go(Routes.section(me.churchId, s)),
        badge: badge,
      );

  @override
  Widget build(BuildContext context) {
    // 권한이 없는 메뉴 주소로 들어왔다면 첫 화면으로 보낸다 (예: 교인이 인원 관리 주소를 직접 열었을 때).
    if ((_staffOnly.contains(section) && !me.canManage) ||
        (_adminOnly.contains(section) && !me.isAdmin) ||
        // 전체 일정 조회는 일정을 만드는 권한이 있는 사람만 본다.
        (section == ChurchSection.allMeetings &&
            !me.can(Permission.meetingManage)) ||
        // 공지사항 관리는 일정 관리 권한이 전체인 사람만 본다.
        (section == ChurchSection.notices && !canManageNotices(me))) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.go(Routes.home(me.churchId));
      });
    }

    // 목록 모양(알록달록 · 심플)은 기도제목 · 모임 · 성경이 함께 따르고, 위쪽 탭에서 바꾼다.
    final listStyle = AppScope.read(context).listStyle;
    // 서랍에서만 들어가는 메뉴(관리 · 기도 설정)에서는 하단 탭 대신 뒤로가기 버튼이 있다.
    final fromDrawer =
        _staffOnly.contains(section) ||
        _adminOnly.contains(section) ||
        _everyone.contains(section) ||
        section == ChurchSection.myMeetings ||
        section == ChurchSection.allMeetings ||
        section == ChurchSection.notices;
    final hasList = const {
      ChurchSection.prayer,
      ChurchSection.meetings,
      ChurchSection.bible,
    }.contains(section);
    Widget frame(int pending) => ListenableBuilder(
      listenable: Listenable.merge([
        listStyle,
        AppScope.read(context).preferences,
      ]),
      builder: (context, _) {
        // 알록달록 기도제목은 상단 바까지 게시판 색 하나로 통일한다. 심플은 일반 배경이다.
        final board =
            kPostItEnabled &&
            section == ChurchSection.prayer &&
            listStyle.style == ListStyle.colorful;
        return SidebarScaffold(
          userName: userName,
          userPhotoUrl: me.photoUrl,
          onProfile: () => context.push(Routes.account),
          onSignOut: onSignOut,
          title: hasList || section == ChurchSection.home
              ? _tabLabels[section]
              : _labels[section],
          onBack: fromDrawer
              ? () => ExitGuard.back(
                  context,
                  section == ChurchSection.myMeetings
                      ? Routes.section(me.churchId, ChurchSection.mine)
                      // 전체 일정 조회는 들어온 곳인 내 일정 관리로 돌아간다.
                      : section == ChurchSection.allMeetings
                      ? Routes.section(me.churchId, ChurchSection.myMeetings)
                      : Routes.home(me.churchId),
                )
              : null,
          backgroundColor: board ? prayerBoardColor(context) : null,
          // 무늬와 빛무리도 상단 바 뒤까지 한 장으로 깔아 배경이 끊기지 않게 한다.
          backdrop: board ? const PrayerBoardBackground() : null,
          // 위쪽 탭(서랍 버튼 줄) 오른쪽: 목록 모양(알록달록 · 심플)을 고른다.
          topBarTrailing: section == ChurchSection.people
              ? PeopleAffiliationSelect(me: me, choice: affiliationChoice)
              : !hasList
              ? null
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // 모임 일정: 모임 신청 알림을 바로 볼 수 있게 알림 버튼을 둔다.
                    if (section == ChurchSection.meetings)
                      NotificationsButton(
                        pendingRequests: pending,
                        churchId: me.churchId,
                      ),
                  ],
                ),
          railActions: [
            NotificationsButton(
              pendingRequests: pending,
              churchId: me.churchId,
            ),
          ],
          // 서랍 맨 위: 앱 이름에서 조금 띄워 "내가 속한 교회"를 보여준다.
          sidebarHeader: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 6),
                  child: Text(
                    // 앱 개발자가 연 교회는 "내가 속한"이 아니다.
                    me.isOperatorView ? '교회' : '내가 속한 교회',
                    style: TextStyle(
                      color: context.palette.muted,
                      fontSize: 12,
                    ),
                  ),
                ),
                _ChurchCard(
                  me: me,
                  onSwitch: () => me.isOperatorView
                      ? context.go(Routes.adminChurches)
                      : context.push(Routes.churchList),
                ),
              ],
            ),
          ),
          // 하단 탭(알약): 홈 · 일정 · 기도 · 말씀.
          tabs: [
            _tab(context, ChurchSection.home),
            _tab(context, ChurchSection.meetings),
            _tab(context, ChurchSection.prayer),
            _tab(context, ChurchSection.bible),
          ],
          // 서랍: 교역자에게는 관리 메뉴가 있다.
          footer: kEdgeBibleAdEnabled ? const EdgeBibleAd() : null,
          groups: [
            // 앱 개발자에게는 앱 개발자 화면으로 돌아가는 길이 있다. 교회 탐색은 서랍이 아니라 "내가 속한 교회"의 교회 추가에 있다.
            if (me.isOperatorView)
              SidebarGroup(
                panel: '일반',
                items: [
                  SidebarItem(
                    label: '앱 개발자 화면',
                    icon: AppIcons.crown,
                    selectedIcon: AppIcons.crown,
                    selected: false,
                    onTap: () => context.go(Routes.admin),
                  ),
                ],
              ),
            // 교회: 모든 교인이 보는 메뉴.
            SidebarGroup(
              panel: '일반',
              title: '교회',
              items: [
                _item(context, ChurchSection.people),
                _item(context, ChurchSection.calendar),
              ],
            ),
            // 나: 내 활동 · 내 일정 관리와 이 기기에서만 쓰는 개인 설정 (모든 교인, 앱 개발자는 회원이 아니라 내 활동이 없다).
            SidebarGroup(
              panel: '일반',
              title: '나',
              items: [
                if (!me.isOperatorView) _item(context, ChurchSection.mine),
                _item(context, ChurchSection.myMeetings),
                _item(context, ChurchSection.preferences),
              ],
            ),
            // 공지: 모임 일정 화면의 공지사항. 일정 관리 권한이 전체인 사람 (교역자 이상 기본).
            if (canManageNotices(me))
              SidebarGroup(
                panel: '관리',
                title: '공지',
                items: [_item(context, ChurchSection.notices)],
              ),
            // 회원: 사람에 관한 일. 입장 요청이 있으면 회원 관리 오른쪽에 숫자가 나온다.
            if (me.canManage)
              SidebarGroup(
                panel: '관리',
                title: '회원',
                items: [
                  _item(context, ChurchSection.members, badge: pending),
                  _item(context, ChurchSection.join),
                  _item(context, ChurchSection.affiliations),
                  if (me.isAdmin) _item(context, ChurchSection.positions),
                ],
              ),
            // 기능 설정: 하단 탭 순서(일정 · 중보기도 · 말씀묵상)와 같다. 교회 관리자만.
            if (me.isAdmin)
              SidebarGroup(
                panel: '관리',
                title: '기능 설정',
                items: [
                  _item(context, ChurchSection.meetingSettings),
                  _item(context, ChurchSection.prayerSettings),
                  _item(context, ChurchSection.devotionSettings),
                ],
              ),
            // 교회 설정: 교회 자체에 관한 일. 교회 관리자만.
            if (me.isAdmin)
              SidebarGroup(
                panel: '관리',
                title: '교회 설정',
                items: [
                  _item(context, ChurchSection.info),
                  _item(context, ChurchSection.memberLog),
                ],
              ),
          ],
          // 개인 설정: 중보기도 · 말씀묵상 화면만의 글씨 크기 · 글꼴.
          child: _screenKey == null
              ? child
              : ScreenStyle(screen: _screenKey!, child: child),
        );
      },
    );

    return ChurchScope(
      me: me,
      userName: userName,
      onSignOut: onSignOut,
      affiliationChoice: affiliationChoice,
      child: me.canManage
          ? ViewModelBuilder<PendingMembersViewModel>(
              create: (context) => PendingMembersViewModel(
                AppScope.read(context).members,
                me.churchId,
              ),
              builder: (context, pvm) => StreamBuilder<int>(
                stream: pvm.count,
                initialData: 0,
                builder: (context, snap) => frame(snap.data ?? 0),
              ),
            )
          : frame(0),
    );
  }
}

/// 왼쪽 메뉴 위의 "지금 보는 교회" 카드: 교회 이름과 교회 바꾸기 버튼, 그 아래에 내 직급과 소속.
/// 카드 어디를 눌러도 내 교회 목록이 열린다.
class _ChurchCard extends StatefulWidget {
  const _ChurchCard({required this.me, required this.onSwitch});

  final Member me;
  final VoidCallback onSwitch;

  @override
  State<_ChurchCard> createState() => _ChurchCardState();
}

class _ChurchCardState extends State<_ChurchCard> {
  // 스트림은 한 번만 만든다 (build마다 새로 만들면 재구독으로 깜빡인다).
  late final Stream<List<Position>> _positions = AppScope.read(context)
      .positions
      .positions(widget.me.churchId);
  late final Stream<List<Affiliation>> _affiliations = AppScope.read(context)
      .affiliations
      .affiliations(widget.me.churchId);

  /// 직급 자리에 보이는 이름: 직급이 있으면 그 이름, 없으면 역할.
  String _roleLabel(Position? position) =>
      position?.name ??
      switch (widget.me.role) {
        Role.admin => '교회 운영자',
        Role.staff => '교역자',
        Role.member => '교인',
      };

  @override
  Widget build(BuildContext context) {
    final me = widget.me;
    final palette = context.palette;
    final radius = BorderRadius.circular(AppRadius.card);
    // 어두운 모드에서는 보라색 면을 깔지 않는다: 서랍 바탕과 같은 결의 면에 얇은 테두리만 둬서 튀지 않게 한다.
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = dark ? palette.ink : palette.brand;
    return Semantics(
      button: true,
      label: '내 교회 목록',
      child: Material(
        color: dark
            ? palette.ink.withValues(alpha: 0.05)
            : palette.brand.withValues(alpha: 0.08),
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: dark ? BorderSide(color: palette.border) : BorderSide.none,
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: widget.onSwitch,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 12, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: dark
                            ? palette.ink.withValues(alpha: 0.08)
                            : palette.brand.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(AppRadius.control),
                      ),
                      child: Icon(AppIcons.church, size: 20, color: accent),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        me.churchName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 16, height: 1.3),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(AppIcons.caretUpDown, size: 20, color: palette.muted),
                  ],
                ),
                // 앱 개발자는 교인이 아니라 직급 · 소속이 없다.
                if (!me.isOperatorView) ...[
                  const SizedBox(height: 14),
                  Divider(
                    height: 1,
                    color: dark
                        ? palette.border
                        : palette.brand.withValues(alpha: 0.16),
                  ),
                  const SizedBox(height: 14),
                  // 직급: 직급 모양(아이콘 · 색)과 이름.
                  StreamBuilder<List<Position>>(
                    stream: _positions,
                    builder: (context, snap) {
                      Position? position;
                      for (final p in snap.data ?? const <Position>[]) {
                        if (p.id == me.positionId) position = p;
                      }
                      return Row(
                        children: [
                          MemberMark(
                            role: me.role,
                            position: position,
                            roles: me.rolePermissions,
                            size: 18,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _roleLabel(position),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 14),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  // 소속: 이름 알약들. 교회 운영자는 모든 소속에 속하고, 없으면 미배정이다.
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Icon(
                          AppIcons.network,
                          size: 18,
                          color: palette.muted,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: StreamBuilder<List<Affiliation>>(
                          stream: _affiliations,
                          builder: (context, snap) {
                            if (me.role == Role.admin) {
                              return const _AffPill('모든 소속');
                            }
                            final names = [
                              for (final a
                                  in snap.data ?? const <Affiliation>[])
                                if (me.affiliationIds.contains(a.id)) a.name,
                            ];
                            if (names.isEmpty) {
                              return const _AffPill('미배정', empty: true);
                            }
                            return Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [for (final n in names) _AffPill(n)],
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 소속 이름 알약: 인디고→코랄 옅은 그라데이션 바탕에 같은 색 점과 이름.
/// 소속이 없는 상태(미배정)는 색 없이 흐린 회색으로 구분한다.
class _AffPill extends StatelessWidget {
  const _AffPill(this.name, {this.empty = false});

  final String name;

  /// 소속이 없는 상태 (미배정).
  final bool empty;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fill = dark ? 0.22 : 0.12;
    final textColor = empty
        ? palette.muted
        : dark
        ? palette.ink
        : palette.brand;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 4, 12, 4),
      decoration: BoxDecoration(
        gradient: empty
            ? null
            : LinearGradient(
                colors: [
                  palette.brand.withValues(alpha: fill),
                  palette.accent.withValues(alpha: fill * 0.8),
                ],
              ),
        color: empty ? palette.ink.withValues(alpha: 0.06) : null,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(
          color: empty
              ? palette.border
              : palette.brand.withValues(alpha: dark ? 0.4 : 0.22),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: empty ? palette.muted.withValues(alpha: 0.5) : null,
              gradient: empty
                  ? null
                  : LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [palette.brand, palette.accent],
                    ),
            ),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: textColor,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
