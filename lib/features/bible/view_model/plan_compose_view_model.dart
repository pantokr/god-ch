import '../../../core/mvvm/view_model.dart';
import '../../../data/models/devotion_plan.dart';
import '../data/devotion_plan_repository.dart';

/// 묵상 모임 내용 구성: 칸들을 한 칸씩 넣는다. 형태(구성 · 기간 · 진행)와 시작일은 모임을 만들 때 정해져 바뀌지 않는다.
/// 칸마다 읽을 성경 범위를 넣는다.
/// 글은 칸 번호로 묶이므로, 글이 있는 마지막 칸까지([locked]칸)는 빼거나 옮기지 못하고 범위만 고친다.
class PlanComposeViewModel extends ViewModel {
  PlanComposeViewModel(this._repo, this.churchId, this.plan, {this.locked = 0})
    : items = [...plan.readings];

  final DevotionPlanRepository _repo;
  final String churchId;
  final DevotionPlan plan;

  /// 앞에서부터 이만큼의 칸에는 글이 있을 수 있어 빼거나 옮기지 못한다.
  final int locked;

  final List<String> items;

  /// 지금 고친 칸으로 본 모임 (칸 이름 · 날짜 표기용).
  DevotionPlan get preview => DevotionPlan(
    id: plan.id,
    title: plan.title,
    unit: plan.unit,
    startDate: plan.startDate,
    readings: items,
  );

  bool get full => items.length >= DevotionPlan.maxDays;

  /// 처음 상태와 다른가.
  bool get dirty =>
      items.length != plan.readings.length ||
      items.join('|') != plan.readings.join('|');

  bool canRemove(int i) => i >= locked;
  bool canMove(int i, int delta) {
    final j = i + delta;
    return i >= locked && j >= locked && j >= 0 && j < items.length;
  }

  /// 칸 하나를 끝에 더한다.
  void add(String code) {
    if (full || code.isEmpty) return;
    items.add(code);
    notifyListeners();
  }

  /// 여러 칸을 끝에 더한다 (넘치면 자른다).
  void addAll(List<String> codes) {
    final room = DevotionPlan.maxDays - items.length;
    items.addAll(codes.take(room < 0 ? 0 : room));
    notifyListeners();
  }

  void replace(int i, String code) {
    if (code.isEmpty) return;
    items[i] = code;
    notifyListeners();
  }

  void remove(int i) {
    if (!canRemove(i)) return;
    items.removeAt(i);
    notifyListeners();
  }

  void move(int i, int delta) {
    if (!canMove(i, delta)) return;
    final v = items.removeAt(i);
    items.insert(i + delta, v);
    notifyListeners();
  }

  Future<bool> save() =>
      run(() => _repo.compose(churchId, plan, readings: List.of(items)));
}
