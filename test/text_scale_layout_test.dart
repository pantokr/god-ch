import 'package:god_ch/data/models/church.dart';
import 'package:god_ch/data/models/activity_log.dart';
import 'package:god_ch/features/platform/view/activity_log_page.dart';
import 'package:god_ch/core/icons.dart';
import 'package:god_ch/features/activity/data/activity_log_repository.dart';
import 'package:god_ch/features/auth/view/sign_up_page.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:god_ch/app/app_scope.dart';
import 'package:god_ch/app/list_style_controller.dart';
import 'package:god_ch/app/preferences_controller.dart';
import 'package:god_ch/app/theme_mode_controller.dart';
import 'package:god_ch/core/layout/manage_list_row.dart';
import 'package:god_ch/core/theme.dart';
import 'package:god_ch/core/widgets/casual_card.dart';
import 'package:god_ch/core/widgets/expandable_text.dart';
import 'package:god_ch/core/widgets/labeled_field.dart';
import 'package:god_ch/core/widgets/view_mode_toggle.dart';
import 'package:god_ch/data/models/affiliation.dart';
import 'package:god_ch/data/models/app_notification.dart';
import 'package:god_ch/data/models/meeting.dart';
import 'package:god_ch/features/meetings/data/notice_repository.dart';
import 'package:god_ch/data/models/notice.dart';
import 'package:god_ch/data/models/person_card.dart';
import 'package:god_ch/features/home/view/home_page.dart';
import 'package:god_ch/features/meetings/view/meeting_detail_page.dart';
import 'package:god_ch/features/meetings/view/meetings_page.dart';
import 'package:god_ch/data/models/meeting_comment.dart';
import 'package:god_ch/data/models/meeting_settings.dart';
import 'package:god_ch/data/models/member.dart';
import 'package:god_ch/data/models/church_content.dart';
import 'package:god_ch/data/models/devotion_plan.dart';
import 'package:god_ch/core/widgets/shadow_switch.dart';
import 'package:god_ch/features/meetings/view_model/my_meetings_view_model.dart';
import 'package:god_ch/features/home/view/post_meta.dart';
import 'package:god_ch/core/widgets/role_chips.dart';
import 'package:god_ch/features/bible/view/verse_card.dart';
import 'package:god_ch/features/shell/view/preferences_page.dart';
import 'package:god_ch/features/bible/view/bible_page.dart' show BiblePage;
import 'package:god_ch/features/bible/view/devotion_plan_page.dart';
import 'package:god_ch/data/models/devotion_settings.dart';
import 'package:god_ch/data/models/position.dart';
import 'package:god_ch/data/models/prayer.dart';
import 'package:god_ch/data/models/prayer_settings.dart';
import 'package:god_ch/data/models/reaction.dart';
import 'package:god_ch/features/bible/view/bible_page.dart' show DevotionCard;
import 'package:god_ch/features/prayers/view/prayer_board_page.dart'
    show PrayerTile;
import 'package:god_ch/features/prayers/view/prayer_settings_panel.dart';
import 'package:god_ch/features/prayers/view/reaction_bar.dart';
import 'package:god_ch/features/admin/data/position_repository.dart';
import 'package:god_ch/features/admin/view/affiliation_manage_page.dart';
import 'package:god_ch/features/admin/view/church_members_tab.dart';
import 'package:god_ch/features/admin/view/position_manage_page.dart';
import 'package:god_ch/features/auth/data/auth_repository.dart';
import 'package:god_ch/features/auth/data/profile_repository.dart';
import 'package:god_ch/features/bible/data/bible_repository.dart';
import 'package:god_ch/features/church/data/affiliation_repository.dart';
import 'package:god_ch/features/church/data/church_closure_repository.dart';
import 'package:god_ch/features/church/data/church_repository.dart';
import 'package:god_ch/features/church/data/church_request_repository.dart';
import 'package:god_ch/features/home/data/content_repository.dart';
import 'package:god_ch/features/inquiry/data/inquiry_repository.dart';
import 'package:god_ch/features/home/data/reflection_repository.dart';
import 'package:god_ch/features/meetings/data/meeting_repository.dart';
import 'package:god_ch/features/bible/data/devotion_plan_repository.dart';
import 'package:god_ch/features/meetings/view/meeting_form.dart';
import 'package:god_ch/features/members/data/member_repository.dart';
import 'package:god_ch/features/notifications/data/notification_repository.dart';
import 'package:god_ch/features/people/data/people_repository.dart';
import 'package:god_ch/features/platform/data/church_registry_repository.dart';
import 'package:god_ch/features/prayers/data/prayer_repository.dart';

class _Auth extends Fake implements AuthRepository {}

class _Profiles extends Fake implements ProfileRepository {}

class _Churches extends Fake implements ChurchRepository {}

class _Requests extends Fake implements ChurchRequestRepository {}

class _Registry extends Fake implements ChurchRegistryRepository {
  @override
  Stream<List<Church>> churches() =>
      _many([const Church(id: 'c1', name: '은혜교회', phone: '', address: '')]);
}

class _Closures extends Fake implements ChurchClosureRepository {}

class _Affs extends Fake implements AffiliationRepository {
  @override
  Stream<List<Affiliation>> affiliations(String churchId) => _many(const [
    Affiliation('a1', '청년회'),
    Affiliation('a2', '아주 긴 이름의 소속 모임 이름이 카드에 들어갑니다'),
  ]);
}

/// 실제 저장소(SharedStreams)처럼 여러 곳이 들어도 되고, 새로 듣는 쪽에 값을 바로 주는 스트림.
Stream<T> _many<T>(T value) => Stream<T>.multi((c) => c.add(value));

class _Contents extends Fake implements ContentRepository {
  @override
  Stream<List<ChurchContent>> ofPlans(
    String churchId,
    Stream<List<String>> planIds, {
    int perPlan = 60,
    int limit = 150,
  }) =>
      // 실제 ofPlans처럼 한 번만 들을 수 있는 스트림 (ViewModel이 Replay로 감싸야 한다).
      Stream.value([
        ChurchContent(
          id: 'd1',
          kind: ContentKind.devotion,
          title: '창1:1',
          body: '1 태초에',
          date: DateTime.now(),
          meditation: '묵상 내용이 열 글자 이상입니다.',
          authorId: 'x',
          authorName: '작성자',
          planId: 'p1',
          createdAt: DateTime.now(),
          extras: const [
            DevotionPassage(
              title: '요 3:16',
              body: '16 하나님이',
              meditation: '두 번째 묵상입니다 충분히',
            ),
          ],
        ),
      ]);

  @override
  Stream<List<ChurchContent>> ofPlan(
    String churchId,
    String planId, {
    int limit = 300,
  }) => _many([
    ChurchContent(
      id: 'd9',
      kind: ContentKind.devotion,
      title: '창1:1',
      body: '1 태초에',
      date: DateTime.now(),
      meditation: '묵상 내용이 열 글자 이상입니다.',
      authorId: 'x',
      authorName: '작성자',
      planId: 'p1',
      day: 3,
      createdAt: DateTime.now(),
    ),
  ]);

  @override
  Stream<DevotionSettings> settings(String churchId) =>
      _many(DevotionSettings.standard);
}

class _Reflections extends Fake implements ReflectionRepository {
  @override
  Stream<int> count(String churchId, String devotionId) => _many(12);
}

class _Meetings extends Fake implements MeetingRepository {
  @override
  Stream<List<Meeting>> latest(String churchId, {int limit = 300}) =>
      _many(_periodMeetings);

  @override
  Stream<Meeting?> one(String churchId, String id) =>
      _many(_periodMeetings.where((m) => m.id == id).firstOrNull);

  @override
  Stream<MeetingSettings> settings(String churchId) =>
      _many(const MeetingSettings());

  @override
  Stream<List<MeetingComment>> comments(String churchId, String meetingId) =>
      _many(const []);

  @override
  Future<void> addView(String churchId, String id) async {}

  @override
  Future<String?> exampleUrl(String seed) async => null;

  @override
  NoticeRepository get notices => _Notices();
}

class _Notices extends Fake implements NoticeRepository {
  @override
  Stream<List<Notice>> latest(String churchId, {int limit = 50}) =>
      _many(const []);

  @override
  Stream<List<Notice>> publishedLatest(String churchId, {int limit = 100}) =>
      _many(const []);
}

/// 시험용 기간 모임: 진행 중 · 다가오는 · 끝난 모임, 승인 필요, 회비, 교회 전체 공개.
final _periodMeetings = () {
  final now = DateTime.now();
  DateTime d(int days, [int h = 9]) =>
      DateTime(now.year, now.month, now.day + days, h);
  return [
    Meeting(
      id: 'm1',
      title: '겨울 수련회',
      description: '2박 3일 겨울 수련회입니다.',
      place: '양평수양관',
      date: d(15, 15),
      endDate: d(17, 13),
      capacity: 40,
      fee: 80000,
      leaderId: 'u1',
      leaderName: '송규민',
      participantIds: const ['u1', 'x2', 'x3'],
      likedBy: const ['x2'],
      createdAt: d(-3),
    ),
    Meeting(
      id: 'm2',
      title: '성탄 찬양 연습',
      description: '매주 화 · 목 저녁',
      place: '본당',
      date: d(-10, 19),
      endDate: d(13, 21),
      capacity: 20,
      leaderId: 'u1',
      leaderName: '송규민',
      participantIds: const ['u1'],
      affiliationIds: const ['a1'],
      createdAt: d(-20),
    ),
    Meeting(
      id: 'm3',
      title: '가을 성경학교',
      description: '',
      place: '교육관',
      date: d(-31),
      endDate: d(-27, 16),
      capacity: 30,
      fee: 10000,
      leaderId: 'u1',
      leaderName: '송규민',
      participantIds: const ['u1', 'x2'],
      affiliationIds: const ['a1'],
      createdAt: d(-40),
    ),
    Meeting(
      id: 'm4',
      title: '제주 아웃리치',
      description: '모임장 승인 후 확정',
      place: '제주',
      date: d(66, 8),
      endDate: d(69, 20),
      capacity: 15,
      fee: 350000,
      needsApproval: true,
      leaderId: 'x9',
      leaderName: '이서연',
      participantIds: const ['x9'],
      pendingIds: const ['u1', 'x3'],
      affiliationIds: const ['a1'],
      createdAt: d(-1),
    ),
  ];
}();

class _DevotionPlans extends Fake implements DevotionPlanRepository {
  @override
  Stream<List<DevotionPlan>> all(String churchId) => _many([_plan]);

  @override
  Stream<DevotionPlan?> one(String churchId, String id) => _many(_plan);

  @override
  Stream<List<DevotionProgress>> progress(String churchId, String planId) =>
      _many([
        DevotionProgress(uid: _me.id, name: '나', done: const {0, 1, 2}),
      ]);
}

/// 시험용 묵상 모임: 아주 긴 제목 · 소속 둘. 단위별 시험에서 [_variants]로 바꿔 끼운다.
var _plan = _dayPlan;
final _dayPlan = DevotionPlan(
  id: 'p1',
  title: '스물네 글자 제목의 아주 긴 말씀묵상 모임 이름',
  startDate: DateTime.now().subtract(const Duration(days: 3)),
  readings: DevotionPlan.buildReadings(
    startBook: 0,
    startChapter: 1,
    endBook: 1,
    endChapter: 40,
    perDay: 3,
  ),
  affiliationIds: const ['a1', 'a2'],
  // 시험하는 사람(u)도 참여해 카드 줄에 진척 막대가 그려진다 (IntrinsicHeight 안의 LayoutBuilder 확인).
  participantIds: const ['u1', 'u'],
);

/// 단위별 묵상 모임 (주차별 · 성경별 · 구성 전 · 시작 전).
final _variants = <String, DevotionPlan>{
  '주차별': DevotionPlan(
    id: 'p1',
    title: '시편 주간 묵상',
    unit: PlanUnit.week,
    startDate: DateTime.now().subtract(const Duration(days: 21)),
    readings: [for (var i = 1; i <= 150; i += 15) '18:$i-${i + 14}'],
    affiliationIds: const ['a1'],
    participantIds: const ['u1', 'u'],
  ),
  '성경별': DevotionPlan(
    id: 'p1',
    title: '사복음서 깊이 읽기',
    unit: PlanUnit.book,
    startDate: DateTime(2020),
    readings: const ['39:1-4', '39:5-7', '40:1-5'],
    affiliationIds: const ['a1'],
    participantIds: const ['u1', 'u'],
  ),
  '구성 전': DevotionPlan(
    id: 'p1',
    title: '새벽 묵상 나눔',
    startDate: DateTime.now(),
    readings: const [],
    affiliationIds: const ['a1'],
    participantIds: const ['u1', 'u'],
  ),
  '시작 전': DevotionPlan(
    id: 'p1',
    title: '다음 달 통독',
    startDate: DateTime.now().add(const Duration(days: 10)),
    readings: const ['0:1-3', '0:4-6'],
    affiliationIds: const ['a1'],
    participantIds: const ['u1', 'u'],
  ),
};

class _People extends Fake implements PeopleRepository {
  @override
  ValueListenable<Map<String, String>> photos(String churchId) =>
      ValueNotifier(const {});

  @override
  Stream<List<PersonCard>> people(String churchId) => _many(const []);
}

class _Prayers extends Fake implements PrayerRepository {
  static const legacySettings = PrayerSettings(
    reactions: {'pray', 'love', 'cheer', 'peace'},
  );

  @override
  Stream<PrayerSettings> settings(String churchId) => _many(legacySettings);

  @override
  Stream<ReactionSummary> reactions(String churchId, String prayerId) =>
      _many(ReactionSummary.empty);

  @override
  Stream<int> commentCount(String churchId, String prayerId) => _many(7);

  @override
  Stream<List<Prayer>> feedFor(
    String churchId, {
    List<String>? affiliationIds,
    int limit = 30,
  }) => _many(const []);
}

class _Notifications extends Fake implements NotificationRepository {
  // 홈의 새 댓글 카드: 긴 글 제목과 이름이 한 줄씩 잘리는지 본다.
  @override
  Stream<List<AppNotification>> notifications() => Stream.value([
    AppNotification(
      id: 'n1',
      title: '댓글 · 아주 긴 제목의 중보기도 글이 홈의 새 댓글 카드에 들어갑니다',
      body: '아주 긴 이름의 교인님이 댓글을 남겼어요.',
      type: NotificationType.postComment,
      read: false,
      churchId: 'c',
      postKind: 'prayer',
      postId: 'p1',
    ),
  ]);
}

class _Bible extends Fake implements BibleRepository {}

class _Inquiries extends Fake implements InquiryRepository {}

class _Activity extends Fake implements ActivityLogRepository {
  static final items = [
    ActivityLog(
      id: '1',
      uid: 'u1',
      userName: '김성도',
      type: ActivityType.login,
      at: DateTime(2026, 11, 11, 9, 30),
    ),
    ActivityLog(
      id: '2',
      uid: 'u2',
      userName: '이집사',
      type: ActivityType.meetingCreate,
      churchId: 'c1',
      summary: '성경 공부 모임을 아주 길게 이어서 쓴 제목',
      at: DateTime(2026, 11, 11, 9, 31),
    ),
  ];
  final requested = <String>[];

  @override
  Stream<List<ActivityLog>> recent({int limit = 200}) {
    requested.add('recent/$limit');
    return _many(items);
  }

  @override
  Stream<List<ActivityLog>> byUser(String uid, {int limit = 200}) {
    requested.add('byUser/$uid/$limit');
    return _many([
      for (final l in items)
        if (l.uid == uid) l,
    ]);
  }
}

class _Positions extends Fake implements PositionRepository {
  @override
  Stream<List<Position>> positions(String churchId) => _many(const [
    Position(id: 'p1', name: '찬양팀', permissions: {'prayer.write'}),
  ]);
}

class _Members extends Fake implements MemberRepository {
  @override
  Future<void> syncAdminAffiliations(String churchId) async {}

  @override
  Stream<List<Member>> members(String churchId) => _many([
    const Member(
      id: 'm1',
      churchId: 'c',
      churchName: '교회',
      name: '아주긴이름을가진교인이름',
      role: Role.staff,
      status: MemberStatus.approved,
      loginId: 'verylongloginid',
      affiliationIds: ['a1', 'a2'],
      positionId: 'p1',
    ),
    const Member(
      id: 'm2',
      churchId: 'c',
      churchName: '교회',
      name: '홍길동',
      role: Role.member,
      status: MemberStatus.approved,
    ),
    Member(
      id: 'm3',
      churchId: 'c',
      churchName: '교회',
      name: '입장신청자',
      role: Role.member,
      status: MemberStatus.pending,
      loginId: 'newcomer',
      phone: '010-1234-5678',
      affiliationIds: const ['a1'],
      createdAt: DateTime(2026, 11, 9, 14, 30),
    ),
  ]);
}

const _me = Member(
  id: 'u',
  churchId: 'c',
  churchName: '교회',
  name: '관리자',
  role: Role.admin,
  status: MemberStatus.approved,
);

/// 앱이 쓰는 글씨 배율: 폰(좁은 화면)은 1.08, 와이드는 1.18에 개인 설정 배율(작게 0.92 · 보통 1.0 · 크게 1.12)을 곱한다.
final _cases = <(String, double, double)>[
  for (final size in TextSize.values) ...[
    ('폰 · ${size.label}', 390, 1.08 * size.factor),
    ('와이드 · ${size.label}', 1000, 1.18 * size.factor),
  ],
];

Widget _scoped(Widget child, double scale, [PreferencesController? prefs]) =>
    AppScope(
      themeMode: ThemeModeController(null),
      listStyle: ListStyleController(null),
      preferences: prefs ?? PreferencesController(null),
      auth: _Auth(),
      profiles: _Profiles(),
      churches: _Churches(),
      churchRequests: _Requests(),
      churchRegistry: _Registry(),
      churchClosures: _Closures(),
      affiliations: _Affs(),
      contents: _Contents(),
      reflections: _Reflections(),
      meetings: _Meetings(),
      devotionPlans: _DevotionPlans(),
      positions: _Positions(),
      members: _Members(),
      people: _People(),
      prayers: _Prayers(),
      notifications: _Notifications(),
      bible: _Bible(),
      activityLogs: _Activity(),
      inquiries: _Inquiries(),
      child: MaterialApp(
        theme: buildTheme(Brightness.light),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(body: child),
      ),
    );

Future<void> _pump(
  WidgetTester tester,
  Widget child,
  double width,
  double scale, [
  PreferencesController? prefs,
]) async {
  tester.view.physicalSize = Size(width, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_scoped(child, scale, prefs));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void _noop() {}

void main() {
  testWidgets('기존 평안 반응 설정이 있어도 관리와 게시글에서 표시하지 않는다', (tester) async {
    await _pump(
      tester,
      Column(
        children: [
          PrayerSettingsPanel(
            settings: _Prayers.legacySettings,
            onChanged: (_) {},
          ),
          const ReactionBar(churchId: 'c', prayerId: 'p'),
        ],
      ),
      390,
      1.21,
    );

    expect(find.textContaining('평안을 빌어요'), findsNothing);
    expect(find.byTooltip('평안을 빌어요'), findsNothing);
    for (final label in ['함께 중보기도해요', '사랑해요', '힘내세요']) {
      expect(find.textContaining(label), findsOneWidget);
      expect(find.byTooltip(label), findsOneWidget);
    }
    const peaceOnly = PrayerSettings(reactions: {'peace'});
    expect(peaceOnly.reactionsOn, isFalse);
    expect(peaceOnly.toMap()['reactions'], isEmpty);
  });

  testWidgets('좁은 모임 양식에서 일시는 한 줄, 기간은 두 줄로 표시한다', (tester) async {
    final year = DateTime.now().year + 1;
    final startDate = DateTime(year, 12, 10, 19, 30);
    final endDate = DateTime(year, 12, 12, 21, 30);
    final startDay = '월화수목금토일'[startDate.weekday - 1];
    final endDay = '월화수목금토일'[endDate.weekday - 1];
    MeetingFormResult? result;
    await _pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            result = await showMeetingForm(
              context,
              me: _me,
              upload: (_, _) async => null,
              initial: Meeting(
                id: 'm1',
                title: '모임',
                description: '',
                place: '',
                date: startDate,
                capacity: 8,
                leaderId: _me.id,
                leaderName: _me.name,
              ),
            );
          },
          child: const Text('열기'),
        ),
      ),
      320,
      1.21,
    );
    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();

    final single = find.widgetWithText(
      OutlinedButton,
      '12/10($startDay) 19:30',
    );
    expect(single, findsOneWidget);
    expect(find.textContaining('종료'), findsNothing);

    await tester.tap(find.text('기간'));
    await tester.pumpAndSettle();
    final start = find.widgetWithText(
      OutlinedButton,
      '시작  12/10($startDay) 19:30',
    );
    final end = find.widgetWithText(
      OutlinedButton,
      '종료  12/10($startDay) 21:30',
    );
    expect(single, findsNothing);
    expect(start, findsOneWidget);
    expect(end, findsOneWidget);
    expect(tester.getTopLeft(start).dx, tester.getTopLeft(end).dx);
    expect(tester.getBottomLeft(start).dy, lessThan(tester.getTopLeft(end).dy));
    expect(tester.takeException(), isNull);

    await tester.tap(end);
    await tester.pumpAndSettle();
    expect(find.text('종료 날짜'), findsOneWidget);
    await tester.tap(find.text('12'));
    await tester.tap(find.widgetWithText(FilledButton, '확인'));
    await tester.pumpAndSettle();
    expect(find.text('종료 시각'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, '확인'));
    await tester.pumpAndSettle();
    expect(find.text('종료  12/12($endDay) 21:30'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, '저장'));
    await tester.pumpAndSettle();
    expect(result?.date, startDate);
    expect(result?.endDate, endDate);
  });

  testWidgets('모임 만들기에서 기간 버튼을 입력칸에 맞추고 지난 일정을 막는다', (tester) async {
    await _pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () =>
              showMeetingForm(context, me: _me, upload: (_, _) async => null),
          child: const Text('열기'),
        ),
      ),
      1000,
      1.32,
    );
    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('기간'));
    await tester.pumpAndSettle();

    final start = find.ancestor(
      of: find.textContaining('시작  '),
      matching: find.byType(OutlinedButton),
    );
    final end = find.ancestor(
      of: find.textContaining('종료  '),
      matching: find.byType(OutlinedButton),
    );
    final place = find.descendant(
      of: find.byWidgetPredicate((w) => w is LabeledField && w.label == '장소'),
      matching: find.byType(TextField),
    );
    final inputX = tester.getTopLeft(place).dx;
    expect(tester.getTopLeft(start).dx, inputX);
    expect(tester.getTopLeft(end).dx, inputX);

    await tester.tap(start);
    await tester.pumpAndSettle();
    await tester.tap(find.text('오늘'));
    await tester.pumpAndSettle();
    final previousMonth = find.byWidgetPredicate(
      (w) => w is IconButton && w.tooltip == '이전 달',
    );
    expect(tester.widget<IconButton>(previousMonth).onPressed, isNull);
    final today = DateTime.now();
    if (today.day > 1) {
      final yesterday = find.ancestor(
        of: find.text('${today.day - 1}'),
        matching: find.byType(InkWell),
      );
      expect(tester.widget<InkWell>(yesterday).onTap, isNull);
    }

    final confirm = find.widgetWithText(FilledButton, '확인');
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    await tester.tap(find.text('지금'));
    await tester.pumpAndSettle();
    expect(find.text('이미 지난 시각입니다.'), findsOneWidget);
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
  });

  // 제목 30자(띄어쓰기 없는 한글: 가장 넓은 경우)가 폰 너비에서도 두 줄 안에 다 보이는가.
  for (final width in [320.0, 360.0, 412.0, 880.0]) {
    for (final grid in [false, true]) {
      testWidgets(
        '중보기도 제목 30자가 다 보인다 (리스트 3줄 · 그리드 5줄 안, ${width.toInt()}px ${grid ? '그리드' : '리스트'})',
        (tester) async {
          final title = ('가나다라마바사아자차카타파하' * 3).substring(0, Prayer.maxTitle);
          final tile = PrayerTile(
            prayer: Prayer(
              id: 'fit',
              authorId: 'x',
              authorName: '긴이름을가진작성자',
              title: title,
              content: '내용',
              visibility: PrayerVisibility.public,
              deleted: false,
              createdAt: DateTime.now(),
            ),
            me: _me,
            settings: PrayerSettings.standard,
            gutter: grid ? 0 : null,
            grid: grid,
          );
          await _pump(
            tester,
            SingleChildScrollView(
              child: grid ? TwoColumn(children: [tile]) : tile,
            ),
            width,
            1.0,
          );
          expect(tester.takeException(), isNull);
          final paragraph = tester.renderObject<RenderParagraph>(
            find.text(title),
          );
          expect(paragraph.didExceedMaxLines, isFalse);
          // 리스트는 세 줄 안에 보인다.
          if (!grid) expect(paragraph.maxLines, 3);
        },
      );
    }
  }

  for (final (name, width, scale) in _cases) {
    group('글씨 크기 $name (배율 ${scale.toStringAsFixed(2)})', () {
      testWidgets('소속 관리 카드(미배정 포함)가 넘치지 않는다', (tester) async {
        await _pump(tester, const AffiliationManagePage(me: _me), width, scale);
        expect(tester.takeException(), isNull);
      });

      testWidgets('회원 관리 목록 줄이 넘치지 않는다', (tester) async {
        await _pump(tester, const ChurchMembersTab(me: _me), width, scale);
        expect(tester.takeException(), isNull);
      });

      testWidgets('입장 요청 줄을 누르면 그 사람의 상세 정보가 열린다', (tester) async {
        await _pump(tester, const ChurchMembersTab(me: _me), width, scale);
        await tester.tap(find.textContaining('입장신청자'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.takeException(), isNull);
        expect(find.text('010-1234-5678'), findsOneWidget);
        expect(find.text('newcomer'), findsOneWidget);
        expect(find.text('승인 대기'), findsOneWidget);
        expect(find.text('요청일'), findsOneWidget);
        // 상세 페이지는 보기만 한다: 역할 · 상태를 고치는 칸이 없다.
        expect(find.text('저장'), findsNothing);
      });

      testWidgets('회원가입 화면이 넘치지 않고 입력 묶음이 모두 보인다', (tester) async {
        await _pump(tester, const SignUpPage(), width, scale);
        expect(tester.takeException(), isNull);
        expect(find.text('회원가입'), findsOneWidget);
        expect(find.text('로그인 정보'), findsOneWidget);
        expect(find.text('기본 정보'), findsOneWidget);
        // 주소 · 생년월일은 가입 때 받지 않는다 (교회에 입장할 때 한 번 제출한다).
        expect(find.text('추가 정보 (선택)'), findsNothing);
      });

      testWidgets('개인정보 동의: 줄을 누르면 체크되고 내용 보기에서 바로 동의한다', (tester) async {
        await _pump(tester, const SignUpPage(), width, scale);
        bool checked() =>
            find.byIcon(AppIcons.checkCircleFill).evaluate().isNotEmpty;
        await tester.ensureVisible(find.text('전체 내용 보기'));
        await tester.pump();
        await tester.tap(
          find.textContaining('개인정보 제3자 제공 동의', findRichText: true),
        );
        await tester.pump();
        expect(checked(), isTrue);
        await tester.tap(
          find.textContaining('개인정보 제3자 제공 동의', findRichText: true),
        );
        await tester.pump();
        expect(checked(), isFalse);
        await tester.tap(find.text('전체 내용 보기'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull);
        expect(find.text('제공받는 자'), findsOneWidget);
        await tester.tap(find.text('동의'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(checked(), isTrue);
        expect(tester.takeException(), isNull);
      });

      testWidgets('활동 기록 화면이 넘치지 않고, 줄을 누르면 그 회원만 본다', (tester) async {
        await _pump(tester, const ActivityLogPage(), width, scale);
        expect(tester.takeException(), isNull);
        expect(find.text('김성도 · 로그인'), findsOneWidget);
        expect(find.text('이집사 · 모임 만들기'), findsOneWidget);
        expect(find.textContaining('은혜교회 · 성경 공부'), findsOneWidget);
        await tester.tap(find.text('김성도 · 로그인'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
        expect(find.text('이집사 · 모임 만들기'), findsNothing);
      });

      testWidgets('직급 관리가 넘치지 않는다', (tester) async {
        await _pump(tester, const PositionManagePage(me: _me), width, scale);
        expect(tester.takeException(), isNull);
      });

      testWidgets('교회 관리자 인원 창이 오류 없이 열린다', (tester) async {
        await _pump(tester, const PositionManagePage(me: _me), width, scale);
        await tester.tap(find.byTooltip('인원').first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull);
        expect(find.text('교회 관리자 인원'), findsOneWidget);
      });

      testWidgets('직급 수정 페이지(권한명 · 범위 나열)가 넘치지 않는다', (tester) async {
        await _pump(tester, const PositionManagePage(me: _me), width, scale);
        // 직접 만든 직급(찬양팀)의 연필을 눌러 수정 페이지를 연다.
        await tester.tap(find.byTooltip('수정').at(2));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull);
        expect(find.text('범위'), findsNothing);
        expect(find.text('전체 게시물'), findsWidgets);
        expect(find.text('본인 게시물'), findsWidgets);
      });

      testWidgets('관리 목록 줄(이름 · 표시 · 칩 · 버튼)이 넘치지 않는다', (tester) async {
        await _pump(
          tester,
          Column(
            children: [
              Builder(
                builder: (context) => ManageListRow(
                  leading: ManageListRow.avatar(context, '가'),
                  title: '아주 긴 이름을 가진 교인의 이름이 여기에 들어갑니다 (verylongid)',
                  badge: '본인',
                  line1: '요청일 11.09',
                  affiliations: const ['청년회', '장년회', '풋살모임'],
                  trailing: [
                    TextButton(onPressed: () {}, child: const Text('관리')),
                    TextButton(onPressed: () {}, child: const Text('삭제')),
                  ],
                ),
              ),
            ],
          ),
          width,
          scale,
        );
        expect(tester.takeException(), isNull);
      });

      for (final grid in [false, true]) {
        testWidgets('중보기도 · 말씀묵상 카드(${grid ? '그리드' : '리스트'})가 넘치지 않는다', (
          tester,
        ) async {
          final prayers = [
            for (final long in [false, true])
              PrayerTile(
                prayer: Prayer(
                  id: 'p${long ? 1 : 0}',
                  authorId: 'x',
                  authorName: '긴이름을가진작성자',
                  title: long ? '아주 아주 긴 중보기도 제목이 두 줄을 넘어갑니다 정말로' : '짧은 제목',
                  content: long ? '기도 제목이 아주 길어서 여러 줄로 넘어갑니다. ' * 8 : '짧은 기도',
                  visibility: PrayerVisibility.private,
                  deleted: false,
                  affiliationId: 'a1',
                  createdAt: DateTime.now(),
                ),
                me: _me,
                settings: PrayerSettings.standard,
                affiliationNames: const {'a1': '청년회'},
                gutter: grid ? 0 : null,
                grid: grid,
              ),
          ];
          final devotions = [
            for (final extras in [0, 3])
              DevotionCard(
                content: ChurchContent(
                  id: 'd$extras',
                  kind: ContentKind.devotion,
                  title: '데살로니가후서 3:1-3',
                  body: '1 본문',
                  date: DateTime.now(),
                  meditation: '묵상 내용이 길게 이어집니다. ' * 10,
                  visibility: 'private',
                  authorId: 'x',
                  authorName: '작성자',
                  planId: 'p1',
                  day: 2,
                  createdAt: DateTime.now(),
                ),
                me: _me,
                settings: DevotionSettings.standard,
                plan: _plan,
                affiliationNames: const {
                  'a1': '청년회',
                  'a2': '아주 긴 이름의 소속 모임 이름이 카드에 들어갑니다',
                },
                gutter: grid ? 0 : null,
                grid: grid,
              ),
          ];
          final cards = [...prayers, ...devotions];
          await _pump(
            tester,
            SingleChildScrollView(
              child: grid
                  ? TwoColumn(children: cards)
                  : Column(children: cards),
            ),
            width,
            scale,
          );
          expect(tester.takeException(), isNull);
        });
      }

      testWidgets('묵상 모임 상세(진척 · 읽기표 · 참여자)가 넘치지 않는다', (tester) async {
        await _pump(
          tester,
          SizedBox(
            height: 2400,
            child: DevotionPlanPage(me: _me, id: 'p1'),
          ),
          width,
          scale,
        );
        await tester.pump(const Duration(milliseconds: 800));
        expect(tester.takeException(), isNull);
        expect(find.textContaining('4일차'), findsWidgets);
      });

      testWidgets('기간 모임으로 모임 일정 · 상세 · 홈이 오류 없이 열린다', (tester) async {
        await _pump(
          tester,
          SizedBox(height: 2000, child: MeetingsPage(me: _me)),
          width,
          scale,
        );
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
        for (final m in _periodMeetings) {
          await _pump(
            tester,
            SizedBox(
              height: 2400,
              child: MeetingDetailPage(me: _me, id: m.id),
            ),
            width,
            scale,
          );
          await tester.pump(const Duration(milliseconds: 300));
          expect(tester.takeException(), isNull, reason: m.title);
        }
        await _pump(
          tester,
          SizedBox(height: 2400, child: HomePage(me: _me)),
          width,
          scale,
        );
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
      });

      for (final v in _variants.entries) {
        testWidgets('묵상 모임 상세 · 목록이 ${v.key}에서도 오류 없이 열린다', (tester) async {
          _plan = v.value;
          addTearDown(() => _plan = _dayPlan);
          await _pump(
            tester,
            SizedBox(
              height: 2400,
              child: DevotionPlanPage(me: _me, id: 'p1'),
            ),
            width,
            scale,
          );
          await tester.pump(const Duration(milliseconds: 800));
          expect(tester.takeException(), isNull);
          await _pump(
            tester,
            SizedBox(height: 2000, child: BiblePage(me: _me)),
            width,
            scale,
          );
          await tester.pump(const Duration(milliseconds: 300));
          expect(tester.takeException(), isNull);
          await _pump(
            tester,
            SizedBox(height: 2400, child: HomePage(me: _me)),
            width,
            scale,
          );
          await tester.pump(const Duration(milliseconds: 300));
          expect(tester.takeException(), isNull);
        });
      }

      testWidgets('말씀묵상 화면이 오류 없이 열린다', (tester) async {
        await _pump(
          tester,
          SizedBox(height: 2000, child: BiblePage(me: _me)),
          width,
          scale,
        );
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
      });

      testWidgets('색을 바꾼 뒤에도 말씀묵상 화면이 오류 없이 열린다', (tester) async {
        SharedPreferences.setMockInitialValues({
          'tint_bible': 'sand',
          'size_bible': 'large',
        });
        final prefs = PreferencesController(
          await SharedPreferences.getInstance(),
        );
        await _pump(
          tester,
          SizedBox(height: 2000, child: BiblePage(me: _me)),
          width,
          scale,
          prefs,
        );
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
      });

      testWidgets('개인 설정의 말씀묵상 카드 색이 카드에 반영된다', (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = PreferencesController(
          await SharedPreferences.getInstance(),
        );
        final card = DevotionCard(
          content: ChurchContent(
            id: 'dt',
            kind: ContentKind.devotion,
            title: '데살로니가후서 3:1-3',
            body: '1 본문',
            date: DateTime.now(),
            meditation: '묵상',
            visibility: 'public',
            authorId: 'x',
            authorName: '작성자',
            createdAt: DateTime.now(),
          ),
          me: _me,
          settings: DevotionSettings.standard,
          affiliationNames: const {},
        );
        await _pump(tester, card, width, scale, prefs);
        Color? inkColor() {
          // 카드 면은 CasualCard 안의 CardSurface가 칠한다.
          final t = tester.widget<CardSurface>(
            find
                .descendant(
                  of: find.byType(CasualCard),
                  matching: find.byType(CardSurface),
                )
                .first,
          );
          return t.fill;
        }

        final before = inkColor();
        prefs.setTint('bible', ScreenTint.sand);
        await tester.pump();
        expect(inkColor(), ScreenTint.sand.colorFor(Brightness.light));
        expect(inkColor(), isNot(before));
      });

      testWidgets('개인 설정 화면이 넘치지 않는다 (미리보기 · 신규 표시 · 글꼴 없음)', (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = PreferencesController(
          await SharedPreferences.getInstance(),
        );
        await _pump(
          tester,
          const SingleChildScrollView(child: PreferencesPage()),
          width,
          scale,
          prefs,
        );
        expect(tester.takeException(), isNull);
        expect(find.text('디자인'), findsOneWidget);
        expect(find.text('신규 표시'), findsNothing);
        expect(find.text('글꼴'), findsNothing);
        expect(find.text('본문 글꼴'), findsNothing);
      });

      testWidgets('개인 설정: 글씨 크기 카드는 크기가 같고 2 · 3개 라디오와 같은 열에 놓인다', (
        tester,
      ) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = PreferencesController(
          await SharedPreferences.getInstance(),
        );
        await _pump(
          tester,
          const SingleChildScrollView(child: PreferencesPage()),
          width,
          scale,
          prefs,
        );
        expect(tester.takeException(), isNull);

        // 카드(테두리 상자): 글자 '가' 바로 바깥의 DecoratedBox.
        Finder tile(int i) => find
            .ancestor(
              of: find.text('가').at(i),
              matching: find.byType(DecoratedBox),
            )
            .first;
        final sizes = [for (var i = 0; i < 3; i++) tester.getSize(tile(i))];
        expect(sizes[0].height, lessThan(160), reason: '카드 하나의 높이여야 한다');
        for (final s in sizes) {
          expect(s.width, sizes[0].width, reason: '글씨 크기 카드 폭이 같다');
          expect(s.height, sizes[0].height, reason: '글씨 크기 카드 높이가 같다');
        }

        // 같은 열: 2개 줄(책 이름) · 3개 줄(디자인) · 글씨 크기 카드의 두 번째 칸이 같은 x에서 시작한다.
        final second2 = tester.getTopLeft(find.byType(Radio<bool>).at(1)).dx;
        final second3 = tester
            .getTopLeft(find.byType(Radio<DevotionDesign>).at(1))
            .dx;
        final secondTile = tester.getTopLeft(tile(1)).dx;
        expect(second2, closeTo(second3, 0.5), reason: '2개 줄과 3개 줄이 어긋남');
        expect(secondTile, closeTo(second3, 0.5), reason: '글씨 크기 카드가 라디오와 어긋남');
      });

      testWidgets('절 번호 · 말씀 디자인 설정이 말씀 본문 카드에 반영된다', (tester) async {
        for (final design in DevotionDesign.values) {
          for (final numbers in [true, false]) {
            SharedPreferences.resetStatic();
            SharedPreferences.setMockInitialValues({
              'verse_numbers': numbers,
              'design_bible': design.name,
            });
            final prefs = PreferencesController(
              await SharedPreferences.getInstance(),
            );
            await _pump(
              tester,
              // 설정이 바뀐 뒤에는 새로 그려야 해서 매번 다른 키를 준다.
              VerseCard(
                key: UniqueKey(),
                title: '시편 23:1',
                body: '1 여호와는 나의 목자시니',
              ),
              width,
              scale,
              prefs,
            );
            expect(tester.takeException(), isNull, reason: '$design');
            expect(
              find.text(numbers ? '1 여호와는 나의 목자시니' : '여호와는 나의 목자시니'),
              findsOneWidget,
              reason: '$design 절 번호 $numbers',
            );
          }
        }
      });

      testWidgets('일정 공개 범위 소속 칩(표시 · 선택)이 넘치지 않는다', (tester) async {
        var picked = false;
        await _pump(
          tester,
          StatefulBuilder(
            builder: (context, setState) => Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const AffiliationChips([
                    '청년회',
                    '아주 긴 이름의 소속 모임 이름이 카드에 들어갑니다',
                    '장년회',
                  ]),
                  const AffiliationChips([]),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      AffiliationChoiceChip(
                        label: '아주 긴 이름의 소속 모임 이름이 카드에 들어갑니다',
                        selected: picked,
                        onTap: () => setState(() => picked = !picked),
                      ),
                      const AffiliationChoiceChip(
                        label: '청년회',
                        selected: true,
                        onTap: _noop,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          width,
          scale,
        );
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
        expect(find.text('전체'), findsOneWidget);
        await tester.tap(find.byType(AffiliationChoiceChip).first);
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
        expect(picked, isTrue);
      });

      testWidgets('명조는 말씀 본문 한 군데에만 쓰이고 나머지는 고딕이다', (tester) async {
        late BuildContext inner;
        await _pump(
          tester,
          Builder(
            builder: (context) {
              inner = context;
              return Column(
                children: [
                  // 말씀 본문 카드: 명조.
                  VerseCard(
                    key: UniqueKey(),
                    title: '시편 23:1',
                    body: '1 여호와는 나의 목자시니',
                  ),
                  // 묵상 · 기도 같은 긴 글: 고딕.
                  Text('묵상', style: readingStyle(context)),
                ],
              );
            },
          ),
          width,
          scale,
        );
        expect(tester.takeException(), isNull);
        expect(verseTextStyle(inner).fontFamily, contains('Serif'));
        expect(
          readingStyle(inner).fontFamily ?? 'Pretendard',
          isNot(contains('Serif')),
        );
        // 말씀 본문 글자만 명조다.
        final verse = tester.widget<ExpandableText>(
          find.byType(ExpandableText),
        );
        expect(verse.style?.fontFamily, contains('Serif'));
        final meditation = tester.widget<Text>(find.text('묵상'));
        expect(
          meditation.style?.fontFamily ?? 'Pretendard',
          isNot(contains('Serif')),
        );
      });

      testWidgets('상세 정보 줄의 라벨과 값이 좌우로 맞닿지 않는다', (tester) async {
        await _pump(
          tester,
          const Padding(
            padding: EdgeInsets.all(16),
            child: PostMeta(
              churchId: 'c',
              date: '2026.11.09 10:00',
              isPrivate: true,
              views: 12,
            ),
          ),
          width,
          scale,
        );
        expect(tester.takeException(), isNull);
        for (final (label, value) in [
          ('작성일', '2026.11.09 10:00'),
          ('조회수', '12회'),
          ('공개 여부', '교역자 전용'),
        ]) {
          // 라벨 글자가 실제로 차지하는 오른쪽 끝(칸 너비가 아니라 글자 너비)과 값의 왼쪽 끝.
          final paragraph = tester.renderObject<RenderParagraph>(
            find.text(label),
          );
          final labelRight =
              tester.getTopLeft(find.text(label)).dx +
              paragraph.getMaxIntrinsicWidth(double.infinity);
          final valueLeft = tester.getTopLeft(find.text(value)).dx;
          expect(
            valueLeft - labelRight,
            greaterThanOrEqualTo(4),
            reason: '$label · $value',
          );
        }
      });

      testWidgets('내 일정 스위치(참여 예정 · 관심 일정 · 참여 완료)가 넘치지 않는다', (tester) async {
        var selected = MyMeetingView.upcoming;
        await _pump(
          tester,
          StatefulBuilder(
            builder: (context, setState) => Padding(
              padding: const EdgeInsets.all(16),
              child: ShadowSwitch<MyMeetingView>(
                values: const [
                  MyMeetingView.upcoming,
                  MyMeetingView.liked,
                  MyMeetingView.attended,
                ],
                selected: selected,
                onChanged: (v) => setState(() => selected = v),
                labelOf: (v) => v.label,
              ),
            ),
          ),
          width,
          scale,
        );
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('참여 완료'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(selected, MyMeetingView.attended);
        expect(tester.takeException(), isNull);
      });

      testWidgets('더보기 글과 4열 그리드가 넘치지 않는다', (tester) async {
        await _pump(
          tester,
          SingleChildScrollView(
            child: Column(
              children: [
                ExpandableText('말씀 본문 ' * 120, maxLines: 6),
                TwoColumn(
                  children: [
                    for (var i = 0; i < 7; i++)
                      Container(
                        padding: const EdgeInsets.all(16),
                        color: Colors.white,
                        child: const Text('카드 제목이 조금 긴 편입니다 카드 제목'),
                      ),
                  ],
                ),
              ],
            ),
          ),
          width,
          scale,
        );
        expect(tester.takeException(), isNull);
      });
    });
  }
}
