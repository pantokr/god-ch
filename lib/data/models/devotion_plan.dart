import 'package:cloud_firestore/cloud_firestore.dart';

import '../bible_books.dart';
import '../bible_reference.dart' show useBookAbbreviation;
import '../firestore_codec.dart';
import 'member.dart';

/// 하루 읽기의 한 덩어리: 한 권 안의 [from]장부터 [to]장까지 (장은 1부터).
class ReadingRange {
  const ReadingRange(this.book, this.from, this.to);

  /// 책 번호 (0 = 창세기).
  final int book;
  final int from;
  final int to;

  int get chapters => to - from + 1;

  /// 저장 형식 "책:시작-끝" (예: "0:1-3").
  String get code => '$book:$from-$to';

  static ReadingRange? parse(String code) {
    final m = RegExp(r'^(\d+):(\d+)-(\d+)$').firstMatch(code.trim());
    if (m == null) return null;
    final book = int.parse(m.group(1)!);
    final from = int.parse(m.group(2)!);
    final to = int.parse(m.group(3)!);
    if (book < 0 || book >= bibleBooks.length || from < 1 || to < from) {
      return null;
    }
    return ReadingRange(book, from, to);
  }

  /// 화면 표기: "창세기 1-3장", "창세기 1장" (개인 설정의 책 이름 줄임말을 따른다).
  String get label {
    final name = useBookAbbreviation
        ? bibleBookAbbreviations[book]
        : bibleBooks[book];
    return from == to ? '$name $from장' : '$name $from-$to장';
  }
}

/// 묵상 모임의 기간 형태와 진행: 기간형 매일(하루에 한 칸) · 기간형 매주(한 주에 한 칸) · 기간 자유형(날짜 없이 차례만).
/// 저장 필드 이름은 `unit`이다 (옛 값 그대로: day · week · book). 만들 때만 정하고 고치지 못한다.
enum PlanUnit {
  day('day', '매일'),
  week('week', '매주'),
  book('book', '자유형');

  const PlanUnit(this.code, this.label);

  /// 저장 값 (`firestore.rules`의 planValid와 같다).
  final String code;
  final String label;

  /// 날짜에 묶이는가 (기간형).
  bool get dated => this != book;

  static PlanUnit of(String? code) =>
      values.firstWhere((u) => u.code == code, orElse: () => day);
}

/// 말씀묵상 모임: `churches/{id}/devotionPlans`. 만들 때 제목 · 소개 · 공개 소속과 함께
/// 기간 형태와 진행([unit]) · 시작일([startDate])을 정한다. 형태는 나중에 고치지 못하고,
/// 시작일은 시작 전에만 고친다. 칸([readings], 칸마다 성경 범위)은 권한이 있는 사람이 내용 구성에서 따로 한 칸씩 넣는다.
/// 묵상 글은 성경을 인용하는 것이 기본이고, 인용 없이 쓰는 것도 된다.
/// 공개 소속([affiliationIds])의 교인이 참여하고 구성 전에도 묵상 글을 올린다 (칸이 없는 글은 `day`가 -1).
/// 칸마다 올린 글은 `devotionPlans/{id}/progress/{uid}`의 [DevotionProgress]에 채워진다.
/// 글자 수 · 개수 제한은 `firestore.rules`의 devotionPlans 규칙과 같아야 한다.
class DevotionPlan {
  const DevotionPlan({
    required this.id,
    required this.title,
    required this.startDate,
    required this.readings,
    this.unit = PlanUnit.day,
    this.description = '',
    this.affiliationIds = const [],
    this.participantIds = const [],
    this.createdBy = '',
    this.creatorName = '',
    this.createdAt,
    this.deleted = false,
  });

  static const maxTitle = 24;
  static const maxDescription = 500;

  /// 커리큘럼의 최대 칸 수 (성경 전체를 하루 한 장씩 읽어도 1189일).
  static const maxDays = 1200;

  /// 공개 소속의 최대 개수.
  static const maxAffiliations = 20;

  final String id;
  final String title;
  final String description;

  /// 공개 범위(소속들). 하나 이상 있다.
  final List<String> affiliationIds;

  /// 기간 형태와 진행 (기간형 매일 · 매주, 기간 자유형).
  final PlanUnit unit;

  /// 첫 칸의 날짜 (시각은 0시). 기간 자유형이면 쓰지 않는다.
  final DateTime startDate;

  /// 칸마다 읽을 범위의 저장 형식 ("0:1-3", 여러 권에 걸치면 "0:50-50,1:1-2"). 구성 전이면 비어 있다.
  final List<String> readings;
  final List<String> participantIds;
  final String createdBy;
  final String creatorName;
  final DateTime? createdAt;
  final bool deleted;

  /// 커리큘럼 칸 수.
  int get count => readings.length;

  /// 커리큘럼이 아직 없다.
  bool get composing => readings.isEmpty;

  /// 칸이 날짜에 묶이는가 (기간형).
  bool get scheduled => unit.dated;

  /// 형태 표기: "기간형 · 매일", "기간형 · 매주", "기간 없음".
  String get typeLabel => scheduled ? '기간형 · ${unit.label}' : '기간 없음';

  /// [i]번째 칸의 이름 ("3일차", "2주차", "5번째").
  String itemName(int i) => switch (unit) {
    PlanUnit.day => '${i + 1}일차',
    PlanUnit.week => '${i + 1}주차',
    PlanUnit.book => '${i + 1}번째',
  };

  /// 글이 속한 칸의 이름. 칸 없는 글(-1)이나 커리큘럼 밖의 칸이면 null.
  String? postItemName(int day) =>
      day >= 0 && day < count ? itemName(day) : null;

  /// [i]번째 칸(0부터)이 시작하는 날짜.
  DateTime dateOf(int i) => DateTime(
    startDate.year,
    startDate.month,
    startDate.day + (unit == PlanUnit.week ? i * 7 : i),
  );

  /// [i]번째 칸이 끝나는 날짜 (주차별은 시작한 날부터 엿새 뒤).
  DateTime lastDateOf(int i) {
    final d = dateOf(i);
    return unit == PlanUnit.week ? DateTime(d.year, d.month, d.day + 6) : d;
  }

  /// 마지막 칸이 끝나는 날.
  DateTime get endDate => lastDateOf(count - 1);

  /// 시작일부터 [now]까지의 날 수 (시작 전이면 음수).
  int _daysFromStart(DateTime now) {
    final start = DateTime(startDate.year, startDate.month, startDate.day);
    final today = DateTime(now.year, now.month, now.day);
    // 일광 절약 시간에도 하루 단위가 어긋나지 않게 반올림한다.
    return (today.difference(start).inHours / 24).round();
  }

  /// 시작일까지 남은 날 수 (시작했으면 0 이하).
  int get daysToStart => -_daysFromStart(DateTime.now());

  /// [now]가 몇 번째 칸인가 (0부터). 시작 전이면 음수, 끝난 뒤면 [count] 이상이다. 성경별은 null.
  int? itemAt(DateTime now) {
    if (!scheduled) return null;
    final days = _daysFromStart(now);
    return unit == PlanUnit.week ? (days / 7).floor() : days;
  }

  /// 오늘의 칸 (성경별은 null).
  int? get current => itemAt(DateTime.now());

  bool get started => (current ?? 0) >= 0;

  /// 분량 끝: 기간형의 마지막 칸이 지났다 (구성 전 · 기간 자유형은 해당 없음).
  /// 모임이 끝난 것은 아니다: 칸을 더 넣으면 오늘의 칸부터 다시 이어진다.
  bool get pastLast => !composing && scheduled && current! >= count;

  /// [i]번째 칸을 아직 쓸 수 없는가 (날짜가 오지 않았다).
  bool isFuture(int i) {
    final c = current;
    return c != null && i > c;
  }

  bool joinedBy(String uid) => participantIds.contains(uid);

  /// [me]에게 보이는 모임인가: 교역자 이상은 모두, 교인은 공개 소속 중 하나라도 내 소속이면.
  bool visibleTo(Member me) =>
      me.isStaff || affiliationIds.any(me.affiliationIds.contains);

  /// [day]번째 칸의 읽기 범위들.
  List<ReadingRange> rangesOf(int day) => day < 0 || day >= count
      ? const []
      : [for (final c in readings[day].split(',')) ?ReadingRange.parse(c)];

  /// [day]번째 날의 읽기 표기 (예: "창세기 1-3장").
  String labelOf(int day) => rangesOf(day).map((r) => r.label).join(' · ');

  /// [day]번째 날 첫 장의 첫 절 (구절 고르기 화면을 그 장에서 연다, 예: "창세기 1:1").
  String firstVerseOf(int day) {
    final r = rangesOf(day);
    if (r.isEmpty) return '';
    return '${bibleBooks[r.first.book]} ${r.first.from}:1';
  }

  /// 커리큘럼 전체의 책별 장 수 (책 번호 → 장 수, 성경 순서).
  Map<int, int> get chaptersByBook =>
      chaptersByBookOf(List<int>.generate(count, (i) => i));

  /// [doneDays]에 든 날들의 책별 장 수.
  Map<int, int> chaptersByBookOf(Iterable<int> doneDays) {
    final out = <int, int>{};
    for (final d in doneDays) {
      for (final r in rangesOf(d)) {
        out[r.book] = (out[r.book] ?? 0) + r.chapters;
      }
    }
    return Map.fromEntries(
      out.entries.toList()..sort((a, b) => a.key.compareTo(b.key)),
    );
  }

  /// 읽기표의 모든 장 수.
  int get totalChapters => chaptersByBook.values.fold(0, (a, b) => a + b);

  /// 공개 소속 범위가 [names]에서 어떻게 불리는가 (모르는 소속은 뺀다).
  List<String> affiliationNames(Map<String, String> names) => [
    for (final id in affiliationIds) ?names[id],
  ];

  /// [startBook]권 [startChapter]장부터 [endBook]권 [endChapter]장까지를 하루 [perDay]장씩 나눈 읽기표.
  /// 장은 1부터. 범위가 틀리면 빈 목록이다.
  static List<String> buildReadings({
    required int startBook,
    required int startChapter,
    required int endBook,
    required int endChapter,
    required int perDay,
  }) {
    if (perDay < 1 ||
        startBook < 0 ||
        endBook >= bibleBooks.length ||
        startBook > endBook ||
        (startBook == endBook && startChapter > endChapter)) {
      return const [];
    }
    // 범위 안의 모든 장을 차례로 늘어놓는다.
    final chapters = <(int, int)>[];
    for (var b = startBook; b <= endBook; b++) {
      final first = b == startBook ? startChapter : 1;
      final last = b == endBook ? endChapter : bibleChapterCounts[b];
      for (var c = first; c <= last; c++) {
        if (c >= 1 && c <= bibleChapterCounts[b]) chapters.add((b, c));
      }
    }
    final out = <String>[];
    for (var i = 0; i < chapters.length; i += perDay) {
      final day = chapters.sublist(
        i,
        i + perDay > chapters.length ? chapters.length : i + perDay,
      );
      // 같은 책의 이어진 장들을 한 덩어리로 묶는다.
      final ranges = <ReadingRange>[];
      for (final (b, c) in day) {
        final last = ranges.isEmpty ? null : ranges.last;
        if (last != null && last.book == b && last.to == c - 1) {
          ranges[ranges.length - 1] = ReadingRange(b, last.from, c);
        } else {
          ranges.add(ReadingRange(b, c, c));
        }
      }
      out.add(ranges.map((r) => r.code).join(','));
    }
    return out;
  }

  factory DevotionPlan.fromDoc(DocumentSnapshot<Json> doc) {
    final d = doc.data() ?? const {};
    return DevotionPlan(
      id: doc.id,
      title: d['title'] as String? ?? '',
      description: d['description'] as String? ?? '',
      affiliationIds: List<String>.from(
        d['affiliationIds'] as List? ?? const [],
      ),
      unit: PlanUnit.of(d['unit'] as String?),
      startDate: toDate(d['startDate']) ?? DateTime.now(),
      readings: List<String>.from(d['readings'] as List? ?? const []),
      participantIds: List<String>.from(
        d['participantIds'] as List? ?? const [],
      ),
      createdBy: d['createdBy'] as String? ?? '',
      creatorName: d['creatorName'] as String? ?? '',
      createdAt: toDate(d['createdAt']),
      deleted: d['deleted'] == true,
    );
  }
}

/// 묵상 모임 참여자 한 사람의 진척: 묵상 글을 올린 날들([done], 0부터).
/// `devotionPlans/{모임}/progress/{uid}`. 본인만 쓴다.
class DevotionProgress {
  const DevotionProgress({
    required this.uid,
    this.name = '',
    this.photoUrl = '',
    this.done = const {},
    this.updatedAt,
  });

  final String uid;
  final String name;
  final String photoUrl;
  final Set<int> done;
  final DateTime? updatedAt;

  /// 커리큘럼 [days]칸 중 채운 비율 (0~1).
  double ratio(int days) =>
      days <= 0 ? 0 : (done.where((d) => d < days).length / days).clamp(0, 1);

  factory DevotionProgress.fromDoc(DocumentSnapshot<Json> doc) {
    final d = doc.data() ?? const {};
    return DevotionProgress(
      uid: doc.id,
      name: d['name'] as String? ?? '',
      photoUrl: d['photoUrl'] as String? ?? '',
      done: {
        for (final v in d['done'] as List? ?? const [])
          if (v is num) v.toInt(),
      },
      updatedAt: toDate(d['updatedAt']),
    );
  }
}
