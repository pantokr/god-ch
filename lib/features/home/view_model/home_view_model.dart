import 'dart:async';

import '../../../core/mvvm/view_model.dart';
import '../../../data/models/affiliation.dart';
import '../../../data/models/app_notification.dart';
import '../../../data/models/devotion_plan.dart';
import '../../../data/models/meeting.dart';
import '../../../data/models/member.dart';
import '../../../data/models/prayer.dart';
import '../../../data/models/prayer_settings.dart';
import '../../../data/shared_stream.dart';
import '../../bible/data/devotion_plan_repository.dart';
import '../../meetings/data/meeting_repository.dart';
import '../../notifications/data/notification_repository.dart';
import '../../prayers/data/prayer_repository.dart';

/// 홈의 두 일정: 새로 올라온 일정과 참여자가 많은 일정 (같은 모임이면 인기 쪽은 다음 모임).
typedef HomeMeetings = ({Meeting? fresh, Meeting? popular});

/// 홈: 묶음마다 하나씩만 보인다 — 오늘의 묵상(내 진척 · 할 일), 내 글에 달린 새 댓글,
/// 새 중보기도, 새 일정 · 참여 많은 일정. 공지는 히어로가 따로 읽는다.
/// 화면 틀이 바뀌어 다시 들어도 되게 스트림은 생성자에서 한 번 만들어 [Replay]로 나눈다.
class HomeViewModel extends ViewModel {
  HomeViewModel({
    required MeetingRepository meetings,
    required PrayerRepository prayers,
    required DevotionPlanRepository plans,
    required NotificationRepository notifications,
    required this.me,
    this.affiliations = const Stream.empty(),
  }) : _planRepo = plans,
       _notifications = notifications,
       _meetings = Replay(
         () => meetings.latest(me.churchId).map((all) => pickMeetings(all, me)),
       ),
       prayerSettings = prayers.settings(me.churchId),
       // 앱 개발자는 중보기도를 볼 수 없다.
       _prayer = Replay(
         () => me.isOperatorView
             ? Stream.value(null)
             : prayers
                   .feedFor(
                     me.churchId,
                     affiliationIds: me.isStaff ? null : me.affiliationIds,
                     limit: 10,
                   )
                   .map((l) => newestPrayer(l, me.id)),
       ),
       _plans = Replay(
         () => plans
             .all(me.churchId)
             .map(
               (all) => [
                 for (final p in all)
                   if (p.visibleTo(me)) p,
               ],
             ),
       ),
       // 앱 개발자는 이 교회의 회원이 아니라 내 글이 없다.
       _comment = Replay(
         () => me.isOperatorView
             ? Stream.value(const <AppNotification>[])
             : notifications.notifications().map(
                 (l) => commentsOf(l, me.churchId),
               ),
       );

  final Member me;
  final Stream<List<Affiliation>> affiliations;
  final Stream<PrayerSettings> prayerSettings;

  final Replay<HomeMeetings> _meetings;
  final Replay<Prayer?> _prayer;
  final Replay<List<DevotionPlan>> _plans;
  final Replay<List<AppNotification>> _comment;

  Stream<HomeMeetings> get meetings => _meetings.stream;
  Stream<Prayer?> get latestPrayer => _prayer.stream;
  Stream<List<DevotionPlan>> get plans => _plans.stream;

  /// 이 교회에서 내 중보기도 · 말씀묵상 글에 달린 확인하지 않은 댓글 (최신순, 최대 [maxComments]개).
  Stream<List<AppNotification>> get unreadComments => _comment.stream;

  /// 홈 맨 위에 보이는 확인하지 않은 댓글의 최대 개수.
  static const maxComments = 3;

  final DevotionPlanRepository _planRepo;
  final NotificationRepository _notifications;
  final Map<String, Stream<Set<int>>> _myDone = {};

  /// 묵상 모임에서 내가 채운 칸들 (오늘의 묵상 카드). 모임마다 한 번만 만든다.
  Stream<Set<int>> myDone(String planId) => _myDone.putIfAbsent(
    planId,
    () => _planRepo
        .progress(me.churchId, planId)
        .map(
          (all) =>
              all.where((x) => x.uid == me.id).firstOrNull?.done ??
              const <int>{},
        ),
  );

  /// 댓글 알림을 읽은 것으로 한다 (홈에서 눌러 글을 열 때).
  Future<void> markRead(AppNotification n) async {
    if (n.read) return;
    await run(() => _notifications.markRead(n.id));
  }

  /// 오늘 쓸 칸이 있는 내가 참여한 모임 (날짜에 묶인 커리큘럼이 진행 중인 모임).
  static List<DevotionPlan> todayPlans(List<DevotionPlan> all, String uid) => [
    for (final p in all)
      if (p.joinedBy(uid) &&
          !p.deleted &&
          !p.composing &&
          p.current != null &&
          p.current! >= 0 &&
          p.current! < p.count)
        p,
  ];

  /// 오늘까지 써야 하는데 아직 안 쓴 칸 수 (오늘 칸 포함). 내 할 일.
  static int owed(DevotionPlan p, Set<int> done) {
    final today = p.current;
    if (today == null || today < 0) return 0;
    final last = today < p.count ? today : p.count - 1;
    var n = 0;
    for (var d = 0; d <= last; d++) {
      if (!done.contains(d)) n++;
    }
    return n;
  }

  /// 새 중보기도: 내 글을 뺀 가장 최근 글 (목록은 최신순).
  static Prayer? newestPrayer(List<Prayer> list, String uid) =>
      list.where((p) => p.authorId != uid).firstOrNull;

  /// 이 교회의 내 중보기도 · 말씀묵상 글에 달린 확인하지 않은 댓글 알림 (목록은 최신순, 최대 [maxComments]개).
  static List<AppNotification> commentsOf(
    List<AppNotification> list,
    String churchId,
  ) => list
      .where(
        (n) =>
            !n.read &&
            n.type == NotificationType.postComment &&
            n.churchId == churchId &&
            (n.postKind == 'prayer' || n.postKind == 'devotion'),
      )
      .take(maxComments)
      .toList();

  /// 새 일정(가장 최근에 만든 것)과 참여자가 많은 일정. 내게 보이는 아직 끝나지 않은 모임에서 고른다.
  static HomeMeetings pickMeetings(List<Meeting> all, Member me) {
    final open = [
      for (final m in all)
        if (!m.deleted && !m.ended && m.visibleTo(me)) m,
    ];
    if (open.isEmpty) return (fresh: null, popular: null);
    final byNew = [...open]
      ..sort(
        (a, b) =>
            (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)),
      );
    final fresh = byNew.first;
    final byJoined = [...open]
      ..sort((a, b) {
        final c = b.joined.compareTo(a.joined);
        return c != 0 ? c : b.likes.compareTo(a.likes);
      });
    final popular = byJoined.where((m) => m.id != fresh.id).firstOrNull;
    return (fresh: fresh, popular: popular);
  }

  @override
  void dispose() {
    _meetings.close();
    _prayer.close();
    _plans.close();
    _comment.close();
    super.dispose();
  }
}
