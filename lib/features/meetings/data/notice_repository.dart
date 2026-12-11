import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/app_exception.dart';
import '../../../data/firestore_codec.dart';
import '../../../data/firestore_paths.dart';
import '../../../data/models/notice.dart';
import '../../auth/data/auth_repository.dart';
import '../../home/data/content_repository.dart';
import '../../../core/image_ratio.dart';

/// 모임 일정 공지사항을 읽고 쓴다 (`churches/{id}/notices`, 이미지는 Storage `churches/{id}/notices`).
/// 쓰기는 일정 관리(전체) 권한이 있는 사람만 하고, `firestore.rules`가 같은 기준으로 막는다.
class NoticeRepository {
  NoticeRepository(this._paths, this._auth, this._contents);

  final FirestorePaths _paths;
  final AuthRepository _auth;
  final ContentRepository _contents;

  CollectionReference<Json> _col(String churchId) =>
      _paths.church(churchId).collection('notices');

  /// 최신 공지가 위 (작성 시각 하나로만 정렬하므로 복합 색인이 필요 없다).
  Stream<List<Notice>> latest(String churchId, {int limit = 50}) =>
      _col(churchId)
          .orderBy('createdAt', descending: true)
          .limit(limit)
          .snapshots()
          .map((s) => [for (final d in s.docs) Notice.fromDoc(d)]);

  /// 게시된 공지만, 최신이 위. 교인에게 보이는 목록이다 (`published == true`만 읽도록 규칙이 막는다).
  /// 조건 하나로만 묻고(복합 색인 없이) 작성 시각 정렬은 여기서 한다.
  Stream<List<Notice>> publishedLatest(String churchId, {int limit = 100}) =>
      _col(churchId)
          .where('published', isEqualTo: true)
          .limit(limit)
          .snapshots()
          .map((s) {
            final list = [for (final d in s.docs) Notice.fromDoc(d)];
            list.sort(
              (a, b) => (b.createdAt ?? DateTime.now()).compareTo(
                a.createdAt ?? DateTime.now(),
              ),
            );
            return list;
          });

  /// 공지 한 건. 지워졌거나 없으면 null.
  Stream<Notice?> one(String churchId, String id) =>
      _col(churchId)
          .doc(id)
          .snapshots()
          .map((s) => s.exists ? Notice.fromDoc(s) : null);

  Future<Notice?> load(String churchId, String id) async {
    final s = await _col(churchId).doc(id).get();
    return s.exists ? Notice.fromDoc(s) : null;
  }

  /// 본문에 넣을 이미지를 올리고 주소를 돌려준다 (긴 변 1600px로 줄인 JPEG).
  Future<String> uploadImage(String churchId, Uint8List bytes) =>
      _contents.uploadImageTo('churches/$churchId/notices', bytes: bytes);

  /// 공지 썸네일을 앱의 썸네일 비율([ImageRatio.cover])로 잘라 올린다 (모임 썸네일과 같은 크기).
  Future<String> uploadCover(String churchId, Uint8List bytes) =>
      _contents.uploadThumbnailTo(
        'churches/$churchId/notices',
        bytes: bytes,
        size: 512,
        aspectRatio: ImageRatio.cover,
      );

  /// 제목 · 본문을 다듬고 검사한다. 빈 글 덩어리는 빼고, 이어진 글 덩어리는 한 덩어리로 합친다.
  (String, List<Map<String, String>>) _check(
    String title,
    List<NoticeBlock> blocks,
  ) {
    final t = title.trim();
    if (t.isEmpty) throw const AppException('제목을 입력해 주세요.');
    if (t.length > Notice.maxTitle) {
      throw AppException('제목은 ${Notice.maxTitle}자까지 쓸 수 있어요.');
    }
    final clean = normalizeNoticeBlocks(blocks);
    if (clean.isEmpty) throw const AppException('내용을 입력해 주세요.');
    if (clean.length > Notice.maxBlocks) {
      throw const AppException('본문이 너무 길어요.');
    }
    if (clean.where((b) => b.isImage).length > Notice.maxImages) {
      throw AppException('이미지는 ${Notice.maxImages}장까지 넣을 수 있어요.');
    }
    if (clean.any((b) => !b.isImage && b.text!.length > Notice.maxText)) {
      throw AppException('글은 이미지 사이마다 ${Notice.maxText}자까지 쓸 수 있어요.');
    }
    return (t, [for (final b in clean) b.toMap()]);
  }

  Future<void> create(
    String churchId, {
    required String authorName,
    required String title,
    required List<NoticeBlock> blocks,
    String imageUrl = '',
  }) {
    final (t, body) = _check(title, blocks);
    return _col(churchId).add({
      'title': t,
      'blocks': body,
      'imageUrl': imageUrl,
      // 새 공지는 게시된 채로 시작한다 (게시 상태는 공지사항 관리에서 바꾼다).
      'published': true,
      'authorId': _auth.uid,
      'authorName': authorName,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> update(
    String churchId,
    String id, {
    required String title,
    required List<NoticeBlock> blocks,
    String imageUrl = '',
  }) {
    final (t, body) = _check(title, blocks);
    return _col(churchId).doc(id).update({
      'title': t,
      'blocks': body,
      'imageUrl': imageUrl,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// 게시 상태만 바꾼다 (게시 ↔ 비게시). 수정 시각은 건드리지 않는다.
  Future<void> setPublished(String churchId, String id, bool published) =>
      _col(churchId).doc(id).update({'published': published});

  Future<void> delete(String churchId, String id) =>
      _col(churchId).doc(id).delete();
}

/// 저장할 본문 모양으로 다듬는다: 글의 앞뒤 빈 줄을 걷어 내고, 빈 글은 빼고, 이어진 글은 줄을 바꿔 합친다.
List<NoticeBlock> normalizeNoticeBlocks(List<NoticeBlock> blocks) {
  final out = <NoticeBlock>[];
  for (final b in blocks) {
    if (b.isImage) {
      out.add(b);
      continue;
    }
    final text = b.text!.replaceAll(RegExp(r'^\s*\n|\n\s*$'), '').trimRight();
    if (text.trim().isEmpty) continue;
    if (out.isNotEmpty && !out.last.isImage) {
      out[out.length - 1] = NoticeBlock.text('${out.last.text}\n$text');
    } else {
      out.add(NoticeBlock.text(text));
    }
  }
  return out;
}
