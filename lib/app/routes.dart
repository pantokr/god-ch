/// 교회 안의 메뉴. 주소의 마지막 부분이 [path]다. 왼쪽 메뉴(서랍)에서 고른다.
enum ChurchSection {
  /// 홈: 공지 · 인기 모임 · 최신 중보기도 · 최신 말씀묵상. 교회의 첫 화면이다.
  home('home'),

  /// 기도제목: 공개 기도제목이 포스트잇 카드로 떠다닌다.
  prayer('prayer'),

  /// 모임(일정): 교회 모임 목록.
  meetings('meetings'),

  /// 성경: 말씀묵상 글과 내 묵상.
  bible('bible'),

  /// 내 활동: 내가 쓴 기도제목과 묵상 (서랍 메뉴, 모든 교인).
  mine('mine'),

  /// 중보기도 설정 (교회 운영자만): 중보기도 운영 방식.
  prayerSettings('prayer-settings'),

  /// 말씀묵상 설정 (교회 운영자만): 좋아요 · 댓글 · 조회수 · 글쓴이 운영 방식.
  devotionSettings('devotion-settings'),

  /// 모임 일정 설정 (교회 운영자만): 좋아요 · 댓글 · 조회수 운영 방식.
  meetingSettings('meeting-settings'),

  /// 공지사항 관리 (일정 관리 권한이 전체인 사람): 모임 일정 화면의 검색 필드 아래에 보이는 공지를 쓰고 고치고 지운다.
  notices('notices'),

  /// 직급 관리 (교회 운영자만): 직급 만들기 · 수정 · 삭제 · 권한 부여와 교인에게 직급 주기.
  positions('positions'),

  /// 인원 관리 (교역자·교회 운영자): 새로 등록된 인원 승인, 등록 인원 조회.
  members('members'),

  /// 교회 입장 관리 (교역자·교회 운영자): 입장 방식과 초대 코드.
  join('join'),

  /// 교회 정보 관리 (교회 운영자만): 교회 정보 수정과 폐쇄 요청.
  info('info'),

  /// 입장 · 탈퇴 기록 (교회 운영자만): 누가 언제 입장하고 탈퇴했는지.
  memberLog('member-log'),

  /// 소속 관리 (교역자·교회 운영자): 소속 목록과 소속별 인원 (주소 `/affiliations/{소속}`).
  affiliations('affiliations'),

  /// 우리 소속 (모든 교인): 내가 속한 소속의 사람들.
  people('people'),

  /// 달력 (모든 교인): 모임 일정과 생일.
  calendar('calendar'),

  /// 내 일정 (내 활동의 자세히 보기): 참여 예정 · 관심 · 완료 일정.
  myMeetings('my-meetings'),

  /// 전체 일정 조회 (일정을 만드는 교역자 · 교회 관리자): 내 일정 관리 위의 바로가기로 들어가는 별도 화면.
  /// 모든 일정을 검색 · 필터로 찾고, 그 안에서 내가 만든 일정만 볼 수 있다.
  allMeetings('all-meetings'),

  /// 개인 설정 (모든 교인): 이 기기에서만 쓰는 화면별 취향 (글씨 크기 · 기본 보기 · 정렬 등).
  preferences('preferences');

  const ChurchSection(this.path);

  final String path;

  static ChurchSection? fromPath(String path) {
    for (final s in values) {
      if (s.path == path) return s;
    }
    return null;
  }
}

/// 앱 운영자 패널의 메뉴. 각 메뉴는 자기 주소를 가진다.
enum PlatformSection {
  dashboard(Routes.admin),
  churches(Routes.adminChurches),
  users(Routes.adminUsers),
  activity(Routes.adminActivity),
  inquiries(Routes.adminInquiries);

  const PlatformSection(this.location);

  final String location;

  /// 현재 주소가 어느 메뉴에 속하는지 (교회 상세 주소는 교회 관리에 속한다).
  static PlatformSection fromPath(String path) {
    if (path.startsWith(Routes.adminChurches)) return churches;
    if (path.startsWith(Routes.adminUsers)) return users;
    if (path.startsWith(Routes.adminActivity)) return activity;
    if (path.startsWith(Routes.adminInquiries)) return inquiries;
    return dashboard;
  }
}

/// 앱의 모든 화면 주소. 브라우저 주소창과 뒤로가기가 이 주소를 따라 움직인다.
class Routes {
  Routes._();

  // 로그인 전후의 안내 화면
  static const loading = '/loading';
  static const login = '/login';
  static const signUp = '/sign-up';
  static const profile = '/profile';

  // 회원
  static const churches = '/churches';

  /// 알림 (페이지 스택에 쌓인다: 알림에서 이동한 화면에서 뒤로가기하면 알림으로 돌아온다).
  static const notifications = '/notifications';

  /// 내 교회 목록을 일부러 열 때의 주소. 이 주소가 아닌 `/churches`는 소속 교회가 있으면
  /// 바로 그 교회의 메인으로 넘어간다.
  static const churchList = '/churches?list=1';

  /// 교회 탐색: 공개 탐색에 노출된 교회를 찾아 입장을 요청한다.
  static const explore = '/explore';

  /// 내 정보 페이지 (프로필 사진을 누르면 열린다).
  static const account = '/account';

  /// 문의 (앱 정보 창의 문의하기 버튼).
  static const inquiry = '/inquiry';

  static String church(String churchId) => '/churches/$churchId';

  /// 교회 안의 메뉴.
  static String section(String churchId, ChurchSection s) =>
      '/churches/$churchId/${s.path}';

  /// 한 소속의 인원 관리 화면.
  static String affiliation(String churchId, String affId) =>
      '${section(churchId, ChurchSection.affiliations)}/$affId';

  /// 교회의 첫 화면 (홈).
  static String home(String churchId) => section(churchId, ChurchSection.home);

  /// 말씀 상세 (교회 틀 밖의 전체 화면).
  static String devotion(String churchId, String id) =>
      '/churches/$churchId/devotion/$id';

  /// 묵상 모임 상세: 읽기표 · 진척 · 그 모임의 묵상 (교회 틀 밖의 전체 화면).
  static String devotionPlan(String churchId, String id) =>
      '/churches/$churchId/devotion-plan/$id';

  /// 모임 상세 (교회 틀 밖의 전체 화면).
  static String meeting(String churchId, String id) =>
      '/churches/$churchId/meeting/$id';

  /// 공지사항 보기 (교회 틀 밖의 전체 화면).
  static String notice(String churchId, String id) =>
      '/churches/$churchId/notice/$id';

  /// 새 공지 쓰기.
  static String newNotice(String churchId) => '/churches/$churchId/notice/new';

  static String editNotice(String churchId, String id) =>
      '/churches/$churchId/notice/$id/edit';

  static String meetingParticipants(String churchId, String id) =>
      '/churches/$churchId/meeting/$id/participants';

  static String prayer(String churchId, String prayerId) =>
      '/churches/$churchId/prayers/$prayerId';

  /// 새 기도제목 쓰기. [aff]가 있으면 그 소속이 기본 게시 범위다.
  static String newPrayer(String churchId, {String? aff}) {
    final base = '/churches/$churchId/prayers/new';
    return aff == null ? base : '$base?aff=$aff';
  }

  static String editPrayer(String churchId, String prayerId) =>
      '/churches/$churchId/prayers/$prayerId/edit';

  // 앱 운영자
  static const admin = '/admin';
  static const adminChurches = '/admin/churches';
  static const adminUsers = '/admin/users';
  static const adminActivity = '/admin/activity';
  static const adminInquiries = '/admin/inquiries';

  /// 로그인 전 화면 주소들.
  static const publicPaths = {login, signUp};

  /// 로그인 상태가 정해지기 전이나 정보 입력 중에만 보이는 화면 주소들.
  static const gatePaths = {loading, login, signUp, profile};
}
