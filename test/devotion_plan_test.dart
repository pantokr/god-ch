import 'package:flutter_test/flutter_test.dart';
import 'package:god_ch/data/bible_books.dart';
import 'package:god_ch/data/models/church_content.dart';
import 'package:god_ch/data/models/devotion_plan.dart';

void main() {
  test('성경 66권 장 수의 합은 1189장이다', () {
    expect(bibleChapterCounts.length, bibleBooks.length);
    expect(bibleChapterCounts.fold<int>(0, (a, b) => a + b), 1189);
  });

  test('하루 3장씩 나누면 책을 넘는 날은 두 덩어리가 된다', () {
    // 창세기 49장 ~ 출애굽기 4장 = 6장 → 2일.
    final r = DevotionPlan.buildReadings(
      startBook: 0,
      startChapter: 49,
      endBook: 1,
      endChapter: 4,
      perDay: 3,
    );
    expect(r, ['0:49-50,1:1-1', '1:2-4']);
    final p = DevotionPlan(
      id: 'p',
      title: 't',
      startDate: DateTime(2026, 1, 1),
      readings: r,
    );
    expect(p.labelOf(0), '창세기 49-50장 · 출애굽기 1장');
    expect(p.firstVerseOf(1), '출애굽기 2:1');
    expect(p.chaptersByBook, {0: 2, 1: 4});
    expect(p.chaptersByBookOf({1}), {1: 3});
    expect(p.endDate, DateTime(2026, 1, 2));
  });

  test('성경 전체를 하루 한 장이면 1189일이다', () {
    final r = DevotionPlan.buildReadings(
      startBook: 0,
      startChapter: 1,
      endBook: 65,
      endChapter: 22,
      perDay: 1,
    );
    expect(r.length, 1189);
    expect(r.length <= DevotionPlan.maxDays, isTrue);
  });

  test('틀린 범위는 빈 읽기표다', () {
    expect(
      DevotionPlan.buildReadings(
        startBook: 1,
        startChapter: 1,
        endBook: 0,
        endChapter: 1,
        perDay: 1,
      ),
      isEmpty,
    );
  });

  test('진척 비율과 날짜 계산', () {
    final p = DevotionPlan(
      id: 'p',
      title: 't',
      startDate: DateTime(2026, 3, 1),
      readings: List.filled(10, '0:1-1'),
    );
    expect(p.itemAt(DateTime(2026, 3, 1, 23)), 0);
    expect(p.itemAt(DateTime(2026, 3, 5)), 4);
    expect(p.itemAt(DateTime(2026, 2, 28)), -1);
    // 읽기표 밖의 날은 세지 않는다.
    expect(
      const DevotionProgress(uid: 'u', done: {0, 1, 2, 99}).ratio(10),
      0.3,
    );
  });

  test('주차별 · 성경별 · 구성 전', () {
    final week = DevotionPlan(
      id: 'p',
      title: 't',
      unit: PlanUnit.week,
      startDate: DateTime(2026, 3, 1),
      readings: List.filled(4, '0:1-1'),
    );
    expect(week.itemAt(DateTime(2026, 3, 7)), 0);
    expect(week.itemAt(DateTime(2026, 3, 8)), 1);
    expect(week.itemAt(DateTime(2026, 2, 28)), -1);
    expect(week.itemName(1), '2주차');
    expect(week.endDate, DateTime(2026, 3, 28));

    final book = DevotionPlan(
      id: 'p',
      title: 't',
      unit: PlanUnit.book,
      startDate: DateTime(2020, 1, 1),
      readings: const ['0:1-11', '0:12-50'],
    );
    expect(book.itemAt(DateTime.now()), isNull);
    expect(book.pastLast, isFalse);
    expect(book.isFuture(1), isFalse);

    final empty = DevotionPlan(
      id: 'p',
      title: 't',
      startDate: DateTime(2020, 1, 1),
      readings: const [],
    );
    expect(empty.composing, isTrue);
    expect(empty.pastLast, isFalse);
    expect(empty.postItemName(-1), isNull);
    expect(PlanUnit.of('week'), PlanUnit.week);
    expect(PlanUnit.of(null), PlanUnit.day);
  });

  test('형태 표기: 기간형 매일 · 매주, 기간 없음', () {
    expect(PlanUnit.book.dated, isFalse);
    DevotionPlan plan(PlanUnit u) => DevotionPlan(
      id: 'p',
      title: 't',
      unit: u,
      startDate: DateTime(2026, 1, 1),
      readings: const ['0:1-1'],
    );
    expect(plan(PlanUnit.day).typeLabel, '기간형 · 매일');
    expect(plan(PlanUnit.week).typeLabel, '기간형 · 매주');
    expect(plan(PlanUnit.book).typeLabel, '기간 없음');
  });

  test('분량 끝: 기간형의 마지막 칸이 지나면 pastLast, 칸을 더하면 오늘의 칸부터 다시 이어진다', () {
    final start = DateTime.now().subtract(const Duration(days: 10));
    DevotionPlan plan(int n) => DevotionPlan(
      id: 'p',
      title: 't',
      startDate: DateTime(start.year, start.month, start.day),
      readings: List.filled(n, '0:1-1'),
    );
    expect(plan(7).pastLast, isTrue);
    final more = plan(14);
    expect(more.pastLast, isFalse);
    expect(more.current, 10);
  });

  test('성경을 인용하지 않은 묵상 글은 묵상 첫 줄이 글 이름이다', () {
    expect(ChurchContent.headlineOf('시편 23:1', '묵상'), '시편 23:1');
    expect(ChurchContent.headlineOf('', '  오늘 감사한 일\n둘째 줄'), '오늘 감사한 일');
    expect(ChurchContent.headlineOf('', 'ㄱ' * 50), '${'ㄱ' * 40}…');
  });
}
