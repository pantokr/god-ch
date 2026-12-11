import 'dart:async';

import '../../../core/mvvm/view_model.dart';
import '../../../data/models/affiliation.dart';
import '../../../data/models/church_content.dart';
import '../../../data/models/devotion_plan.dart';
import '../../../data/models/devotion_settings.dart';
import '../../../data/models/meeting.dart';
import '../../../data/models/member.dart';
import '../../../data/models/prayer.dart';
import '../../../data/models/prayer_settings.dart';
import '../../bible/data/devotion_plan_repository.dart';
import '../../meetings/data/meeting_repository.dart';
import '../../prayers/data/prayer_repository.dart';
import '../data/content_repository.dart';

/// 홈: 공지(배너가 따로 읽는다), 인기 모임, 최신 중보기도, 최신 말씀묵상. 스트림은 한 번만 만든다.
class HomeViewModel extends ViewModel {
  HomeViewModel({
    required MeetingRepository meetings,
    required PrayerRepository prayers,
    required ContentRepository contents,
    required DevotionPlanRepository plans,
    required this.me,
    this.affiliations = const Stream.empty(),
  }) : hotMeetings = meetings
           .latest(me.churchId)
           .map((all) => hottest(all, me)),
       prayerSettings = prayers.settings(me.churchId),
       // 앱 개발자는 중보기도를 볼 수 없다.
       latestPrayers = me.isOperatorView
           ? Stream.value(const <Prayer>[])
           : prayers
                 .feedFor(
                   me.churchId,
                   affiliationIds: me.isStaff ? null : me.affiliationIds,
                   limit: 20,
                 )
                 .map((l) => l.take(shown).toList()),
       plans = plans
           .all(me.churchId)
           .map(
             (all) => [
               for (final p in all)
                 if (p.visibleTo(me)) p,
             ],
           ) {
    latestDevotions = contents.ofPlans(
      me.churchId,
      this.plans.map((l) => [for (final p in l) p.id]),
      perPlan: 10,
      limit: shown,
    );
    _settingsSub = contents.settings(me.churchId).listen((v) {
      devotionSettings = v;
      notifyListeners();
    }, onError: (_) {});
  }

  /// 각 묶음에 보이는 글 수.
  static const shown = 4;

  final Member me;
  final Stream<List<Affiliation>> affiliations;
  final Stream<List<Meeting>> hotMeetings;
  final Stream<List<Prayer>> latestPrayers;
  final Stream<PrayerSettings> prayerSettings;
  final Stream<List<DevotionPlan>> plans;
  late final Stream<List<ChurchContent>> latestDevotions;

  late final StreamSubscription<DevotionSettings> _settingsSub;
  DevotionSettings devotionSettings = DevotionSettings.standard;

  @override
  void dispose() {
    _settingsSub.cancel();
    super.dispose();
  }

  /// 인기 모임: 내게 보이는 아직 끝나지 않은 모임 중 참여 · 좋아요 · 조회가 많은 순 (최근 2주 안에 만든 모임에 가산).
  static List<Meeting> hottest(
    List<Meeting> all,
    Member me, {
    int count = 6,
    DateTime? now,
  }) {
    final t = now ?? DateTime.now();
    double score(Meeting m) {
      final fresh =
          m.createdAt != null && t.difference(m.createdAt!).inDays < 14;
      return m.joined * 3 + m.likes * 2 + m.views * 0.2 + (fresh ? 5 : 0);
    }

    final open = [
      for (final m in all)
        if (!m.deleted && !m.ended && m.visibleTo(me)) m,
    ]..sort((a, b) => score(b).compareTo(score(a)));
    return open.take(count).toList();
  }
}
