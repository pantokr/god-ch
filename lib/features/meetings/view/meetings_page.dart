import '../../../core/widgets/toast.dart';
import '../../../core/layout/responsive.dart';
import '../../../core/widgets/app_loader.dart';

import 'package:flutter/material.dart';

import '../../../core/widgets/view_mode_toggle.dart';

import 'package:go_router/go_router.dart';

import '../../../app/app_scope.dart';
import '../../../app/list_style_controller.dart';
import '../../../app/routes.dart';
import '../../../core/icons.dart';
import '../../../core/layout/page_frame.dart';
import '../../../core/mvvm/view_model_builder.dart';
import '../../../core/widgets/like_heart.dart';
import '../../../core/widgets/create_fab.dart';
import '../../../core/widgets/refresh_scope.dart';
import '../../../core/widgets/sort_pad.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/stat_icons.dart';
import '../../../data/models/permission.dart';
import '../../../data/models/meeting.dart';
import '../../../data/models/meeting_settings.dart';
import '../../../data/models/member.dart';
import '../../home/view/content_widgets.dart';
import '../view_model/meetings_view_model.dart';
import 'meeting_format.dart';
import 'meeting_form.dart';
import 'notice_strip.dart';

/// 모임 목록. 기본(알록달록)은 2열 이미지 중심 카드 격자, 심플은 글 중심 목록이다 ([ListStyleController]).
/// 카드에는 D-N(마감 · 종료) · 하트 · 참여 조건 · 비용(무료/유료) · 제목 · 날짜와 시각 · 인원이 있고, 누르면 상세가 열린다.
/// 모임은 교역자 이상이 만든다 (만든 사람이 모임장).
class MeetingsPage extends StatelessWidget {
  const MeetingsPage({super.key, required this.me});

  final Member me;

  @override
  Widget build(BuildContext context) {
    return RefreshScope(
      builder: (context, generation, refresh) =>
          ViewModelBuilder<MeetingsViewModel>(
            key: ValueKey('meetings/${me.churchId}/$generation'),
            create: (context) => MeetingsViewModel(
              AppScope.read(context).meetings,
              me.churchId,
              me.name,
            ),
            builder: (context, vm) => Stack(
              fit: StackFit.expand,
              children: [
                SingleChildScrollView(
                  // 오른쪽 아래 버튼에 마지막 줄이 가리지 않게 아래를 비운다.
                  padding: const EdgeInsets.only(bottom: CreateFab.clearance),
                  child: PageFrame(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // 검색 필드는 탭 설명 위에 있다.
                        _SortPanel(vm: vm),
                        // 공지사항: 검색 필드 바로 아래 (모임 일정 설정에서 끌 수 있다).
                        NoticeStrip(me: me),
                        const SizedBox(height: 24),
                        BleedBox(
                          padding: const EdgeInsets.only(top: 20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // 목록 맨 위 제목 (가는 글씨).
                              Gutter(
                                child: Text(
                                  '다가오는 일정',
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w300),
                                ),
                              ),
                              const SizedBox(height: 8),
                              // 참여 가능 일정만 보기 (기본 체크). 끄면 종료 전 일정이 모두 나온다.
                              Gutter(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(8),
                                    onTap: () => vm.setOpenOnly(!vm.openOnly),
                                    child: Padding(
                                      padding: const EdgeInsets.only(right: 8),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Checkbox(
                                            value: vm.openOnly,
                                            onChanged: (v) =>
                                                vm.setOpenOnly(v ?? true),
                                          ),
                                          const Text('참여 가능 일정만 보기'),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              // 정렬 순서는 격자 바로 위에 붙는다.
                              SortStrip(
                                options: [
                                  for (final s in MeetingSort.values)
                                    PadOption(
                                      s.label,
                                      selected: vm.sort == s,
                                      onTap: () => vm.setSort(s),
                                    ),
                                ],
                              ),
                              SortBody(
                                child: StreamBuilder<List<Meeting>>(
                                  stream: vm.items,
                                  builder: (context, snap) {
                                    if (snap.hasError) {
                                      return EmptyHint(
                                        '불러오지 못했습니다\n${snap.error}',
                                      );
                                    }
                                    final all = snap.data;
                                    if (all == null) {
                                      return const Padding(
                                        padding: EdgeInsets.all(48),
                                        child: Center(child: AppLoader()),
                                      );
                                    }
                                    final items = vm.apply(all, me);
                                    if (items.isEmpty) {
                                      return EmptyHint(
                                        all.isEmpty ? '모임 없음' : '해당 모임 없음',
                                      );
                                    }
                                    return MeetingListView(
                                      meetings: items,
                                      me: me,
                                      onLike: me.isOperatorView
                                          ? null
                                          : (m, liked) =>
                                                vm.setLike(m.id, liked: liked),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // 모임은 교역자 이상이 만든다. 앱 개발자는 교인이 아니라 만들지 않는다.
                if (me.can(Permission.meetingManage) && !me.isOperatorView)
                  Positioned(
                    right: 16,
                    bottom: 16 + MediaQuery.paddingOf(context).bottom,
                    child: CreateFab(
                      label: '모임 만들기',
                      onTap: vm.busy ? null : () => _create(context, vm),
                    ),
                  ),
              ],
            ),
          ),
    );
  }

  Future<void> _create(BuildContext context, MeetingsViewModel vm) async {
    final result = await showMeetingForm(
      context,
      me: me,
      upload: vm.uploadImage,
    );
    if (result == null || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final inset = MediaQuery.paddingOf(context).bottom;
    if (await vm.create(result)) {
      showToastOn(messenger, '추가되었습니다', bottom: inset);
    } else if (vm.error != null) {
      showToastOn(messenger, vm.error!);
    }
  }
}

/// 모임 목록 본체: 알록달록은 2열 카드 격자, 심플은 글 중심 줄이다 ([ListStyleController]).
/// 일정 탭과 내 활동의 일정이 같은 모양으로 쓴다. [onLike]가 없으면 하트를 눌러도 반응하지 않는다.
class MeetingListView extends StatefulWidget {
  const MeetingListView({
    super.key,
    required this.meetings,
    required this.me,
    this.onLike,
  });

  final List<Meeting> meetings;
  final Member me;
  final void Function(Meeting meeting, bool liked)? onLike;

  @override
  State<MeetingListView> createState() => _MeetingListViewState();
}

class _MeetingListViewState extends State<MeetingListView> {
  // 스트림은 한 번만 만든다 (build마다 새로 만들면 다시 구독되어 깜빡인다).
  late final Stream<MeetingSettings> _settings = AppScope.read(context).meetings
      .settings(widget.me.churchId);

  @override
  Widget build(BuildContext context) {
    final meetings = widget.meetings;
    final me = widget.me;
    final onLike = widget.onLike;
    final style = AppScope.read(context).listStyle;
    return StreamBuilder<MeetingSettings>(
      stream: _settings,
      initialData: MeetingSettings.standard,
      builder: (context, snap) {
        final settings = snap.data ?? MeetingSettings.standard;
        return Gutter(
          child: ListenableBuilder(
            listenable: style,
            builder: (context, _) => style.style == ListStyle.colorful
                ? _CardGrid(
                    children: [
                      for (final m in meetings)
                        _ColorfulCard(
                          meeting: m,
                          me: me,
                          settings: settings,
                          onLike: onLike == null
                              ? null
                              : (liked) => onLike(m, liked),
                        ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < meetings.length; i++)
                        _MinimalRow(
                          meeting: meetings[i],
                          me: me,
                          settings: settings,
                          last: i == meetings.length - 1,
                        ),
                    ],
                  ),
          ),
        );
      },
    );
  }
}

/// 검색 · 정렬 영역.
class _SortPanel extends StatefulWidget {
  const _SortPanel({required this.vm});

  final MeetingsViewModel vm;

  @override
  State<_SortPanel> createState() => _SortPanelState();
}

class _SortPanelState extends State<_SortPanel> {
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
      // 말씀묵상 · 중보기도와 같은 검색창 (제목 · 장소 · 모임장 · 소개).
      child: TextField(
        controller: _search,
        onChanged: vm.setQuery,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: '모임명을 입력하세요',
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

/// 2열 격자. 모든 카드가 같은 크기다 (이미지 높이는 폭에 맞추고, 글 영역은 고정 높이).
class _CardGrid extends StatelessWidget {
  const _CardGrid({required this.children});

  final List<Widget> children;

  static const gap = 12.0;

  /// 글 영역 높이: 참여 조건·비용 + 제목 2줄 + 날짜·시각.
  static const textHeight = 96.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final cols = TwoColumn.columnsFor(box.maxWidth);
        final width = (box.maxWidth - gap * (cols - 1)) / cols;
        final scale = MediaQuery.textScalerOf(context).scale(1);
        return GridView.count(
          padding: EdgeInsets.zero,
          crossAxisCount: cols,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          // 테두리 없는 카드라 위아래 간격을 좌우보다 넓혀 줄을 나눈다.
          mainAxisSpacing: gap * 1.75,
          crossAxisSpacing: gap,
          // 이미지 영역이 앱의 썸네일 비율(ImageRatio.cover) 그대로가 되도록 카드 높이를 맞춘다.
          childAspectRatio:
              width / (width / _ColorfulCard.imageRatio + textHeight * scale),
          children: children,
        );
      },
    );
  }
}

/// 모집이 끝난 모임의 상태: 지난 모임은 "종료", 정원이 찬 모임은 "마감". 모집 중이면 null.
String? seatStatus(Meeting m) => m.ended
    ? '종료'
    : m.isFull
    ? '마감'
    : null;

/// 알록달록: 테두리 없는 이미지 중심 카드.
/// 둥근 썸네일 왼쪽 위에 반투명 알약(D-N, 마감 · 종료), 오른쪽 위에 반투명 원 위의 하트.
/// 아래에는 작은 회색 줄(참여 조건 · 비용), 제목 두 줄, 달력 아이콘과 날짜 · 시각, 오른쪽 끝에 인원.
/// 정원이 0 이하인 모임은 인원 제한이 없는 것으로 보고 참여 인원만 보인다.
/// 장소는 상세에서 본다.
class _ColorfulCard extends StatelessWidget {
  const _ColorfulCard({
    required this.meeting,
    required this.me,
    required this.settings,
    this.onLike,
  });

  final Meeting meeting;
  final Member me;
  final MeetingSettings settings;

  /// 하트를 눌렀을 때 (누른 뒤의 상태). 앱 개발자는 교인이 아니라 null이다.
  final void Function(bool liked)? onLike;

  /// 이미지 영역의 가로:세로 비.
  static const imageRatio = meetingThumbRatio;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final m = meeting;
    final hue = Pastel.hue(Pastel.indexOf(m.id));
    final liked = m.likedByUser(me.id);
    final scale = MediaQuery.textScalerOf(context).scale(1);
    // 보조 글자(참여 조건 · 비용, 날짜)는 본문 글자색을 옅게 써서 제목과 구별한다.
    final soft = palette.muted.withValues(alpha: 0.62);
    // 정원이 0 이하면 인원 제한이 없는 모임이다.
    final limited = m.capacity > 0;
    Widget thumb = MeetingThumb(m);
    if (m.ended) {
      // 지난 모임은 흑백으로.
      thumb = ColorFiltered(colorFilter: _grayscale, child: thumb);
    }
    return InkWell(
      onTap: () => context.push(Routes.meeting(me.churchId, m.id)),
      borderRadius: BorderRadius.circular(AppRadius.control),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 이미지가 카드의 남는 높이를 채운다 (글 영역은 고정 높이).
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.control),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          hue.withValues(alpha: 0.85),
                          hue.withValues(alpha: 0.45),
                        ],
                      ),
                    ),
                  ),
                  thumb,
                  // D-N · 마감 · 종료: 왼쪽 위의 반투명 흰 알약 (하트 자리는 비운다, 좁으면 줄어든다).
                  Positioned(
                    left: 8,
                    top: 8,
                    right: 48,
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.topLeft,
                        child: _StatusPill(meeting: m),
                      ),
                    ),
                  ),
                  // 내가 신청한 모임: 왼쪽 아래의 "승인 중" · "승인 완료" 표시.
                  if (m.joinedBy(me.id) || m.pendingBy(me.id))
                    Positioned(
                      left: 8,
                      bottom: 8,
                      right: 8,
                      child: Align(
                        alignment: Alignment.bottomLeft,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.bottomLeft,
                          child: JoinedBadge(meeting: m, uid: me.id),
                        ),
                      ),
                    ),
                  if (settings.allowLikes)
                    Positioned(
                      right: 0,
                      top: 0,
                      // 툴팁 · 눌림 효과 없이 하트를 이미지 오른쪽 위에 둔다 (눌러서 바꾸는 것은 그대로).
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: onLike == null ? null : () => onLike!(!liked),
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          // 어떤 이미지 위에서도 보이게: 반투명 짙은 원 위에 하트를 둔다.
                          child: Container(
                            width: 32,
                            height: 32,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.black.withValues(alpha: 0.38),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.35),
                              ),
                            ),
                            child: LikeHeart(
                              liked: liked,
                              size: 18,
                              likedColor: AppColors.like,
                              unlikedColor: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          SizedBox(
            height: _CardGrid.textHeight * scale,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(2, 10, 2, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 참여 조건 · 비용: 작은 회색 한 줄.
                  Text(
                    '${m.needsApproval ? '모임장 승인' : '자유 참여'} · '
                    '${m.isFree ? '무료' : '유료'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: soft, fontSize: 12, height: 1.3),
                  ),
                  const SizedBox(height: 4),
                  // 제목은 한 줄이어도 두 줄 높이를 잡아 카드 모양을 맞춘다.
                  SizedBox(
                    height: 15 * 1.35 * 2 * scale,
                    child: Text(
                      m.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        height: 1.35,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  // 달력 아이콘 + 날짜(요일) · 시각, 오른쪽 끝에 인원 (정원이 있으면 참여/정원).
                  // 인원은 잘리지 않게 따로 두고, 좁으면 요일을 뺀다.
                  LayoutBuilder(
                    builder: (context, box) {
                      final when = box.maxWidth < 172 * scale
                          ? meetingDayTime(m.date)
                          : meetingCardWhen(m.date);
                      final style = TextStyle(
                        color: soft,
                        fontSize: 12.5,
                        height: 1.3,
                      );
                      // 모집 중이고 정원이 찬 모임만 인원을 빨갛게 (마감은 알약에도 보인다).
                      final full = limited && m.isFull && !m.ended;
                      return Row(
                        children: [
                          Icon(AppIcons.calendarBlank, size: 14, color: soft),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              when,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: style,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            AppIcons.user,
                            size: 13,
                            color: full ? AppColors.danger : soft,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            limited
                                ? '${m.joined}/${m.capacity}'
                                : '${m.joined}명',
                            maxLines: 1,
                            style: style.copyWith(
                              color: full ? AppColors.danger : soft,
                              fontWeight: full ? FontWeight.w700 : null,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 흑백 필터 (지난 모임 이미지).
  static const _grayscale = ColorFilter.matrix([
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0, 0, 0, 1, 0, //
  ]);
}

/// 썸네일 왼쪽 위의 반투명 흰 알약: 남은 날(D-N). 정원이 찬 모임은 옆에 빨간 "마감", 지난 모임은 "종료".
class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.meeting});

  final Meeting meeting;

  @override
  Widget build(BuildContext context) {
    final m = meeting;
    const ink = Color(0xFF191B2E);
    final dday = meetingDDay(m.date);
    final full = m.capacity > 0 && m.isFull;
    final parts = <Widget>[
      if (m.ended || dday == null)
        const Text(
          '종료',
          style: TextStyle(
            color: Color(0xFF4A4A58),
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        )
      else ...[
        Text(
          dday,
          style: TextStyle(
            // 7일 이내로 다가오면 붉게.
            color: meetingDDayNear(m.date) ? AppColors.danger : ink,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (full) ...[
          Container(
            width: 1,
            height: 10,
            margin: const EdgeInsets.symmetric(horizontal: 6),
            color: ink.withValues(alpha: 0.25),
          ),
          const Text(
            '마감',
            style: TextStyle(
              color: AppColors.danger,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ],
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.5)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Row(mainAxisSize: MainAxisSize.min, children: parts),
      ),
    );
  }
}

/// 아이콘 + 한 줄 글 (일자 · 시각, 장소).
class MeetingInfoLine extends StatelessWidget {
  const MeetingInfoLine(this.icon, this.text, {super.key});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final muted = context.palette.muted;
    return Row(
      children: [
        Icon(icon, size: 14, color: muted),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: muted, fontSize: 13, height: 1.3),
          ),
        ),
      ],
    );
  }
}

/// 남은 날 배지: 남은 자리 배지 오른쪽에 놓는 짙은 면의 작은 글씨.
class DDayBadge extends StatelessWidget {
  const DDayBadge({super.key, required this.label, this.near = false});

  final String label;

  /// 7일 이내로 다가온 모임: 글자를 붉게 (짙은 바탕에서 읽히는 밝은 빨강).
  final bool near;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        child: Text(
          label,
          style: TextStyle(
            color: near ? const Color(0xFFFF7B7B) : Colors.white,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}

/// 내가 신청한 모임 표시: 승인을 기다리면 "승인 중", 참여자가 되면 "승인 완료".
/// 미니멀하게: 흰 알약(D-N 알약과 같은 모양)에 상태 점 하나와 진한 글자. 어떤 썸네일 위에서도 또렷하다.
/// 승인 완료의 점만 앱의 그라데이션이고, 승인 중은 회색 점이다.
class JoinedBadge extends StatelessWidget {
  const JoinedBadge({super.key, required this.meeting, required this.uid});

  final Meeting meeting;
  final String uid;

  static const _ink = Color(0xFF191B2E);

  @override
  Widget build(BuildContext context) {
    final done = meeting.joinedBy(uid);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 6,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(7, 3, 9, 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: done ? AppDepth.brand(context) : null,
                color: done ? null : _ink.withValues(alpha: 0.3),
              ),
            ),
            const SizedBox(width: 5),
            Text(
              done ? '승인 완료' : '승인 중',
              style: TextStyle(
                color: done ? _ink : _ink.withValues(alpha: 0.7),
                fontSize: 12,
                fontWeight: FontWeight.w600,
                height: 1.25,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 입장 조건 배지: 썸네일 왼쪽 아래에 "모임장 승인" 또는 "자유 참여".
class JoinModeBadge extends StatelessWidget {
  const JoinModeBadge({super.key, required this.meeting});

  final Meeting meeting;

  @override
  Widget build(BuildContext context) {
    final approval = meeting.needsApproval;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              approval ? AppIcons.userCheck : AppIcons.user,
              size: 13,
              color: Colors.white,
            ),
            const SizedBox(width: 3),
            Text(
              approval ? '모임장 승인' : '자유 참여',
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class SeatBadge extends StatelessWidget {
  const SeatBadge({super.key, required this.meeting});

  final Meeting meeting;

  @override
  Widget build(BuildContext context) {
    final gray = meeting.ended || meeting.isFull;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: gray ? const Color(0xFF6B6B7B) : AppColors.danger,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        // 모집 중이면 사람 아이콘과 참여/정원, 끝났으면 "종료" · "마감".
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (seatStatus(meeting) == null) ...[
              const Icon(AppIcons.user, size: 13, color: Colors.white),
              const SizedBox(width: 3),
            ],
            Text(
              seatStatus(meeting) ?? '${meeting.joined}/${meeting.capacity}',
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

/// 심플: 구분선만 있는 글 중심 줄. 오른쪽 가장자리에 조회수 · 좋아요와 참여 인원.
class _MinimalRow extends StatelessWidget {
  const _MinimalRow({
    required this.meeting,
    required this.me,
    required this.settings,
    required this.last,
  });

  final Meeting meeting;
  final Member me;
  final MeetingSettings settings;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final m = meeting;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: () => context.push(Routes.meeting(me.churchId, m.id)),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              children: [
                // 썸네일 비율은 격자(카드)와 같다.
                SizedBox(
                  width: 148,
                  child: AspectRatio(
                    aspectRatio: meetingThumbRatio,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(
                            AppRadius.control,
                          ),
                          child: MeetingThumb(m),
                        ),
                        // 남은 자리와 D-N 배지는 격자처럼 썸네일 안쪽 왼쪽 위에 둔다 (좁으면 줄어든다).
                        Positioned(
                          left: 4,
                          top: 4,
                          right: 4,
                          child: Align(
                            alignment: Alignment.topLeft,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.topLeft,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SeatBadge(meeting: m),
                                  if (meetingDDay(m.date) case final d?) ...[
                                    const SizedBox(width: 4),
                                    DDayBadge(
                                      label: d,
                                      near: meetingDDayNear(m.date),
                                    ),
                                  ],
                                  if (m.joinedBy(me.id) ||
                                      m.pendingBy(me.id)) ...[
                                    const SizedBox(width: 4),
                                    JoinedBadge(meeting: m, uid: me.id),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                        // 입장 조건은 썸네일 왼쪽 아래 (좁으면 줄어든다).
                        Positioned(
                          left: 4,
                          bottom: 4,
                          right: 4,
                          child: Align(
                            alignment: Alignment.bottomLeft,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.bottomLeft,
                              child: JoinModeBadge(meeting: m),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  // 썸네일과 같은 높이: 제목은 위, 모임장은 아래.
                  child: SizedBox(
                    height: 148 / meetingThumbRatio,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      // 제목은 위, 일자 · 장소 · 회비 세 줄은 타일 아래에 붙는다.
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          m.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 16),
                        ),
                        // 일자 · 시각, 장소, 회비는 아이콘으로 구별한다.
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            MeetingInfoLine(
                              AppIcons.calendarDays,
                              meetingDayTime(m.date),
                            ),
                            if (m.place.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              MeetingInfoLine(AppIcons.mapPin, m.place),
                            ],
                            const SizedBox(height: 2),
                            MeetingInfoLine(AppIcons.wallet, meetingFee(m)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                StatIcons(
                  showViews: settings.showViews,
                  showLikeCount: settings.showLikeCount,
                  views: m.views,
                  likes: m.likes,
                  liked: m.likedByUser(me.id),
                ),
              ],
            ),
          ),
        ),
        if (!last) Divider(height: 1, color: context.cardEdge),
      ],
    );
  }
}
