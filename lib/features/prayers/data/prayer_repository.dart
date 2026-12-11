import '../../../data/models/activity_log.dart';
import '../../activity/data/activity_log_repository.dart';

import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../data/shared_stream.dart';

import '../../../core/app_exception.dart';

import '../../../data/firestore_codec.dart';
import '../../../data/firestore_paths.dart';
import '../../../data/models/prayer.dart';
import '../../../data/models/prayer_settings.dart';
import '../../../data/models/reaction.dart';
import '../../../data/models/text_entry.dart';
import '../../auth/data/auth_repository.dart';
import '../../notifications/data/activity_notice.dart';

/// 기도제목과 그 하위 데이터(응원, 교역자 댓글, 비공개 글 답변, 열람 기록).
/// 접근 권한은 firestore.rules가 강제한다.
class PrayerRepository {
  PrayerRepository(FirebaseFirestore db, this._auth, {this.activity})
    : _db = db,
      _paths = FirestorePaths(db);

  final FirebaseFirestore _db;
  final FirestorePaths _paths;
  final AuthRepository _auth;

  /// 활동 기록 (없으면 남기지 않는다).
  final ActivityLogRepository? activity;

  /// 같은 조회(운영 설정 · 글마다의 반응 · 댓글 수)를 카드마다 · 화면마다 따로 듣지 않고 하나를 나눠 쓴다.
  final _shared = SharedStreams();

  // ---- 운영 설정 ----

  DocumentReference<Json> _settings(String churchId) =>
      _paths.church(churchId).collection('settings').doc('prayer');

  /// 교회가 정한 기도 요청 운영 설정. 정한 적 없으면 표준 설정이다.
  Stream<PrayerSettings> settings(String churchId) => _shared.of(
    'settings/$churchId',
    () => _settings(churchId).snapshots().map(PrayerSettings.fromDoc),
  );

  Future<PrayerSettings> loadSettings(String churchId) async =>
      PrayerSettings.fromDoc(await _settings(churchId).get());

  Future<void> saveSettings(String churchId, PrayerSettings settings) =>
      _settings(churchId).set(settings.toMap());

  // ---- 조회 ----
  //
  // 복합 색인이 필요 없게 설계했다: 조회는 같음(==) 조건만 쓰고 orderBy를 붙이지 않는다.
  // 같음 조건만 있는 조회는 단일 필드 색인(자동)만으로 되고, 결과는 문서 ID 순서로 나온다.
  // 글의 문서 ID를 시간 역순으로 만들기 때문에([newId]) 그 순서가 곧 최신순이다.
  // 새 조회를 더할 때도 orderBy와 where를 함께 쓰지 말 것 (test/no_composite_query_test.dart가 막는다).

  /// 글 ID: 시간이 지날수록 이름순으로 앞에 오도록 (9999999999999 - 지금 밀리초)를 앞에 붙인다.
  static String newId() {
    final reversed = (9999999999999 - DateTime.now().millisecondsSinceEpoch)
        .toString()
        .padLeft(13, '0');
    final rnd = Random.secure();
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final tail = List.generate(6, (_) => chars[rnd.nextInt(chars.length)]);
    return '${reversed}_${tail.join()}';
  }

  /// 한 번에 읽는 글 수의 기본값.
  static const pageSize = 100;

  /// 반드시 visibility/deleted 조건을 쿼리에 포함해야 규칙을 통과한다.
  /// [affiliationId]가 null이면 교회 전체 글, 값이 있으면 그 소속 전용 글만 가져온다. 최신 글부터.
  Stream<List<Prayer>> publicFeed(
    String churchId, {
    String? affiliationId,
    int limit = pageSize,
  }) => _paths
      .prayers(churchId)
      .where('visibility', isEqualTo: PrayerVisibility.public.name)
      .where('deleted', isEqualTo: false)
      .where('affiliationId', isEqualTo: affiliationId)
      .limit(limit)
      .snapshots()
      .map(_toPrayers);

  /// 중보기도 목록 (최신 글부터). [affiliationIds]가 null이면(교역자 이상) 모든 공개 글,
  /// 있으면 그 소속들의 글을 소속마다 따로 물어 합친다 (교인은 자기 소속의 글만 읽을 수 있다). 비어 있으면 빈 목록.
  Stream<List<Prayer>> feedFor(
    String churchId, {
    List<String>? affiliationIds,
    int limit = pageSize,
  }) {
    if (affiliationIds == null) {
      return _paths
          .prayers(churchId)
          .where('visibility', isEqualTo: PrayerVisibility.public.name)
          .where('deleted', isEqualTo: false)
          .limit(limit)
          .snapshots()
          .map(_toPrayers);
    }
    if (affiliationIds.isEmpty) return Stream.value(const <Prayer>[]);
    if (affiliationIds.length == 1) {
      return publicFeed(
        churchId,
        affiliationId: affiliationIds.first,
        limit: limit,
      );
    }
    late final StreamController<List<Prayer>> controller;
    final subs = <StreamSubscription<List<Prayer>>>[];
    final parts = <String, List<Prayer>>{};
    controller = StreamController<List<Prayer>>(
      onListen: () {
        for (final id in affiliationIds) {
          subs.add(
            publicFeed(churchId, affiliationId: id, limit: limit).listen((v) {
              parts[id] = v;
              if (parts.length < affiliationIds.length) return;
              // 글 ID는 시간 역순이라 이름순이 곧 최신순이다.
              final all = [for (final l in parts.values) ...l]
                ..sort((a, b) => a.id.compareTo(b.id));
              controller.add(all.take(limit).toList());
            }, onError: controller.addError),
          );
        }
      },
      onCancel: () async {
        for (final s in subs) {
          await s.cancel();
        }
      },
    );
    return controller.stream;
  }

  Stream<List<Prayer>> myPrayers(String churchId, {int limit = pageSize}) =>
      _paths
          .prayers(churchId)
          .where('authorId', isEqualTo: _auth.uid)
          .where('deleted', isEqualTo: false)
          .limit(limit)
          .snapshots()
          .map(_toPrayers);

  Stream<Prayer?> prayer(String churchId, String id) => _paths
      .prayers(churchId)
      .doc(id)
      .snapshots()
      .map((s) => s.exists ? Prayer.fromDoc(s) : null);

  /// 문서 ID 순서(= 최신순)를 그대로 쓴다. 혹시 섞여 있어도 만든 시각으로 한 번 더 맞춘다.
  List<Prayer> _toPrayers(QuerySnapshot<Json> s) {
    final list = s.docs.map(Prayer.fromDoc).toList();
    list.sort(
      (a, b) => (b.createdAt ?? DateTime.now()).compareTo(
        a.createdAt ?? DateTime.now(),
      ),
    );
    return list;
  }

  // ---- 쓰기 ----

  Future<void> create(
    String churchId, {
    required String authorName,
    required String title,
    required String content,
    required PrayerVisibility visibility,
    String? affiliationId,
    bool authorHidden = false,
  }) {
    final id = newId();
    return _paths
        .prayers(churchId)
        .doc(id)
        .set({
          'authorId': _auth.uid,
          'authorName': authorName,
          'affiliationId': affiliationId,
          'title': title,
          'content': content,
          'visibility': visibility.name,
          'authorHidden': authorHidden,
          'deleted': false,
          'views': 0,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        })
        .logged(
          activity,
          ActivityType.prayerCreate,
          churchId: churchId,
          targetId: id,
        );
  }

  Future<void> update(
    String churchId,
    String id, {
    required String title,
    required String content,
    required PrayerVisibility visibility,
    bool authorHidden = false,
  }) => _paths
      .prayers(churchId)
      .doc(id)
      .update({
        'title': title,
        'content': content,
        'visibility': visibility.name,
        'authorHidden': authorHidden,
        'updatedAt': FieldValue.serverTimestamp(),
      })
      .logged(
        activity,
        ActivityType.prayerEdit,
        churchId: churchId,
        targetId: id,
      );

  Future<void> deleteOwn(String churchId, String id) =>
      _softDelete(churchId, id, '본인 삭제');

  Future<void> deleteByStaff(String churchId, String id, String reason) =>
      _softDelete(churchId, id, reason);

  Future<void> _softDelete(String churchId, String id, String reason) => _paths
      .prayers(churchId)
      .doc(id)
      .update({
        'deleted': true,
        'deletedAt': FieldValue.serverTimestamp(),
        'deletedBy': _auth.uid,
        'deleteReason': reason,
      })
      .logged(
        activity,
        ActivityType.prayerDelete,
        churchId: churchId,
        targetId: id,
        summary: reason,
      );

  Future<void> restore(String churchId, String id) => _paths
      .prayers(churchId)
      .doc(id)
      .update({
        'deleted': false,
        'deletedAt': FieldValue.delete(),
        'deletedBy': FieldValue.delete(),
        'deleteReason': FieldValue.delete(),
      })
      .logged(
        activity,
        ActivityType.prayerRestore,
        churchId: churchId,
        targetId: id,
      );

  /// 기도제목을 열 때 조회수를 하나 올린다. 규칙이 +1만 허용한다.
  Future<void> addView(String churchId, String id) => _paths
      .prayers(churchId)
      .doc(id)
      .update({'views': FieldValue.increment(1)});

  /// 글을 읽었다고 표시한다 (내 uid만 더한다).
  Future<void> markRead(String churchId, String id) =>
      _paths.prayers(churchId).doc(id).update({
        'readBy': FieldValue.arrayUnion([_auth.uid]),
      });

  Future<void> markResponsesSeen(String churchId, String id) => _paths
      .prayers(churchId)
      .doc(id)
      .update({'responseSeenAt': FieldValue.serverTimestamp()});

  // ---- 이모티콘 응원 ----

  /// 반응한 사람의 정보는 노출하지 않고, 이모티콘별 개수와 내 선택만 계산한다.
  Stream<ReactionSummary> reactions(String churchId, String prayerId) =>
      _shared.of(
        'reactions/${_auth.uid}/$churchId/$prayerId',
        () => _reactions(churchId, prayerId),
      );

  Stream<ReactionSummary> _reactions(String churchId, String prayerId) => _paths
      .prayers(churchId)
      .doc(prayerId)
      .collection('reactions')
      .snapshots()
      .map((s) {
        final counts = <String, int>{};
        final mine = <String>{};
        for (final d in s.docs) {
          final data = d.data();
          // 취소한 반응(active: false)은 기록으로만 남고 세지 않는다.
          if (data['active'] == false) continue;
          final type = data['type'];
          if (type is! String || !reactionTypes.any((r) => r.id == type)) {
            continue;
          }
          counts[type] = (counts[type] ?? 0) + 1;
          if (data['uid'] == _auth.uid) mine.add(type);
        }
        return ReactionSummary(counts, mine);
      });

  Future<void> toggleReaction(
    String churchId,
    String prayerId,
    String type,
    bool currentlyOn,
  ) {
    final ref = _paths
        .prayers(churchId)
        .doc(prayerId)
        .collection('reactions')
        .doc('${_auth.uid}_$type');
    // 반응은 지우지 않고 켜고 끄는 표시(active)만 바꾼다.
    return ref.get().then((snap) async {
      if (snap.exists) {
        return ref.update({
          'active': !currentlyOn,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      // 처음 남기는 반응만 글쓴이에게 그 반응의 알림을 같은 묶음으로 보낸다 (켰다 껐다 해도 되풀이하지 않는다).
      final prayerRef = _paths.prayers(churchId).doc(prayerId);
      final prayer = await prayerRef.get();
      final batch = _db.batch()
        ..set(ref, {
          'uid': _auth.uid,
          'type': type,
          'active': true,
          'createdAt': FieldValue.serverTimestamp(),
        });
      ActivityNotice.add(
        batch,
        _db,
        me: _auth.uid,
        authorId: prayer.data()?['authorId'] as String? ?? '',
        churchId: churchId,
        kind: ActivityNotice.prayer,
        postId: prayerId,
        postTitle: prayer.data()?['content'] as String? ?? '',
        actorName: _auth.displayName,
        comment: false,
        reaction: type,
      );
      await batch.commit();
    });
  }

  // ---- 교역자 댓글 / 비공개 글 답변 ----

  Stream<List<TextEntry>> comments(String churchId, String prayerId) =>
      _entries(churchId, prayerId, 'comments');

  /// 지우지 않은 댓글 수 (목록의 댓글 표시).
  Stream<int> commentCount(String churchId, String prayerId) => _shared.of(
    'commentCount/$churchId/$prayerId',
    () => _commentCount(churchId, prayerId),
  );

  Stream<int> _commentCount(String churchId, String prayerId) => _paths
      .prayers(churchId)
      .doc(prayerId)
      .collection('comments')
      .snapshots()
      .map((s) => s.docs.where((d) => d.data()['deleted'] != true).length);

  Stream<List<TextEntry>> responses(String churchId, String prayerId) =>
      _entries(churchId, prayerId, 'responses');

  Stream<List<TextEntry>> _entries(
    String churchId,
    String prayerId,
    String sub,
  ) => _paths.prayers(churchId).doc(prayerId).collection(sub).snapshots().map((
    s,
  ) {
    final list = [
      for (final d in s.docs)
        // 지운 표시가 있는 댓글은 보이지 않는다.
        if (d.data()['deleted'] != true)
          TextEntry(
            d.id,
            d.data()['content'] as String? ?? '',
            toDate(d.data()['createdAt']),
            authorId: d.data()['authorId'] as String? ?? '',
            authorName: d.data()['authorName'] as String? ?? '',
            edited: d.data()['editedAt'] != null,
          ),
    ];
    // 오래된 순. 서버가 시각을 확정하기 전의 글은 맨 뒤.
    list.sort(
      (a, b) => (a.createdAt ?? DateTime(9999)).compareTo(
        b.createdAt ?? DateTime(9999),
      ),
    );
    return list;
  });

  Future<void> addComment(
    String churchId,
    String prayerId,
    String content, {
    required String authorName,
  }) async {
    final prayerRef = _paths.prayers(churchId).doc(prayerId);
    final prayer = await prayerRef.get();
    final batch = _db.batch()
      ..set(prayerRef.collection('comments').doc(), {
        'authorId': _auth.uid,
        'authorName': authorName,
        'content': content,
        'createdAt': FieldValue.serverTimestamp(),
      });
    // 글쓴이에게 "댓글" 알림을 같은 묶음으로 보낸다 (내 글이면 보내지 않는다).
    ActivityNotice.add(
      batch,
      _db,
      me: _auth.uid,
      authorId: prayer.data()?['authorId'] as String? ?? '',
      churchId: churchId,
      kind: ActivityNotice.prayer,
      postId: prayerId,
      postTitle: prayer.data()?['content'] as String? ?? '',
      actorName: authorName,
      comment: true,
    );
    await batch.commit();
    activity?.log(
      ActivityType.prayerComment,
      churchId: churchId,
      targetId: prayerId,
    );
  }

  /// 내 댓글의 내용을 고친다 (고친 시각이 남는다).
  Future<void> editComment(
    String churchId,
    String prayerId,
    String commentId,
    String content,
  ) {
    final t = content.trim();
    if (t.isEmpty) throw const AppException('댓글을 입력해 주세요.');
    if (t.length > 500) throw const AppException('댓글은 500자까지 쓸 수 있어요.');
    return _paths
        .prayers(churchId)
        .doc(prayerId)
        .collection('comments')
        .doc(commentId)
        .update({'content': t, 'editedAt': FieldValue.serverTimestamp()});
  }

  /// 댓글을 지운 것으로 표시한다 (기록 보관).
  Future<void> deleteComment(
    String churchId,
    String prayerId,
    String commentId,
  ) => _paths
      .prayers(churchId)
      .doc(prayerId)
      .collection('comments')
      .doc(commentId)
      .update({
        'deleted': true,
        'deletedAt': FieldValue.serverTimestamp(),
        'deletedBy': _auth.uid,
      });

  Future<void> addResponse(
    String churchId,
    String prayerId,
    String content,
  ) async {
    final prayerRef = _paths.prayers(churchId).doc(prayerId);
    final batch = _db.batch();
    batch.set(prayerRef.collection('responses').doc(), {
      'staffId': _auth.uid,
      'content': content,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.update(prayerRef, {'lastResponseAt': FieldValue.serverTimestamp()});
    await batch.commit();
  }

  /// 교역자가 타인의 비공개 글을 열람할 때 남기는 기록 (최상위 `activityLogs`, 앱 운영자 > 활동 기록에서 본다).
  void logPrivateAccess(String churchId, String prayerId) => activity?.log(
    ActivityType.privatePrayerView,
    churchId: churchId,
    targetId: prayerId,
  );
}
