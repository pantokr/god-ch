import 'package:flutter_test/flutter_test.dart';
import 'package:god_ch/data/bible_books.dart';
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
    expect(p.dayAt(DateTime(2026, 3, 1, 23)), 0);
    expect(p.dayAt(DateTime(2026, 3, 5)), 4);
    expect(p.dayAt(DateTime(2026, 2, 28)), -1);
    // 읽기표 밖의 날은 세지 않는다.
    expect(
      const DevotionProgress(uid: 'u', done: {0, 1, 2, 99}).ratio(10),
      0.3,
    );
  });
}
