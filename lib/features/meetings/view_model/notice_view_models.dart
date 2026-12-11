import 'dart:typed_data';

import '../../../core/mvvm/view_model.dart';
import '../../../data/models/meeting_settings.dart';
import '../../../data/models/member.dart';
import '../../../data/models/notice.dart';
import '../../../data/models/permission.dart';
import '../data/meeting_repository.dart';
import '../data/notice_repository.dart';

/// 공지사항을 쓰고 고치고 지울 수 있는가: 일정 관리 권한이 있고 범위가 전체인 사람
/// (`firestore.rules`의 notices 규칙 `isAll(교회, 'meeting.manage')`와 같다).
bool canManageNotices(Member me) => me.canAll(Permission.meetingManage);

/// 공지 목록과 모임 일정 설정(공지 표시 여부). 모임 일정 화면의 공지 영역과 공지사항 관리가 쓴다.
class NoticeListViewModel extends ViewModel {
  NoticeListViewModel(MeetingRepository repo, this.churchId)
    : _notices = repo.notices,
      items = repo.notices.latest(churchId),
      visible = repo.notices.publishedLatest(churchId),
      settings = repo.settings(churchId);

  final NoticeRepository _notices;
  final String churchId;

  /// 모든 공지 (게시 · 비게시): 공지사항 관리 전용.
  final Stream<List<Notice>> items;

  /// 게시된 공지: 모임 일정 화면의 공지 영역.
  final Stream<List<Notice>> visible;
  final Stream<MeetingSettings> settings;

  Future<bool> delete(String id) => run(() => _notices.delete(churchId, id));

  Future<bool> setPublished(String id, bool published) => run(
    () => _notices.setPublished(churchId, id, published),
    blocking: false,
  );
}

/// 공지 한 건 보기.
class NoticeDetailViewModel extends ViewModel {
  NoticeDetailViewModel(MeetingRepository repo, this.churchId, this.id)
    : _notices = repo.notices,
      notice = repo.notices.one(churchId, id);

  final NoticeRepository _notices;
  final String churchId;
  final String id;
  final Stream<Notice?> notice;

  Future<bool> delete() => run(() => _notices.delete(churchId, id));
}

/// 공지 작성 · 수정. [existing]이 있으면 수정이다.
class NoticeEditorViewModel extends ViewModel {
  NoticeEditorViewModel(MeetingRepository repo, this.me, {this.existing})
    : _notices = repo.notices;

  final NoticeRepository _notices;
  final Member me;
  final Notice? existing;

  bool get isEditing => existing != null;
  bool get canWrite => canManageNotices(me);

  bool _uploading = false;

  /// 이미지를 올리는 중인가 (저장 버튼을 막는다).
  bool get uploading => _uploading;

  Future<bool> save({
    required String title,
    required List<NoticeBlock> blocks,
    String imageUrl = '',
  }) {
    final e = existing;
    return run(
      () => e == null
          ? _notices.create(
              me.churchId,
              authorName: me.name,
              title: title,
              blocks: blocks,
              imageUrl: imageUrl,
            )
          : _notices.update(
              me.churchId,
              e.id,
              title: title,
              blocks: blocks,
              imageUrl: imageUrl,
            ),
    );
  }

  /// 본문 이미지 올리기 ([cover]면 썸네일 비율로 잘라 올린다). 실패하면 null이고 [error]에 까닭이 남는다.
  Future<String?> uploadImage(Uint8List bytes, {bool cover = false}) async {
    String? url;
    _uploading = true;
    notifyListeners();
    await run(
      () async => url = cover
          ? await _notices.uploadCover(me.churchId, bytes)
          : await _notices.uploadImage(me.churchId, bytes),
      blocking: false,
    );
    _uploading = false;
    notifyListeners();
    return url;
  }
}
