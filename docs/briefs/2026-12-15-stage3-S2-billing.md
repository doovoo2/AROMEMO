# S2 지시서 — 결제 기반(RevenueCat): PRO 상태, 구매·복원·관리, 결제 ID 서버, 가짜 구매 제거

- **담당**: ChatGPT 6.3 Astra, effort **xhigh** (T3 Code: Codex `gpt-6.3-astra`, `reasoningEffort: xhigh`). 돈·계정 삭제·비밀값이 걸린 작업
- **브랜치**: `feature/billing` (main에서 시작). 끝나면 Opus 검수 뒤 fast-forward로 합침. S1이 먼저 합쳐지면 main 위로 rebase(`pubspec.lock` 충돌은 `flutter pub get`으로 다시 만들어 해결)
- **같이 진행되는 작업**: S1 날씨(`feature/weather-openweather`, Neon). **`lib/data/weather_*`, `lib/features/home/home_screen.dart`의 날씨 카드, `record_weather_row.dart`, `weather_location_sheet.dart`, `test/location_privacy_test.dart`는 건드리지 않습니다.**
  `pubspec.yaml`·`pubspec.lock`·`lib/core/i18n_ja.dart`는 필요한 줄만 추가(다른 줄의 순서·형식을 바꾸지 않음)
- **먼저 읽을 것**: `AGENTS.md`, `docs/briefs/2026-12-15-stage3-monetization-design.md`(2장 RevenueCat 행, **4장 전체**, 9장 V4·V5·V9), `docs/briefs/2026-12-13-login-design.md`(탈퇴 순서 원칙), 이 문서
- **지금 코드 기준**: PRO `lib/data/pro_membership.dart`(`ProPlan`·`ProState`), `lib/state/providers.dart`(`ProMembershipController`·`proProvider`·`isProProvider`·`AuthController`),
  페이월 `lib/widgets/paywall_sheet.dart`, 설정 `lib/features/settings/settings_sheet.dart`(PRO 카드, 탈퇴 확인 창), 서버 `functions/src/index.ts`(`deleteBillingCustomer` 빈 자리)·`social.ts`(`providerRequest` 규칙),
  빌드 `tool/build_release.ps1`, `lib/main.dart`(예시 다이어리 시딩), 가짜 구매를 쓰는 테스트(`pro_monetization_test`·`auth_security_ja_test`·`layering_combo_test`·`promo_art_test`·`protected_key_test`·`spray_layering_test`)
- **패키지 승인(12-15)**: `purchases_flutter` **12.2.0으로 고정**(`^` 없이). 다른 패키지(특히 `purchases_ui_flutter`)는 추가하지 않음
- **배포·비밀값 입력·콘솔 변경을 하지 않습니다.** RevenueCat·Play 설정과 비밀값은 검수 뒤 사용자가 합니다

## 공개 값과 비밀값

| 값 | 내용 | 둘 곳 |
| --- | --- | --- |
| RevenueCat Test Store 공개 키(`test_…`) | 앱에 들어가는 공개 값. **디버그 빌드에서만** | `android\local.properties`의 `revenuecat.testStoreKey`(Git 제외) → `-BillingTest` 빌드가 `--dart-define=AROMEMO_RC_KEY=…`로 넣음 |
| RevenueCat Play 공개 키(`goog_…`) | 앱에 들어가는 공개 값. 스토어 빌드 | `android\local.properties`의 `revenuecat.playKey` → `-Store` 빌드가 `--dart-define` |
| RevenueCat v1 비밀 키(`sk_…`) | **비밀**. 고객 삭제용 | 서버 `defineSecret("REVENUECAT_SECRET_KEY")`, `deleteMyAccount`에만 |
| `BILLING_ID_KEY` | **비밀**. 무작위 32바이트를 소문자 16진수 64자로 | 서버 `defineSecret("BILLING_ID_KEY")`, `getBillingId`·`deleteMyAccount`에 |

비밀값은 코드·Git·채팅·로그·보고서·테스트 출력에 넣지 않습니다. 공개 키도 저장소에 커밋하지 않습니다(빌드 종류를 섞지 않기 위해 `local.properties`에서만).

## 핵심 설계(Opus, 12-15 — 설계 4장 요약과 구체화)

1. **결제 ID**: 서버 함수 `getBillingId`(로그인 필수) → `{billingId: "am_" + hex(HMAC-SHA256(BILLING_ID_KEY, "aromemo-billing-id:v1:" + uid)).slice(0, 32)}`
   - 앱은 `^am_[0-9a-f]{32}$`가 아니면 버림. 계정마다 기기에 캐시(`{uid, billingId}`를 `SecureStorageCodec`로 암호화해 SharedPreferences, 키 예: `billing_id_v1`). 로그아웃·탈퇴 때 지움
   - `BILLING_ID_KEY`가 `^[0-9a-f]{64}$`가 아니면 `unavailable`(키를 16진수 디코드해 HMAC 키로)
2. **RevenueCat 사용자 연결** — `AuthController`를 고치지 않고 새 결제 컨트롤러가 `authProvider`의 계정을 지켜봄
   - 시작: 인증 준비(`authReadyProvider`)를 기다린 뒤 `Purchases.configure` **한 번**. 로그인 상태이고 그 uid의 캐시된 결제 ID가 있으면 `appUserID`로 바로 설정(익명 고객을 만들지 않음). 아니면 익명으로 설정
   - 로그인 상태인데 RevenueCat 사용자 ID가 그 계정 결제 ID가 아니면: 캐시 → 없으면 `getBillingId` 호출 → `Purchases.logIn(id)`. 실패(오프라인 등)하면 지금 상태 유지, 앱으로 돌아올 때·페이월을 열 때 다시 시도
   - 로그아웃(계정 → null, 탈퇴 포함): `Purchases.logOut()`(이미 익명이면 부르지 않음, 오류 무시) + 결제 ID 캐시 삭제
   - **로그인 사용자의 구매는 계정 연결이 끝난 뒤에만**: 페이월에서 구매를 누를 때 연결이 안 됐으면 먼저 연결을 시도하고, 실패하면 구매하지 않고 네트워크 안내
   - 게스트는 익명 ID로 구매 가능. 나중에 로그인하면 `logIn`이 익명 구매를 계정으로 합침(설계 2장)
   - 고객 속성(`setAttributes`·`setEmail`·`setDisplayName`·기기 식별자 수집 등)은 **부르지 않음**. 릴리스 빌드 로그 수준은 `error`(SDK 로그에 사용자 ID가 나올 수 있음)
3. **PRO 상태**
   - 새 `ProState`: `active`, `productId`(스토어 상품 ID), `expiresAt`(평생권은 null), `willRenew`, `managementUrl`, 출처(`cache`·`store`·`none`). 요금제 종류(월간·연간·평생)는 `productId`로 판별
   - 판단: `customerInfo.entitlements.all['pro']?.isActive == true` **그리고** `customerInfo.entitlements.verification != VerificationResult.failed`(Trusted Entitlements `informational` 모드로 설정)
   - 캐시: 마지막 상태 `{active, productId, expiresAt}`를 암호화해 저장(새 키, 예: `pro_entitlement_v2`). 시작 때 캐시로 먼저 표시하되 `expiresAt`이 지났으면 무료. 스토어 결과가 오면 덮어씀
   - 갱신: `addCustomerInfoUpdateListener` + 앱으로 돌아올 때 `getCustomerInfo()`(SDK 캐시 5분)
   - **예전 가짜 상태 지우기**: 새 버전 첫 실행 때 `pro_membership_v1` 키 삭제(테스트 기기의 가짜 PRO는 무료로 돌아감 — 정상)
   - S3(광고)가 읽을 수 있게 `isProProvider`(bool)는 이름 그대로 유지하고, 상태가 아직 캐시뿐인지 확정됐는지도 provider로 노출
4. **결제 준비 안 됨**: Android가 아니거나, `AROMEMO_RC_KEY`가 비었거나, 릴리스 모드인데 키가 `test_`로 시작하면(Test Store 키는 릴리스에서 SDK가 일부러 종료 — 설계 2장) **`configure`를 부르지 않음**.
   앱은 무료로 정상 동작, 페이월은 열리되 구매·복원 버튼 비활성 + "결제를 준비하고 있어요" 안내(3개 언어). 일반 테스트 APK가 이 상태
5. **가짜 구매 제거**: `activate()`·`resetToFree()`·페이월의 "무료로 전환" 버튼·가짜 "복원"·코드의 고정 가격(₩·$·¥ 문자열, `priceKrw`·`priceUsd`·`priceJpy`, `mfd_pro_*` 상품 ID) 삭제.
   테스트는 provider override(가짜 결제 서비스나 고정 `ProState`)로 PRO를 만듦 — `test/support/`에 도우미

## 할 일

### 0. 패키지 소스 점검(구현 전에)

`flutter pub get` 뒤 pub 캐시의 `purchases_flutter-12.2.0`(Dart API와 `android/` 쪽)을 읽고 보고합니다(B-a·B-b).
- 아래 5번의 API 이름이 실제로 있는지, 이름이 다르면 실제 이름
- 기본 로그 수준에서 사용자 ID·영수증이 로그로 나가는지, `setLogLevel`로 줄일 수 있는지
- Android 요구 사항(minSdk·compileSdk·Kotlin·Java, `FlutterActivity` 그대로 되는지)과 지금 설정(Flutter 3.50.1, `minSdk = flutter.minSdkVersion`, Kotlin 2.4.20, `MainActivity` singleTop)이 맞는지.
  minSdk가 모자라면 `android/app/build.gradle.kts`에서 필요한 값으로 명시하고 보고
- 문제가 있으면 **구현하지 말고 멈춘 뒤 보고**(패키지를 고치거나 포크하지 않음)

### 1. 서버(`functions/src/`, 새 파일 예: `billing.ts`)

- `BILLING_ID_KEY`, `REVENUECAT_SECRET_KEY` — `defineSecret`
- `billingIdFor(uid, keyHex)`: 위 설계 1. 순수 함수로 두고 테스트
- **`getBillingId`** (callable, 지금 `options`·`safeBody` 그대로, `secrets: [BILLING_ID_KEY]`):
  `auth?.uid` 없으면 `unauthenticated`. 입력은 `null` 또는 빈 객체만(그 밖 `invalid-argument`). 결과 `{billingId}`. uid·결제 ID를 로그에 남기지 않음
- **`deleteBillingCustomer(uid)`**: 같은 HMAC로 결제 ID → `DELETE https://api.revenuecat.com/v1/subscribers/{encodeURIComponent(id)}`, `Authorization: Bearer <REVENUECAT_SECRET_KEY>`
  - `social.ts`의 `providerRequest` 규칙을 따름: 5초 제한, 리디렉션 금지, 실패 응답 본문 읽지 않음, 키·ID 로그 금지
  - **200·404 = 성공**(404는 결제 고객이 없었거나 이미 지움). 그 밖·시간 초과·키 형식 오류 = `unavailable`(계정 유지)
- `deleteMyAccount`: `secrets`에 두 비밀값 추가. 순서는 그대로 **제공자 연결 끊기 → `deleteBillingCustomer` → Firebase 사용자 삭제**
- 서버에 좌표 키가 없어야 함(`test/location_privacy_test.dart`가 `functions/src` 전체를 검사)

### 2. 앱 결제 계층(`lib/core/billing/` 새 폴더 권장)

- `BillingService` 인터페이스(configure·logIn·logOut·현재 사용자 ID·customerInfo 받기·변경 스트림·offerings·구매·복원)와 `purchases_flutter` 구현, 테스트용 가짜
- 결제 ID 공급자: `cloud_functions`로 `getBillingId`(지역 `asia-northeast3` — `firebase_auth_backend.dart`와 같은 값) 호출. 인증 백엔드 코드는 바꾸지 않음
- 결제 컨트롤러(Riverpod): 위 설계 2·3을 구현. 상태 = PRO 상태 + 연결 상태 + 상품 목록(있을 때)
- 오류 처리(`PurchasesErrorHelper.getErrorCode` 등 실제 API 이름은 0번 결과로):
  - 사용자 취소 → 조용히
  - 결제 보류(pending) → "결제가 끝나면 PRO가 켜져요" 안내
  - 이미 가진 상품 → 복원 안내
  - 네트워크 → 네트워크 안내
  - 스토어 문제·그 밖 → 일반 안내
  - **오류 원문·코드 문자열·사용자 ID를 화면·로그·Crashlytics에 넣지 않음**
- 구매 성공 판단은 반드시 결과 `CustomerInfo`의 권한으로(버튼 결과만으로 PRO를 켜지 않음)

### 3. 페이월(`paywall_sheet.dart`) — 기능만, 디자인 다듬기는 S4(Neon)

- Offering `default`의 `$rc_monthly`·`$rc_annual`·`$rc_lifetime` 패키지를 지금 세 칸에 연결. 패키지가 없는 칸은 비활성
- 가격은 **스토어 가격 문자열**(`priceString` 등)만. 연간의 "월 환산·할인율"은 같은 통화일 때 숫자로 계산할 수 있으면 표시, 아니면 생략
- **무료 체험 문구는 체험 옵션이 실제로 있을 때만**(Play는 자격 없는 사용자에게 체험 옵션을 주지 않음 — 설계 2장). 버튼 문구도 같음
- 구매 중에는 버튼을 막고 진행 표시, 시트를 닫아도 결과는 컨트롤러가 반영
- "구매 복원" → `restorePurchases` → PRO면 성공 안내, 아니면 "복원할 구매가 없어요"
- 아래 안내 문구에 **이용약관·개인정보처리방침 링크**(`LegalLinks`) 추가. 자동 갱신 안내 문구는 지금 것 유지(법적 문구 확정은 S5 전에 Opus가 V1·V2 검토)
- 지금 화면 구조·글래스 스타일은 유지, 7개 크기 × 3개 언어 넘침 없음

### 4. 설정·탈퇴 화면(`settings_sheet.dart`)

- PRO 카드: 요금제(월간·연간·평생), 구독이면 다음 갱신일 또는 만료일, **"구독 관리"** 버튼 → `managementUrl` 또는 `https://play.google.com/store/account/subscriptions?package=com.aromemo.app` (`openExternal`). 평생권은 관리 버튼 없음
- 탈퇴 확인 창: "구독은 스토어에서 따로 해지" 문구 유지. **활성 구독(평생권 제외)이 있으면** 같은 창에 "구독 관리" 버튼(설계 4-5)
- 탈퇴 성공 뒤 결제 컨트롤러가 계정 null을 받아 `logOut` + 캐시 삭제(위 설계 2) — 인증 백엔드에 결제 코드를 넣지 않음

### 5. 빌드(`tool/build_release.ps1`, `lib/main.dart`)

- 새 옵션 **`-BillingTest`**: `flutter build apk --debug --target-platform android-arm64`
  + `--dart-define=AROMEMO_RC_KEY=<revenuecat.testStoreKey>` + `--dart-define=AROMEMO_BILLING_TEST=true`. 같은 테스트 서명(지금 테스트 APK는 debug 서명 설정을 씀 — 같은 인증서인지 B-f로 확인)
  - 키가 비었거나 `test_`로 시작하지 않으면 멈춤(값은 출력하지 않음). `-Store`와 함께 쓰면 멈춤
  - 파일 이름에 `billingtest`를 넣어 일반 테스트 APK와 구분. Crashlytics 심벌 업로드 단계는 건너뜀(난독화 없음)
- `-Store`: `revenuecat.playKey`가 비었거나 `goog_`로 시작하지 않으면 멈춤. `--dart-define=AROMEMO_RC_KEY=…`
- 일반 테스트 APK: **RevenueCat 키를 넣지 않음**(결제 준비 안 됨 상태)
- Dart 쪽에서도 한 번 더: 릴리스 모드 + `test_` 키 → `configure`하지 않음(설계 4)
- **`main.dart`: `AROMEMO_BILLING_TEST`가 true면 예시 다이어리 시딩을 하지 않음.** 결제 시험 APK는 사용자의 테스트 기록 위에 덮어 설치되므로 예시 기록이 섞이면 안 됨
- 키 값은 빌드 로그·`Write-Host`에 나오지 않게(`--dart-define` 인자를 그대로 출력하지 않음)

## 확인할 것(보고서에 공식 문서 주소·패키지 소스 위치와 함께)

- **B-a (V4)** `purchases_flutter` 12.2.0 실제 Dart 이름: `PurchasesConfiguration`(appUserID, entitlement verification 모드), `logIn`·`logOut`·`appUserID`·`isAnonymous`, `getOfferings`, 구매 함수(`purchase(PurchaseParams…)` 또는 `purchasePackage`), `restorePurchases`, `getCustomerInfo`, 리스너 추가·제거, 오류 코드(취소·보류·이미 소유·네트워크), `StoreProduct.priceString`, 체험 옵션(`defaultOption`·`freePhase` 등), `CustomerInfo.managementURL`, `EntitlementInfos.verification`
- **B-b** Android 요구 사항과 지금 설정, R8 규칙 포함 여부, 새 네이티브 라이브러리 16KB 정렬(`zipalign -c -P 16 4`)
- **B-c (V5)** RevenueCat REST v1 `DELETE /v1/subscribers/{id}`가 v1 비밀 키로 지금도 되는지, 응답 코드, 요청 한도. v2 키만 발급되는 경우의 대안(멈추고 보고)
- **B-d** 익명 상태에서 `logOut` 호출 결과, 서버에서 고객을 지운 뒤 앱의 `logOut`·다음 `configure` 동작
- **B-e** Test Store가 "디버그 빌드"를 무엇으로 판단하는지(디버그 가능 플래그 등) → `-BillingTest`가 디버그 빌드여야 하는 근거
- **B-f (V9)** `-BillingTest` APK를 지금 테스트 APK 위에 덮어 설치할 수 있는지(인증서 SHA-256 비교 — 기존 `036715c2…605d`), 데이터 유지, 다시 일반 테스트 APK로 덮어 설치 가능한지(같은 버전 코드)

## 완료 기준(테스트)

1. 서버 테스트(외부 API·Admin SDK 가짜, 기존 `functions/test/` 방식):
   - `billingIdFor`: 같은 uid·키 → 같은 ID, 다른 uid → 다른 ID, 형식 `^am_[0-9a-f]{32}$`, 알려진 입력의 고정 기대값 1개, 키 형식 오류 → `unavailable`
   - `getBillingId`: 로그인 없음 → `unauthenticated` / 입력에 키 있음 → `invalid-argument` / 정상 → 결과
   - 탈퇴: 고객 삭제 200·404 → Firebase 삭제까지 / 500·시간 초과 → `unavailable`이고 Firebase 사용자 유지 / 순서(제공자 → 결제 → Firebase)
   - 요청 주소·`Authorization` 헤더 모양 확인. 로그에 비밀 키·uid·결제 ID 없음
   - 기존 123개 테스트 전부 통과(수 보고). `npm run build`, `npm test`
2. 앱 테스트(가짜 결제 서비스·가짜 결제 ID 공급자):
   - 시작: 로그인 + 캐시 ID → 그 ID로 configure(익명 생성 없음) / 게스트 → 익명 / 키 없음·웹·릴리스+`test_` 키 → configure 안 함, 무료, 페이월 버튼 비활성
   - 로그인 전환: 게스트 → 로그인 = `getBillingId` 1회 + `logIn` / 로그아웃 = `logOut` + 캐시 삭제 / A → 로그아웃 → B = B의 ID로 `logIn`
   - 결제 ID 형식 위반 응답 → 버림, `logIn` 안 함
   - PRO 판단: 권한 활성 + 검증 실패 → 무료 / 권한 활성 + 검증 통과·미검증 → PRO / 만료 → 무료 / 캐시만 있고 만료일 지남 → 무료 / 평생권(만료 없음) → PRO
   - 예전 `pro_membership_v1` 키가 첫 실행 때 지워지고 PRO가 켜지지 않음
   - 구매: 취소 → 조용히, 보류·네트워크·이미 소유 → 각각 안내, 성공이어도 권한이 없으면 PRO 아님. 로그인 사용자의 연결 실패 → 구매 함수 호출 0회
   - 체험 옵션 있음/없음에 따라 체험 문구 표시/숨김, 가격은 가짜 스토어 문자열 그대로
   - 설정: 구독이면 관리 버튼과 올바른 주소, 평생권이면 없음. 탈퇴 창의 관리 버튼은 활성 구독일 때만
   - 오류 원문이 화면에 나오지 않음
3. 저장소 검사 테스트: `lib/`에 `activate(`·`resetToFree`·`mfd_pro_`·고정 가격 문자열(`₩4,900`·`$3.99`·`¥490` 등)이 없음. `lib/`·`tool/`·`android/`(빌드 산출물 제외)에 실제 키 모양 값(정규식 `\b(test|goog|sk)_[A-Za-z0-9]{16,}`)이 없음 — 접두사 검사용 `'test_'`·`'goog_'` 같은 짧은 문자열은 허용
4. `flutter analyze`: `lib/`·`tool/` 0건(테스트 파일 기존 경고 24건을 늘리지 않음). `flutter test` 전부 통과(통과·건너뜀 수 보고). 7개 크기 × 3개 언어 넘침 없음
5. 테스트 APK(키 없음) 빌드 성공 + `zipalign` + 인증서 같음. `-BillingTest`는 가짜 키(`test_` + 임의 문자)로 **빌드만** 확인하고 그 값을 지움(실제 키로 시험 구매는 사용자 키를 받은 뒤 Opus가 안내)

## 하지 않을 것

배포·비밀값 입력·RevenueCat·Play 콘솔 설정, 광고(S3), 페이월 디자인 개편(S4), 약관 페이지(S5), iOS(4단계), App Check, 인증 백엔드(`firebase_auth_backend.dart`) 변경, main 병합, APK 업로드, 패키지 수정·포크, `purchases_ui_flutter` 등 다른 패키지 추가

## 보고

`AGENTS.md` 3장 4번 형식. 추가로:
- B-a~B-f 결과와 공식 문서 주소
- 바꾼 Android 설정(minSdk 등)과 패키지 버전(`pubspec.lock`)
- 사용자가 할 일 순서(검수 뒤 Opus가 다시 안내):
  RevenueCat 프로젝트·권한 `pro`·Test Store 상품 3개·Offering `default`,
  `android\local.properties`에 `revenuecat.testStoreKey=`,
  `BILLING_ID_KEY` 만들기(Opus가 화면에 출력하지 않는 명령을 줌),
  `firebase.cmd functions:secrets:set REVENUECAT_SECRET_KEY`, 함수 배포
- 설계와 다르게 한 부분과 이유
