import '../../../core/mvvm/view_model.dart';

import 'dart:async';

import '../../../data/models/church_content.dart';
import '../../../data/models/devotion_settings.dart';
import '../../../data/models/devotion_plan.dart';
import '../../home/data/content_repository.dart';
import '../data/devotion_plan_repository.dart';

/// 말씀 상세: 글 한 편(실시간), 좋아요, 수정 · 삭제. 글을 열 때 조회수를 하나 올린다.
class DevotionDetailViewModel extends ViewModel {
  DevotionDetailViewModel(
    this._repo,
    this.churchId,
    this.id, {
    DevotionPlanRepository? plans,
  }) : content = _repo.one(churchId, id),
       // ignore: prefer_initializing_formals
       _plans = plans {
    // 조회수 기록이 실패해도(권한 · 네트워크) 글을 보는 데는 영향이 없다.
    _repo.addView(churchId, id).catchError((Object _) {});
    _repo.markRead(churchId, id).catchError((Object _) {});
    _settingsSub = _repo.settings(churchId).listen((v) {
      settings = v;
      notifyListeners();
    }, onError: (_) {});
  }

  late final StreamSubscription<DevotionSettings> _settingsSub;

  /// 교회가 정한 말씀묵상 운영 설정.
  DevotionSettings settings = DevotionSettings.standard;

  @override
  void dispose() {
    _settingsSub.cancel();
    super.dispose();
  }

  final ContentRepository _repo;
  final String churchId;
  final String id;
  final Stream<ChurchContent?> content;
  final DevotionPlanRepository? _plans;

  /// 글이 속한 묵상 모임 (모임 이름 · 그날 읽기 · 공개 소속을 보인다). 모임마다 한 번만 만든다.
  Stream<DevotionPlan?> planOf(String planId) => _planStreams[planId] ??=
      _plans?.one(churchId, planId) ?? Stream<DevotionPlan?>.value(null);
  final _planStreams = <String, Stream<DevotionPlan?>>{};

  Future<bool> setLike(bool liked) =>
      run(() => _repo.setLike(churchId, id, liked: liked), blocking: false);

  Future<bool> save({
    required String title,
    required String body,
    required String meditation,
    List<DevotionPassage> extras = const [],
    required DateTime date,
    bool authorHidden = false,
  }) => run(
    () => _repo.save(
      churchId,
      id: id,
      title: title,
      body: body,
      meditation: meditation,
      extras: extras,
      date: date,
      authorHidden: authorHidden,
    ),
  );

  Future<bool> delete(ChurchContent c) => run(() => _repo.delete(churchId, c));
}
