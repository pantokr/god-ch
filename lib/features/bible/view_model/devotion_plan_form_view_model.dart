import '../../../core/mvvm/view_model.dart';
import '../../../data/bible_books.dart';
import '../../../data/models/devotion_plan.dart';
import '../../../data/models/member.dart';
import '../data/devotion_plan_repository.dart';

/// 묵상 모임 만들기 · 고치기: 제목 · 소개 · 공개 소속 · 시작일과 읽기 범위(권 · 장)와 하루 분량.
/// 읽기표는 범위와 하루 분량으로 만든다 ([DevotionPlan.buildReadings]).
class DevotionPlanFormViewModel extends ViewModel {
  DevotionPlanFormViewModel(
    this._repo,
    this.churchId, {
    required this.me,
    this.initial,
  }) {
    final p = initial;
    if (p != null) {
      final first = p.rangesOf(0);
      final last = p.rangesOf(p.days - 1);
      if (first.isNotEmpty && last.isNotEmpty) {
        startBook = first.first.book;
        startChapter = first.first.from;
        endBook = last.last.book;
        endChapter = last.last.to;
        perDay = first.fold(0, (a, r) => a + r.chapters).clamp(1, maxPerDay);
      }
      affiliationIds = {...p.affiliationIds};
      startDate = p.startDate;
    } else {
      // 내 소속이 하나뿐이면 미리 고른다.
      if (me.affiliationIds.length == 1) {
        affiliationIds = {me.affiliationIds.first};
      }
    }
  }

  final DevotionPlanRepository _repo;
  final String churchId;
  final Member me;

  /// 고치는 모임 (새로 만들면 null).
  final DevotionPlan? initial;

  static const maxPerDay = 30;

  // 기본: 마태복음 전체를 하루 한 장.
  int startBook = 39;
  int startChapter = 1;
  int endBook = 39;
  int endChapter = 28;
  int perDay = 1;
  Set<String> affiliationIds = {};
  DateTime startDate = DateTime.now();

  List<String> get readings => DevotionPlan.buildReadings(
    startBook: startBook,
    startChapter: startChapter,
    endBook: endBook,
    endChapter: endChapter,
    perDay: perDay,
  );

  /// 끝 범위가 시작보다 앞서면 끝을 시작에 맞춘다.
  void _fixEnd() {
    if (endBook < startBook ||
        (endBook == startBook && endChapter < startChapter)) {
      endBook = startBook;
      endChapter = bibleChapterCounts[startBook];
    }
  }

  void setStart(int book, int chapter) {
    startBook = book;
    startChapter = chapter.clamp(1, bibleChapterCounts[book]);
    _fixEnd();
    notifyListeners();
  }

  void setEnd(int book, int chapter) {
    endBook = book;
    endChapter = chapter.clamp(1, bibleChapterCounts[book]);
    if (endBook < startBook ||
        (endBook == startBook && endChapter < startChapter)) {
      startBook = endBook;
      startChapter = 1;
    }
    notifyListeners();
  }

  /// 한 권 전체로 범위를 맞춘다.
  void setWholeBook(int book) {
    startBook = endBook = book;
    startChapter = 1;
    endChapter = bibleChapterCounts[book];
    notifyListeners();
  }

  /// 여러 권 묶음 (예: 신약 전체 39~65).
  void setBooks(int first, int last) {
    startBook = first;
    startChapter = 1;
    endBook = last;
    endChapter = bibleChapterCounts[last];
    notifyListeners();
  }

  void setPerDay(int v) {
    perDay = v.clamp(1, maxPerDay);
    notifyListeners();
  }

  void setStartDate(DateTime d) {
    startDate = d;
    notifyListeners();
  }

  void toggleAffiliation(String id) {
    affiliationIds.contains(id)
        ? affiliationIds.remove(id)
        : affiliationIds.add(id);
    notifyListeners();
  }

  Future<bool> save({required String title, required String description}) {
    final ids = affiliationIds.toList()..sort();
    final p = initial;
    return run(
      () => p == null
          ? _repo.create(
              churchId,
              creatorName: me.name,
              title: title,
              description: description,
              affiliationIds: ids,
              startDate: startDate,
              readings: readings,
            )
          : _repo.update(
              churchId,
              p,
              title: title,
              description: description,
              affiliationIds: ids,
              startDate: startDate,
              readings: readings,
            ),
    );
  }
}
