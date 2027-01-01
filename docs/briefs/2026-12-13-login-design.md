# 2단계 실제 로그인 설계 (2026-12-13, Opus)

가짜 로그인(`AuthController.signInWith`)을 Firebase Authentication으로 바꾸는 설계입니다.
작업 지시서는 같은 폴더의 `2026-12-13-auth-T1-client-core.md`, `2026-12-13-auth-T2-functions.md`입니다.
공통 규칙은 `AGENTS.md`를 따릅니다.

## 1. 로그인이 하는 일(범위)

- 일기·사진·컬렉션은 **기기 데이터**로 그대로 둡니다. 서버 동기화는 첫 출시 범위가 아닙니다(12-08 결정).
- 로그인의 목적은 **PRO 구독을 계정에 묶는 것**입니다. 3단계에서 RevenueCat의 사용자 ID를 Firebase uid로 지정하면
  기기를 바꾸거나 Android ↔ iPhone을 오가도 같은 로그인 수단으로 PRO가 따라옵니다.
- 게스트 사용은 유지합니다. 첫 실행 화면의 "로그인 없이 시작"도 그대로 둡니다. 로그인은 PRO 구매 직전과 백업할 때 권합니다.
- 서버에 두는 사용자 데이터는 **Firebase Authentication 계정 기록뿐**입니다. Firestore·Storage는 쓰지 않습니다.

## 2. 로그인 수단별 방식

| 수단 | 화면 | 방식 | 서버 함수 |
| --- | --- | --- | --- |
| Google | ko·en·ja | `google_sign_in` → Firebase Google 자격 증명 | 필요 없음 |
| Apple | ko·en·ja, **iOS만**(결정 D2) | `signInWithProvider(AppleAuthProvider())` | 필요 없음. 탈퇴 시 `revokeTokenWithAuthorizationCode` |
| 카카오 | ko | 카카오 SDK → 액세스 토큰 → 서버 함수가 검증 → Firebase 맞춤 토큰 | `exchangeSocialToken` |
| 네이버 | ko | 네이버 SDK → 액세스 토큰 → 서버 함수 검증 → 맞춤 토큰 | 같음. **검증 방법 확인 전에는 구현하지 않음**(7장 V1) |
| LINE | ja | LINE SDK → ID 토큰 → 서버 함수가 LINE 검증 API로 확인 → 맞춤 토큰 | 같음 |
| X | ja | **첫 출시에서 제외**(결정 D1) | — |

Firebase의 OIDC 공급자 방식은 무료 구간이 월 50명이라 쓰지 않습니다. 맞춤 토큰은 일반 로그인과 같은 무료 구간(월 5만 명)에 들어갑니다.

### 결정(12-13 사용자 확정, 모두 권장안대로)

| 번호 | 결정 | 확정 | 이유 |
| --- | --- | --- | --- |
| D1 | X 로그인 | **첫 출시에서 뺌**. 일본어 화면은 Google·Apple·LINE | X API는 2026년 신규 개발자 무료 등급이 없어지고 사용량 과금. 로그인 호출 비용을 미리 알 수 없음 |
| D2 | Android의 Apple 로그인 | **iOS에서만 보임** | Android에서는 Apple 인증 코드가 오지 않아 탈퇴 때 앱에서 토큰을 취소할 수 없음(Apple 요구 사항). 서버에서 취소하려면 Apple 비밀 키를 서버에 둬야 함. Apple 개발자 계정도 1월에 생김 |
| D3 | 만 14세 미만 | **처음 로그인할 때 "만 14세 이상" 확인 창**(한 번만). 게스트 사용은 영향 없음 | 개인정보보호법 제22조의2: 만 14세 미만은 법정대리인 동의가 필요. 확인 창이 가장 단순한 대응 |
| D4 | 개인정보처리방침·이용약관·탈퇴 안내 페이지 | **Firebase Hosting**(`aromemo.web.app`)에 3개 언어로 올림 | 스토어 등록과 Google Play 탈퇴 요청 주소에 필요. 무료 구간 안 |

D1·D2를 바꾸면 버튼 목록(`SocialProvider.forLanguage`)과 작업량만 달라지고 구조는 같습니다.

## 3. 구조

```text
앱(Flutter)                                        Firebase(asia-northeast3)
LoginScreen ─▶ AuthController ─▶ AuthBackend ─┬─▶ Firebase Auth (Google·Apple)
                 (상태: 로그인·게스트·진행중·오류)  └─▶ exchangeSocialToken(callable) ─▶ 카카오·네이버·LINE 검증 API
설정 ─▶ 계정 삭제 ─▶ AuthController.deleteAccount ─▶ deleteMyAccount(callable) ─▶ 카카오 연결 끊기, Auth 계정 삭제
                                                                                     (3단계: RevenueCat 고객 삭제)
```

- `AuthBackend`는 인터페이스입니다. 실제 구현은 `FirebaseAuthBackend`, 테스트는 `test/support/`의 가짜 구현을 씁니다.
  가짜 구현을 `lib/`에 두지 않아 출시 빌드에 들어갈 수 없게 합니다.
- 로그인 상태의 기준은 `FirebaseAuth.authStateChanges()`입니다. 앱에 따로 저장하던 암호화 세션(`auth_session_v1`)은 없앱니다.
  `onboardingDone`(첫 화면을 봤는지)만 기기 설정에 남깁니다.
- 맞춤 토큰 계정의 uid는 `kakao:<회원번호>`, `naver:<id>`, `line:<sub>` 형식입니다. Firebase가 만드는 uid와 겹치지 않습니다.
  어떤 수단으로 로그인했는지는 맞춤 토큰의 클레임 `sp`(예: `kakao`)로 알 수 있습니다.
- 웹 미리보기(출시 대상 아님)는 로그인 버튼 대신 "로그인은 앱에서 할 수 있어요"를 보여 줍니다.

### 계정 하나 = 로그인 수단 하나

- 이메일이 같아도 다른 수단의 계정을 자동으로 합치지 않습니다(남의 계정을 가로채는 사고를 막기 위해).
- iOS에서 Google과 Apple을 같은 이메일로 쓰면 Firebase가 `account-exists-with-different-credential`을 돌려줍니다.
  "이미 Google로 로그인한 계정이에요. Google로 로그인해 주세요"처럼 처음 쓴 수단을 안내합니다.
- 계정 연결(한 계정에 여러 수단 붙이기)은 출시 뒤 검토합니다.

### 모으는 정보 줄이기

- 카카오·네이버·LINE은 **회원 식별자만** 받습니다. 이름·이메일·프로필 사진 동의 항목을 요청하지 않습니다.
  카카오는 회원번호가 기본 제공 정보라 동의 항목 없이도 받을 수 있습니다(콘솔에서 동의 항목 없이 확인할 것).
- 맞춤 토큰에는 이름·이메일을 넣지 않습니다. Google·Apple 계정은 Firebase가 이메일을 기본으로 저장합니다.
  개인정보처리방침에 적습니다.
- 설정의 계정 카드는 "카카오 계정으로 로그인됨"처럼 수단만 보여 줍니다(이름·이메일 표시 없음).
- 위치 원칙 그대로: 서버 함수와 Firebase 어디에도 좌표를 보내지 않습니다. `test/location_privacy_test.dart`가 `functions/`도 검사하게 넓힙니다.
- Crashlytics에 uid를 붙이지 않습니다(`setUserIdentifier` 쓰지 않음).

## 4. 흐름

### 로그인

1. 버튼을 누르면 해당 수단 SDK로 로그인합니다. 사용자가 취소하면 조용히 원래 화면으로 돌아갑니다.
2. Google·Apple은 Firebase에 바로 로그인합니다. 카카오·네이버·LINE은 받은 토큰을 `exchangeSocialToken`에 보내 맞춤 토큰을 받아 로그인합니다.
3. D3: 처음 소셜 로그인 버튼을 누를 때 **SDK 로그인 전에** 한 번 "만 14세 이상" 확인을 받습니다(12-14 변경: 로그인 뒤가 아니라 전에 물어 만 14세 미만의 계정이 아예 만들어지지 않게). 거절하면 로그인하지 않고 게스트로 둘러볼 수 있습니다. 확인 여부는 기기 설정에만 저장(백업 제외).
4. 3단계부터: 로그인 직후 RevenueCat `logIn(uid)`.

### 로그아웃

Firebase 로그아웃 + 해당 SDK 로그아웃(구글 `signOut`, 카카오 `logout`, 네이버 `logOut`, LINE `logout`).
기록은 기기에 남습니다.

### 계정 삭제(양쪽 스토어 필수)

1. 지금의 확인 창을 띄웁니다(삭제되는 것·남는 것·구독은 스토어에서 따로 해지).
2. **다시 로그인**: 같은 수단으로 한 번 더 로그인합니다. Firebase는 최근 로그인을 요구하고, Apple은 이때 받는 인증 코드로 토큰을 취소합니다.
3. 수단별 연결 끊기
   - Apple(iOS): `FirebaseAuth.revokeTokenWithAuthorizationCode(code)`
   - Google: `GoogleSignIn.disconnect()` (실패해도 진행)
   - 카카오: 서버가 Admin 키로 `POST /v1/user/unlink`(target_id = 회원번호)
   - 네이버: 서버가 토큰 삭제(`grant_type=delete`) — V1 확인 뒤
   - LINE: 앱이 SDK `logout`(액세스 토큰 취소)
4. `deleteMyAccount` 호출: 서버가 로그인 시각이 5분 이내인지 확인하고 → 카카오 연결 끊기 → (3단계) RevenueCat 고객 삭제 → Auth 계정 삭제.
   T1 단계(Google만 있을 때)는 앱에서 `currentUser.delete()`로 지우고, T3에서 모든 수단을 이 서버 함수로 통일합니다.
5. 성공하면 앱을 로그아웃 상태로 두고 "계정을 삭제했어요". 실패하면 계정을 그대로 두고 다시 시도하게 합니다.
6. 기기의 일기는 지우지 않습니다(지금 안내 문구와 같음).

Google Play가 요구하는 **웹 탈퇴 요청 주소**는 Hosting의 안내 페이지로 만듭니다: 앱에서 지우는 방법과 운영자 이메일 요청 방법.
운영자 이메일은 사용자가 정합니다(개인정보처리방침의 빈칸과 같은 값).

## 5. 서버 함수(Cloud Functions 2세대, Node 22, TypeScript)

| 함수 | 입력 | 하는 일 |
| --- | --- | --- |
| `exchangeSocialToken` | `{provider: 'kakao'\|'naver'\|'line', token, nonce?}` | 수단별 검증 → uid 결정 → `createCustomToken(uid, {sp})` 반환 |
| `deleteMyAccount` | `{naverToken?}` | 로그인 필수, `auth_time` 5분 이내 → 연결 끊기 → `deleteUser(uid)` |

수단별 검증(공식 문서 기준, 12-13 확인):
- **카카오**: `GET kapi.kakao.com/v1/user/access_token_info` → 응답의 `app_id`가 우리 앱 ID와 같아야 함. `id` = 회원번호.
- **LINE**: `POST api.line.me/oauth2/v2.1/verify`(`id_token`, `client_id` = 우리 채널 ID, `nonce`) → `sub`.
  ID 토큰을 직접 해독하지 말고 이 API를 씁니다(LINE 문서가 위조 가능성을 경고).
- **네이버**: 7장 V1을 확인하기 전에는 구현하지 않습니다.

보안 규칙:
- 입력은 형식·길이를 검사하고 허용한 수단만 받습니다. 토큰·uid를 로그에 남기지 않습니다. 오류는 일반 코드로만 돌려줍니다.
- 카카오 Admin 키, 네이버 Client Secret, LINE 채널 액세스 토큰은 `defineSecret`(Secret Manager)에만 둡니다.
  사용자가 직접 `firebase functions:secrets:set`으로 입력합니다(채팅·Git 금지).
- **App Check**: 처음에는 기록만 하고 막지 않습니다. 테스트 APK는 Play 스토어 설치가 아니라 Play Integrity를 통과하지 못합니다.
  Play 내부 테스트를 시작할 때 사용자 기기 디버그 토큰을 등록하고, 공개 출시 전에 강제로 바꿉니다(출시 점검 목록에 넣음).
- 지역은 `asia-northeast3`(서울). 최소 인스턴스 0(대기 비용 없음).
- **출시 전 보강(T3 검수 12-14)**: LINE nonce는 지금 앱(SDK)이 만들어 서버가 "방금 발급된 토큰"인지 확인하지 못하고, 카카오 접근 토큰도 최대 12시간 유효합니다.
  공개 출시 전에 서버가 일회용 nonce를 발급·소모하는 방식(LINE 로그인 `nonce` 지정, 카카오는 탈퇴 재확인 때 토큰 발급 시각 확인 또는 동등한 방법)으로 바꿉니다.
  App Check 강제 전환과 함께 출시 점검 목록에 넣음. 지금은 계정에 걸린 것이 PRO 권한뿐이고 탈취에는 앱 통신 가로채기가 필요해 위험이 낮음.
- T3부터 Google을 포함한 모든 계정 삭제가 `deleteMyAccount`를 거치므로, **서버 함수 배포 전에 만든 APK에서는 계정 삭제가 되지 않습니다.** 새 테스트 APK는 배포 뒤에 배포합니다.

## 6. 비용(출시 초기)

| 항목 | 예상 |
| --- | --- |
| Firebase Blaze 전환 | 카드 등록 필요. **예산 알림**(예: 월 1만 원)을 꼭 설정 |
| Authentication | 월 활성 5만 명까지 무료(Google 공식 요금표) |
| Cloud Functions | 로그인·탈퇴 때만 호출. 무료 구간 안으로 예상(12-08 문서 기준, 출시 전 재확인) |
| Secret Manager | 비밀값 3~4개, 월 수십 원 수준 |
| Hosting | 정적 페이지 몇 장, 무료 구간 안 |
| 합계 | **0원에 가까움** |

## 7. 구현 전에 확인할 것

| 번호 | 확인할 것 | 결과에 따라 |
| --- | --- | --- |
| V1 | 네이버 접근 토큰이 **우리 앱(client_id)에 발급된 것인지** 서버에서 확인하는 방법, `/v1/nid/me`의 `id`가 앱마다 다른 값인지 | 둘 중 하나라도 되면 구현. 둘 다 안 되면 서버에서 인증 코드를 교환하는 방식으로 바꾸거나 네이버를 첫 출시에서 뺌. Opus에게 결과 보고 |
| V2 | LINE 로그인 채널에서 `deauthorize`용 채널 액세스 토큰을 받을 수 있는지 | 안 되면 탈퇴 때 SDK `logout`만 함 |

**V1·V2 결과(12-13, T2 Astra 조사 + Opus 검수)** — T3 지시서에 반영

- **V1 네이버**: `/v1/nid/verify` 응답에 `client_id`가 없어 접근 토큰만으로는 우리 앱에서 발급됐는지 확인할 수 없음.
  `/v1/nid/me`의 `response.id`는 앱마다 다른 값(다른 앱 토큰으로는 우리 사용자 uid를 만들 수 없음).
  토큰 삭제는 현행 명세 `POST /oauth2.0/revoke`(`client_id`, `client_secret`, `token`).
  → **T3에서는 네이버 OIDC의 서명된 ID 토큰을 서버가 검증(`aud` = 우리 client_id)하는 방식으로 설계**하고, 안 되면 회원 식별자 방식으로 대체.
- **V2 LINE**: LINE 로그인 채널에서도 채널 액세스 토큰(v2.1 또는 Stateless)을 받아 `POST /user/v1/deauthorize`를 쓸 수 있고,
  LINE 개발 지침이 탈퇴 시 권한 해제를 요구함. → **T3에서 탈퇴 때 앱이 사용자 액세스 토큰을 `deleteMyAccount`에 넘기고 서버가 권한 해제**.
  채널 액세스 토큰 발급용 비밀값은 `defineSecret`에만 둠.
- **서버 삭제 순서**: 제공자 연결 끊기 → Firebase 사용자 삭제(T2 그대로). 계정을 먼저 지우면 연결 끊기 실패 시 다시 시도할 길이 없기 때문.
  앱에서 직접 지우는 Google은 반대로 삭제 → 연결 끊기(T1, 실패해도 무시).
| V3 | `google_sign_in` 최신 버전의 Android 설정(Credential Manager, `serverClientId`) | 지시서대로 |
| V4 | 새 패키지의 네이티브 라이브러리가 16KB 페이지를 지원하는지 | `build_release.ps1`의 `zipalign -P 16` 검사 통과 |
| V5 | 카카오 키 해시 등록(테스트 서명, 업로드 키, Play 앱 서명 키) | 사용자 콘솔 작업 |

## 8. 작업 나누기

| 작업 | 담당·강도 | 브랜치 | 선행 |
| --- | --- | --- | --- |
| U1 콘솔 설정·패키지 승인(아래) | 사용자 | — | — |
| **T1** 앱 로그인 기반 + Google, 가짜 로그인 제거 | Astra **xhigh** | `feature/auth-core` | U1의 Google 부분 |
| **T2** 서버 함수(카카오·LINE, 계정 삭제) + 테스트 | Astra **xhigh** | `feature/auth-functions`(별도 워크트리) | U1의 Blaze·비밀값. T1과 동시 진행 가능(폴더가 다름) |
| T3 카카오·LINE 앱 연결, 모든 수단 서버 탈퇴(카카오·LINE은 제공자 토큰 재확인), LINE 권한 해제 — 지시서 `2026-12-14-auth-T3-social.md` | Astra xhigh | `feature/auth-social` | T1·T2 합친 뒤 |
| T3b 네이버(회원 식별자 방식, 탈퇴 때 토큰 폐기) — 지시서 `2026-12-14-auth-T3b-naver.md` | Astra xhigh | `feature/auth-naver` | ✅ 12-14 개발자 앱 등록·패키지 승인(`flutter_naver_login` 2.2.0 고정) |
| App Check 켜기(`firebase_app_check`, 기록만) | Astra high | — | Play 내부 테스트 시작 때 |
| T4 로그인·설정 화면 다듬기, 14세 확인, 문구 3개 언어 | Neon high | `feature/auth-ui` | T1 합친 뒤 |
| T5 Hosting 페이지(개인정보처리방침·이용약관·탈퇴 안내 3개 언어) | Neon high | `feature/hosting-pages` | 운영자 정보(사용자) |
| 검수 | Opus | — | 각 작업 뒤 |

T3·T4·T5 지시서는 T1이 합쳐진 뒤 실제 코드 기준으로 씁니다.

### U1. 사용자가 할 일

1. ✅ 12-13: Firebase 콘솔 → Authentication → **Google** 사용 설정
2. ✅ 12-13: 테스트 서명 지문 등록, Google 켠 뒤 `google-services.json`을 다시 받아 `D:\Fragrance Diary\android\app\`에 둠(OAuth 클라이언트 확인). Play 등록 뒤 Play Console **앱 서명 인증서** 지문 추가(업로드 키 지문은 필요 없음)
3. 요금제 **Blaze** 전환 + 예산 알림 설정(T2 배포 전까지)
4. 카카오 개발자: ✅ 12-13 앱 만들기(앱 ID `1692661`, 사업자 등록 없이 생성, 비즈 앱 불필요), 카카오 로그인 ON, Android `com.aromemo.app` + 테스트 서명 키 해시 `rKbetDv0lq138GnqODrLwFxUnNs=` 등록, 네이티브 앱 키(공개 값) `738a0dbccf19985a2752fd9868964992`. 남은 것: 업로드·Play 앱 서명 키 해시(Play 등록 뒤). 원래 항목: 카카오 로그인 켜기, 동의 항목은 아무것도 켜지 않기, Android 패키지·키 해시 등록 → 네이티브 앱 키(앱에 들어가는 공개 값)와 앱 ID를 알려 주기. Admin 키는 T2 배포 때 직접 비밀값으로 입력
5. LINE 개발자: ✅ 12-14 Provider·LINE Login 채널(Japan, Mobile app) 생성, 채널 ID(공개 값) `2013162548`. 상태 Developing(출시 전 Published로 전환). 원래 항목: Provider·LINE Login 채널, 패키지 등록 → 채널 ID 알려 주기(공개 값)
6. 네이버 개발자: ✅ 12-14 애플리케이션 `Aromemo` 등록(네이버 로그인, Android `com.aromemo.app`), Client ID(공개 값) `Y7SdyT0Bv06LOIp3qCAq`. 상태 개발 중(출시 전 검수 요청). Client Secret은 배포 때 직접 비밀값으로 입력, 앱 빌드용은 `android\local.properties`
7. 패키지 승인: `firebase_auth`, `google_sign_in`, `cloud_functions`, `firebase_app_check`(T1·T3),
   `kakao_flutter_sdk_user`, `flutter_line_sdk`(T3), 서버 쪽 npm `firebase-functions`, `firebase-admin`, 개발용 `typescript`·테스트 도구(T2)

## 9. Apple 로그인 켜기 (27-01-01 코드 준비, 아직 꺼 둠)

Apple 개발자 가입이 승인되기 전이라 **스위치를 끈 채** 넣었습니다.
꺼져 있는 동안은 지금 앱과 똑같이 움직입니다(로그인 화면에 Apple 단추가 나오지 않음).

### 만든 것

- **로그인**: iPhone에서만. 이름과 이메일을 묻지 않습니다(범위를 비워 둠).
- **탈퇴**: 같은 Apple 계정으로 다시 로그인 → Apple 토큰 취소 → `deleteMyAccount` → 로그아웃.
  토큰 취소는 로그인한 상태에서만 되므로 계정을 지우기 **전에** 합니다. 취소에 실패하면 계정을 그대로 두고 다시 시도하게 합니다.
- **서버 함수 `appleAccountChanged`**: Apple이 계정 변경을 알려 주는 주소입니다. 서명과 앱 ID를 확인한 뒤,
  Apple 계정이 없어졌으면 결제 고객과 로그인 기록을 지우고, 앱 연결만 끊었으면 로그아웃만 시킵니다. 식별자는 기록하지 않습니다.
  **아직 배포하지 않았습니다.** 다른 함수를 먼저 배포할 때 함께 올라가지 않게 함수 이름을 지정합니다(`firebase deploy --only functions:<이름>`).
- **스위치**: `lib/core/auth/firebase_auth_backend.dart`의 `appleSignInReady`. 권한 파일과 따로 켜지면 테스트와 출시 빌드 검사가 막습니다.

### 서버 알림 주소가 필요한 이유

| 사실 | 근거 |
| --- | --- |
| iPhone에서 로그인만 하면 Firebase의 Services ID·키 칸은 비워도 됨 | 공식([Firebase Unity 안내](https://firebase.google.com/docs/auth/unity/apple)) |
| 탈퇴 때 토큰을 취소하려면 **Services ID와 팀 ID·키 ID·비공개 키를 채워야** 함 | 공식([Firebase iOS 안내](https://firebase.google.com/docs/auth/ios/apple)) |
| Apple은 탈퇴할 때 토큰을 취소하라고 함 | 공식([Apple](https://developer.apple.com/support/offering-account-deletion-in-your-app/)) |
| 2026-01-01부터 한국 개발자는 Services ID를 등록하거나 고칠 때 **서버 알림 주소를 내야** 함 | 공식([Apple 소식](https://developer.apple.com/news/?id=j9zukcr6)) |
| 주소를 적는 곳은 App ID의 Sign in with Apple 설정 안 | 다른 개발자 기록([예](https://github.com/ditto-develop/ditto-server/issues/280)), 콘솔에서 확인 필요 |

### 켜는 날 순서

1. Apple 개발자 사이트에서 앱 ID `com.aromemo.app`에 Sign in with Apple(과 나이대 권한)을 켭니다.
2. `appleAccountChanged`를 배포하고(**따로 승인**), 나온 주소를 앱 ID의 서버 알림 주소에 적습니다.
3. Services ID와 Sign in with Apple 키(`.p8`)를 만듭니다. 키는 **한 번만 내려받을 수 있으니** `%USERPROFILE%\.aromemo-signing`에 두고 채팅·Git에 올리지 않습니다.
4. Firebase 콘솔 → Authentication → Apple에 사용자가 직접 네 값을 넣습니다.
5. 같은 커밋에서 `appleSignInReady = true`로 바꾸고 `ios/Runner/Runner.entitlements`에 `com.apple.developer.applesignin`을 넣습니다.
   무료 Apple 계정으로 만드는 시험 빌드는 이 권한이 있으면 서명이 안 되므로 그 폴더에서는 뺍니다.
6. 실제 iPhone에서 로그인 → 로그아웃 → 다시 로그인 → 탈퇴를 하고, 휴대폰 설정의 "Apple로 로그인" 목록에서 Aromemo가 사라졌는지 봅니다.
7. 약관 제2조와 개인정보처리방침의 로그인 수단에 Apple을 더합니다(1월 법률 페이지 배포와 함께).

### 아직 모르는 것

- 실제 iPhone과 Apple 서버로는 한 번도 시험하지 못했습니다(가짜 SDK로만 확인).
- 단추의 사과 모양은 앱 글꼴(Material)의 그림입니다. Apple은 자기 디자인 자료의 로고를 쓰라고 하므로, 가입 뒤 그 자료로 바꿀지 봅니다.
