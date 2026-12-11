import '../../../core/widgets/app_loader.dart';

import 'package:flutter/material.dart';

import '../../../core/widgets/toast.dart';

import '../../../data/models/person_card.dart';
import '../../people/view/person_avatar.dart';
import '../../people/view/person_row.dart';
import '../../people/view/person_popup.dart';

import 'package:go_router/go_router.dart';

import '../../../app/app_scope.dart';
import '../../../app/routes.dart';
import '../../../core/widgets/like_button.dart';
import '../../../core/widgets/trash_icon.dart';
import '../../../core/icons.dart';
import '../../../core/layout/confirm_dialog.dart';
import '../../../core/layout/sub_page.dart';
import '../../../core/mvvm/view_model_builder.dart';
import '../../../core/theme.dart';
import '../../../data/models/permission.dart';
import '../../../data/models/meeting.dart';
import '../../../data/models/member.dart';
import '../view_model/meeting_detail_view_model.dart';
import 'meeting_comments_card.dart';
import 'meeting_form.dart';
import 'meeting_format.dart';
import '../../../core/format.dart';
import '../../home/view/post_meta.dart';
import 'meetings_page.dart' show seatStatus;
import '../../../core/image_ratio.dart';

/// 주소 `/churches/:cid/meeting/:id`: 모임 상세. 정보 · 소개 · 참여 · 반응이 분리된 카드로 보인다.
/// 모임장과 교역자는 고치고 지울 수 있고, 다른 교인은 참여를 신청하거나 취소한다.
class MeetingDetailPage extends StatelessWidget {
  const MeetingDetailPage({super.key, required this.me, required this.id});

  final Member me;
  final String id;

  @override
  Widget build(BuildContext context) {
    final back = Routes.section(me.churchId, ChurchSection.meetings);
    return ViewModelBuilder<MeetingDetailViewModel>(
      key: ValueKey('meeting/$id'),
      create: (context) => MeetingDetailViewModel(
        AppScope.read(context).meetings,
        me.churchId,
        id,
      ),
      builder: (context, vm) => StreamBuilder<Meeting?>(
        stream: vm.meeting,
        builder: (context, snap) {
          final m = snap.data;
          if (m == null) {
            return SubPage(
              title: '모임',
              fallbackLocation: back,
              child: snap.connectionState == ConnectionState.waiting
                  ? const Padding(
                      padding: EdgeInsets.all(48),
                      child: Center(child: AppLoader()),
                    )
                  : const Card(
                      child: Padding(
                        padding: EdgeInsets.all(48),
                        child: Center(child: Text('볼 수 없는 모임입니다.')),
                      ),
                    ),
            );
          }
          final canManage =
              m.leaderId == me.id || me.canAll(Permission.meetingManage);
          return SubPage(
            title: m.title,
            fallbackLocation: back,
            actions: [
              if (canManage) ...[
                TextButton.icon(
                  icon: const Icon(AppIcons.pencilSimple, size: 18),
                  label: const Text('수정'),
                  onPressed: () => _edit(context, vm, m),
                ),
                TextButton.icon(
                  style: TrashIcon.textStyle(context),
                  icon: const TrashIcon(),
                  label: const Text('삭제'),
                  onPressed: () => _delete(context, vm, m, back),
                ),
              ],
            ],
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 사진 · 제목 · 소개 → 일시 · 장소 정보 → 참여 → 모임장(좋아요 · 조회수 포함) → 댓글.
                _InfoCard(meeting: m, churchId: me.churchId),
                const SizedBox(height: 12),
                _InfoCard(meeting: m, churchId: me.churchId, details: true),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: _JoinCard(meeting: m, me: me, vm: vm),
                  ),
                ),
                const SizedBox(height: 12),
                _LeaderCard(meeting: m, churchId: me.churchId, me: me, vm: vm),
                const SizedBox(height: 12),
                MeetingCommentsCard(
                  meetingId: m.id,
                  me: me,
                  canWrite: vm.settings.allowComments,
                  publicList: vm.settings.commentsPublic,
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _edit(
    BuildContext context,
    MeetingDetailViewModel vm,
    Meeting m,
  ) async {
    final result = await showMeetingForm(
      context,
      initial: m,
      me: me,
      upload: vm.uploadImage,
    );
    if (result == null || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    if (!await vm.update(m, result) && vm.error != null) {
      showToastOn(messenger, vm.error!);
    }
  }

  Future<void> _delete(
    BuildContext context,
    MeetingDetailViewModel vm,
    Meeting m,
    String back,
  ) async {
    final router = GoRouter.of(context);
    final ok = await confirmChange(
      context,
      title: '모임 삭제',
      body: '"${m.title}"을(를) 삭제할까요?',
      confirmLabel: '삭제',
      danger: true,
    );
    if (!ok) return;
    if (await vm.delete()) {
      router.canPop() ? router.pop() : router.go(back);
    }
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.meeting,
    required this.churchId,
    this.details = false,
  });

  final Meeting meeting;
  final String churchId;

  /// true이면 일시 · 장소 · 회비 · 입장 조건 카드, 아니면 사진 · 제목 · 모임장 카드.
  final bool details;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final m = meeting;
    Widget row(IconData icon, String label, String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: palette.muted),
          const SizedBox(width: 10),
          SizedBox(
            // 글씨가 커져도 라벨이 값에 맞닿지 않게 칸 너비가 글씨 배율을 따르고, 사이에 여백을 둔다.
            width: MediaQuery.textScalerOf(context).scale(72) + 8,
            child: Text(label, style: TextStyle(color: palette.muted)),
          ),
          Expanded(child: Text(text)),
        ],
      ),
    );
    if (details) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              row(
                AppIcons.calendarDays,
                m.isPeriod ? '기간' : '일시',
                meetingWhenOf(m, twoLines: true),
              ),
              if (m.place.isNotEmpty) row(AppIcons.mapPin, '장소', m.place),
              row(AppIcons.wallet, '회비', meetingFee(m)),
              row(
                AppIcons.userCheck,
                '입장 조건',
                m.needsApproval ? '모임장 승인' : '자유 참여',
              ),
            ],
          ),
        ),
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 사진이 없어도 목록처럼 기본 이미지 칸을 보여준다.
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.control),
              child: AspectRatio(
                aspectRatio: ImageRatio.cover,
                child: MeetingThumb(m),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              m.title,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w400),
            ),
            if (m.description.isNotEmpty) ...[
              const SizedBox(height: 28),
              SelectableText(
                m.description,
                style: const TextStyle(height: 1.6),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 참여: 인원 막대와 신청 · 취소 버튼.
class _JoinCard extends StatelessWidget {
  const _JoinCard({required this.meeting, required this.me, required this.vm});

  final Meeting meeting;
  final Member me;
  final MeetingDetailViewModel vm;

  /// 참여 · 신청 · 취소를 처리하고 결과를 토스트로 알린다 (실패 문구는 카드 안에 보인다).
  Future<void> _toggle(BuildContext context, {required bool join}) async {
    final messenger = ScaffoldMessenger.of(context);
    final m = meeting;
    final wasPending = m.pendingBy(me.id);
    final asksApproval = join && m.needsApproval && m.leaderId != me.id;
    final ok = await vm.setJoined(m, join, applicantName: me.name);
    if (!ok) return;
    showToastOn(
      messenger,
      join
          ? (asksApproval ? '참여를 신청했어요' : '모임에 참여했어요')
          : (wasPending ? '신청을 취소했어요' : '참여를 취소했어요'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final m = meeting;
    final joined = m.joinedBy(me.id);
    final pending = m.pendingBy(me.id);
    final isLeader = m.leaderId == me.id;
    final Widget button;
    if (me.isOperatorView) {
      button = const SizedBox.shrink();
    } else if (!me.can(Permission.meetingJoin)) {
      button = const OutlinedButton(onPressed: null, child: Text('참여 권한 없음'));
    } else if (joined) {
      button = OutlinedButton(
        // 이미 지난(종료된) 모임은 참여를 취소할 수 없다.
        onPressed: vm.busy || m.ended
            ? null
            : () => _toggle(context, join: false),
        style: OutlinedButton.styleFrom(
          foregroundColor: Theme.of(context).colorScheme.error,
        ),
        child: const Text('참여 취소'),
      );
    } else if (pending) {
      // 모임장 승인 대기 중: 신청을 취소할 수 있다.
      button = OutlinedButton(
        onPressed: vm.busy || m.ended
            ? null
            : () => _toggle(context, join: false),
        style: OutlinedButton.styleFrom(
          foregroundColor: Theme.of(context).colorScheme.error,
        ),
        child: const Text('신청 취소'),
      );
    } else if (!m.openTo(
      isStaff: me.isStaff,
      affiliationIds: me.affiliationIds,
    )) {
      // 공개 범위(소속) 밖의 교인은 참여할 수 없다.
      button = const OutlinedButton(onPressed: null, child: Text('소속 전용'));
    } else {
      button = FilledButton(
        onPressed: vm.busy || m.isFull || m.ended
            ? null
            : () => _toggle(context, join: true),
        child: Text(
          m.ended
              ? '종료'
              : m.isFull
              ? '마감'
              : '참여 신청',
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(AppIcons.usersThree, size: 18, color: context.palette.accent),
            const SizedBox(width: 8),
            Text(
              ['참여 ${m.joined}/${m.capacity}명', ?seatStatus(m)].join(' · '),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ],
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: m.capacity == 0 ? 0 : m.joined / m.capacity),
            duration: const Duration(milliseconds: 400),
            curve: Curves.easeOutCubic,
            builder: (context, value, _) =>
                LinearProgressIndicator(value: value, minHeight: 8),
          ),
        ),
        // 내 참여 상태: 참여하거나 신청하면 카드 안에 면이 나타나고, 취소하면 사라진다.
        if (!me.isOperatorView)
          AnimatedSize(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: ScaleTransition(
                  scale: Tween(begin: 0.94, end: 1.0).animate(animation),
                  child: child,
                ),
              ),
              child: joined
                  ? _MyStatus(
                      key: ValueKey(m.ended ? 'done' : 'joined'),
                      label: m.ended ? '참여 완료' : '참여 예정',
                      icon: AppIcons.checkCircleFill,
                      color: context.palette.accent,
                    )
                  : pending
                  ? const _MyStatus(
                      key: ValueKey('pending'),
                      label: '승인 대기',
                      icon: AppIcons.hourglassHigh,
                      color: AppColors.crown,
                    )
                  : const SizedBox.shrink(key: ValueKey('none')),
            ),
          ),
        if (vm.error != null) ...[
          const SizedBox(height: 8),
          Text(
            vm.error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
        const SizedBox(height: 14),
        button,
        // 모임장과 승인 권한이 있는 사람(교회 관리자 포함)에게만: 승인을 기다리는 신청자 목록.
        if ((isLeader || me.canAll(Permission.meetingParticipants)) &&
            m.pendingIds.isNotEmpty) ...[
          const SizedBox(height: 20),
          _PendingRequests(meeting: m, me: me, vm: vm),
        ],
        // 모임장 · 교회 운영자에게만: 참여자 목록 페이지로 가는 줄.
        if ((isLeader ||
                me.isOperatorView ||
                me.canAll(Permission.meetingParticipants)) &&
            m.participantIds.isNotEmpty) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () =>
                context.push(Routes.meetingParticipants(me.churchId, m.id)),
            icon: const Icon(AppIcons.usersThree, size: 18),
            label: Text('참여자 ${m.participantIds.length}명'),
          ),
        ],
      ],
    );
  }
}

/// 내 참여 상태 면 (승인 대기 · 참여 예정 · 참여 완료): 색 있는 면에 아이콘과 상태.
class _MyStatus extends StatelessWidget {
  const _MyStatus({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
  });

  final String label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 10),
            Text(label, style: TextStyle(color: color, fontSize: 15)),
          ],
        ),
      ),
    );
  }
}

/// 모임장 정보 카드: 프로필 · 이름과 등록일이 한 줄에 나란히, 그 아래 조회수, 맨 아래 좋아요
/// (중보기도 · 말씀묵상 상세의 작성 정보 카드와 같은 모양).
class _LeaderCard extends StatelessWidget {
  const _LeaderCard({
    required this.meeting,
    required this.churchId,
    required this.me,
    required this.vm,
  });

  final Meeting meeting;
  final String churchId;
  final Member me;
  final MeetingDetailViewModel vm;

  @override
  Widget build(BuildContext context) {
    final m = meeting;
    final liked = m.likedByUser(me.id);
    return PostInfoCard(
      meta: PostMeta(
        churchId: churchId,
        author: PostAuthor(
          avatar: PersonTap(
            churchId: churchId,
            uid: m.leaderId,
            name: m.leaderName,
            child: PersonAvatar(
              churchId: churchId,
              uid: m.leaderId,
              name: m.leaderName.isEmpty ? '?' : m.leaderName,
              radius: PostAuthor.avatarRadius,
            ),
          ),
          name: PersonTap(
            churchId: churchId,
            uid: m.leaderId,
            name: m.leaderName,
            child: Text(
              m.leaderName.isEmpty ? '이름 없음' : m.leaderName,
              style: PostAuthor.nameStyle(context),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        date: fmtPosted(m.createdAt),
        views: vm.settings.showViews ? m.views : null,
        isPrivate: false,
        // 공개 여부(공개 · 교역자 전용)는 없고, 공개 범위(소속)만 보인다.
        showPrivacy: false,
        affiliationIds: m.affiliationIds,
      ),
      footer: vm.settings.allowLikes
          ? LikeButton(
              liked: liked,
              count: m.likes,
              showCount: vm.settings.showLikeCount,
              onTap: me.isOperatorView ? null : () => vm.setLike(!liked),
            )
          : null,
    );
  }
}

/// 상세에서 바로 처리할 수 있게 보여 주는 승인 대기 인원 (나머지는 참여자 페이지에서 처리한다).
const _pendingPreview = 3;

/// 승인을 기다리는 참여 신청자 목록(모임장 전용): 이름과 승인 · 거절 버튼.
class _PendingRequests extends StatelessWidget {
  const _PendingRequests({
    required this.meeting,
    required this.me,
    required this.vm,
  });

  final Meeting meeting;
  final Member me;
  final MeetingDetailViewModel vm;

  @override
  Widget build(BuildContext context) {
    final m = meeting;
    final palette = context.palette;
    return StreamBuilder<List<PersonCard>>(
      stream: AppScope.read(context).people.people(me.churchId),
      builder: (context, snap) {
        final cards = {
          for (final p in snap.data ?? const <PersonCard>[]) p.id: p,
        };
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('승인 대기 ${m.pendingIds.length}명', style: const TextStyle()),
            const SizedBox(height: 8),
            // 대기자가 많아져도 화면이 끝없이 늘어나지 않게 앞의 몇 명만 보인다.
            for (final uid in m.pendingIds.take(_pendingPreview))
              PersonRow(
                churchId: me.churchId,
                uid: uid,
                card: cards[uid],
                trailing: [
                  TextButton(
                    onPressed: vm.busy || m.ended
                        ? null
                        : () => vm.reject(m, uid),
                    style: TextButton.styleFrom(foregroundColor: palette.muted),
                    child: const Text('거절'),
                  ),
                  FilledButton(
                    // 정원이 찼거나 종료된 모임은 승인할 수 없다.
                    onPressed: vm.busy || m.isFull || m.ended
                        ? null
                        : () => vm.approve(m, uid),
                    child: const Text('승인'),
                  ),
                  const SizedBox(width: 8),
                ],
              ),
            if (m.pendingIds.length > _pendingPreview)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => context.push(
                    Routes.meetingParticipants(me.churchId, m.id),
                  ),
                  child: Text(
                    '더보기 (+${m.pendingIds.length - _pendingPreview})',
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
