import '../../../core/mvvm/view_model.dart';
import '../../../data/models/devotion_plan.dart';
import '../../../data/models/member.dart';
import '../data/devotion_plan_repository.dart';

/// 묵상 모임 만들기 · 정보 고치기: 제목 · 소개 · 공개 소속과
/// 기간 형태와 진행 · 시작일. 형태는 만들 때만 고르고, 시작일은 시작 전에만 고친다.
/// 칸은 내용 구성([PlanComposeViewModel])에서 따로 넣는다.
class DevotionPlanFormViewModel extends ViewModel {
  DevotionPlanFormViewModel(
    this._repo,
    this.churchId, {
    required this.me,
    this.initial,
  }) {
    final p = initial;
    if (p != null) {
      affiliationIds = {...p.affiliationIds};
      unit = p.unit;
      startDate = p.startDate;
    } else if (me.affiliationIds.length == 1) {
      // 내 소속이 하나뿐이면 미리 고른다.
      affiliationIds = {me.affiliationIds.first};
    }
  }

  final DevotionPlanRepository _repo;
  final String churchId;
  final Member me;

  /// 고치는 모임 (새로 만들면 null).
  final DevotionPlan? initial;

  Set<String> affiliationIds = {};

  /// 기간 형태와 진행 (만들 때만 고른다).
  PlanUnit unit = PlanUnit.day;

  /// 시작일 (기간형). 새 모임은 오늘.
  DateTime startDate = _today();

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  bool get creating => initial == null;

  /// 형태를 고를 수 있는가: 새로 만들 때만.
  bool get canChooseType => creating;

  /// 시작일을 고를 수 있는가: 기간형이고, 새로 만들거나 아직 시작 전인 모임.
  bool get canChooseStart =>
      unit.dated && (creating || initial!.daysToStart > 0);

  /// 기간형(진행은 지금 고른 매일 · 매주, 처음엔 매일) / 기간 자유형.
  void setDated(bool dated) {
    if (!canChooseType) return;
    unit = dated ? (unit.dated ? unit : PlanUnit.day) : PlanUnit.book;
    notifyListeners();
  }

  void setPace(PlanUnit u) {
    if (!canChooseType || !u.dated) return;
    unit = u;
    notifyListeners();
  }

  void setStartDate(DateTime d) {
    if (!canChooseStart) return;
    startDate = DateTime(d.year, d.month, d.day);
    notifyListeners();
  }

  /// 형태 · 시작일이 처음과 다른가 (저장하지 않고 나갈 때 묻는다).
  bool get typeDirty {
    final p = initial;
    if (p == null) {
      return unit != PlanUnit.day || startDate != _today();
    }
    return startDate.year != p.startDate.year ||
        startDate.month != p.startDate.month ||
        startDate.day != p.startDate.day;
  }

  void toggleAffiliation(String id) {
    affiliationIds.contains(id)
        ? affiliationIds.remove(id)
        : affiliationIds.add(id);
    notifyListeners();
  }

  /// 저장하면 모임 ID, 실패하면 null.
  Future<String?> save({
    required String title,
    required String description,
  }) async {
    final ids = affiliationIds.toList()..sort();
    final p = initial;
    String? id;
    final ok = await run(() async {
      id = p == null
          ? await _repo.create(
              churchId,
              creatorName: me.name,
              title: title,
              description: description,
              affiliationIds: ids,
              unit: unit,
              startDate: startDate,
            )
          : await _repo
                .update(
                  churchId,
                  p,
                  title: title,
                  description: description,
                  affiliationIds: ids,
                  startDate: canChooseStart ? startDate : null,
                )
                .then((_) => p.id);
    });
    return ok ? id : null;
  }
}
