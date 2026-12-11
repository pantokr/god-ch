# 개발 가이드라인

앱 이름 **같이** · Flutter(웹 우선) + Firebase · 프로젝트 `god-ch` · https://god-ch.web.app
작업 규칙의 원본은 [CLAUDE.md](../CLAUDE.md), 환경 설정은 [README.md](../README.md). 이 문서는 지금까지의 진행 상황을 바탕으로 한 요약이다.

## 1. 구조

- **Feature-first + MVVM**, 추가 상태관리 패키지 없음.
  - 기능 폴더: `data`(저장소) · `view_model` · `view`
  - 공통: `lib/core`(theme, layout, mvvm), 모델: `lib/data/models`
- 화면은 저장소를 직접 부르지 않고 **ViewModel만** 쓴다. ViewModel은 `core/mvvm/view_model.dart`를 상속하고 `run()`으로 busy/error를 관리한다.
- ViewModel은 `ViewModelBuilder`로 만들고 저장소는 `AppScope.read(context)`로 꺼낸다.
- 스트림은 ViewModel 생성자에서 **한 번만** 만든다 (build마다 만들면 재구독으로 깜빡인다).

## 문구 원칙

- **서술형 문장을 최대한 쓰지 않는다.** 제목 · 버튼 · 라벨은 짧은 명사형으로 쓴다 ("디자인 선택", "초대 코드").
- "~를 골라요", "~해 주세요" 같은 안내 문장과 부차적인 설명(부제 · 예시)을 두지 않는다. 오류 · 확인처럼 꼭 필요한 곳만 한 줄로 쓴다.
- 입력칸은 미니멀하게: 채움과 상자 없이 밑줄 하나, 최소 높이 44px (`core/theme.dart`의 `inputDecorationTheme`).

## 2. 데이터와 권한

- 모든 교회 데이터는 `churches/{churchId}/...` 아래.
- 권한은 **`firestore.rules` / `storage.rules`가 강제**한다. 화면에서 숨기는 것만으로는 안 된다.
- **권한 체계**: 앱 개발자(`admin` 계정, 앱 운영자 화면) 위에, 교회 안에서 **교회 관리자 / 교역자 / 회원** 세 단계가 있다.

  | | 교회 관리자 | 교역자 | 회원 |
  |---|---|---|---|
  | 앱 수정 (소속 만들기/이름 · 소속별 기도·성경 켜기 · 노출 · 입장 시 필수 정보 · 기도 설정 · 교회 정보 · 폐쇄 요청 · 차단) | ✅ | ❌ | ❌ |
  | 묵상 모임 만들기 · 수정 · 삭제 (`devotion.plan`) | ✅ | ✅ | ❌ (직급으로 줄 수 있음) |
  | 말씀묵상 글 쓰기 (참여한 묵상 모임의 커리큘럼 칸마다, 구성 전이면 칸 없이) | ✅ | ✅ | ✅ |
  | 조회 · 교역자 업무 (인원 관리 · 입장 요청 승인 · 거절 · 소속 인원 배치 · 초대 코드(교인용) · 비공개 기도제목 열람/응답 · 삭제 사유 기록) | ✅ | ✅ | ❌ |
  | 교역자/관리자 역할 지정 · 교인 정보 수정 · 추방 · 교역자용 초대 코드 | ✅ | ❌ | ❌ |
  | 기도 · 말씀 이용, 이모티콘 응원, 기도제목 쓰기 | ✅ | ✅ | ✅ (소속 허용 시) |

  - **교역자에게 줄 수 있는 권한을 모두 줘도 교회 관리자와 다른 점** (직급으로 줄 수 없는 고정 권한과, 교회 관리자에게만 있는 화면):
    - 직급 · 권한: 직급 만들기 · 수정 · 삭제 · 권한 부여 (`position.manage`)
    - 교인: 역할 변경 · 추방 · 차단 · 차단 해제 (`member.role`), 교역자로 들어오는 요청의 승인, 교역자용 초대 코드
    - 소속: 이름 변경 · 소속별 기능 허용 (`affiliation.manage`). 소속 만들기 · 삭제는 `affiliation.edit`로 줄 수 있다
    - 입장: 공개 탐색 노출 · **입장 시 필수 정보** 정하기 (입장 관리 화면의 두 카드는 교회 관리자만 보인다)
    - 설정: 중보기도 · 말씀묵상 · 모임 일정 설정 (`settings`), 교회 정보 수정 · 폐쇄 요청 (`church.info`), 입장 · 탈퇴 기록 화면
    - 교역자 고정 권한 `prayer.moderate`(비공개 중보기도 교역자 응답)는 교역자도 갖는다.
  - 앱 개발자(`platformAdmin`)는 교회 회원이 아니어도 교회의 모든 것을 고칠 수 있다 (기도제목 내용만 볼 수 없다). 교회 회원이 될 수 없다.
  - 권한은 `firestore.rules` / `storage.rules`가 강제한다 (`isOwner` = 앱 개발자 · 교회 관리자, `isManager` = 거기에 교역자). 서랍의 관리 메뉴도 같은 기준으로 보인다: 교역자는 인원 · 입장 · 소속, 교회 관리자는 거기에 기도 설정 · 교회 정보.
- 비공개 기도제목은 일반 교인 쿼리에 포함되지 않는다. 피드 쿼리에는 `visibility`/`deleted`/`departmentId` 조건을 반드시 넣는다.
- 로그인은 아이디+비밀번호(`loginIds/{id}` → 이메일). 예약 아이디는 `LoginId.aliasEmail`.
- 교회 생성은 `churchRequests` 승인 또는 직접 등록. 입장은 두 길이다 (둘 다 **요청 후 교역자 승인**을 거쳐야 교인이 된다).
  - **공개 탐색**: 교회 관리자가 교회 입장 관리의 **노출**에서 공개를 고르면(`churches/{id}.listed`) 교회 탐색(`/explore`)에 나타나고, 누구나 입장을 요청한다 (초대 코드 없이, 항상 교인 역할 · 승인 대기).
  - **비공개**(기본): 탐색에 나오지 않고 만료 있는 `inviteCodes`로만 들어온다. 공개 교회도 초대 코드를 쓸 수 있다.
- **설정을 바꿀 때는 확인 팝업**(`confirmChange`)을 거친다: 노출 여부, 입장 시 필수 정보, 소속별 기도 · 성경, 기도 요청 운영 설정 저장. 새 설정 화면을 만들 때도 같은 방식으로 실수나 가벼운 선택을 막는다.
  - 초대 코드는 역할 · 소속(선택 박스, 0~1개) · **일회용** 여부를 정한다. 일회용 코드는 그 코드로 입장을 신청하는 순간 신청과 같은 트랜잭션에서 사라진다.
  - 입장 시 필수 정보(주소 · 생년월일)는 코드가 아니라 입장 관리의 **"입장 시 필수 정보"** 카드에서 교회 전체에 한 번 정한다 (`churches/{id}/settings/join`). 전화번호 인증은 SMS 인증을 만들기 전까지 쓸 수 없다.
  - **주소 · 생년월일은 교회별로 입장할 때 한 번 제출한다.** 가입(`users`)에서는 받지 않고 내 프로필에도 없다. 요청한 교회의 교인 문서(`churches/{id}/members/{uid}`)에만 저장된다. ① 입장 신청 때 필수 항목이 비어 있으면 신청이 거부되고(`joinOk`, 앱은 매번 직접 입력받고 프로필에서 가져오지 않는다), ② 입장한 뒤 교회가 필수 항목을 새로 정하면 이미 있는 교인은 제출하기 전에는 교회를 쓸 수 없고(`RequiredInfoGate`), ③ 제출한 뒤에는 교인도 앱 운영자도 고치거나 비울 수 없다 (규칙은 비어 있는 항목을 채우는 쓰기만 허용). 내 정보에서는 이름 · 전화번호 · 사진만 고치고 속한 교회마다 제출한 정보를 보기만 한다.
- 입장 요청(승인 대기) 수는 왼쪽 메뉴 "인원 관리"의 숫자 배지와 알림 버튼의 **N** 표시에 반영된다. 읽지 않은 알림이 있어도 N으로 표시한다.
- 콘텐츠 종류는 말씀묵상(`devotions`) 하나이고 `ContentKind`와 `firestore.rules`가 **일치**해야 한다.
- 이미지는 교회 · 회원 썸네일(Storage, 256px 정사각 JPEG)뿐이다.
- **새 필드를 추가하면 모델 · 저장소 · `firestore.rules`의 `hasOnly([...])`를 같이 고친다.** 새 쿼리가 복합 조건이면 `firestore.indexes.json`도 고친다.

### 권한과 직급 (`lib/data/models/permission.dart`)

**기본 직급 세 개: 교회 관리자(총괄) > 교역자 > 회원.** 삭제할 수 없다. 교회 관리자는 그 교회에서 모든 권한(절대 권한)을 가지며 고칠 수 없고, 교역자 · 회원은 `positions/staff` · `positions/member` 문서에 권한을 정한다(없으면 교역자는 줄 수 있는 권한 전부, 회원은 없음). 이름은 고정이다.

역할(교인 · 교역자 · 교회 운영자)은 기본 권한을 정하고, **직급**(`churches/{id}/positions`)은 교회 관리자가 만드는 이름 있는 권한 묶음이다.
교인에게 직급을 주면 권한이 교인 문서의 `permissions`에 복사되고, `firestore.rules`의 `can(교회, 권한)`이 같은 기준으로 막는다.
직급을 고치거나 지우면 그 직급의 교인 문서도 함께 고친다 (지운 직급은 `deleted` 표시만 남는다).

| 묶음 | 권한 | 내용 | 교역자 기본 | 회원 기본 |
|---|---|---|---|---|
| 인원 | `member.approve` | 인원 승인 · 상태 변경 | ✅ |  |
| 인원 | `invite.manage` | 초대 코드 관리 | ✅ |  |
| 인원 | `affiliation.assign` | 소속 인원 배치 | ✅ |  |
| 중보기도 | `prayer.write` | 글 작성 | ✅ | ✅ |
| 중보기도 | `prayer.viewPrivate` | 비공개 조회 | ✅ |  |
| 중보기도 | `prayer.react` | 반응(이모티콘 응원) | ✅ | ✅ |
| 중보기도 | `prayer.comment` | 댓글 작성 (교인은 직급으로 받아야 한다) | ✅ |  |
| 중보기도 | `prayer.commentDeleteOthers` | 타인 댓글 삭제 (본인 댓글 삭제는 권한이 아니라 모두에게 있다) | ✅ |  |
| 중보기도 | `prayer.deleteOthers` | 타인 글 삭제 (본인 글 삭제는 권한이 아니라 모두에게 있다) | ✅ |  |
| 말씀묵상 | `devotion.plan` | 묵상 모임 만들기 · 수정 · 삭제 (범위 전체면 남의 모임까지) | ✅ |  |
| 말씀묵상 | `devotion.post` | 타인 글 수정 · 삭제 (글 쓰기는 모임 참여자 누구나, 본인 글 수정 · 삭제도 누구나) | ✅ |  |
| 말씀묵상 | `devotion.viewPrivate` | 비공개(소속 전용) 조회 (화면에서만 거름) | ✅ |  |
| 말씀묵상 | `devotion.react` | 반응(좋아요) | ✅ | ✅ |
| 말씀묵상 | `devotion.comment` | 댓글 작성 | ✅ | ✅ |
| 말씀묵상 | `devotion.commentDeleteOthers` | 타인 댓글 삭제 (본인 댓글 삭제는 댓글을 쓸 수 있으면 누구나) | ✅ |  |
| 말씀묵상 | `devotion.deleteOthers` | 타인 글 삭제 (본인 글 삭제는 글을 쓸 수 있으면 누구나) | ✅ |  |
| 일정 | `meeting.create` | 일정 생성 | ✅ |  |
| 일정 | `meeting.delete` | 일정 삭제 (타인 일정 포함) | ✅ |  |
| 일정 | `meeting.join` | 일정 참여 | ✅ | ✅ |
| 관리자 고정 | `member.role` `affiliation.manage` `position.manage` `prayer.moderate` `settings` `church.info` | 역할 변경 · 회원 소속 관리 · 직급 권한 관리 · 비공개 중보기도 교역자 응답 · 설정 · 교회 정보 | (`prayer.moderate`만 교역자) | 불가 |

새 권한을 직급으로 줄 수 있게 하려면 `Permission`(앱)과 `firestore.rules`의 `delegable()` 목록을 함께 고치고, 그 권한을 쓰는 규칙을 `can()`으로 바꾼다.

### 컬렉션 구조 (`lib/data/firestore_paths.dart`)

```
users/{uid}                          프로필
  notifications/{id}                 내 알림
loginIds/{아이디}                    아이디 → 이메일
admins/{uid}                         앱 운영자
churchRequests/{id}                  교회 생성 요청
churchClosureRequests/{id}           교회 폐쇄 요청
inviteCodes/{코드}                   초대 코드 (입장 전에 읽어야 해서 최상위)
churches/{churchId}
  members/{uid}  affiliations/{id}  blocked/{uid}
  settings/{join | features | prayer | devotion}
  positions/{id}
  prayers/{id}  reactions · comments · responses
  devotionPlans/{id}  progress/{uid}   묵상 모임 (커리큘럼 · 참여자) · 참여자별 진척
  devotions/{id}  reflections/{uid}  묵상 글 (planId · day)
  meetings/{id}
```

settings 세 문서는 읽는 사람이 달라서(join은 입장 신청자도 읽는다) 나누어 둔다. 폐쇄 요청은 요청 형식과 읽는 사람이 달라 생성 요청과 따로 둔다.

## 3. 정보 구조

**기능은 기도제목 · 모임 · 성경 셋과, 그 셋을 모아 보는 홈뿐이다.** 레이아웃을 고르는 방식(페이지 편집 · 디자인 갤러리 · 스타일/팔레트)과 공지 · 일정 · 사진첩 · 설교영상은 없앴다. 새 기능은 하단 탭이나 서랍에 항목만 더하고, 화면마다 모양은 하나다.

### 하단 탭과 서랍 (모바일)

| 하단 탭 | 화면 | 내용 |
|---|---|---|
| 홈 | 홈 | 공지 히어로 · 확인하지 않은 내 글 댓글(최대 3개) · 오늘의 묵상(진척 · 할 일) · 기도해 주세요(새 중보기도) · 뜨는 일정(새 일정과 참여 많은 일정) (묶음마다 하나). 교회의 첫 화면 (`HomePage`) |
| 일정 | 모임 | 교회 모임 카드 (모임장 · 정원 · 참여) |
| 기도 | 기도제목 | 내 소속의 공개 기도제목 전부 (소속을 고르지 않는다) |
| 말씀 | 성경 | 묵상 모임(커리큘럼 · 진척)과 그 모임들의 묵상 글 |

- 하단 바는 알약 모양이고 네 칸이 같은 크기다 (`_PillTabBar`). 내 활동은 서랍의 "나" 묶음에 있다 (모든 교인, 앱 개발자에게는 없다).
- **서랍**: 앱 이름 아래에 조금 띄워 **내가 속한 교회**(교회 바꾸기), **교회 탐색**(공개 교회를 찾아 입장 요청). 교역자에게는 관리 메뉴(인원 → 입장 → 소속, 교회 관리자는 기도 설정 · 교회 정보)가 더해진다.
- **서랍은 교회 안에만 있다.** "내가 속한 교회"(교회 목록)와 "교회 탐색"은 교회 위에 쌓이는 **별도의 화면**이라 서랍이 없다. 다만 **오른쪽 계정 띠(`AccountRail`)는 교회에 속하지 않았어도 볼 수 있어서** 이 화면들에도 늘 붙어 있다.
- **프로필과 설정은 MECE로 나눈다.** 프로필(오른쪽 띠의 프로필 사진)은 *나에 관한 것*: 내 정보와 비밀번호 — `showAccountDialog`. 설정(톱니바퀴)은 *앱 자체에 관한 것*: 화면 모드 · 앱 정보 — `showSettingsDialog`.
- 오른쪽 계정 띠(프로필 · 알림 · 로그아웃 · 설정)는 56px 폭이고, ☰를 누르면 서랍과 함께 열려 두 너비의 합이 화면 너비가 된다.
- **소속**(부서의 역할): 교회 운영자가 소속을 만들고(`churches/{id}/affiliations`), **교역자 · 교회 운영자가 교인을 소속에 넣는다.** 교인은 여러 소속에 **중복해서** 속할 수 있고(`members.affiliationIds`), **스스로 고를 수 없다** (규칙에도 본인 수정 경로가 없다). 소속은 회원 상세 관리의 체크박스나 소속 관리의 인원 배치, 초대 코드(역할 · 소속 · 일회용)로 정한다. 교회 운영자는 모든 소속에 자동으로 속한다.
  - **소속별 허용**: 교역자가 소속마다 기도 · 성경을 켜고 끈다 (`settings/features`, `ChurchFeatures`). 설정한 적 없으면 모두 허용이고, 속한 소속이 모두 꺼져 있으면 "본 서비스가 허용되지 않았습니다"만 본다 (`FeatureGate`). 속한 소속이 없는 교인과 교역자는 막히지 않는다.
  - **소속 전용 기도제목**: 기도제목은 내가 속한 소속에 올린다 (`affiliationId`). 목록은 소속을 고르지 않고 내 소속의 글을 모두 보이며(소속마다 따로 물어 합친다, `PrayerRepository.feedFor`), 카드의 말풍선(`AffiliationBubble`)이 어느 소속의 글인지 알린다. `firestore.rules`의 `inAff`가 같은 기준으로 막는다.
  - **묵상 모임**: 공개 소속(`affiliationIds`, 하나 이상)의 교인에게 보이고, 그 모임의 글도 같은 범위다 (`planOpen`). 글 조회는 모임마다 `planId` 조건으로 묻는다.
  - 내 정보의 "내가 속한 교회"에서 내 소속을 보기만 한다 (`MyAffiliationsCard`).

### 목록과 상세 (기도제목 · 모임 · 성경)

- **목록 모양은 사용자가 고른다**: 알록달록(색이 있는 카드) / 심플(글 중심 목록). 위쪽 탭 오른쪽의 스위치(`ListStyleToggle`)로 바꾸고, 기기에 저장된다 (`ListStyleController`). 세 화면이 함께 따른다. 알록달록 기도제목은 포스트잇이 떠다니는 화면(배경은 바깥 틀이 깐다), 심플은 목록이다.
- **줄 가장자리에 조회수와 좋아요**가 세로로 보인다 (`StatIcons`). 줄을 누르면 **분리된 카드**로 상세가 열린다.
  - 묵상 모임 `/churches/:cid/devotion-plan/:id`: 공개 소속 · 기간 · 참여, 내 진척(둥근 퍼센트 · 연속 · 밀림), 칸마다 하나인 커리큘럼(형태는 만들 때 정하는 기간형 매일 · 기간형 매주 · 기간 없음, 칸은 내용 구성에서 넣는다), 고른 칸의 읽기와 묵상 쓰기, 책별 진척, 참여자 진척 순위, 모임의 묵상 글.
  - 성경 `/churches/:cid/devotion/:id`: 모임 · 몇째 날 · 그날 읽기, 말씀 · 묵상 · 반응(좋아요, 조회수) · 댓글. 글에는 `planId` · `day` · `meditation`, `views`, `likedBy`가 있다.
  - 모임 `/churches/:cid/meeting/:id`: 정보 · 소개 · 참여(정원 막대, 신청 · 취소) · 반응. 교인이 만들면 모임장이 되고, 참여자는 `participantIds`에 담기며 정원은 규칙이 막는다. 모임장 · 교역자는 고치고 지운다.
  - 기도제목: 기존 상세(본문 + 이모티콘 응원 + 교역자 댓글)에 `views`가 더해졌다. 목록의 "좋아요"는 이모티콘 응원의 합이다.
- 조회수는 상세를 열 때 +1, 좋아요 · 참여는 내 uid를 `likedBy` · `participantIds`에 더하고 빼는 것만 규칙이 허용한다 (`onlyMeDiff`, `viewBump`).

### 기도 설정

- 교회 관리자는 서랍의 **기도 설정**에서 운영 방식을 정한다 (`PrayerSettingsPage`, `PrayerSettingsPanel`). 라디오 · 체크 · 선택 박스이고 `churches/{id}/settings/prayer`에 저장된다 (`PrayerSettings`). 정한 적 없으면 표준 설정이다.
- 작성: 쓸 수 있는 사람(교인 전체 / 교역자만).
- 공개 범위: 교역자 전용 비공개 허용 여부, 기본 공개 범위. 비공개 글은 일반 교인 쿼리에 포함되지 않는다.
- 이모티콘 응원: 쓸 수 있는 이모티콘(🙏 ❤️ 💪 🕊️)을 고르고, 이모티콘별 개수 표시 여부를 정한다. 모두 끄면 응원이 사라진다. 반응한 사람의 이름은 노출하지 않는다.
- 삭제: 교역자 삭제 시 사유 필수 (본인 글 삭제는 설정 없이 누구나). 삭제는 소프트 삭제이고 교역자가 복구할 수 있다.
- 교역자: 공개 글 교역자 댓글, 비공개 글 교역자 응답, 비공개 글 열람 기록(최상위 `activityLogs`의 `privatePrayerView`). 일반 교인의 댓글 · 자유 답글은 없다.
- 규칙(`firestore.rules`의 `prayerOpt`)이 작성자 · 비공개 · 응원 종류 · 삭제 · 댓글 · 응답을 같은 기준으로 막는다.
- 아직 없는 것: 기도 응답 나눔, 교역자 답변 푸시 알림, 삭제 글 자동 영구 삭제 기간.

## 4. UI 규칙

- 공통 위젯: `PageFrame`, `CardGrid`, `SubPage`, `showAppDialog`, `ManageListRow`(76px 고정 행), `BlurValidatedField`(포커스 이탈 시 검증), `RequiredLabel`(빨간 *).
- 색·모서리·깊이는 `core/theme.dart`만 쓴다. 하드코딩하지 않는다.
  - `AppColors`(light/dark 팔레트), `AppRadius`(control 4 · card 6 · panel/dialog 8), `AppDepth`(raised · brand 네온 그라데이션 · glow)
  - 모서리는 아주 약하게. 알약/큰 둥근 모서리 금지 — 예외는 원형 아바타 · 선택 점과 **하단 알약 탭 바**.
  - 포인트 면은 `AppDepth.brand`(파랑→보라→마젠타). 채움 버튼은 테마가 자동 적용.
- 레이아웃: **모바일 전용**으로 설계한다 (요구사항: [REQUIREMENTS_LOGIN.md](REQUIREMENTS_LOGIN.md)). 새 화면은 모바일 기준으로 만들고, 넓은 화면(`kNarrow` 800 이상, `kContentWidth` 880)은 차후 관리자용 데스크탑 개발 때까지 새로 손대지 않는다. 기존 데스크탑 코드는 지우지 않고 유지한다.
- 라이트·다크 둘 다 확인한다. 글자색은 배경 위에서 읽혀야 한다.
- 이미지는 `Image.network(..., webHtmlElementStrategy: WebHtmlElementStrategy.fallback)`(또는 `ThumbnailAvatar`)로 불러 CORS를 피한다.

## 5. 작업 순서

1. 모델 → 저장소 → 규칙/인덱스 → ViewModel → View 순으로 만든다.
2. `dart format lib` → `flutter analyze`(경고 0) → `flutter build web --no-wasm-dry-run`.
3. 규칙을 바꿨으면 `firebase deploy --only firestore:rules --dry-run`으로 문법 검사 후 배포.
4. 커밋은 요청이 있을 때만. 메시지는 한국어, 변경 요지를 한 줄로.

## 6. 배포

```
firebase deploy --only firestore            # 규칙 + 인덱스
firebase deploy --only storage              # 이미지 저장소 규칙
firebase deploy --only hosting              # 빌드(build/web) 후
```

- Storage 버킷 CORS는 `tool/cors.json`을 `gsutil cors set`으로 한 번 적용해야 한다.
- 말씀묵상 성경 본문은 Storage `bible/verse.csv`(저장소에는 커밋하지 않음, `/data/bible/*.csv`는 gitignore).
- 앱 운영자 계정은 `tool/create_admin.ps1`로 만든다. **비밀번호는 저장소에 커밋하지 않는다.**

## 7. 환경 주의사항 (Windows)

- PowerShell 5.1의 `Set-Content -Encoding utf8`은 BOM을 붙인다. **`firestore.rules`는 BOM 없이** 저장한다.
- PowerShell 문자열로 치환할 때 `$(database)` 같은 `$`가 변수로 풀리지 않게 작은따옴표 here-string을 쓴다.
- 웹 핫 리로드는 불안정하다. 이상하면 완전히 다시 실행한다. 개발 실행은 `.vscode/launch.json`의 "웹 (로그인 유지)"(포트 5000).

## 8. 미결 사항

- 전화번호 인증(SMS)은 미구현이다 (Blaze 요금제와 전화번호 연결 단계가 필요). 입장 시 필수 정보에서는 비활성 칩으로만 있다.
- 개인정보 제3자 제공 동의 문구(`features/auth/view/consent_checkbox.dart`)는 초안이다.
- 데스크탑은 일반 사용자에게 제공하지 않고 차후 별도 관리자용으로 개발한다. 웹 폐쇄 방식(사이트 내리기 / 안내 화면)은 정해지지 않았다.
- 교회 전체 색 프리셋(테마)은 차후 과제다.
- 변경은 대부분 아직 **커밋 · hosting 배포 전**이다 (firestore 규칙은 한 차례 배포됨, 이후 `group`/기도제목 규칙 변경은 재배포 필요).
