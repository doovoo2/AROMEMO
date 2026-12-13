# T1 지시서 — 앱 로그인 기반 + Google, 가짜 로그인 제거

- **담당**: ChatGPT 6.3 Astra, effort **xhigh** (T3 Code: Codex `gpt-6.3-astra`, `reasoningEffort: xhigh`)
- **브랜치**: `feature/auth-core` (main에서 시작). 끝나면 Opus 검수 뒤 fast-forward로 합침
- **먼저 읽을 것**: `AGENTS.md`, `docs/briefs/2026-12-13-login-design.md`(설계), 이 문서
- **선행**: 사용자가 Firebase에서 Google 로그인을 켜고 SHA-1·SHA-256 등록 후 `google-services.json`을 새로 받음.
  `firebase_auth`, `google_sign_in` 추가 승인. 승인 전이면 패키지 없이 할 수 있는 부분(인터페이스·가짜 구현·테스트·화면 정리)부터 하고 멈춰서 보고

## 목표

가짜 로그인을 없애고, Firebase Authentication을 기준으로 하는 로그인 구조를 만든 뒤 **Google 로그인을 실제로 동작**시킵니다.
카카오·네이버·LINE은 T3, 서버 함수는 T2(동시 진행 중, `functions/` 폴더는 건드리지 않음), 화면 다듬기는 T4입니다.

## 할 일

### 1. 인증 계층(`lib/core/auth/`)

- `auth_backend.dart`
  - `AuthAccount { uid, provider }`(이름·이메일 없음)
  - `abstract class AuthBackend`: `Stream<AuthAccount?> changes`, `AuthAccount? current`, `bool supports(SocialProvider)`,
    `Future<AuthOutcome> signIn(SocialProvider)`, `Future<void> signOut()`, `Future<AuthOutcome> deleteAccount()`
  - `AuthOutcome`: 성공 / 사용자 취소 / 실패(종류: 네트워크, 다른 수단으로 가입된 이메일, 설정 없음, 알 수 없음)
- `firebase_auth_backend.dart`: Firebase 구현
  - Google: `google_sign_in` 최신 안정 버전의 공식 사용법(설계 7장 V3)으로 자격 증명을 받아 `signInWithCredential`
  - `supports()`: 이번 작업에서는 Google만 true. Apple은 iOS이면서 설정이 끝난 경우만(4단계), 나머지는 T3에서 켬
  - 계정 삭제(Google): 다시 로그인 → `GoogleSignIn.disconnect()`(실패해도 진행) → `currentUser.delete()` → 로그아웃.
    T3에서 서버 함수 `deleteMyAccount` 호출로 바꿀 예정이니 수단별 단계를 함수로 나눠 둠
  - Firebase 설정이 없거나(웹·테스트) 초기화에 실패하면 `supports()`가 모두 false이고 앱은 게스트로 정상 동작
- Firebase 초기화를 한 곳으로: `lib/core/crash_reporting.dart`의 `Firebase.initializeApp()`과 인증이 같은 초기화(한 번만 실행되는 함수)를 기다리게 함.
  앱 시작을 늦추지 않음(지금처럼 기다리지 않고 시작)

### 2. 상태(`lib/state/providers.dart`, `lib/data/auth_user.dart`)

- `AuthController`는 `AuthBackend.changes`를 따라가는 얇은 계층으로 바꿈. 상태: 계정(없으면 게스트), `onboardingDone`, 진행 중인 수단
- **없앨 것**: `signInWith`(가짜), `isPreviewSession`, 이름·이메일, 암호화 세션 저장(`auth_session_v1`), `SocialProvider.facebook`·`SocialProvider.x`(설계 D1)
- `SocialProvider.forLanguage`: ko = Google·Apple·네이버·카카오, ja = Google·Apple·LINE, en = Google·Apple.
  화면에는 여기에 더해 `backend.supports()`가 true인 것만 보임 → 이번 작업 뒤에는 Android에서 Google 버튼만 보임
- `onboardingDone`은 일반 설정(`SharedPreferences` bool, 예: `onboarding_done_v1`)에 저장
- **기존 사용자 이전**: `auth_session_v1` 키가 있으면(암호화 여부와 상관없이) `onboardingDone = true`로 옮기고 키를 지움.
  예전 가짜 세션은 게스트가 됨. 보안 저장소가 잠겨 있어도 이 이전은 동작해야 함
- 백업 파일에 인증 정보가 들어가지 않는 것은 그대로 유지

### 3. 화면(최소 수정, 디자인은 T4)

- `lib/features/auth/login_screen.dart`: 미리보기 대화상자와 미리보기 로그인을 없애고 `AuthController.signIn` 결과에 따라 처리.
  취소는 조용히, 실패는 기존 토스트 방식으로 3개 언어 문구
- `lib/features/settings/settings_sheet.dart`: 계정 카드는 "Google 계정으로 로그인됨"처럼 수단만 표시(이메일 줄 삭제).
  계정 삭제는 새 흐름을 쓰고, 다시 로그인 취소 시 아무것도 지우지 않음
- `lib/app.dart`: 잠금 안내 문구에서 "계정"을 빼고 PRO만 언급(계정은 더 이상 이 저장소를 쓰지 않음)
- 웹: 로그인 버튼 대신 "로그인은 앱에서 할 수 있어요"(3개 언어)

## 지킬 것

- `AGENTS.md` 4장 전체. 특히 좌표·비밀값·새 패키지 승인·Crashlytics에 uid 넣지 않기
- 가짜 구현은 `test/support/`에만 둠. `lib/`에 가짜 로그인 경로가 남으면 안 됨
- Google 로그인에서 이메일·이름을 앱에 저장하거나 화면에 보이지 않음
- `google-services.json`은 커밋하지 않음(이미 `.gitignore`)

## 완료 기준(테스트)

1. `test/support/fake_auth_backend.dart` + 새 테스트
   - 로그인 성공 → 계정 상태, 취소 → 게스트 유지, 실패 종류별 처리
   - 로그아웃 → 게스트, 기록은 그대로
   - 계정 삭제: 다시 로그인 취소 시 아무것도 안 지움, 실패 시 계정 유지, 성공 시 게스트
   - `auth_session_v1` 이전: 평문·암호문·보안 저장소 잠김 세 경우 모두 `onboardingDone = true` + 키 삭제
   - 언어별 버튼 목록과 `supports()` 필터
2. `lib/`에 `signInWith(`, `isPreviewSession`, `Facebook`, `auth_session_v1`(이전 코드 제외) 문자열이 없음을 확인하는 테스트
3. 기존 테스트 수정: `account_deletion_test.dart`, `auth_security_ja_test.dart`, `protected_key_test.dart`, `diary_archive_test.dart`
4. `flutter analyze`: `lib/`·`tool/` 0건. `flutter test` 전부 통과. `smoke_screens_test.dart` 7개 크기에서 로그인·설정 넘침 없음
5. 테스트 APK 빌드(`tool\build_release.ps1 -Copy ...`) 성공, `zipalign -P 16` 검사 통과(설계 V4)
6. 실기기 확인은 사용자가 함: Google 로그인 → 앱 재실행 후 유지 → 로그아웃 → 다시 로그인 → 계정 삭제 → Firebase 콘솔 사용자 목록에서 사라짐

## 하지 않을 것

카카오·네이버·LINE 연결, 서버 함수, App Check, RevenueCat, Apple 실제 연결(iOS), 화면 디자인 변경, `functions/` 폴더

## 보고

`AGENTS.md` 3장 4번 형식. 추가로:
- 설계 V3(google_sign_in 설정)에서 확인한 내용과 공식 문서 주소
- 사용자가 콘솔에서 더 해야 할 일이 생겼다면 그 목록
- 설계와 다르게 한 부분과 이유
