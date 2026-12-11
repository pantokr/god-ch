import '../../../core/widgets/app_loader.dart';
import '../../../core/icons.dart';

import 'package:flutter/material.dart';

import 'package:go_router/go_router.dart';

import '../../../app/app_scope.dart';
import '../../../app/routes.dart';
import '../../../core/format.dart';
import '../../../core/layout/page_frame.dart';
import '../../../core/layout/sidebar_scaffold.dart';
import '../../../core/mvvm/view_model_builder.dart';
import '../../../core/theme.dart';
import '../../../data/models/app_notification.dart';
import '../view_model/notifications_view_model.dart';
import '../../../data/models/reaction.dart';

/// 알림 탭: 내 알림 내역. 다른 화면처럼 상단 탭(뒤로가기 + 제목)이 있고,
/// 삭제는 상단의 "삭제"를 눌러 삭제 모드로 들어가 체크박스로 골라 한꺼번에 한다 (평소에는 줄에 삭제 표시가 없다).
/// 화면을 열면 읽지 않은 알림이 읽음 처리되어 버튼의 N · 숫자는 사라지지만, 알림은 지워지지 않고
/// 다음에 들어와도 그대로 볼 수 있다. 이번에 처음 본 알림에는 점과 굵은 글씨가 남아 새 것임을 알려 준다.
class NotificationsPage extends StatefulWidget {
  const NotificationsPage({
    super.key,
    this.pendingRequests = 0,
    this.onOpenRequests,
    this.onOpenMeeting,
    this.onOpenPost,
  });

  /// 승인을 기다리는 입장 요청 수. 0보다 크면 목록 맨 위에 안내가 나온다.
  final int pendingRequests;
  final VoidCallback? onOpenRequests;

  /// 모임 신청 알림을 눌렀을 때 그 모임을 연다 (교회 아이디, 모임 아이디).
  final void Function(String churchId, String meetingId)? onOpenMeeting;

  /// 내 기도제목 · 말씀묵상 글에 달린 댓글 · 좋아요 알림을 눌렀을 때 그 글을 연다 (교회 아이디, 글 종류, 글 아이디).
  final void Function(String churchId, String kind, String postId)? onOpenPost;

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  /// 삭제 모드: 켜져 있을 때만 줄마다 체크박스가 보인다.
  bool _selecting = false;
  final _selected = <String>{};

  void _setSelecting(bool on) => setState(() {
    _selecting = on;
    _selected.clear();
  });

  void _toggle(String id) => setState(() {
    if (!_selected.remove(id)) _selected.add(id);
  });

  Future<void> _deleteSelected(NotificationsViewModel vm) async {
    final ok = await vm.deleteMany(_selected.toList());
    if (ok && mounted) _setSelecting(false);
  }

  /// 상단 탭: 뒤로가기 + 제목, 오른쪽에 삭제 버튼.
  /// 삭제 모드에서는 취소 · 선택 수 · 전체 선택 · 삭제가 나온다.
  Widget _bar(
    BuildContext context,
    NotificationsViewModel vm,
    List<AppNotification> items,
  ) {
    final palette = context.palette;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final allSelected = items.isNotEmpty && _selected.length == items.length;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: dark ? palette.surface : Colors.white,
        border: Border(bottom: BorderSide(color: palette.border)),
      ),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: SidebarScaffold.menuBarHeight,
          child: Row(
            children: [
              IconButton(
                tooltip: _selecting ? '취소' : '돌아가기',
                icon: Icon(_selecting ? AppIcons.x : AppIcons.arrowLeft),
                onPressed: _selecting
                    ? () => _setSelecting(false)
                    : () => context.canPop()
                          ? context.pop()
                          : context.go(Routes.churches),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Text(
                    _selecting ? '${_selected.length}개 선택' : '알림',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontSize: 17),
                  ),
                ),
              ),
              if (_selecting) ...[
                TextButton(
                  onPressed: () => setState(() {
                    if (allSelected) {
                      _selected.clear();
                    } else {
                      _selected.addAll(items.map((n) => n.id));
                    }
                  }),
                  child: Text(allSelected ? '선택 해제' : '전체 선택'),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                  ),
                  onPressed: _selected.isEmpty || vm.busy
                      ? null
                      : () => _deleteSelected(vm),
                  child: const Text('삭제'),
                ),
              ] else if (items.isNotEmpty) ...[
                TextButton(
                  onPressed: vm.busy ? null : () => vm.markAllRead(items),
                  child: const Text('모두 읽음'),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                  ),
                  onPressed: () => _setSelecting(true),
                  child: const Text('삭제'),
                ),
              ],
              const SizedBox(width: 4),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pendingRequests = widget.pendingRequests;
    final onOpenRequests = widget.onOpenRequests;
    return ViewModelBuilder<NotificationsViewModel>(
      create: (context) =>
          NotificationsViewModel(AppScope.read(context).notifications),
      builder: (context, vm) => Scaffold(
        body: StreamBuilder<List<AppNotification>>(
          stream: vm.notifications,
          builder: (context, snap) {
            final items = snap.data ?? const <AppNotification>[];
            // 다른 곳에서 사라진 알림은 선택에서 뺀다.
            _selected.removeWhere((id) => !items.any((n) => n.id == id));
            return Column(
              children: [
                _bar(context, vm, items),
                Expanded(
                  child: SafeArea(
                    top: false,
                    child: SingleChildScrollView(
                      child: PageFrame(
                        inset: true,
                        verticalPadding: 16,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (pendingRequests > 0)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Card(
                                  child: ListTile(
                                    leading: Icon(
                                      AppIcons.userPlus,
                                      color: context.palette.brand,
                                    ),
                                    // 처리하지 않은 요청이 있는 동안 N 표시가 붙는다.
                                    title: Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            '신규 입장 요청 $pendingRequests건',
                                            style: const TextStyle(),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 1,
                                          ),
                                          decoration: BoxDecoration(
                                            color: context.palette.accent,
                                            borderRadius: BorderRadius.circular(
                                              99,
                                            ),
                                          ),
                                          child: const Text(
                                            'N',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    subtitle: const Text('회원 관리'),
                                    trailing: const Icon(AppIcons.caretRight),
                                    onTap: onOpenRequests,
                                  ),
                                ),
                              ),
                            if (snap.hasError)
                              Text('불러오지 못했습니다\n${snap.error}')
                            else if (!snap.hasData)
                              const Padding(
                                padding: EdgeInsets.all(48),
                                child: Center(child: AppLoader()),
                              )
                            else if (items.isEmpty)
                              Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(40),
                                  child: Center(
                                    child: Text(
                                      '알림이 없어요.',
                                      style: TextStyle(
                                        color: context.palette.muted,
                                      ),
                                    ),
                                  ),
                                ),
                              )
                            else
                              Card(
                                child: Column(
                                  children: [
                                    for (var i = 0; i < items.length; i++) ...[
                                      if (i > 0) const Divider(),
                                      _Row(
                                        item: items[i],
                                        isNew: !items[i].read,
                                        selecting: _selecting,
                                        selected: _selected.contains(
                                          items[i].id,
                                        ),
                                        onTap: () {
                                          final n = items[i];
                                          if (_selecting) return _toggle(n.id);
                                          vm.markRead(n);
                                          if (!n.hasTarget) return;
                                          final (kind, id) = n.target;
                                          // 알림은 페이지 스택에 남아 있어 뒤로가기로 돌아온다.
                                          kind == 'meeting'
                                              ? widget.onOpenMeeting?.call(
                                                  n.churchId,
                                                  id,
                                                )
                                              : widget.onOpenPost?.call(
                                                  n.churchId,
                                                  kind,
                                                  id,
                                                );
                                        },
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// 알림 종류의 동그라미: 반응은 그 반응 일러스트(🙏 · ❤️ · 💪), 댓글은 말풍선, 모임은 달력, 그 밖은 종.
/// 읽지 않은 알림은 오른쪽 위에 작은 점이 붙는다.
class _Badge extends StatelessWidget {
  const _Badge({required this.item, required this.isNew});

  final AppNotification item;
  final bool isNew;

  static const size = 40.0;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final Widget inner;
    final Color tone;
    switch (item.type) {
      case NotificationType.postLike:
        // 반응 일러스트: 중보기도 반응은 그 반응, 좋아요(이전 알림 포함)는 하트.
        final emoji =
            reactionTypes
                .where((r) => r.id == item.reaction)
                .firstOrNull
                ?.emoji ??
            '❤️';
        tone = palette.accent;
        inner = Text(emoji, style: const TextStyle(fontSize: 19, height: 1));
      case NotificationType.postComment:
        tone = palette.brand;
        inner = Icon(AppIcons.messageCircle, size: 19, color: tone);
      case NotificationType.meetingJoinRequest ||
          NotificationType.meetingApproved ||
          NotificationType.meetingRejected:
        tone = palette.brand;
        inner = Icon(AppIcons.calendarBlank, size: 19, color: tone);
      default:
        tone = palette.muted;
        inner = Icon(AppIcons.bell, size: 19, color: tone);
    }
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: tone.withValues(alpha: isNew ? 0.13 : 0.07),
            ),
            // 읽은 알림은 그림을 흐리게.
            child: Opacity(opacity: isNew ? 1 : 0.55, child: inner),
          ),
          if (isNew)
            Positioned(
              right: -1,
              top: -1,
              child: Container(
                width: 11,
                height: 11,
                decoration: BoxDecoration(
                  color: palette.brand,
                  shape: BoxShape.circle,
                  border: Border.all(color: palette.surface, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.item,
    required this.isNew,
    required this.selecting,
    required this.selected,
    required this.onTap,
  });

  final AppNotification item;

  /// 이 화면에서 처음 본 알림이면 점과 진한 글씨로 보인다.
  final bool isNew;

  /// 삭제 모드일 때만 체크박스가 보이고, 줄을 누르면 선택이 바뀐다.
  final bool selecting;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    // 테마의 보조 글자색이 본문색과 같아서, 읽은 알림은 본문색을 흐리게 한 회색을 따로 쓴다.
    final gray = palette.ink.withValues(alpha: 0.4);
    // "유형 · 글 제목" 꼴이면 유형은 왼쪽 동그라미가 알리므로 글 제목만 보인다.
    final title = item.titleParts?.$2 ?? item.displayTitle;
    final body = item.displayBody;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.fromLTRB(selecting ? 4 : 16, 14, 16, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (selecting)
              SizedBox(
                width: 40,
                height: 24,
                child: Checkbox(value: selected, onChanged: (_) => onTap()),
              )
            else ...[
              _Badge(item: item, isNew: isNew),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (title.isNotEmpty)
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      // 안 읽은 알림은 기본 글자색(흐리지 않음), 읽은 알림은 회색.
                      style: TextStyle(
                        color: isNew ? null : gray,
                        height: 1.35,
                      ),
                    ),
                  if (body.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      body,
                      style: TextStyle(
                        color: isNew
                            ? palette.ink.withValues(alpha: 0.7)
                            : gray,
                        fontSize: 13.5,
                        height: 1.35,
                      ),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    fmtPosted(item.createdAt),
                    style: TextStyle(
                      color: isNew ? palette.muted : gray,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            if (!selecting && item.hasTarget)
              Icon(AppIcons.caretRight, size: 18, color: palette.muted),
          ],
        ),
      ),
    );
  }
}
