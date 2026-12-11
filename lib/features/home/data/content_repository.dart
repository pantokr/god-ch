import '../../../data/models/activity_log.dart';
import '../../activity/data/activity_log_repository.dart';

import 'dart:async';

import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../data/shared_stream.dart';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:image/image.dart' as img;

import '../../../core/app_exception.dart';
import '../../../data/firestore_codec.dart';
import '../../../data/firestore_paths.dart';
import '../../notifications/data/activity_notice.dart';
import '../../../data/models/church_content.dart';
import '../../../data/models/devotion_settings.dart';
import '../../auth/data/auth_repository.dart';

/// 말씀묵상 글을 읽고 쓴다. 이미지 올리기(교회 · 회원 사진)도 여기서 한다.
/// 읽기는 승인된 교인, 글쓰기는 교역자 · 교회 운영자만 가능하다 (`firestore.rules`가 강제한다).
class ContentRepository {
  ContentRepository(
    FirebaseFirestore db,
    this._storage,
    this._auth, {
    this.activity,
  }) : _paths = FirestorePaths(db);

  /// 이미지 한 장의 최대 크기. `storage.rules`의 제한과 같아야 한다.
  static const maxImageBytes = 10 * 1024 * 1024;

  final FirestorePaths _paths;
  final FirebaseStorage _storage;
  final AuthRepository _auth;

  /// 활동 기록 (없으면 남기지 않는다).
  final ActivityLogRepository? activity;

  CollectionReference<Json> _col(String churchId) => _paths.devotions(churchId);

  DocumentReference<Json> _settings(String churchId) =>
      _paths.church(churchId).collection('settings').doc('devotion');

  /// 교회가 정한 말씀묵상 운영 설정. 정한 적 없으면 표준 설정이다.
  Stream<DevotionSettings> settings(String churchId) => _shared.of(
    'settings/$churchId',
    () => _settings(churchId).snapshots().map(DevotionSettings.fromDoc),
  );

  /// 같은 조회(운영 설정)를 화면마다 따로 듣지 않고 하나를 나눠 쓴다.
  final _shared = SharedStreams();

  Future<DevotionSettings> loadSettings(String churchId) async =>
      DevotionSettings.fromDoc(await _settings(churchId).get());

  Future<void> saveSettings(String churchId, DevotionSettings settings) =>
      _settings(churchId).set(settings.toMap());

  List<ChurchContent> _toList(QuerySnapshot<Json> s) =>
      [for (final d in s.docs) ChurchContent.fromDoc(ContentKind.devotion, d)]
          .where((c) => !c.deleted)
          .toList();

  /// 한 묵상 모임의 글 (최근 날짜순). 규칙이 모임의 공개 범위로 막으므로 모임 아이디 조건이 꼭 있어야 한다.
  Stream<List<ChurchContent>> ofPlan(
    String churchId,
    String planId, {
    int limit = 300,
  }) =>
      _col(churchId)
          .where('planId', isEqualTo: planId)
          .where('visibility', isEqualTo: 'public')
          .limit(limit)
          .snapshots()
          .map((s) => _toList(s)..sort((a, b) => b.date.compareTo(a.date)));

  /// 여러 묵상 모임의 글을 하나로 합친다 (최근 날짜순, 모임마다 따로 묻는다).
  /// [planIds]가 바뀌면 새 목록으로 다시 묻는다. 모임이 없으면 빈 목록이다.
  /// 한 번만 들을 수 있다: 여러 곳이 들으면 ViewModel이 Replay(`shared_stream.dart`)로 감싼다.
  Stream<List<ChurchContent>> ofPlans(
    String churchId,
    Stream<List<String>> planIds, {
    int perPlan = 60,
    int limit = 150,
  }) {
    late final StreamController<List<ChurchContent>> controller;
    final subs = <String, StreamSubscription<List<ChurchContent>>>{};
    final parts = <String, List<ChurchContent>>{};
    StreamSubscription<List<String>>? idsSub;
    var ready = false;
    void emit() {
      if (!ready || controller.isClosed) return;
      // 모든 모임의 첫 응답이 오기 전에는 빈 목록을 보내지 않는다 (깜빡임 방지).
      if (subs.keys.any((id) => !parts.containsKey(id))) return;
      final all = [for (final l in parts.values) ...l]
        ..sort((a, b) => b.date.compareTo(a.date));
      controller.add(all.take(limit).toList());
    }

    controller = StreamController<List<ChurchContent>>(
      onListen: () {
        idsSub = planIds.listen((ids) {
          final want = ids.toSet();
          for (final gone
              in subs.keys.where((k) => !want.contains(k)).toList()) {
            subs.remove(gone)?.cancel();
            parts.remove(gone);
          }
          for (final id in want.where((k) => !subs.containsKey(k))) {
            subs[id] = ofPlan(churchId, id, limit: perPlan).listen((v) {
              parts[id] = v;
              emit();
            }, onError: controller.addError);
          }
          ready = true;
          emit();
        }, onError: controller.addError);
      },
      onCancel: () async {
        await idsSub?.cancel();
        for (final s in subs.values) {
          await s.cancel();
        }
      },
    );
    return controller.stream;
  }

  /// 내가 쓴 글 (최근 날짜순).
  Stream<List<ChurchContent>> mine(String churchId, {int limit = 300}) =>
      _col(churchId)
          .where('createdBy', isEqualTo: _auth.uid)
          .limit(limit)
          .snapshots()
          .map((s) => _toList(s)..sort((a, b) => b.date.compareTo(a.date)));

  /// 글 한 건. 지워졌거나 없으면 null.
  Stream<ChurchContent?> one(String churchId, String id) =>
      _col(churchId).doc(id).snapshots().map((s) {
        if (!s.exists) return null;
        final c = ChurchContent.fromDoc(ContentKind.devotion, s);
        return c.deleted ? null : c;
      });

  /// 내가 이 글을 읽었다고 남긴다 (목록의 읽음 표시). 이미 남았으면 그대로다.
  Future<void> markRead(String churchId, String id) =>
      _col(churchId).doc(id).update({
        'readBy': FieldValue.arrayUnion([_auth.uid]),
      });

  /// 조회수를 하나 올린다 (글을 열 때마다). 규칙이 +1만 허용한다.
  Future<void> addView(String churchId, String id) =>
      _col(churchId).doc(id).update({'views': FieldValue.increment(1)});

  /// 좋아요를 누르거나 취소한다. 누른 사람의 uid가 [ChurchContent.likedBy]에 담긴다.
  /// 누를 때 글쓴이에게 "좋아요" 알림이 같은 묶음으로 간다.
  Future<void> setLike(
    String churchId,
    String id, {
    required bool liked,
  }) async {
    final doc = _col(churchId).doc(id);
    final batch = _paths.db.batch()
      ..update(doc, {
        'likedBy': liked
            ? FieldValue.arrayUnion([_auth.uid])
            : FieldValue.arrayRemove([_auth.uid]),
      });
    if (liked) {
      final post = await doc.get();
      ActivityNotice.add(
        batch,
        _paths.db,
        me: _auth.uid,
        authorId: post.data()?['createdBy'] as String? ?? '',
        churchId: churchId,
        kind: ActivityNotice.devotion,
        postId: id,
        postTitle: ChurchContent.headlineOf(
          post.data()?['title'] as String? ?? '',
          post.data()?['meditation'] as String? ?? '',
        ),
        actorName: _auth.displayName,
        comment: false,
      );
    }
    await batch.commit();
  }

  /// [id]가 null이면 [planId] 모임의 [day]번째 칸 글을 새로 만들고, 있으면 고친다 (모임 · 칸은 바꾸지 않는다).
  /// 새 글은 같은 묶음에서 내 진척(`progress/{uid}`)에 그 칸을 더한다. 칸 없는 글([day]가 -1)은 진척에 들지 않는다.
  Future<void> save(
    String churchId, {
    String? id,
    String planId = '',
    int day = 0,
    required String title,
    required String body,
    required String meditation,
    List<DevotionPassage> extras = const [],
    required DateTime date,
    String authorName = '',
    String authorPhotoUrl = '',
    bool authorHidden = false,
  }) {
    // 구절 이름(성경을 인용하지 않은 글은 비어 있다).
    final t = title.trim();
    if (t.length > 100) throw const AppException('제목은 100자까지 쓸 수 있어요.');
    if (body.trim().length > 5000) {
      throw const AppException('내용은 5000자까지 쓸 수 있어요.');
    }
    if (meditation.trim().length < ChurchContent.minMeditation) {
      throw const AppException('묵상은 ${ChurchContent.minMeditation}자 이상 써 주세요.');
    }
    if (meditation.trim().length > 5000) {
      throw const AppException('묵상은 5000자까지 쓸 수 있어요.');
    }
    if (extras.length > ChurchContent.maxPassages - 1) {
      throw const AppException(
        '묵상은 최대 ${ChurchContent.maxPassages}개까지 올릴 수 있어요.',
      );
    }
    for (final e in extras) {
      if (e.title.trim().length > 100 || e.body.trim().length > 5000) {
        throw const AppException('말씀이 너무 길어요.');
      }
      if (e.meditation.trim().length < ChurchContent.minMeditation) {
        throw const AppException(
          '묵상은 ${ChurchContent.minMeditation}자 이상 써 주세요.',
        );
      }
      if (e.meditation.trim().length > 5000) {
        throw const AppException('묵상은 5000자까지 쓸 수 있어요.');
      }
    }
    final data = {
      'extras': [for (final e in extras) e.toMap()],
      'title': t,
      'body': body.trim(),
      'meditation': meditation.trim(),
      'date': Timestamp.fromDate(date),
      'authorHidden': authorHidden,
    };
    if (id == null) {
      if (planId.isEmpty) throw const AppException('묵상 모임을 찾지 못했어요.');
      final ref = _col(churchId).doc();
      final batch = _paths.db.batch()
        ..set(ref, {
          ...data,
          'planId': planId,
          'day': day,
          'visibility': 'public',
          'views': 0,
          'likedBy': <String>[],
          'createdBy': _auth.uid,
          'authorName': authorName,
          'authorPhotoUrl': authorPhotoUrl,
          'createdAt': FieldValue.serverTimestamp(),
        });
      if (day >= 0) {
        batch.set(_paths.planProgress(churchId, planId).doc(_auth.uid), {
          'name': authorName,
          'photoUrl': authorPhotoUrl,
          'done': FieldValue.arrayUnion([day]),
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
      return batch.commit().then((_) {
        activity?.log(
          ActivityType.devotionCreate,
          churchId: churchId,
          targetId: ref.id,
          summary: ChurchContent.headlineOf(t, meditation),
        );
      });
    }
    return _col(churchId)
        .doc(id)
        .update({...data, 'updatedAt': FieldValue.serverTimestamp()})
        .logged(
          activity,
          ActivityType.devotionEdit,
          churchId: churchId,
          targetId: id,
          summary: ChurchContent.headlineOf(t, meditation),
        );
  }

  /// 글을 지운 것으로 표시한다 (기록 보관). 내 글이고 그날 남은 내 글이 없으면 내 진척에서 그날을 뺀다.
  Future<void> delete(String churchId, ChurchContent c) async {
    final batch = _paths.db.batch()
      ..update(_col(churchId).doc(c.id), {
        'deleted': true,
        'deletedAt': FieldValue.serverTimestamp(),
        'deletedBy': _auth.uid,
      });
    if (c.authorId == _auth.uid && c.planId.isNotEmpty && c.day >= 0) {
      final mine = await _col(churchId)
          .where('createdBy', isEqualTo: _auth.uid)
          .where('planId', isEqualTo: c.planId)
          .get();
      final othersSameDay = _toList(mine)
          .any((o) => o.id != c.id && o.day == c.day);
      if (!othersSameDay) {
        batch.set(_paths.planProgress(churchId, c.planId).doc(_auth.uid), {
          'done': FieldValue.arrayRemove([c.day]),
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    }
    await batch.commit().logged(
      activity,
      ActivityType.devotionDelete,
      churchId: churchId,
      targetId: c.id,
    );
  }

  /// Storage 파일의 내려받기 주소. 파일이 없거나 읽을 수 없으면 null.
  Future<String?> downloadUrl(String path) async {
    try {
      return await _storage.ref(path).getDownloadURL();
    } on FirebaseException {
      return null;
    }
  }

  /// 썸네일(교회 · 회원 사진)의 한 변 길이(px)와 JPEG 품질. 작고 낮은 화질로 저장한다.
  static const thumbnailSize = 256;
  static const thumbnailQuality = 60;

  /// 이미지를 가운데 기준 [aspectRatio](가로:세로, 기본 정사각형)로 잘라 긴 변 [size]px,
  /// 낮은 화질 JPEG로 만들어 [folder]에 올린다. 편집 화면에서 이미 그 비로 잘랐으면 그대로 둔다.
  Future<String> uploadThumbnailTo(
    String folder, {
    required Uint8List bytes,
    int size = thumbnailSize,
    double aspectRatio = 1,
  }) async {
    if (_imageExtension(bytes, '') == null) {
      throw const AppException(
        'JPG, PNG, GIF, WEBP 이미지만 올릴 수 있어요. (아이폰 HEIC 사진은 JPG로 바꿔 주세요.)',
      );
    }
    final image = img.decodeImage(bytes);
    if (image == null) throw const AppException('이미지를 읽지 못했어요.');
    // 이미지 안에 들어가는 가장 큰 [aspectRatio] 사각형.
    var w = image.width, h = (image.width / aspectRatio).round();
    if (h > image.height) {
      h = image.height;
      w = (image.height * aspectRatio).round().clamp(1, image.width);
    }
    final cut = (w - image.width).abs() <= 1 && (h - image.height).abs() <= 1
        ? image
        : img.copyCrop(
            image,
            x: (image.width - w) ~/ 2,
            y: (image.height - h) ~/ 2,
            width: w,
            height: h,
          );
    final long = cut.width > cut.height ? cut.width : cut.height;
    final small = long > size
        ? (cut.width >= cut.height
              ? img.copyResize(cut, width: size)
              : img.copyResize(cut, height: size))
        : cut;
    final data = Uint8List.fromList(
      img.encodeJpg(small, quality: thumbnailQuality),
    );
    final name = '${DateTime.now().microsecondsSinceEpoch}.jpg';
    final ref = _storage.ref('$folder/$name');
    await ref.putData(data, SettableMetadata(contentType: 'image/jpeg'));
    return ref.getDownloadURL();
  }

  /// 본문에 넣는 이미지(공지사항): 비율은 그대로 두고 긴 변이 [maxSide]px를 넘으면 줄여 JPEG로 [folder]에 올린다.
  Future<String> uploadImageTo(
    String folder, {
    required Uint8List bytes,
    int maxSide = 1600,
    int quality = 82,
  }) async {
    if (_imageExtension(bytes, '') == null) {
      throw const AppException(
        'JPG, PNG, GIF, WEBP 이미지만 올릴 수 있어요. (아이폰 HEIC 사진은 JPG로 바꿔 주세요.)',
      );
    }
    final decoded = img.decodeImage(bytes);
    if (decoded == null) throw const AppException('이미지를 읽지 못했어요.');
    // 휴대폰 사진의 회전 정보를 픽셀에 반영한다 (JPEG로 다시 쓰면 회전 정보가 빠진다).
    final image = img.bakeOrientation(decoded);
    final longest = image.width > image.height ? image.width : image.height;
    final fitted = longest <= maxSide
        ? image
        : image.width >= image.height
        ? img.copyResize(image, width: maxSide)
        : img.copyResize(image, height: maxSide);
    final data = Uint8List.fromList(img.encodeJpg(fitted, quality: quality));
    final name = '${DateTime.now().microsecondsSinceEpoch}.jpg';
    final ref = _storage.ref('$folder/$name');
    await ref.putData(data, SettableMetadata(contentType: 'image/jpeg'));
    return ref.getDownloadURL();
  }

  /// 이 크기를 넘는 이미지는 올리기 전에 줄인다.
  static const resizeAboveBytes = 2 * 1024 * 1024;

  /// 파일 내용으로 이미지 종류를 알아낸다 (휴대폰에서 고른 파일은 이름에 확장자가 없을 수 있다).
  /// 지원하지 않는 형식(HEIC 등)이면 null.
  static String? _imageExtension(Uint8List b, String fileName) {
    bool starts(List<int> sig, [int at = 0]) {
      if (b.length < at + sig.length) return false;
      for (var i = 0; i < sig.length; i++) {
        if (b[at + i] != sig[i]) return false;
      }
      return true;
    }

    if (starts([0xFF, 0xD8, 0xFF])) return 'jpg';
    if (starts([0x89, 0x50, 0x4E, 0x47])) return 'png';
    if (starts([0x47, 0x49, 0x46, 0x38])) return 'gif';
    if (starts([0x52, 0x49, 0x46, 0x46]) &&
        starts([0x57, 0x45, 0x42, 0x50], 8)) {
      return 'webp';
    }
    return null;
  }
}
