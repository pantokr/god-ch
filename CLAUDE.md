# 작업 가이드 (Claude Code용)

Flutter(웹 우선) + Firebase 앱. 개요와 환경 설정은 [README.md](README.md).

## 문구 원칙

- **서술형 문장을 최대한 쓰지 않는다.** 제목·버튼·라벨은 명사형 단어로 짧게 쓴다 ("디자인 선택", "부서 만들기"). "~를 골라요", "~해 주세요" 같은 안내 문장과 부차적인 설명(부제, 예시)은 두지 않는다. 오류·확인처럼 꼭 필요한 곳만 한 줄로 쓴다.

## 구조 규칙

- **Feature-first + MVVM**, 추가 상태관리 패키지 없음. 기능 폴더는 `data`(저장소) · `view_model` · `view`.
- 화면은 저장소를 직접 부르지 않고 ViewModel만 쓴다. ViewModel은 `core/mvvm/view_model.dart`를 상속하고 `run()`으로 busy/error를 관리한다.
- ViewModel은 `ViewModelBuilder`로 만들고 저장소는 `AppScope.read(context)`로 꺼낸다. 스트림은 ViewModel 생성자에서 한 번만 만든다(build마다 새로 만들면 재구독으로 깜빡인다).
- 공통 UI는 `core/layout`(PageFrame, CardGrid, SubPage, showAppDialog), 색·모서리는 `core/theme.dart`(`AppColors`, `AppRadius`).
- 레이아웃: 내용은 `kContentWidth`(880) 가운데 고정, `kNarrow`(800) 미만이면 모바일(하단 탭). 모서리는 부드럽게(`AppRadius`: 컨트롤 12 · 카드 16 · 대화상자/패널 24), 카드는 `AppShadow.soft`/카드 테마의 옅은 그림자로 띄운다. 포인트 색은 인디고+코랄(`AppPalette`)이다.
- **배경에는 유채색을 쓰지 않는다.** 화면 바탕(`bg`) · 면(`surface`) · 테두리(`border`) · 서랍 바탕은 무채색(회색 · 흰색 · 먹색)이고, 색은 버튼 · 칩 · 아이콘 · 리본 같은 포인트 요소에만 쓴다.
- 홈 · 중보기도 · 말씀묵상은 직접 그린 요소를 쓴다 (`core/widgets/pressable.dart` · `editorial.dart`, 머티리얼 Card · InkWell · 기본 검색칸을 쓰지 않는다). 모양은 심플하게 둔다(티켓 · 리본 같은 장식 없음): 글 카드는 `CasualCard`(둥근 면 `CardSurface` 하나), 누름 반응은 `Pressable`, 묶음 머리글은 `SectionHead`, 검색 · 정렬은 `SearchCapsule` · `SortChips`, 빈 목록은 `SoftEmpty`.

## 데이터·권한

- 모든 교회 데이터는 `churches/{churchId}/...` 아래. 권한은 **`firestore.rules`가 강제**한다 (화면에서 숨기는 것만으로는 안 된다).
- 역할: 앱 운영자(`platformAdmin` 클레임, 교회 소속 아님) / 교회 운영자(`admin`) / 교역자(`staff`) / 교인(`member`).
- 로그인은 아이디+비밀번호. `loginIds/{id}`가 아이디→이메일을 연결한다. 예약 아이디(`admin` 등)는 가상 이메일(`LoginId.aliasEmail`)로 로그인한다.
- 교회는 앱 운영자의 승인(`churchRequests`)이나 직접 등록으로만 만들어지고, 입장은 만료 있는 초대 코드(`inviteCodes`)로만 가능하다.
- **기능은 기도제목 · 모임 · 성경 셋과 그 셋을 모아 보는 홈뿐이다.** 레이아웃 다양화·페이지 편집·공지/일정/사진첩/설교영상은 없앴다. 새 기능은 왼쪽 메뉴(서랍)나 하단 탭(`ChurchShell`)에 항목만 더한다.
- 하단 알약 탭은 홈 · 모임 일정 · 중보기도 · 말씀묵상이다. 홈(`ChurchSection.home`, `HomePage`, 교회의 첫 화면 `Routes.home`)은 공지 히어로 아래 맨 위에 내 중보기도 · 말씀묵상 글의 확인하지 않은 댓글(있을 때만 최대 3개, `HomeViewModel.commentsOf`)이 오고, 그 아래 묶음마다 하나씩만 보인다: 오늘의 묵상(참여 중인 모임의 진척 · 할 일 `HomeViewModel.owed`) · 기도해 주세요(새 중보기도, 내 글 제외 `newestPrayer`) · 뜨는 일정(새 일정과 참여 많은 일정, `pickMeetings`). 더 보려면 그 탭으로 간다 (최신 말씀묵상 목록은 두지 않는다). 내 활동은 서랍의 "나" 묶음에 있다 (모든 교인, 앱 개발자 제외).
- 중보기도 · 말씀묵상은 소속을 고르지 않는다: 교인은 내 소속의 글을 모두 보고(교역자 이상은 모두), 카드의 말풍선(`AffiliationBubble`, `CasualCard.tag`)이 공개 소속을 알린다. 교인의 조회는 규칙을 통과하도록 소속마다(중보기도 `feedFor`) · 묵상 모임마다(`ContentRepository.ofPlans`) 따로 물어 합친다.
- 말씀묵상은 **묵상 모임**(`churches/{id}/devotionPlans`, `DevotionPlan`) 중심이다. **모임 형태는 만들 때 정하고 고치지 못한다**: 만들기(`showDevotionPlanForm`)는 제목 · 소개 · 공개 소속 `affiliationIds`(1~20)와 형태 `unit`(`PlanUnit`: 기간형 매일 `day` · 기간형 매주 `week` · 기간 없음 `book`) · 시작일(기간형)을 받고 빈 커리큘럼으로 만든다. 모임 정보 · 내용 구성은 고칠 수 있지만 `unit`은 바꾸지 못하고(규칙이 막는다), 시작일은 시작 전까지만 내일 이후 날짜로 고친다 (규칙: 저장된 시작일과 새 시작일이 모두 지금보다 뒤일 때만 `startDate` 변경 허용). 성경 구성형 / 자유형 구분은 없다. 만든 직후부터 참여 · 게시가 된다(구성 전 글은 칸 없이 `day` -1, 진척에 들지 않는다). 내용 구성(`showPlanCompose`, `PlanComposeViewModel`, 모임 상세의 "내용 구성")은 권한자가 칸 `readings`(칸마다 "책:시작-끝" 덩어리, 최대 1200칸)를 한 칸씩 넣는다 ("범위로 채우기"로 한꺼번에 더할 수도 있다). 글은 칸 번호로 묶이므로 글이 있는 마지막 칸까지(`DevotionPlanViewModel.locked`)는 빼거나 옮기지 못하고 범위만 고친다. 매일은 하루 한 칸, 매주는 한 주 한 칸(`itemAt`), 기간 없음은 날짜 없이 언제든 쓰고 끝나지 않는다. 기간형은 마지막 칸이 지나면 "종료"가 아니라 "분량 끝"이고, 칸을 이어 붙이면 오늘 칸부터 다시 진행된다 (매주 다음 주 분량을 올리는 교회). 만들기 · 고치기 · 구성 · 지우기는 `devotion.plan` 권한(만든 사람은 본인 모임, 범위 전체면 남의 모임도). 공개 소속의 교인이 참여하고, 참여자가 칸(`day`)에 묵상 글을 올리면 같은 묶음에서 `devotionPlans/{id}/progress/{uid}`의 `done`에 그 칸이 더해져 진척이 오른다 (지우면 그 칸에 남은 내 글이 없을 때 뺀다). 글자 수 · 개수 제한은 `DevotionPlan`과 규칙의 `planValid`가 일치해야 한다 (`test/devotion_plan_test.dart`).
- 성경(말씀묵상) 글은 `churches/{id}/devotions`에 있고 `planId` · `day`를 가진다 (`ContentKind`와 `firestore.rules`가 일치). 읽기는 본인 글이거나 그 모임이 열려 있을 때(`planOpen`), 쓰기는 지우지 않은 모임의 참여자가 커리큘럼 안의 칸이나 칸 없이(-1)(`planWritable`). 글은 성경 구절을 인용하는 것이 기본이지만 인용 없이 묵상만 써도 된다 (제목 · 말씀이 비고, 규칙의 `contentValid`도 빈 제목을 허용한다. 제목이 비면 묵상 첫 줄 `ChurchContent.headline`이 카드 · 상세 · 알림의 제목 자리에 온다). 타인 글 수정 · 삭제는 `devotion.post` 범위 전체. 이미지 업로드는 교회·회원·모임 썸네일과 모임 공지 본문 이미지뿐이다(`storage.rules`).
- 모임 일정 공지사항은 `churches/{id}/notices`에 있다 (제목 40자 · 본문 `blocks`는 글 `{text}` / 이미지 `{image}` 덩어리 목록, `Notice`와 `firestore.rules`가 일치). 쓰기는 일정 관리 권한이 전체(`isAll(.., 'meeting.manage')`, 앱은 `canManageNotices`)인 사람이 왼쪽 메뉴 공지사항 관리에서 하고, 이미지는 Storage `churches/{id}/notices`에 긴 변 1600px JPEG로 올린다. 홈 맨 위 히어로(`NoticeFeed` · `NoticeHero`, 나머지 홈 내용은 그 위로 올라오는 면 `_RisingHome`)에만 최신 5개가 보이며(모임 일정 화면에는 없다) 모임 일정 설정의 `showNotices`로 끈다.
- 모임은 `churches/{id}/meetings`에 있다 (모임장 · 정원 · 참여자 · 좋아요 · 조회수 · 썸네일 `imageUrl`, 제목 24자 · 장소 8자 제한은 `Meeting.maxTitle`/`maxPlace`와 규칙이 일치). 목록 모양은 알록달록 / 심플 중 사용자가 고른다(`ListStyleController`).
- 중보기도 글에는 제목이 있다 (새 글은 필수, 1~30자는 `Prayer.maxTitle`과 `firestore.rules`가 일치, 제목 받기 전의 옛 글은 비어 있고 카드에서는 "중보기도"가 제목 자리에 온다). 카드의 제목은 `CasualCard.title`(이름은 `name`)이고 폰에서 30자가 다 보이는지는 `test/text_scale_layout_test.dart`가 확인한다.
- 말씀묵상 글(구절 한 단락)에는 교인이 자기 글을 남긴다: `churches/{id}/devotions/{글}/reflections/{uid}` (한 사람 한 편에 한 개, `firestore.rules`의 reflections 규칙, 길이 1000자는 `DevotionReflection.maxLength`와 일치).
- 권한은 역할 기본값 + **직급**(`positions`, 교회 운영자가 만들고 교인에게 준다)이다. 목록은 `lib/data/models/permission.dart`이고, 규칙은 `can(교회, 권한)`으로 막는다. 중보기도 설정 · 말씀묵상 설정 · 직급 권한 관리 · 교회 정보는 교회 운영자(`admin`)만 한다.
- 화면에는 "기도" 대신 **중보기도**라고 쓴다.
- 프로필 사진(`photoUrl`)은 Storage 이미지 주소이거나 기본 일러스트 `avatar:번호`(`core/widgets/default_avatars.dart`의 `DefaultAvatars`, 직접 그린 동물 12가지)다. 가입할 때 일러스트가 무작위로 정해지고, 내 정보의 썸네일(`ThumbnailField(illustrations: true)`)에서 일러스트나 이미지 중 하나로 바꾼다(지우기 없음). 값이 비어 있는 옛 계정은 이름으로 정한 일러스트가 보인다(`ThumbnailAvatar`, 교회 썸네일은 `person: false`로 머리글자).
- 로그인하면 승인된 교회가 있을 때 `/churches`가 마지막 교회의 메인으로 바로 넘어간다. 목록을 보려면 `Routes.churchList`.
- 주소 · 생년월일은 교회별로 입장할 때 한 번 제출한다 (`users`에는 없고 교인 문서에만 있다). 입장 신청(`joinOk`)에서 필수 항목을 받고, 입장한 뒤 새로 필수가 되면 `RequiredInfoGate`가 제출을 받으며, 규칙은 비어 있는 항목을 채우는 쓰기만 허용한다 (낸 뒤에는 본인 · 앱 운영자 모두 못 고친다). 내 정보는 이름 · 전화번호 · 사진만 고치고 교회별 제출 정보는 보기만 한다.
- 입장 요청 거절은 인원 관리 권한(`member.manage`)이고(`canReject`, 규칙의 첫 update 분기와 `removalNoticeOk`), 추방 · 차단 · 역할 변경은 교회 운영자만 한다. 교역자와 교회 운영자의 차이는 `docs/DEVELOPMENT.md` 권한 표에 있다.
- 저장 버튼이 있는 페이지는 뒤로 갈 때 저장하지 않고 나갈지 묻는다: 위로 쌓이는 페이지는 `DiscardGuard`(`SubPage`의 뒤로가기는 `maybePop`), 교회 틀 안의 메뉴 페이지(설정 · 교회 정보)는 `UnsavedGuard`(`ExitGuard`에 등록, 위쪽 바 · 기기 뒤로 가기). 새 저장 페이지를 만들면 둘 중 하나를 건다. (웹 브라우저의 뒤로 가기는 막지 못한다.)
- 작성자 비공개: 중보기도 · 말씀묵상 설정의 `allowAnonymous`(기본 끔)를 켜면 글쓴이가 글마다 `authorHidden`을 고른다 (규칙은 새로 켤 때만 허용을 확인). 가림은 화면에서 한다: 다른 교인에게는 "익명", 본인과 교역자 이상에게는 "이름 (비공개)" (`hidesAuthorFrom`/`authorLabel`). 글 문서에는 글쓴이(`authorId`)가 그대로 있어 데이터 수준의 익명은 아니다. 글쓴이 이름이 나오는 새 화면은 반드시 이 도우미를 거치고, 이름으로 찾는 검색에도 같은 기준을 건다.
- 글 · 댓글의 작성 시각은 `fmtPosted`(개인 설정의 일시 표기: 상대 "몇 분 전" / 날짜)로 보이고, 가입일 · 활동 기록처럼 정확한 시각이 필요한 기록만 `fmtDateTime`을 쓴다.
- 규칙 점검 때 막아 둔 것 (`test/rules_review_test.dart`가 확인): 좋아요 · 참여자 · 읽음 목록은 중복 uid를 넣지 못한다(`onlyMeDiff` · `readByOk`), 일회용 초대 코드는 입장 신청과 같은 묶음에서 `usedBy`를 써야 한다(`inviteConsumed`), 교역자는 승인 대기(`pending`)만 승인하고 `removed`는 되살리지 못한다, 앱 운영자는 기도 응답도 못 읽는다, 사람 목록 카드의 이름은 교인 문서와 같고 직급 이름은 본인이 못 쓴다, 댓글 · 좋아요 알림 문구는 `ActivityNotice`의 틀만 된다. 직급을 고치거나 지울 때 보유자 문서는 `removed`를 빼고 쓴다(규칙이 막아 묶음 전체가 거부된다).
- 생일 공개: 사람 카드(`people/{uid}`)의 `birthPublic`(기본 공개)을 본인이 내 정보 > 내가 속한 교회의 "생일 공개"에서 교회별로 정한다 (개인 설정 화면은 기기 취향만 두므로 거기에 두지 않는다). 끄면 달력 · 사람 정보에서 본인과 교역자 이상에게만 보인다(`PersonCard.birthShownTo`). 가림은 화면에서 하고 카드에는 월-일이 그대로 있다. `mirrorPersonCard`는 merge라 이 값을 지우지 않는다.
- 새 필드를 추가하면 모델·저장소·`firestore.rules`의 `hasOnly([...])` 목록을 **같이** 고친다. 이모티콘 종류도 `lib/data/models/reaction.dart`와 규칙이 일치해야 한다.
- 회원별 접속 · 활동 기록은 최상위 `activityLogs`에 쌓인다 (쓰기는 본인 것만, 수정·삭제 불가, 읽기는 앱 운영자만; 앱 운영자 > 활동 기록에서 조회). 저장소는 `ActivityLogRepository`이고 각 저장소가 쓰기 뒤에 `activity?.log(...)`/`.logged(...)`로 남긴다. 종류는 `ActivityType`이며 `firestore.rules`의 `type in [...]` 목록과 일치해야 한다 (`test/activity_log_test.dart`가 확인). 글 내용은 담지 않고 제목 정도만 `summary`에 둔다. 문서 ID는 시간 역순(복합 색인 없이 최신순).
- 문의는 최상위 `inquiries`에 쌓인다 (오른쪽 계정 띠 맨 아래 앱 정보 창의 문의하기 버튼 → `/inquiry`). 보낸 사람과 앱 운영자만 읽고, 답변은 앱 운영자만 단다(앱 운영자 > 문의, 답변하면 보낸 사람에게 알림). 저장소는 `InquiryRepository`, 길이 제한은 `Inquiry.maxTitle`/`maxMessage`/`maxAnswer`와 `firestore.rules`가 일치해야 한다 (`test/inquiry_test.dart`가 확인). 앱 운영자 화면은 문의를 받는 쪽이라 앱 정보 창에 문의하기 버튼이 없다.

## 자주 쓰는 명령

```
flutter analyze
dart format lib
flutter build web --no-wasm-dry-run
firebase deploy --only firestore            # 규칙 + 인덱스
firebase deploy --only storage              # 이미지 저장소 규칙
firebase deploy --only firestore:rules --dry-run   # 규칙 문법 검사
```

## 주의할 점

- **Windows PowerShell 5.1**에서 `Set-Content -Encoding utf8`은 BOM을 붙인다. `firestore.rules`에 BOM이 들어가면 컴파일이 실패한다. 규칙 파일은 BOM 없이 저장한다.
- 파일을 PowerShell 문자열로 치환할 때 `$(database)` 같은 `$` 표현이 변수로 해석되지 않게 작은따옴표 here-string을 쓴다.
- 로그인 정보나 비밀번호, 운영자 계정 비밀번호는 저장소에 커밋하지 않는다.
- 웹 핫 리로드는 불안정하다. 이상하면 완전히 다시 실행한다. 개발 실행은 `.vscode/launch.json`의 "웹 (로그인 유지)"(포트 5000 + 고정 Chrome 프로필).
- `firestore.rules`는 규칙 한 번에 문서 읽기(`get`·`exists`)가 10번까지다. 권한 판정(`can`·`isAll`)을 한 줄에 여러 번 부르거나 값싼 조건(`changed()` 등)보다 앞에 두면 한도를 넘어 권한이 있어도 거부된다. 규칙을 고친 뒤에는 `tool/perm_matrix/perm_matrix.py`(환경변수 `PLC_PW`, 테스트 교회에서 실제 규칙 응답 측정)를 돌려 `test/fixtures/permission_matrix.json`을 갱신하고 `test/live_permission_matrix_test.dart`로 앱 권한 모델과 맞춰 본다.
- 개인정보 제3자 제공 동의 문구(`features/auth/view/consent_checkbox.dart`)는 초안이다.
