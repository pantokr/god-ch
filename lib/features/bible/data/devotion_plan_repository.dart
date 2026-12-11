import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/app_exception.dart';
import '../../../data/firestore_paths.dart';
import '../../../data/models/activity_log.dart';
import '../../../data/models/devotion_plan.dart';
import '../../../data/shared_stream.dart';
import '../../activity/data/activity_log_repository.dart';
import '../../auth/data/auth_repository.dart';

/// 말씀묵상 모임을 읽고 쓴다 (`churches/{id}/devotionPlans`).
/// 만들기 · 고치기 · 지우기는 묵상 모임 관리 권한(`devotion.plan`), 참여는 공개 소속의 교인이 한다 (`firestore.rules`가 강제한다).
class DevotionPlanRepository {
  DevotionPlanRepository(FirebaseFirestore db, this._auth, {this.activity})
    : _paths = FirestorePaths(db);

  final FirestorePaths _paths;
  final AuthRepository _auth;

  /// 활동 기록 (없으면 남기지 않는다).
  final ActivityLogRepository? activity;

  final _shared = SharedStreams();

  CollectionReference<Map<String, dynamic>> _col(String churchId) =>
      _paths.devotionPlans(churchId);

  /// 지우지 않은 모임 전부 (시작일이 늦은 순). 보이는지는 화면이 [DevotionPlan.visibleTo]로 거른다.
  Stream<List<DevotionPlan>> all(String churchId) => _shared.of(
    'plans/$churchId',
    () =>
        _col(churchId)
            .where('deleted', isEqualTo: false)
            .limit(200)
            .snapshots()
            .map(
              (s) =>
                  [for (final d in s.docs) DevotionPlan.fromDoc(d)]
                    ..sort((a, b) => b.startDate.compareTo(a.startDate)),
            ),
  );

  /// 모임 한 건. 지워졌거나 없으면 null.
  Stream<DevotionPlan?> one(String churchId, String id) =>
      _col(churchId).doc(id).snapshots().map((s) {
        if (!s.exists) return null;
        final p = DevotionPlan.fromDoc(s);
        return p.deleted ? null : p;
      });

  /// 참여자들의 진척.
  Stream<List<DevotionProgress>> progress(String churchId, String planId) =>
      _shared.of(
        'progress/$churchId/$planId',
        () => _paths
            .planProgress(churchId, planId)
            .limit(500)
            .snapshots()
            .map((s) => [for (final d in s.docs) DevotionProgress.fromDoc(d)]),
      );

  String _check(
    String title,
    String description,
    List<String> affiliationIds,
    List<String> readings,
  ) {
    final t = title.trim();
    if (t.isEmpty) throw const AppException('제목을 입력해 주세요.');
    if (t.length > DevotionPlan.maxTitle) {
      throw AppException('제목은 ${DevotionPlan.maxTitle}자까지 쓸 수 있어요.');
    }
    if (description.trim().length > DevotionPlan.maxDescription) {
      throw AppException('소개는 ${DevotionPlan.maxDescription}자까지 쓸 수 있어요.');
    }
    if (affiliationIds.isEmpty) throw const AppException('공개 소속을 골라 주세요.');
    if (affiliationIds.length > DevotionPlan.maxAffiliations) {
      throw const AppException('공개 소속이 너무 많아요.');
    }
    if (readings.isEmpty) throw const AppException('읽기표를 확인해 주세요.');
    if (readings.length > DevotionPlan.maxDays) {
      throw AppException('읽기표는 ${DevotionPlan.maxDays}일까지예요.');
    }
    return t;
  }

  static Timestamp _day(DateTime d) =>
      Timestamp.fromDate(DateTime(d.year, d.month, d.day));

  /// 새 모임. 만든 사람이 첫 참여자다.
  Future<void> create(
    String churchId, {
    required String creatorName,
    required String title,
    String description = '',
    required List<String> affiliationIds,
    required DateTime startDate,
    required List<String> readings,
  }) {
    final t = _check(title, description, affiliationIds, readings);
    final ref = _col(churchId).doc();
    return ref
        .set({
          'title': t,
          'description': description.trim(),
          'affiliationIds': affiliationIds,
          'startDate': _day(startDate),
          'readings': readings,
          'participantIds': [_auth.uid],
          'createdBy': _auth.uid,
          'creatorName': creatorName,
          'deleted': false,
          'createdAt': FieldValue.serverTimestamp(),
        })
        .logged(
          activity,
          ActivityType.devotionPlanCreate,
          churchId: churchId,
          targetId: ref.id,
          summary: t,
        );
  }

  /// 모임 내용을 고친다. 읽기표는 이미 글이 있는 날까지 줄일 수 없다 (화면이 막는다).
  Future<void> update(
    String churchId,
    DevotionPlan p, {
    required String title,
    String description = '',
    required List<String> affiliationIds,
    required DateTime startDate,
    required List<String> readings,
  }) {
    final t = _check(title, description, affiliationIds, readings);
    return _col(churchId)
        .doc(p.id)
        .update({
          'title': t,
          'description': description.trim(),
          'affiliationIds': affiliationIds,
          'startDate': _day(startDate),
          'readings': readings,
          'updatedAt': FieldValue.serverTimestamp(),
        })
        .logged(
          activity,
          ActivityType.devotionPlanEdit,
          churchId: churchId,
          targetId: p.id,
          summary: t,
        );
  }

  /// 모임을 지운 것으로 표시한다 (기록 보관).
  Future<void> delete(String churchId, DevotionPlan p) => _col(churchId)
      .doc(p.id)
      .update({
        'deleted': true,
        'deletedAt': FieldValue.serverTimestamp(),
        'deletedBy': _auth.uid,
      })
      .logged(
        activity,
        ActivityType.devotionPlanDelete,
        churchId: churchId,
        targetId: p.id,
        summary: p.title,
      );

  /// 참여하거나 그만둔다. 그만두어도 진척 기록은 남는다.
  Future<void> setJoined(
    String churchId,
    DevotionPlan p, {
    required bool joined,
  }) => _col(churchId)
      .doc(p.id)
      .update({
        'participantIds': joined
            ? FieldValue.arrayUnion([_auth.uid])
            : FieldValue.arrayRemove([_auth.uid]),
      })
      .logged(
        activity,
        joined ? ActivityType.devotionPlanJoin : ActivityType.devotionPlanLeave,
        churchId: churchId,
        targetId: p.id,
        summary: p.title,
      );
}
