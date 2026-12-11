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
import '../../../core/widgets/toast.dart';
import '../../home/view/content_widgets.dart';
import 'meeting_format.dart';
import '../../../data/models/member.dart';
import '../../../data/models/notice.dart';
import '../view_model/notice_view_models.dart';
import 'notice_widgets.dart';

/// 공지 보기 (교회 틀 밖의 전체 화면): 제목 · 글쓴이 · 올린 때와 본문(글과 이미지).
/// 공지를 다루는 사람에게는 위쪽에 수정 · 삭제 버튼이 있다.
class NoticeDetailPage extends StatelessWidget {
  const NoticeDetailPage({super.key, required this.me, required this.id});

  final Member me;
  final String id;

  @override
  Widget build(BuildContext context) {
    return ViewModelBuilder<NoticeDetailViewModel>(
      key: ValueKey('notice/${me.churchId}/$id'),
      create: (context) => NoticeDetailViewModel(
        AppScope.read(context).meetings,
        me.churchId,
        id,
      ),
      builder: (context, vm) => SubPage(
        title: '',
        barTitle: '공지사항',
        fallbackLocation: Routes.home(me.churchId),
        actions: [
          if (canManageNotices(me)) ...[
            IconButton(
              tooltip: '수정',
              icon: const Icon(AppIcons.pencilSimple),
              onPressed: () => context.push(Routes.editNotice(me.churchId, id)),
            ),
            IconButton(
              tooltip: '삭제',
              icon: const Icon(AppIcons.trash),
              onPressed: vm.busy ? null : () => _delete(context, vm),
            ),
          ],
        ],
        child: StreamBuilder<Notice?>(
          stream: vm.notice,
          builder: (context, snap) {
            if (snap.hasError) {
              return Center(child: Text('불러오지 못했습니다\n${snap.error}'));
            }
            if (snap.connectionState == ConnectionState.waiting) {
              return const Padding(
                padding: EdgeInsets.all(48),
                child: Center(child: AppLoader()),
              );
            }
            final n = snap.data;
            if (n == null) {
              return const Padding(
                padding: EdgeInsets.all(48),
                child: Center(child: Text('삭제된 공지')),
              );
            }
            final muted = context.palette.muted;
            return Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 썸네일: 눌러서 공지의 모든 이미지를 넘겨 본다.
                    if (n.imageUrl.isNotEmpty) ...[
                      MouseRegion(
                        cursor: SystemMouseCursors.zoomIn,
                        child: GestureDetector(
                          onTap: () =>
                              showNoticeImages(context, urls: n.allImages),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(
                              AppRadius.control,
                            ),
                            child: AspectRatio(
                              aspectRatio: meetingThumbRatio,
                              child: ContentImage(n.imageUrl),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                    ],
                    Text(
                      n.title,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      [fmtPosted(n.createdAt)]
                          .where((s) => s.isNotEmpty)
                          .join(' · '),
                      style: TextStyle(color: muted, fontSize: 13),
                    ),
                    const SizedBox(height: 16),
                    Divider(height: 1, color: context.cardEdge),
                    const SizedBox(height: 20),
                    NoticeBody(
                      blocks: n.blocks,
                      // 본문 이미지를 누르면 그 이미지부터 넘겨 본다.
                      onImageTap: (url) => showNoticeImages(
                        context,
                        urls: n.allImages,
                        initial: n.allImages.indexOf(url),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _delete(BuildContext context, NoticeDetailViewModel vm) async {
    if (!await confirmChange(
      context,
      title: '공지 삭제',
      confirmLabel: '삭제',
      danger: true,
    )) {
      return;
    }
    if (!context.mounted) return;
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    if (await vm.delete()) {
      router.canPop() ? router.pop() : router.go(Routes.home(me.churchId));
      showToastOn(messenger, '삭제했어요.');
    } else if (vm.error != null) {
      showToastOn(messenger, vm.error!);
    }
  }
}
