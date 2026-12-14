# T3b 지시서 — 네이버 로그인·탈퇴

- **담당**: ChatGPT 6.3 Astra, effort **xhigh** (T3 Code: Codex `gpt-6.3-astra`, `reasoningEffort: xhigh`). 계정·탈퇴·비밀값을 다루는 작업
- **브랜치**: `feature/auth-naver` (main에서 시작). 끝나면 Opus 검수 뒤 fast-forward로 합침
- **먼저 읽을 것**: `AGENTS.md`, `docs/briefs/2026-12-13-login-design.md`(4·5·7장, V1 결과), `docs/briefs/2026-12-14-auth-T3-social.md`(카카오·LINE 방식 — 네이버도 같은 틀), 이 문서
- **지금 코드 기준**: 앱 `lib/core/auth/firebase_auth_backend.dart`, 서버 `functions/src/index.ts`·`social.ts`, 약관 페이지 `hosting/public/`
- **패키지 승인(12-14)**: `flutter_naver_login` **2.2.0으로 고정**(`^` 없이 `flutter_naver_login: 2.2.0`). 이 패키지가 가져오는 공식 SDK `com.navercorp.nid:oauth:5.12.0` 포함. 다른 패키지는 추가하지 않음
- **배포하지 않습니다.** 비밀값 입력·배포·실기기 확인은 Opus 검수 뒤 사용자가 합니다

## 공개 설정값과 비밀값

| 값 | 내용 | 둘 곳 |
| --- | --- | --- |
| 네이버 Client ID(공개) | `Y7SdyT0Bv06LOIp3qCAq` | 앱 `lib/core/auth/provider_keys.dart` 상수 + Android 리소스(아래). 서버 `defineString("NAVER_CLIENT_ID")` |
| 네이버 Client Secret(비밀) | 사용자만 앎. **코드·Git·채팅·로그·보고서에 넣지 않음** | 서버 `defineSecret("NAVER_CLIENT_SECRET")`. 앱 빌드는 `android/local.properties`의 `naver.clientSecret`에서 읽음(Git 제외 파일, 사용자가 직접 입력) |
| 앱 이름(공개) | `Aromemo` | Android 리소스 `client_name` |

네이버 Android SDK는 초기화에 Client Secret을 요구해서 APK 안에는 들어갑니다(네이버 구조상 피할 수 없음). 그래도 저장소에는 넣지 않습니다.

## 핵심 설계 결정(Opus, 12-14, 네이버 공식 문서 확인)

1. **로그인 확인 = 회원 식별자 방식.** 앱용 SDK(5.12)는 서명된 ID 토큰을 주지 않습니다(OIDC는 웹 흐름 전용, Android SDK 문서에 id_token 없음).
   대신 공식 개발 가이드 3.3.1: "이용자 식별자 … 애플리케이션간에는 이용자 식별자가 공유되지 않습니다."
   → 다른 앱에 발급된 토큰으로 `/v1/nid/me`를 부르면 **우리 앱과 다른 id**가 나오므로 우리 사용자 uid를 만들 수 없습니다.
   - 서버: `GET https://openapi.naver.com/v1/nid/me`(`Authorization: Bearer <접근 토큰>`) → 200이고 `resultcode === "00"`, `response.id`가 문자열이며
     `^[A-Za-z0-9+/_=-]{1,64}$`(가이드: "64자 이내로 구성된 BASE64 형식의 문자열")일 때만 uid `naver:<id>`. 401·403 → `unauthenticated`. 그 밖 → `unavailable`
   - `response`의 다른 필드(별명 등)는 읽지도 저장하지도 로그에 남기지도 않음
   - 맞춤 토큰 클레임은 카카오·LINE과 같이 `{sp: "naver"}`
2. **탈퇴 = 제공자 토큰 재확인 + 토큰 폐기(연동 해제).** T3의 카카오 흐름과 같음.
   - 앱: 탈퇴 확인 → 네이버 SDK로 다시 로그인해 **새 접근 토큰**만 받음(Firebase 세션은 건드리지 않음) → `deleteMyAccount({provider:'naver', token})`
   - 서버: uid 접두사 `naver:`이면 입력 필수, `verifyNaver(token)` 결과가 `auth.uid`와 같을 때만 진행(다르면 `permission-denied`, 아무것도 지우지 않음). `auth_time` 검사 없음
   - 연동 해제: `POST https://nid.naver.com/oauth2.0/revoke`, 본문 `application/x-www-form-urlencoded`: `client_id`, `client_secret`, `token`, `token_type_hint=access_token`
     - 공식 API 명세 4.4: "정상 처리 시 본문 없이 HTTP 200", "token이 이미 폐기되었거나 존재하지 않는 경우"도 200, "응답 본문이 아닌 HTTP 상태 코드를 기준으로 결과를 판단"
     - 그러므로 **200이면 본문을 읽지 않고 성공**(지금 `providerRequest`의 `unlink`는 200 본문을 JSON으로 읽어 빈 본문이면 실패함 → 별도 작업 종류 `revoke`를 추가). 200이 아니면 `unavailable`, 계정 유지
     - 접근 토큰을 폐기하면 연결된 갱신 토큰도 함께 폐기됨(cascade). 가이드 4.3: 서비스 탈퇴 때 이 API로 "연결 관계를 끊을 수 있습니다"
   - 순서: 확인 → 폐기 → 결제 고객 삭제 자리 → Firebase 사용자 삭제(T2 원칙). Firebase 삭제가 실패해 다시 시도하면 사용자가 다시 동의하고 새 토큰을 받으므로 같은 흐름으로 끝남
   - 앱은 서버 성공 **뒤에** `FlutterNaverLogin.logOut()`(기기 토큰만 지움). 서버가 이미 폐기했으므로 `logOutAndDeleteToken()`은 쓰지 않음
3. **로그아웃**: Firebase `signOut` + `FlutterNaverLogin.logOut()`(실패 무시). 네이버 자체 로그아웃 API는 없음(공식 문서: 네이버 밖에서 네이버 로그아웃 불가)
4. **이름·이메일·별명은 받지 않음.** 패키지 2.2.0의 `logIn()`은 성공 뒤 기기에서 `/v1/nid/me`를 한 번 호출해 `account`를 돌려주지만, 앱은 `account`를 **쓰지 않고 버립니다**(저장·표시·로그 금지)

## 할 일

### 0. 패키지 소스 점검(구현 전에)

`flutter pub get` 뒤 pub 캐시의 `flutter_naver_login-2.2.0`(Dart와 `android/src/main/kotlin/.../FlutterNaverLoginPlugin.kt`)을 읽고 보고합니다.
- 접근·갱신 토큰, Client Secret이 `println`·`Log`·예외 메시지로 나가지 않는지(메서드 이름·`clientName` 출력은 허용)
- 네트워크 호출이 `openapi.naver.com`·`nid.naver.com`(SDK 내부)뿐인지
- 사용자 취소가 어떤 결과로 오는지(GitHub master 기준: `onFailure`의 `user_cancel` → `status: loggedOut`), 오류가 `PlatformException`이 아니라 `status: error`로 오는 경로
- `getCurrentAccessToken()`이 토큰 값을 돌려주는지
- 위 중 하나라도 문제가 있으면 **구현하지 말고 멈춘 뒤 보고**(직접 패키지를 고치거나 포크하지 않음)

### 1. 앱 인증 계층(`lib/core/auth/`)

- 패키지를 감싼 작은 인터페이스(예: `NaverClient` — `logIn()` → 접근 토큰 또는 취소/오류, `logOut()`)를 두고 `FirebaseAuthBackend`에 주입. 테스트에서 가짜로 바꿀 수 있게
- `provider_keys.dart`: `naverClientId` 상수
- `supports(naver)`: Android + Firebase 연결 + 네이버 클라이언트 준비. iOS·웹은 지금처럼 false
- `_account(User)`: uid가 `naver:`로 시작하고 뒤가 비지 않으면 `SocialProvider.naver`
- **로그인**: `logIn()` → `loggedIn`이면 `getCurrentAccessToken()`의 `accessToken`이 비지 않아야 함 → `exchangeSocialToken({provider:'naver', token})` → `signInWithCustomToken`.
  `loggedOut`(취소) → `canceled`. `error` → `unknown`(네트워크로 판단할 근거가 확실하면 `network`, 근거를 보고). 오류 메시지 원문을 화면·로그에 보이지 않음
- **탈퇴**: 위 결정 2. 공통 규칙은 T3과 같음(재로그인 취소 → `canceled`, `permission-denied` → `accountMismatch`, 서버 실패 → 계정·세션 유지, 성공 → SDK `logOut` → Firebase 로그아웃)
- 설정 화면의 네이버 탈퇴 안내 문구(`settings_sheet.dart`)는 이미 3개 언어로 있음. 실제 동작과 다르면 최소한으로 고침

### 2. Android 설정

- `android/app/build.gradle.kts`: `local.properties`에서 `naver.clientSecret`을 읽어 `resValue("string", "naver_client_secret", …)`.
  `naver_client_id`(위 공개 값), `naver_client_name`(`Aromemo`)도 `resValue`로. 값이 없으면 빈 문자열로 두되 빌드는 됨(`flutter test`·분석은 비밀값 없이 돌아가야 함)
- `AndroidManifest.xml` `<application>` 안에 패키지 README의 메타데이터 3개: `com.naver.sdk.clientId` / `clientSecret` / `clientName` → 위 `@string/...`
- `strings.xml` 등 **저장소 파일에 비밀값 자리를 만들지 않음**(오직 `resValue`)
- `tool/build_release.ps1`: `android\local.properties`에 `naver.clientSecret=` 값이 비어 있으면 **테스트 APK와 스토어 빌드 모두 멈추고** "네이버 Client Secret을 android\local.properties에 넣어 주세요" 안내(값은 출력하지 않음)
- MainActivity는 지금 그대로(`FlutterActivity`면 유지. 패키지 2.2.0은 `FlutterFragmentActivity`를 요구하지 않음 — 확인해 보고)
- R8 켜진 릴리스 빌드가 되는지, 네이버 SDK에 필요한 ProGuard 규칙이 패키지·SDK에 포함돼 있는지 확인. 따로 넣어야 하면 최소한만 넣고 보고
- 새 네이티브 라이브러리 16KB 정렬(`zipalign -c -P 16 4`) 확인

### 3. 서버(`functions/src/`)

- `NAVER_CLIENT_ID`(`defineString`), `NAVER_CLIENT_SECRET`(`defineSecret`, `deleteMyAccount`의 `secrets`에만 추가. `exchangeSocialToken`에는 필요 없음)
- `loginInput`: `naver` = `{provider, token}`만 허용(`nonce` 등 다른 키 거부). 토큰은 지금의 `validOpaqueToken`
  (가이드: 접근 토큰은 "알파벳 대소문자, 숫자, 특수문자( +/= )가 조합된 256자리 이하" — 길이 상한을 더 좁혀도 됨, 근거 보고). `unimplemented` 분기 제거
- `verifyNaver(token)`: 위 결정 1. `providerRequest`의 규칙(5초 제한, 리디렉션 금지, 실패 본문 미독, 토큰·id 로그 금지)을 그대로
- `revokeNaver(token, clientId, clientSecret)`: 위 결정 2. `clientId`·`clientSecret`이 비면 `unavailable`
- `deleteSocialInput(data, "naver")`: 키가 정확히 `provider`·`token` 2개
- `deleteMyAccount`: `naver:` 분기 추가. uid 뒤쪽이 위 정규식에 맞지 않으면 `unavailable`
- `functions/.env`는 Git 제외 파일이라 건드리지 않음. 보고서에 사용자가 추가할 줄 `NAVER_CLIENT_ID=Y7SdyT0Bv06LOIp3qCAq`를 적음

### 4. 화면

- 로그인 버튼의 네이버 로고가 지금 글자 `N`(임시)입니다. **네이버 공식 로그인 버튼 가이드**(https://developers.naver.com/docs/login/bi/bi.md)에서 내려받은 원본 로고만 `assets/brand/`에 두고 교체. 쓰지 않는 파일은 넣지 않음
- 버튼 색·문구는 그 가이드를 따름(지금 `#03C75A`, "네이버로 계속하기"). 가이드와 다르면 가이드 쪽으로 맞추고 지킨 항목을 보고. 영어·일본어 문구는 지금 값을 유지(네이버 버튼은 ko에서만 보임)
- 설정 계정 카드 배지(`SocialProviderBadge`)도 같은 로고로
- 로그인·설정 화면 7개 크기 × 3개 언어 넘침 없음

### 5. 약관 페이지(`hosting/public/`, 3개 언어)

네이버 로그인이 실제로 동작하게 되므로, 카카오가 나오는 모든 곳에 네이버를 같은 방식으로 추가합니다(사실만, 실제 코드 기준).
- 개인정보처리방침: 로그인 수단 목록("회원 식별자만 처리"), 소셜 로그인 토큰 검증 상자(목적·항목: 네이버 접근 토큰, 탈퇴 시 토큰 폐기), 제공받는 자/처리 위탁 설명,
  국외 이전 단락(카카오처럼 **네이버 주식회사, 대한민국** — 국내 법인), 최소 수집 항목. 네이버 개인정보처리방침 주소는 공식 주소를 확인해 링크
- 탈퇴 안내: 로그인 수단 목록, "소셜 계정 연결" 항목에 "네이버 연동 해제(토큰 폐기)"
- 이용약관: "한 수단 = 한 계정" 목록
- **시행일**: 내용이 바뀌므로 개인정보처리방침·이용약관·탈퇴 안내의 시행일을 작업한 날(한국 시간)로 바꾸고 `test/hosting_pages_test.dart`의 `effectiveDates`도 같게. 아직 공개 출시 전이라 변경 이력 표는 만들지 않음
- `test/hosting_pages_test.dart`에 네이버 관련 필수 문구 확인 추가(3개 언어), 기존 검사(CSP, 인라인 스크립트 없음, 자리표시자 없음) 유지

## 확인할 것(보고서에 공식 문서 주소와 함께)

- **N-a** 패키지 2.2.0 소스 점검 결과(위 0번)
- **N-b** 네이버 SDK 5.12의 Android 요구 사항(minSdk, Java/Kotlin 버전)과 지금 설정(minSdk 24, Flutter 3.50.1)과 맞는지
- **N-c** 네이버 앱이 설치된 기기·없는 기기 각각의 로그인 흐름(SDK가 자동으로 고르는지)
- **N-d** `/v1/nid/me` 오류 응답(만료·잘못된 토큰)의 HTTP 코드가 401인지 — 문서 근거

## 완료 기준(테스트)

1. 앱 가짜 SDK 테스트:
   - 네이버 로그인 성공·취소·오류·토큰 빈 값 → 결과와 uid 수단 판별(`naver:`)
   - 탈퇴: 재로그인 취소 / 서버 `permission-denied` / 서버 실패 / 성공. 성공 때만 SDK `logOut`·Firebase 로그아웃, 실패 때 세션이 바뀌지 않음, SDK `logOut`이 서버 호출 **뒤에** 실행
   - 언어별 버튼: ko = Google·네이버·카카오(Android, Apple 숨김), ja = Google·LINE, en = Google
   - `login.account`(프로필)를 앱이 저장하거나 넘기지 않음
2. 서버 테스트(외부 API·Admin SDK 가짜):
   - 로그인: `resultcode` "00"·정상 id → `naver:<id>` 맞춤 토큰 / 401 → `unauthenticated` / id 형식 위반·`resultcode` 다름 → 거부 / 시간 초과 → `deadline-exceeded`
   - 탈퇴: uid 일치 → 폐기 → 삭제 순서 / 불일치 → `permission-denied`이고 폐기·삭제 없음 / 폐기 200 + 빈 본문 → 성공 / 폐기 401·503 → 계정 유지 `unavailable`
   - 입력: 다른 키, `nonce` 포함, uid 접두사와 다른 `provider` → `invalid-argument`
   - 로그에 토큰·id·Client Secret이 나오지 않음
   - 기존 카카오·LINE·Google 테스트 전부 통과(수 보고)
3. `npm run build`, `npm test` 통과
4. `flutter analyze`: `lib/`·`tool/` 0건. `flutter test` 전부 통과. `test/location_privacy_test.dart` 통과
5. `lib/`·`android/`(빌드 산출물 제외)·`hosting/`에 Client Secret 자리가 `local.properties` 경유 말고는 없음을 확인하는 테스트
   (매니페스트 `clientSecret` 메타데이터가 `@string/naver_client_secret`을 가리키고, 저장소의 `res/values*/`에 그 이름이 정의돼 있지 않음)
6. 테스트 APK 빌드 성공(작업자 PC에 비밀값이 없으면 `build_release.ps1`이 멈추는 것까지 확인하고, 임시로 가짜 값을 넣어 빌드만 확인한 뒤 **가짜 값을 지움**),
   `zipalign -c -P 16 4` 통과, 서명 인증서가 기존과 같음

## 하지 않을 것

배포·비밀값 입력·콘솔 변경, 네이버 검수 요청, iOS(4단계), App Check, 다른 로그인 수단 변경, main 병합, APK 업로드, 패키지 수정·포크

## 보고

`AGENTS.md` 3장 4번 형식. 추가로:
- N-a~N-d 결과와 공식 문서 주소
- 바꾼 Android 설정(Gradle·매니페스트·ProGuard)과 패키지 버전
- 공식 로고 파일 출처 주소와 버튼 가이드에서 지킨 항목
- 바뀐 시행일
- 배포 때 사용자가 할 일: `functions/.env`에 `NAVER_CLIENT_ID` 줄 추가, `firebase.cmd functions:secrets:set NAVER_CLIENT_SECRET`, `android\local.properties`에 `naver.clientSecret=` 입력, 함수·약관 페이지 배포
- 설계와 다르게 한 부분과 이유
