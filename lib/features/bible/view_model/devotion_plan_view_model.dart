import 'dart:async';

import '../../../core/mvvm/view_model.dart';
import '../../../data/models/affiliation.dart';
import '../../../data/models/church_content.dart';
import '../../../data/models/devotion_plan.dart';
import '../../../data/models/devotion_settings.dart';
import '../../../data/models/member.dart';
import '../../../data/models/permission.dart';
import '../../home/data/content_repository.dart';
import '../data/devotion_plan_repository.dart';

/// 묵상 모임 상세: 모임(실시간), 참여자 진척, 모임의 글, 참여 · 그만두기, 그날 묵상 쓰기, 모임 고치기 · 지우기.
class DevotionPlanViewModel extends ViewModel {
  DevotionPlanViewModel(
    this._plans,
    this._contents,
    this.churchId,
    this.planId, {
    required this.me,
    this.affiliations = const Stream.empty(),
  }) : plan = _plans.one(churchId, planId),
       progress = _plans.progress(churchId, planId),
       posts = _contents.ofPlan(churchId, planId) {
    _settingsSub = _contents.settings(churchId).listen((v) {
      settings = v;
      notifyListeners();
    }, onError: (_) {});
  }

  final DevotionPlanRepository _plans;
  final ContentRepository _contents;
  final String churchId;
  final String planId;
  final Member me;

  final Stream<DevotionPlan?> plan;
  final Stream<List<DevotionProgress>> progress;
  final Stream<List<ChurchContent>> posts;
  final Stream<List<Affiliation>> affiliations;

  late final StreamSubscription<DevotionSettings> _settingsSub;
  DevotionSettings settings = DevotionSettings.standard;

  /// 진척표에서 고른 날 (null이면 오늘).
  int? _selected;
  int? get selected => _selected;

  void select(int? day) {
    _selected = day;
    notifyListeners();
  }

  @override
  void dispose() {
    _settingsSub.cancel();
    super.dispose();
  }

  /// 이 모임을 고치거나 지울 수 있는가: 만든 사람(권한이 있을 때) 또는 범위가 전체인 사람.
  bool canManage(DevotionPlan p) => p.createdBy == me.id
      ? me.can(Permission.devotionPlan)
      : me.canAll(Permission.devotionPlan);

  Future<bool> setJoined(DevotionPlan p, bool joined) =>
      run(() => _plans.setJoined(churchId, p, joined: joined));

  Future<bool> deletePlan(DevotionPlan p) =>
      run(() => _plans.delete(churchId, p));

  /// [day]번째 날의 묵상을 올린다.
  Future<bool> post({
    required int day,
    required String title,
    required String body,
    required String meditation,
    List<DevotionPassage> extras = const [],
    bool authorHidden = false,
  }) => run(
    () => _contents.save(
      churchId,
      planId: planId,
      day: day,
      title: title,
      body: body,
      meditation: meditation,
      extras: extras,
      date: DateTime.now(),
      authorName: me.name,
      authorPhotoUrl: me.photoUrl,
      authorHidden: authorHidden,
    ),
  );
}
