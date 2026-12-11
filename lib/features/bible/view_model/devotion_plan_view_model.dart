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

/// 묵상 모임 상세: 모임(실시간), 참여자 진척, 모임의 글, 참여 · 그만두기, 칸마다(구성 전이면 칸 없이) 묵상 쓰기,
/// 모임 정보 고치기 · 내용 구성 · 지우기.
class DevotionPlanViewModel extends ViewModel {
  DevotionPlanViewModel(
    this._plans,
    this._contents,
    this.churchId,
    this.planId, {
    required this.me,
    this.affiliations = const Stream.empty(),
  }) : plan = _plans.one(churchId, planId),
       posts = _contents.ofPlan(churchId, planId) {
    _settingsSub = _contents.settings(churchId).listen((v) {
      settings = v;
      notifyListeners();
    }, onError: (_) {});
    _progressSub = _plans.progress(churchId, planId).listen((v) {
      progress = v;
      final all = {for (final x in v) ...x.done};
      locked = all.isEmpty ? 0 : all.reduce((a, b) => a > b ? a : b) + 1;
      notifyListeners();
    }, onError: (_) {});
  }

  final DevotionPlanRepository _plans;
  final ContentRepository _contents;
  final String churchId;
  final String planId;
  final Member me;

  final Stream<DevotionPlan?> plan;
  final Stream<List<ChurchContent>> posts;
  final Stream<List<Affiliation>> affiliations;

  late final StreamSubscription<DevotionSettings> _settingsSub;
  late final StreamSubscription<List<DevotionProgress>> _progressSub;

  /// 참여자들의 진척 (실시간).
  List<DevotionProgress> progress = const [];
  DevotionSettings settings = DevotionSettings.standard;

  /// 누군가 글을 올린 마지막 칸까지의 칸 수: 내용 구성에서 이 앞의 칸은 빼거나 옮기지 못한다.
  int locked = 0;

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
    _progressSub.cancel();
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

  /// [day]번째 칸의 묵상을 올린다 (-1이면 칸 없이).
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
