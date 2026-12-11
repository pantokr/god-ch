import '../../../core/mvvm/view_model.dart';
import '../../../data/models/affiliation.dart';

import 'dart:async';

import '../../../data/models/church_content.dart';
import '../../../data/models/devotion_plan.dart';
import '../../../data/models/devotion_settings.dart';
import '../../../data/models/member.dart';
import '../../../data/shared_stream.dart';
import '../../home/data/content_repository.dart';
import '../data/devotion_plan_repository.dart';

/// 목록 정렬 기준.
enum DevotionSort {
  latest('최신순'),
  oldest('오래된순'),
  views('조회순'),
  likes('좋아요순');

  const DevotionSort(this.label);

  final String label;
}

/// 성경(말씀묵상) 화면: 내게 열린 묵상 모임들과, 그 모임들에 올라온 글 전부 (소속을 고르지 않는다).
/// 스트림은 한 번만 만든다. 검색 · 정렬은 읽어 온 글에서 화면이 바로 거른다.
class DevotionsViewModel extends ViewModel {
  DevotionsViewModel(
    this._repo,
    DevotionPlanRepository plans,
    this.churchId, {
    required Member me,
    this.affiliations = const Stream.empty(),
  }) : readerId = me.id,
       readerIsStaff = me.isStaff,
       plans = plans
           .all(churchId)
           .map(
             (all) => [
               for (final p in all)
                 if (p.visibleTo(me)) p,
             ],
           ) {
    _items = Replay(
      () => _repo.ofPlans(
        churchId,
        this.plans.map((l) => [for (final p in l) p.id]),
      ),
    );
    _settingsSub = _repo.settings(churchId).listen((v) {
      settings = v;
      notifyListeners();
    }, onError: (_) {});
  }

  late final StreamSubscription<DevotionSettings> _settingsSub;

  /// 교회가 정한 말씀묵상 운영 설정 (좋아요 · 댓글 · 조회수 · 글쓴이). 정한 적 없으면 모두 허용 · 공개.
  DevotionSettings settings = DevotionSettings.standard;

  @override
  void dispose() {
    _settingsSub.cancel();
    _items.close();
    super.dispose();
  }

  final ContentRepository _repo;
  final String churchId;

  /// 읽음 여부를 가릴 교인 (로그인한 교인).
  final String readerId;

  /// 이 교인이 교역자 이상인가 (작성자 비공개 글의 글쓴이를 볼 수 있다).
  final bool readerIsStaff;

  /// 내게 열린 묵상 모임 (교역자 이상은 모두).
  final Stream<List<DevotionPlan>> plans;

  /// 그 모임들에 올라온 글 (최근 날짜순). 화면이 다시 만들어져 다시 들어도 되게 [Replay]로 감싼다.
  late final Replay<List<ChurchContent>> _items;
  Stream<List<ChurchContent>> get items => _items.stream;

  /// 소속 이름 (카드의 공개 소속 말풍선).
  final Stream<List<Affiliation>> affiliations;

  String _query = '';
  DevotionSort _sort = DevotionSort.latest;
  bool _hideRead = false;

  String get query => _query;
  DevotionSort get sort => _sort;

  /// 이미 읽은 글을 빼고 보는가.
  bool get hideRead => _hideRead;

  /// 개인 설정의 기본 정렬을 처음 한 번 적용한다 (만들 때 부른다).
  void initDefaults({String? sort}) {
    _sort = DevotionSort.values.firstWhere(
      (s) => s.name == sort,
      orElse: () => DevotionSort.latest,
    );
  }

  void toggleHideRead() {
    _hideRead = !_hideRead;
    notifyListeners();
  }

  void setQuery(String value) {
    _query = value.trim().toLowerCase();
    notifyListeners();
  }

  void setSort(DevotionSort value) {
    if (_sort == value) return;
    _sort = value;
    notifyListeners();
  }

  /// 검색어(구절 · 말씀 · 묵상 · 글쓴이 · 모임 이름)에 맞는 글을 정렬 기준대로 돌려준다.
  List<ChurchContent> apply(
    List<ChurchContent> all, {
    Map<String, DevotionPlan> plans = const {},
  }) => filter(
    all,
    query: _query,
    sort: _sort,
    hideReadBy: _hideRead ? readerId : null,
    viewerId: readerId,
    viewerIsStaff: readerIsStaff,
    plans: plans,
  );

  /// [apply]의 계산 부분 (내 활동 같은 다른 화면도 같은 검색 · 정렬을 쓴다). [query]는 소문자로 다듬은 검색어.
  static List<ChurchContent> filter(
    List<ChurchContent> all, {
    String query = '',
    DevotionSort sort = DevotionSort.latest,
    String? hideReadBy,

    /// 보는 사람. 작성자 비공개 글은 이 사람에게 글쓴이가 가려지면 글쓴이 이름으로 찾지 못한다.
    String viewerId = '',
    bool viewerIsStaff = false,
    Map<String, DevotionPlan> plans = const {},
  }) {
    final list = [
      for (final c in all)
        if ((hideReadBy == null ||
                hideReadBy.isEmpty ||
                !c.readBy.contains(hideReadBy)) &&
            (query.isEmpty ||
                c.title.toLowerCase().contains(query) ||
                c.body.toLowerCase().contains(query) ||
                c.meditation.toLowerCase().contains(query) ||
                (plans[c.planId]?.title.toLowerCase().contains(query) ??
                    false) ||
                (!c.hidesAuthorFrom(viewerId, staff: viewerIsStaff) &&
                    c.authorName.toLowerCase().contains(query))))
          c,
    ];
    switch (sort) {
      case DevotionSort.latest:
        break; // 읽어 올 때 이미 날짜 최신순이다.
      case DevotionSort.oldest:
        return list.reversed.toList();
      case DevotionSort.views:
        list.sort((a, b) => b.views.compareTo(a.views));
      case DevotionSort.likes:
        list.sort((a, b) => b.likes.compareTo(a.likes));
    }
    return list;
  }

  /// 최근 [within](기본 7일) 안에 글을 쓴 사람들 (중복 없이 최신 글 순서, 이름이 없는 글은 뺀다).
  /// 몇 명을 보여 줄지는 화면이 정한다.
  static List<ChurchContent> recentAuthors(
    List<ChurchContent> all, {
    Duration within = const Duration(days: 7),
    DateTime? now,
  }) {
    final since = (now ?? DateTime.now()).subtract(within);
    final seen = <String>{};
    final out = <ChurchContent>[];
    for (final c in all) {
      if ((c.createdAt ?? c.date).isBefore(since)) continue;
      final key = c.authorId.isNotEmpty ? c.authorId : c.authorName;
      if (c.authorName.isEmpty || !seen.add(key)) continue;
      out.add(c);
    }
    return out;
  }
}
