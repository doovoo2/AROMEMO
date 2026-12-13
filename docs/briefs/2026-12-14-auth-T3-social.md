# T3 지시서 — 카카오·LINE 앱 연결, 모든 수단의 서버 탈퇴

- **담당**: ChatGPT 6.3 Astra, effort **xhigh** (T3 Code: Codex `gpt-6.3-astra`, `reasoningEffort: xhigh`)
- **브랜치**: `feature/auth-social` (main에서 시작). 끝나면 Opus 검수 뒤 fast-forward로 합침
- **먼저 읽을 것**: `AGENTS.md`, `docs/briefs/2026-12-13-login-design.md`(특히 4·5·7장과 V1·V2 결과), 이 문서
- **지금 코드 기준**: 앱 `lib/core/auth/`(T1, Google), 서버 `functions/src/`(T2, `exchangeSocialToken`·`deleteMyAccount`)
- **패키지 승인(12-14)**: `kakao_flutter_sdk_user`, `flutter_line_sdk`, `cloud_functions`. `firebase_app_check`도 승인됐지만 **이번에는 넣지 않음**(아래 "하지 않을 것")
- **배포하지 않습니다.** 실기기 확인은 Opus 검수 → 사용자 배포 뒤에 합니다

## 공개 설정값(비밀 아님)

| 값 | 내용 | 둘 곳 |
| --- | --- | --- |
| 카카오 앱 ID | `1692661` | 서버 `KAKAO_APP_ID`(배포 때 입력, 이미 `defineString`) |
| 카카오 네이티브 앱 키 | `738a0dbccf19985a2752fd9868964992` | 앱: `lib/core/auth/provider_keys.dart` 상수 + Android 매니페스트 스킴 `kakao<키>`(Gradle `manifestPlaceholders`로 한 곳에서) |
| LINE 채널 ID | `2013162548` | 앱 `provider_keys.dart` 상수, 서버 `LINE_CHANNEL_ID`(이미 `defineString`) |

비밀값(카카오 Admin 키, LINE Channel secret)은 코드·Git·채팅에 넣지 않습니다. 서버 `defineSecret`만 씁니다.

## 핵심 설계 결정(Opus, 12-14)

1. **카카오·LINE 탈퇴의 본인 확인은 "제공자 토큰 재확인"으로 합니다.**
   맞춤 토큰 로그인은 Google처럼 `reauthenticateWithCredential`을 쓸 수 없고, 다시 `signInWithCustomToken`을 하면
   사용자가 다른 카카오 계정을 고른 경우 **세션이 그 계정으로 바뀌는 문제**가 생깁니다. 그래서:
   - 앱: 탈퇴 확인 → 같은 수단 SDK로 다시 로그인해 **새 제공자 토큰**만 받음(Firebase 세션은 건드리지 않음)
   - 앱: `deleteMyAccount({provider, token, nonce?, accessToken?})` 호출
   - 서버: T2의 `verifyKakao`/`verifyLine`으로 토큰을 검증해 나온 uid가 **`request.auth.uid`와 같을 때만** 진행. 다르면 `permission-denied`, 아무것도 지우지 않음
   - 카카오·LINE 사용자는 이 재확인이 `auth_time` 5분 검사를 대신합니다. Google(그리고 나중의 Apple)은 지금처럼 `auth_time` 5분 검사
2. **모든 수단의 계정 삭제를 서버 `deleteMyAccount`로 통일**합니다(설계 4장 99행). 3단계 RevenueCat 고객 삭제가 한 곳에서 되도록.
   - Google: 재인증(T1 그대로) → `getIdToken(true)` → `deleteMyAccount({})` → 성공 뒤 `GoogleSignIn.disconnect()`(실패 무시) → 로그아웃
3. **LINE 권한 해제(V2 결과)**: 탈퇴 때 앱이 새로 받은 사용자 액세스 토큰을 함께 보내고 서버가 해제합니다.
   - 서버: 액세스 토큰 검증 `GET https://api.line.me/oauth2/v2.1/verify?access_token=...` → `client_id`가 우리 채널, `expires_in > 0`
   - Stateless 채널 액세스 토큰 발급 `POST https://api.line.me/oauth2/v3/token`(`grant_type=client_credentials`, `client_id`, `client_secret` = 새 비밀값 `LINE_CHANNEL_SECRET`)
   - `POST https://api.line.me/user/v1/deauthorize`(Bearer 채널 토큰, 본문 `{"userAccessToken": ...}`)
   - 순서는 T2 원칙 그대로 **제공자 연결 끊기 → 결제 고객 삭제 자리 → Firebase 사용자 삭제**. 해제가 일시 오류면 계정을 지우지 않고 `unavailable`.
     이미 해제된 경우의 응답 코드를 문서로 확인해 성공으로 처리(카카오 `-101`과 같은 방식). 확인 못 하면 보고
   - 앱은 서버 성공 **뒤에** `LineSDK.logout()`(먼저 하면 액세스 토큰이 취소되어 서버 해제가 실패함)
4. **네이버는 이번에 하지 않습니다(T3b로 분리).** 네이버 개발자 앱 등록과 패키지 승인이 아직이기 때문입니다.
   V1 결과상 `/v1/nid/me`의 `id`가 앱마다 달라 다른 앱의 토큰으로 우리 사용자 uid를 만들 수 없으므로, T3b는 회원 식별자 방식(접근 토큰 → `/v1/nid/me`)을 기본으로 하고
   OIDC ID 토큰을 SDK에서 받을 수 있으면 그쪽을 씁니다. 이번 작업에서는 `exchangeSocialToken`의 `naver` = `unimplemented`를 유지합니다.

## 할 일

### 1. 앱 인증 계층(`lib/core/auth/`)

- `provider_keys.dart`: 위 공개 값 상수
- `FirebaseAuthBackend` 확장(파일이 커지면 수단별 파일로 나눠도 됨. 공용 흐름은 하나로):
  - `supports()`: Google(지금처럼) + 카카오·LINE(Android, Firebase 연결됨, SDK 초기화 성공일 때). 화면은 이미 `forLanguage` ∩ `supports`라 ko에 카카오, ja에 LINE이 보이게 됨
  - **계정 읽기** `_account(User)`: uid가 `kakao:`·`line:`으로 시작하면 해당 수단, `google.com` 제공자면 Google, 그 밖은 null(게스트로 보임)
  - **카카오 로그인**: 카카오톡이 있으면 `loginWithKakaoTalk`, 사용자가 취소하면 `canceled`, 그 밖의 오류는 `loginWithKakaoAccount`로 한 번 더(카카오 공식 권장 흐름).
    받은 액세스 토큰 → `exchangeSocialToken({provider:'kakao', token})` → `signInWithCustomToken`
  - **LINE 로그인**: `LineSDK.instance.setup(채널 ID)`, `login(scopes: ['openid'])` → ID 토큰 원문 + nonce → `exchangeSocialToken({provider:'line', token, nonce})` → `signInWithCustomToken`.
    `profile` 범위 없이 로그인과 ID 토큰이 되는지 확인(아래 V-a). 이름·사진을 앱에 저장하거나 보이지 않음
  - **함수 호출**: `FirebaseFunctions.instanceFor(region: 'asia-northeast3')`. 오류 코드 → `AuthOutcome`
    (`unavailable`·`deadline-exceeded`·네트워크 → `network`, `unimplemented`·`failed-precondition`(설정) → `unavailable`, 나머지 → `unknown`). 서버 오류 본문을 화면에 보이지 않음
  - **로그아웃**: Firebase `signOut` + 해당 SDK 로그아웃(카카오 `logout`, LINE `logout`, Google `signOut`), SDK 쪽 실패는 무시
  - **계정 삭제**: 위 "핵심 설계 결정" 1~3. 공통 규칙:
    - 재로그인 취소 → `canceled`, 아무것도 지우지 않음
    - 서버가 `permission-denied`(다른 계정 선택) → 아무것도 지우지 않고 실패 안내
    - 서버 성공 → 제공자 SDK 정리(실패 무시) → Firebase 로그아웃 → `success`
    - 서버 실패 → 계정과 Firebase 세션 유지, 실패 안내
- 설정 화면의 계정 카드·삭제 안내 문구는 수단 이름만 바뀌면 되게 되어 있음(T1). 카카오·LINE용 문구가 더 필요하면 3개 언어로 최소한만

### 2. Android 설정

- 카카오: `AndroidManifest.xml`에 카카오 SDK 공식 문서의 리디렉션 액티비티와 스킴 `kakao<네이티브 앱 키>`, Android 11+ 카카오톡 확인용 `<queries>`
- LINE: SDK 공식 문서의 Android 요구 사항(minSdk 등). minSdk를 올려야 하면 값과 이유를 보고(지금은 Flutter 기본값)
- 새 네이티브 라이브러리의 16KB 페이지 정렬(`zipalign -P 16`) 확인

### 3. 서버(`functions/src/`)

- `deleteMyAccount` 입력: `null`·`{}`(Google·Apple) 또는 `{provider:'kakao', token}` 또는 `{provider:'line', token, nonce, accessToken}`. 다른 필드·형식은 `invalid-argument`
- 수단 판단은 **`request.auth.uid`의 접두사**로만 합니다. 입력의 `provider`가 uid 접두사와 다르면 `invalid-argument`
  - `kakao:`·`line:`: 입력 토큰 필수, 검증 uid == `auth.uid`여야 함(아니면 `permission-denied`). `auth_time` 검사 없음
  - 그 밖(Google 등): 지금처럼 `auth_time` 5분 검사, 입력은 비어 있어야 함
- LINE: `LINE_CHANNEL_SECRET`(`defineSecret`) 추가, 위 3번 흐름. 외부 호출은 T2의 `providerRequest` 규칙(5초 제한, 본문·토큰 로그 금지, 리디렉션 금지)
- `exchangeSocialToken`은 바꾸지 않음(필요하면 이유 보고)
- 테스트(외부 API·Admin SDK 가짜):
  - 카카오·LINE: 재확인 uid 일치 → 연결 끊기/해제 → 삭제 순서, uid 불일치 → `permission-denied`이고 외부 해제·삭제 없음
  - LINE: 액세스 토큰 `client_id` 다름·만료 → 거부, 채널 토큰 발급 실패·해제 일시 오류 → 계정 유지, 이미 해제됨 → 삭제 계속
  - Google: 입력에 토큰을 넣으면 거부, `auth_time` 규칙 유지
  - 입력 `provider`와 uid 접두사 불일치 거부
  - 로그에 토큰·uid·채널 토큰·Channel secret이 나오지 않음

### 4. 확인할 것(공식 문서, 보고서에 주소와 함께)

- **V-a** LINE: `openid`만으로 로그인·ID 토큰이 되는지, Flutter SDK에서 ID 토큰 원문과 nonce를 받는 방법. 안 되면 멈추고 보고(범위를 넓히지 않음)
- **V-b** LINE: 이미 해제된 사용자에 `deauthorize`를 다시 보낼 때의 응답, Stateless 채널 토큰 발급 응답 형식
- **V-c** 카카오 Flutter SDK 최신 안정 버전의 Android 설정(액티비티 이름, `<queries>`), 카카오톡 미설치 기기 흐름
- **V-d** `cloud_functions`가 Firebase ID 토큰을 자동으로 붙이는지, Google 재인증 뒤 `auth_time`이 새 값으로 서버에 가는지

## 완료 기준(테스트)

1. 앱 가짜 SDK 테스트(`test/support/`):
   - 카카오(톡 있음·없음·취소·톡 실패 후 계정 로그인), LINE(성공·취소·nonce 없음) 로그인 → 계정 상태와 uid 수단 판별
   - 서버 오류 코드 → `AuthOutcome` 변환
   - 탈퇴: 수단별로 재로그인 취소 / 서버 `permission-denied` / 서버 실패 / 성공. 성공 때만 SDK 정리·로그아웃, **실패 때 Firebase 세션이 바뀌지 않음**
   - LINE 탈퇴에서 SDK `logout`이 서버 호출 **뒤에** 실행됨
   - Google 탈퇴가 서버 함수 경로로 바뀌고 순서는 재인증 → 서버 삭제 → 연결 끊기 → 로그아웃
   - 언어별 버튼: ko = Google·카카오, ja = Google·LINE, en = Google(Android 기준, 네이버·Apple 숨김)
2. `npm run build`, `npm test` 통과(서버 테스트 수 보고)
3. `flutter analyze`: `lib/`·`tool/` 0건. `flutter test` 전부 통과. 로그인·설정 7개 크기 × 3개 언어 넘침 없음
4. `test/location_privacy_test.dart` 통과(서버 새 코드 포함)
5. 테스트 APK 빌드 성공, `zipalign -c -P 16 4` 통과, 서명 인증서가 기존과 같음
6. `lib/`에 비밀값(Admin 키·Channel secret)이 없음을 확인하는 테스트

## 하지 않을 것

네이버(T3b), Apple(iOS 4단계), App Check(`firebase_app_check`는 Play 내부 테스트 시작 때 별도 작업. 지금 켜면 Play 밖에서 설치한 테스트 APK가 매 호출마다 토큰 발급에 실패),
만 14세 확인·화면 디자인(T4), 배포·비밀값 입력·Blaze·콘솔 변경, main 병합, APK 업로드

## 보고

`AGENTS.md` 3장 4번 형식. 추가로:
- V-a~V-d 결과와 공식 문서 주소
- 추가한 패키지와 버전, Android 설정 변경(매니페스트·Gradle·minSdk)
- 배포 때 사용자가 넣을 값: `KAKAO_APP_ID`, `LINE_CHANNEL_ID`, 비밀값 `KAKAO_ADMIN_KEY`, `LINE_CHANNEL_SECRET`의 입력 명령
- 설계와 다르게 한 부분과 이유
