import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_scope.dart';
import '../../../app/routes.dart';
import '../../../core/format.dart';
import '../../../core/icons.dart';
import '../../../core/layout/confirm_dialog.dart';
import '../../../core/layout/page_frame.dart';
import '../../../core/layout/responsive.dart';
import '../../../core/mvvm/view_model_builder.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/create_fab.dart';
import '../../../core/widgets/toast.dart';
import '../../../data/models/meeting_settings.dart';
import '../../../data/models/member.dart';
import '../../../data/models/notice.dart';
import '../../home/view/content_widgets.dart';
import '../view_model/notice_view_models.dart';
import 'meeting_format.dart';

/// 공지사항 관리 (왼쪽 메뉴, 일정 관리 권한이 전체인 사람): 공지 목록과 작성 · 수정 · 삭제.
/// 공지는 모임 일정 화면의 검색 필드 아래에 최신순으로 보인다 (모임 일정 설정의 공지 표시가 켜져 있을 때).
class NoticeManagePage extends StatelessWidget {
  const NoticeManagePage({super.key, required this.me});

  final Member me;

  @override
  Widget build(BuildContext context) {
    return ViewModelBuilder<NoticeListViewModel>(
      key: ValueKey('notice-manage/${me.churchId}'),
      create: (context) =>
          NoticeListViewModel(AppScope.read(context).meetings, me.churchId),
      builder: (context, vm) => Stack(
        fit: StackFit.expand,
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: CreateFab.clearance),
            child: PageFrame(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 공지 표시가 꺼져 있으면 목록 위에 한 줄로 알린다.
                  StreamBuilder<MeetingSettings>(
                    stream: vm.settings,
                    builder: (context, snap) => snap.data?.showNotices == false
                        ? Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Gutter(
                              child: Text(
                                '공지 표시 꺼짐 (모임 일정 설정)',
                                style: TextStyle(
                                  color: context.palette.muted,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                  StreamBuilder<List<Notice>>(
                    stream: vm.items,
                    builder: (context, snap) {
                      if (snap.hasError) {
                        return EmptyHint('불러오지 못했습니다\n${snap.error}');
                      }
                      final items = snap.data;
                      if (items == null) {
                        return const Padding(
                          padding: EdgeInsets.all(48),
                          child: Center(child: AppLoader()),
                        );
                      }
                      if (items.isEmpty) return const EmptyHint('공지 없음');
                      return Card(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var i = 0; i < items.length; i++) ...[
                              if (i > 0)
                                Divider(height: 1, color: context.cardEdge),
                              _NoticeRow(
                                notice: items[i],
                                me: me,
                                onPublish: (v) =>
                                    vm.setPublished(items[i].id, v),
                                onDelete: vm.busy
                                    ? null
                                    : () => _delete(context, vm, items[i]),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            right: 16,
            bottom: 16 + MediaQuery.paddingOf(context).bottom,
            child: CreateFab(
              label: '공지 작성',
              onTap: () => context.push(Routes.newNotice(me.churchId)),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _delete(
    BuildContext context,
    NoticeListViewModel vm,
    Notice n,
  ) async {
    if (!await confirmChange(
      context,
      title: '공지 삭제',
      body: n.title,
      confirmLabel: '삭제',
      danger: true,
    )) {
      return;
    }
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    if (await vm.delete(n.id)) {
      showToastOn(messenger, '삭제했어요.');
    } else if (vm.error != null) {
      showToastOn(messenger, vm.error!);
    }
  }
}

/// 공지 한 줄: 썸네일 · 제목 · 올린 때, 오른쪽에 게시 상태 스위치 · 수정 · 삭제. 줄을 누르면 공지 보기가 열린다.
/// 공지사항 관리에서 정하는 것은 글마다의 게시 상태(게시 · 비게시)다.
class _NoticeRow extends StatelessWidget {
  const _NoticeRow({
    required this.notice,
    required this.me,
    required this.onPublish,
    this.onDelete,
  });

  final Notice notice;
  final Member me;
  final ValueChanged<bool> onPublish;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final muted = context.palette.muted;
    final n = notice;
    return InkWell(
      onTap: () => context.push(Routes.notice(me.churchId, n.id)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 4, 10),
        child: Row(
          children: [
            if (n.imageUrl.isNotEmpty) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.control),
                child: SizedBox(
                  width: 56,
                  child: AspectRatio(
                    aspectRatio: meetingThumbRatio,
                    child: ContentImage(n.imageUrl),
                  ),
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    n.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          [fmtPosted(n.createdAt)]
                              .where((s) => s.isNotEmpty)
                              .join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: muted, fontSize: 12),
                        ),
                      ),
                      if (n.hasImage) ...[
                        const SizedBox(width: 6),
                        Icon(AppIcons.image, size: 13, color: muted),
                      ],
                      if (!n.published) ...[
                        const SizedBox(width: 6),
                        Text(
                          '비게시',
                          style: TextStyle(
                            color: AppColors.danger,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            Tooltip(
              message: n.published ? '게시 중' : '비게시',
              child: Switch(value: n.published, onChanged: onPublish),
            ),
            IconButton(
              tooltip: '수정',
              icon: const Icon(AppIcons.pencilSimple, size: 20),
              onPressed: () =>
                  context.push(Routes.editNotice(me.churchId, n.id)),
            ),
            IconButton(
              tooltip: '삭제',
              icon: const Icon(AppIcons.trash, size: 20),
              onPressed: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}
