# 3단계 설계 — 날씨 전환, 결제(RevenueCat), 광고(AdMob·동의 창)

- **작성**: Opus 5.5 (xhigh), 2026-12-15
- **범위**: `docs/DEV_PLAN_2026-12-11.md` 3단계. 날씨 API 전환(수익 기능보다 먼저) → 구독 3종·복원·만료 반영·가짜 구매 제거 → AdMob 배너 + 동의 창(UMP), PRO는 광고를 불러오지 않음
- **지키는 결정(바꾸지 않음)**: 무료 한도(컬렉션 5종·통계 1주일·레이어링 잠금), PRO 가격(월 ₩4,900/\$3.99, 연 ₩39,000/\$29.99, 평생 ₩79,000/\$59.99),
  PRO는 광고 없음, 위치 좌표는 기기에서 날씨 API로만, 일기는 기기에만, 날씨 키는 Remote Config(12-13)
- **이 문서 다음**: 사용자 결정·가입(7장) → 작업별 지시서(8장 순서대로, 지시서는 실제 코드 기준으로 그때 씀)

## 1. 지금 상태(12-15 main `0820ef3` 기준)

| 부분 | 지금 | 문제 |
| --- | --- | --- |
| PRO 상태 | `ProMembershipController.activate()`가 기기 보안 저장소에 `{plan, activated_at}` 저장(`lib/state/providers.dart`) | **가짜 구매**. 누르면 바로 PRO. 출시 전 제거 대상(AGENTS 4장) |
| 페이월 | `lib/widgets/paywall_sheet.dart` — 가격 문구가 코드에 고정(₩·\$·¥), "구매 복원"은 기기 상태만 확인, "무료로 전환" 버튼 | 스토어 가격·체험 자격·약관 링크·구독 관리 없음 |
| 가격 정의 | `ProPlan`(`lib/data/pro_membership.dart`) 상품 ID `mfd_pro_*`, 엔화 ¥490/¥3,900/¥7,900 | 옛 이름(mfd). 엔화는 확정된 적 없음 |
| 광고 | `AdPlaceholder` 3곳(홈·카탈로그·향수 상세), 릴리스 빌드에서는 숨김 | SDK 없음 |
| 날씨 | `weather_fetcher_stub.dart` → Open-Meteo(좌표 소수 둘째 자리 반올림, 약 1km) | **Open-Meteo 무료는 비상업 전용** → 출시 전 반드시 교체. 약관 페이지에도 Open-Meteo로 적혀 있음 |
| 서버 | `deleteMyAccount`의 `deleteBillingCustomer()`는 빈 자리 | 결제 고객 삭제 연결 필요 |

## 2. 확인한 사실(공식 문서, 12-15)

| 항목 | 내용 | 출처 |
| --- | --- | --- |
| `purchases_flutter` | 12.2.0(검증된 게시자 revenuecat.com). Flutter 3.41+, Android minSdk 24, compileSdk 35+, Kotlin 2.1+. 구매를 시작하는 액티비티는 `launchMode` standard/singleTop(우리는 singleTop) | pub.dev, revenuecat.com/docs/getting-started/installation/flutter |
| RevenueCat 사용자 ID | 100자 이하, `/` 포함 금지, 빈 값·`anonymous` 등 금지. **"쉽게 추측되는 ID는 좋지 않다"**(공개 API로 구독 상태를 조회할 수 있음) → 추측 불가 ID 권장 | docs/customers/identifying-customers |
| logIn/logOut | `logIn(id)`: 익명 상태의 구매는 새 ID로 합쳐짐(그 ID에 익명 별칭이 이미 있으면 합치지 않음). `logOut()`: 새 익명 ID | 같은 문서 |
| 복원 동작 | 기본 "Transfer to new App User ID" — 같은 스토어 계정의 구매는 한 번에 한 고객만 가짐 | docs/projects/restore-behavior |
| Test Store | Play 설정 없이 바로 시험 구매. **디버그 빌드에서만**(릴리스 빌드에 Test Store 키를 넣으면 SDK가 일부러 종료. Flutter에는 우회 설정 없음) | docs/test-and-launch/sandbox/test-store |
| 고객 삭제 | `DELETE https://api.revenuecat.com/v1/subscribers/{app_user_id}`(Bearer 비밀 키). 200 또는 404(이미 없음) = 완료. **스토어 구독을 해지하지는 않음** | docs/api-v1/customers |
| 위변조 검사 | Trusted Entitlements 기본 `informational`. 결과는 `customerInfo.entitlements.verification`(`failed`면 앱이 직접 처리해야 함) | docs/customers/trusted-entitlements |
| Play 상품 형식 | 구독은 `<구독ID>:<기본요금제ID>`, 평생권은 Play 일회성 상품 + RevenueCat에서 **non-consumable 지정**(안 하면 자동 소비됨). 체험 자격 없는 사용자에게는 무료 체험 옵션이 아예 안 보임 → 체험 문구는 옵션이 있을 때만 | docs/getting-started/entitlements/android-products, subscription-offers/google-play-offers |
| `google_mobile_ads` | 9.3.0(google.dev, 검증됨). Flutter 3.38.1+. 매니페스트 `com.google.android.gms.ads.APPLICATION_ID` 필수. UMP 내장(`ConsentInformation`, `ConsentForm`) | pub.dev, developers.google.com/admob/flutter/quick-start |
| UMP 순서 | 실행할 때마다 `requestConsentInfoUpdate` → `loadAndShowConsentFormIfRequired` → `canRequestAds()`가 true일 때만 광고 요청. `getPrivacyOptionsRequirementStatus()`가 required면 **앱 안에 개인정보 옵션 버튼 필수** | developers.google.com/admob/flutter/privacy |
| 동의 필요 지역 | 영국·스위스·EEA 일부(ePrivacy) | support.google.com/admob/answer/7676680 |
| 스크롤 안 배너 | 인라인 적응형 배너 권장(`AdSize.getInlineAdaptiveBannerAdSize(width, maxHeight)`), Android 10 이상에서만 권장 | developers.google.com/admob/flutter/banner/inline-adaptive |
| 광고 SDK 수집 | IP(대략 위치 추정), 앱 상호작용, 진단 정보, 광고 ID·앱 세트 ID. 광고·분석·부정 방지 목적으로 공유 | developers.google.com/admob/android/privacy/play-data-disclosure |
| 연령 | `RequestConfiguration(ageRestrictedTreatment: …)`, `maxAdContentRating` g/pg/t/ma | developers.google.com/admob/flutter/targeting |
| app-ads.txt | 스토어 등록정보의 개발자 웹사이트 **루트**(`https://aromemo.web.app/app-ads.txt`) | support.google.com/admob/answer/9363762 |
| OpenWeather | `GET https://api.openweathermap.org/data/2.5/weather?lat&lon&appid&units=metric`. **Free에 포함**(분당 60·월 100만, 넘으면 요금 없이 429), **상업 이용 가능(ODbL)**. 출처 표기 필수: "Weather data provided by OpenWeather" + openweathermap.org 링크 + 로고. 키 앱 제한 기능 없음, 새 키 활성화 최대 2시간 | openweathermap.org/price, /current, /faq, /guide |
| OpenWeather 개인정보 | Openweather Ltd(영국 런던). "API 요청의 매개변수를 수집·저장하지 않음", IP·사용자 에이전트도 저장 안 함 | openweather.co.uk/privacy-policy |
| 날씨 코드 | 2xx 뇌우, 3xx 이슬비, 5xx 비(511 어는 비), 6xx 눈, 7xx 대기(701 박무, 741 안개 등), 800 맑음, 801~804 구름 | openweathermap.org/weather-conditions |
| `firebase_remote_config` | 7.2.0(firebase_core ^5.1 — 우리 5.2와 맞음). **"Remote Config에 기밀을 넣지 말 것"**(받은 값은 사용자가 볼 수 있음). 수집: Firebase 설치 ID | pub.dev, firebase.google.com/docs/remote-config, /support/privacy |

## 3. 날씨 전환(OpenWeather)

1. **호출**: 기기 → `api.openweathermap.org/data/2.5/weather`(lat·lon 소수 둘째 자리 반올림 유지, `units=metric`). `lang`은 보내지 않음(설명 문구를 쓰지 않고 코드로 우리 문구를 고름). 지명은 지금처럼 기기 운영체제가 바꿈(`name` 필드 안 씀)
2. **응답 → 우리 형식**: `main.temp`(°C), `main.humidity`(%), `wind.speed`(m/s → km/h ×3.6, 지금 화면 단위 유지), `weather[0].id` → `WeatherKind`
   - 2xx 뇌우=storm, 3xx·5xx 비=rain(511 포함), 6xx=snow, 701·741 등 7xx=fog(781 토네이도·771 돌풍은 storm), 800=clear, 801=partlyCloudy(구름 조금), 802=partlyCloudy, 803·804=cloudy
   - 기존 기록의 `weatherKind` 문자열은 그대로 읽혀야 함(저장 형식 변경 없음)
3. **키**: Firebase Remote Config 매개변수 `openweather_api_key`. 앱 시작 때 한 번 `fetchAndActivate`(최소 간격 1시간, 시간 제한 5초), 값이 비면 날씨는 "불러올 수 없음"(계절 기본값)으로 동작.
   - 키는 **비밀로 취급하지 않음**(Firebase 안내대로 Remote Config 값은 사용자가 볼 수 있음, APK에서도 꺼낼 수 있음). 남용돼도 무료 플랜은 요금 없이 429로 막힘 → 키를 콘솔에서 바꾸면 앱이 다음 실행 때 새 키를 씀
   - 401(키 무효·미활성)·429(한도)는 실패로 처리하고 **키·응답 본문을 로그·Crashlytics에 남기지 않음**
4. **출처 표기**: 날씨가 보이는 곳(홈 날씨 카드, 기록 화면의 날씨 줄)에 "Weather data provided by OpenWeather" + 링크 + 로고. 로고 파일은 OpenWeather 공식 자료에서만(찾지 못하면 멈추고 보고 — 4장 V7)
5. **웹 미리보기**(`weather_fetcher_web.dart`): 배포하지 않는 개발용. Remote Config 웹 설정이 없어 OpenWeather 키를 쓰지 않음 → **웹은 날씨 끔**(계절 기본값). Open-Meteo 호출은 코드에서 완전히 제거
6. **위치 규칙 테스트**(`test/location_privacy_test.dart`): 허용 호스트를 `api.openweathermap.org`로 바꾸고, 좌표를 보내는 코드가 이 파일 한 곳뿐인지, 서버 함수에 lat/lon이 없는지 계속 검사

## 4. 결제(RevenueCat)

### 4-1. 상품 구성(사용자가 Play Console·RevenueCat에 만들 이름)

| 앱 표시 | Google Play | RevenueCat 상품 ID | 패키지 |
| --- | --- | --- | --- |
| 월간 | 구독 `aromemo_pro`, 기본 요금제 `monthly-autorenewing` | `aromemo_pro:monthly-autorenewing` | `$rc_monthly` |
| 연간 | 같은 구독, 기본 요금제 `annual-autorenewing`(무료 체험 혜택 만들지 않음 — 12-15 삭제) | `aromemo_pro:annual-autorenewing` | `$rc_annual` |
| 평생 | 일회성 상품 `aromemo_pro_lifetime` → RevenueCat에서 **non-consumable** | `aromemo_pro_lifetime` | `$rc_lifetime` |

App Store 상품(27-01-01 사용자 확인). Play의 `구독:기본 요금제` 꼴은 쓸 수 없습니다. App Store Connect는 영문·숫자·`-`·`.`·`_`만 받습니다([공식](https://developer.apple.com/help/app-store-connect/reference/in-app-purchases-and-subscriptions/in-app-purchase-information)).

| 앱 표시 | App Store 종류 | App Store 상품 ID(= RevenueCat 상품 ID) | 패키지 |
| --- | --- | --- | --- |
| 월간 | 자동 갱신 구독, 1개월 | `aromemo_pro_monthly` | `$rc_monthly` |
| 연간 | 같은 구독 그룹, 1년 | `aromemo_pro_annual` | `$rc_annual` |
| 평생 | 비소모성 | `aromemo_pro_lifetime` | `$rc_lifetime` |

앱은 산 스토어와 지금 기기가 달라도(iPhone에서 사고 안드로이드에서 로그인) 요금제를 알아보도록 두 스토어의 이름을 늘 함께 봅니다(`lib/data/pro_membership.dart`의 `ProPlan`).

- 권한(Entitlement) 하나: `pro`. Offering `default`에 패키지 3개
- Play 상품 ID는 지우거나 바꿔도 다시 쓸 수 없으므로 위 이름으로 한 번에 만듦. 코드의 `mfd_pro_*`는 버림
- 가격은 **스토어에서 받은 현지 가격 문자열만** 화면에 씀(코드의 ₩·\$·¥ 고정 문구 삭제). 국가별 가격은 Play Console에서 정함(7장 D1)

### 4-2. 사용자 ID — 서버가 만든 추측 불가 결제 ID

RevenueCat 문서가 추측 가능한 ID를 쓰지 말라고 합니다. 우리 Firebase uid는 `kakao:<회원번호>`처럼 숫자라 추측할 수 있습니다. 그래서:
- 새 서버 함수 `getBillingId`(로그인 필수): `"am_" + hex(HMAC-SHA256(BILLING_ID_KEY, uid))[0:32]` 반환. 같은 계정은 어느 기기·OS에서나 같은 ID, 밖에서는 uid를 알아도 ID를 만들 수 없음
- `BILLING_ID_KEY`: 서버 비밀값(무작위 32바이트). **바꾸면 기존 구매와 계정의 연결이 끊기므로 바꾸지 않음**(바뀌어도 스토어 복원으로 되살릴 수는 있음)
- 앱: 로그인 상태가 되면 `getBillingId` → `Purchases.logIn(id)`. 결과 ID는 계정별로 기기에 캐시(보안 저장소). 로그아웃 때 `Purchases.logOut()`
- 게스트: RevenueCat 익명 ID로 구매 가능(스토어 계정으로 복원). 나중에 로그인하면 `logIn`이 익명 구매를 계정에 합침
- 크래시 보고·로그에 결제 ID·uid를 넣지 않음(AGENTS 4장)

### 4-3. PRO 상태 흐름

- 시작: 기기에 캐시한 마지막 상태 `{active, expiresAt, productId}`로 먼저 표시(광고가 잠깐 보였다 사라지는 일 방지). `expiresAt`이 지났으면 무료로 시작. 평생권은 만료 없음
- RevenueCat 준비 뒤: `getCustomerInfo()` + `addCustomerInfoUpdateListener` → `entitlements.all['pro']?.isActive == true` **그리고** `entitlements.verification != failed`일 때만 PRO
- 앱으로 돌아올 때 `getCustomerInfo()`(SDK가 5분 캐시) → 만료·환불·해지 반영
- 구매: 페이월에서 패키지 선택 → `Purchases.purchase(...)`. 취소는 조용히, 대기 중(결제 보류)·오류는 안내. 성공 뒤 CustomerInfo로 판단(버튼 결과만으로 PRO 주지 않음)
- 복원: `Purchases.restorePurchases()`
- 구독 관리: `customerInfo.managementURL`(없으면 Play 구독 화면 `https://play.google.com/store/account/subscriptions?package=com.aromemo.app`)
- **가짜 구매 제거**: `activate()`·`resetToFree()`·"무료로 전환" 버튼 삭제. 예전 가짜 상태(`pro` 보안 저장소 키)는 새 버전 첫 실행 때 지움(테스트 기기의 가짜 PRO는 무료로 돌아감 — 정상)
- RevenueCat 키가 없는 빌드(지금 테스트 APK): 결제 "준비 중" 상태 — 페이월은 열리되 구매 버튼 비활성 + 안내, 앱은 무료로 정상 동작

### 4-4. 빌드별 키

| 빌드 | RevenueCat 키 | 결제 |
| --- | --- | --- |
| 일반 테스트 APK(`build_release.ps1`, 릴리스 모드) | 없음 | "준비 중"(Test Store 키를 넣으면 SDK가 종료되므로 넣지 않음) |
| 결제 시험 APK(새 옵션 `-BillingTest`, **디버그 빌드**, 같은 테스트 서명) | Test Store 공개 키(`--dart-define`) | Test Store 시험 구매(1개월 구독이 5분마다 갱신) |
| 스토어 AAB(`-Store`) | Play 공개 SDK 키(`goog_…`, `--dart-define`) | 실제 결제. Play 내부 테스트 트랙 + 라이선스 테스터로 시험 |

- 공개 SDK 키는 앱에 들어가는 공개 값이지만 빌드 종류를 섞지 않도록 `--dart-define`으로만 넣고, 릴리스 빌드에 Test Store 키(`test_` 등)가 들어가면 빌드가 멈추게 함
- 비밀 키(RevenueCat `sk_…` v1 secret, `BILLING_ID_KEY`)는 서버 `defineSecret`에만

### 4-5. 계정 삭제와 결제

- 서버 `deleteMyAccount` 순서: 제공자 연결 끊기 → **`deleteBillingCustomer(uid)`**: 같은 HMAC로 결제 ID 계산 → `DELETE /v1/subscribers/{id}`(200·404 = 성공, 그 밖·시간 초과 = `unavailable`, 계정 유지) → Firebase 사용자 삭제
- RevenueCat 고객을 지워도 **스토어 구독은 계속 결제됨** → 탈퇴 확인 창(이미 있음)과 탈퇴 안내 페이지에 "구독은 Play 스토어에서 직접 해지" 문구 유지·강조. 활성 구독이 있으면 탈퇴 창에 구독 관리 버튼도 보여 줌
- 앱: 삭제 성공 뒤 `Purchases.logOut()`

## 5. 광고(AdMob + UMP)

1. **시작 순서**(무료 사용자만): PRO 캐시가 무료면 → UMP `requestConsentInfoUpdate` → `loadAndShowConsentFormIfRequired` → `canRequestAds()`가 true일 때 `MobileAds.instance.initialize()` → 배너 요청. **PRO면 UMP·SDK 초기화·광고 요청을 아예 하지 않음**. 실행 중 PRO가 되면 배너를 즉시 없애고 새 요청을 멈춤
2. **요청 설정**: `maxAdContentRating: MaxAdContentRating.t`(20~30대 일기 앱, 성인 광고 제외), `ageRestrictedTreatment` 지정 안 함(로그인은 만 14세 이상, Play 대상 연령은 18세 이상으로 등록 — 5단계). **12-15 변경**: 나이 확인 창에서 만 14세 미만이라고 답한 기기에만 `AgeRestrictedTreatment.child`와 맞춤형이 아닌 광고 요청을 적용
3. **배너**: 지금 `AdPlaceholder` 3곳을 진짜 배너 위젯으로 교체. Android 10 이상은 인라인 적응형(최대 높이 100dp), 9 이하는 일반 320×50. 버튼과 붙지 않게 위아래 여백(실수 클릭 방지 정책). 불러오기 실패하면 자리를 비움(빈 상자 표시 금지)
4. **개인정보 옵션**: `getPrivacyOptionsRequirementStatus() == required`인 사용자에게만 설정 화면에 "광고 개인정보 설정" 버튼 → `showPrivacyOptionsForm`
5. **광고 ID**
   - 테스트 APK·결제 시험 APK: **항상 Google 테스트 ID**(앱 `ca-app-pub-3940256099942544~3347511713`, 배너는 V8에서 확정한 테스트 단위)
   - 스토어 AAB: 실제 앱 ID(매니페스트, Gradle 값)와 배너 단위 ID(`--dart-define`). 둘 다 공개 값이라 저장소에 두어도 됨
   - 자기 실제 광고를 누르지 않음(계정 정지 위험)
6. **app-ads.txt**: AdMob 게시자 ID를 받으면 `hosting/public/app-ads.txt`로 배포(Play 등록정보 웹사이트 = `https://aromemo.web.app`)
7. iOS 추적 허용 창(ATT)은 4단계

## 6. 약관·개인정보 페이지(3개 언어) 바뀌는 것

- 날씨: Open-Meteo(스위스) → **Openweather Ltd(영국)**. 보내는 것: 반올림 좌표(약 1km), 기기에서 직접. 국외 이전 표 갱신
- 결제: **RevenueCat, Inc.(미국)** — 결제 ID, 구매 기록(스토어 거래 정보), 기기·앱 정보. Google Play 결제(Google)
- 광고: **Google AdMob(미국)** — 광고 ID·앱 세트 ID, IP(대략 위치), 상호작용, 진단 정보. 맞춤형 광고 고지와 거부 방법(기기 광고 설정, UMP 개인정보 옵션)
- Remote Config: Firebase 설치 ID
- 이용약관: 유료 서비스 조항(가격은 스토어 표시, 자동 갱신, 무료 체험 없음(결제 즉시 시작), 해지 방법, 환불·청약철회, 탈퇴해도 구독은 스토어에서 해지)
- 시행일 갱신

## 7. 사용자가 할 일과 결정

### 결정(12-15 사용자 확정: D1~D4 모두 기본안)

| 번호 | 결정 | 확정안 |
| --- | --- | --- |
| D1 | 엔화 가격(일본) | 지금 코드 값 월 ¥490 / 연 ¥3,900 / 평생 ¥7,900. 그 밖 국가는 Play 자동 환산 |
| D2 | 맞춤형 광고 | 허용(UMP로 동의가 필요한 지역은 동의 받음, 그 밖 지역은 개인정보처리방침 고지 + 거부 방법 안내). 비맞춤형만 쓰면 수익이 크게 줄어듦 |
| D3 | 출시 국가 | 한국·일본·미국으로 시작(UMP 코드는 다른 지역 대비로 그대로 둠) |
| D4 | 광고 자리 | 지금 3곳 유지(홈·카탈로그·향수 상세). 기록·일기 화면에는 넣지 않음 |

### 가입·콘솔(값은 공개 값만 채팅으로, 비밀 키는 터미널에 직접)

1. **OpenWeather**: 무료 가입 → API 키 → `tool\check_openweather.ps1`로 확인 → Firebase 콘솔 Remote Config에 `openweather_api_key` 등록(안내 예정)
2. **패키지 승인**: `firebase_remote_config`(S1), `purchases_flutter`(S2), `google_mobile_ads`(S3)
3. **RevenueCat**: 가입 → 프로젝트 `Aromemo` → 권한 `pro` → Test Store 만들기, 상품 3개·Offering `default` → **Test Store 공개 키**(공개 값) 전달. **v1 비밀 키**(`sk_…`)는 `firebase.cmd functions:secrets:set REVENUECAT_SECRET_KEY`로 직접
4. **결제 ID 비밀값**: `BILLING_ID_KEY`는 제가 명령을 드리면 PC에서 무작위로 만들어 바로 Firebase에 넣음(화면에 출력하지 않음)
5. **AdMob**: 가입(지급·세금 정보) → 앱 추가(Android, 스토어 미게시로) → 배너 광고 단위 1개 → 개인정보 및 메시지에서 GDPR(유럽) 동의 메시지 만들기 → 앱 ID와 배너 단위 ID(공개 값) 전달
6. **Google Play 개발자 계정**(1월 초 계획): 앱 만들기 → 4-1 상품 → RevenueCat 서비스 계정 연결(권한 4개, 반영까지 최대 36시간) → 내부 테스트 트랙·라이선스 테스터

## 8. 작업 나누기

| 작업 | 담당·강도 | 브랜치 | 선행 |
| --- | --- | --- | --- |
| **S1** 날씨 OpenWeather 전환 + Remote Config 키 + 출처 표기 + 위치 테스트([지시서](2026-12-15-stage3-S1-weather.md)) | Neon xhigh(12-15 변경: 사용자 Neon 선호) | `feature/weather-openweather` | `firebase_remote_config` 승인. 키 없이도 구현·테스트 가능(가짜 응답) |
| **S2** 결제 기반: RevenueCat 연결, PRO 상태 흐름, 가짜 구매 제거, 복원·관리, `getBillingId`·`deleteBillingCustomer` 서버, `-BillingTest` 빌드([지시서](2026-12-15-stage3-S2-billing.md)) | Astra xhigh | `feature/billing` | `purchases_flutter` 승인. 실제 시험 구매는 Test Store 키 받은 뒤 |
| **S3** 광고: SDK·UMP·배너 위젯·개인정보 옵션, PRO 미로드, 테스트/실제 ID 분리([지시서](2026-12-15-stage3-S3-ads.md)) | Neon xhigh(12-15 변경: Astra 사용량 한도) | `feature/ads` | `google_mobile_ads` 승인, S2 합친 뒤(PRO 상태 흐름에 의존) |
| **S4** 페이월·광고·출처 표기 화면 다듬기(무료 체험 삭제, 법정 표시, 약관 링크, 3개 언어, 7개 화면 크기)([지시서](2026-12-15-stage3-S4-paywall-ui.md)) | Neon xhigh | `feature/paywall-ui` | S2·S3 합친 뒤 |
| **S5** 약관·개인정보 페이지 3개 언어 갱신(6장, [법률 확인](2026-12-15-stage3-legal-review.md))([지시서](2026-12-15-stage3-S5-hosting.md)) + Opus 법률 검토 | Neon xhigh | `feature/hosting-stage3` | S1~S3 합친 뒤(실제 동작 기준) |
| **S6** Play 실상품 연결, 실제 광고 ID, app-ads.txt, 내부 테스트 실결제 | Astra high | — | Play 개발자 계정 |
| 검수 | Opus xhigh | — | 각 작업 뒤 |

- S1과 S2는 동시에 진행 가능(파일이 겹치지 않음). S3는 `providers.dart`의 PRO 흐름을 읽기만 하고 광고 상태는 자기 파일에 둠
- Astra 사용량이 부담되면 S1은 Neon xhigh로 돌려도 됨(로그인 T3처럼). S2·S3는 돈·동의가 걸려 Astra 권장

## 9. 확인할 것(지시서 단계에서 작업자가 공식 문서로 확인·보고)

| 번호 | 확인할 것 |
| --- | --- |
| V1 | 전자상거래법 제13조의2(정기결제 증액·무료→유료 전환 고지)와 시행령: 7일 무료 체험 뒤 유료 전환 때 운영자 고지 의무·시점, Play의 자체 안내로 갈음되는지 — **Opus가 S5 전에 직접 확인** → 12-15 [법률 확인](2026-12-15-stage3-legal-review.md). 무료 체험 삭제로 지금은 해당 없음 |
| V2 | 디지털콘텐츠 청약철회 제한 고지(전자상거래법 제17조) 문구 위치(페이월·약관) — Opus |
| V3 | AdMob을 처리위탁·제3자 제공 중 무엇으로 적을지(구글이 자체 목적으로도 처리), 맞춤형 광고 고지 항목 — Opus |
| V4 | `purchases_flutter` 12.2.0의 Dart 이름: 무료 체험 옵션(`subscriptionOptions`/`defaultOption`/무료 구간), `managementURL`, 결제 보류 오류 코드 |
| V5 | RevenueCat 법인명·국가·개인정보처리방침 주소·DPA, 현재 요금(무료 구간) |
| V6 | `google_mobile_ads` 9.3.0: APPLICATION_ID 없을 때 동작, `AD_ID` 권한, 인라인 적응형 최대 높이 API, 16KB 정렬 |
| V7 | OpenWeather 공식 로고 파일 위치와 표기 규칙(찾지 못하면 멈추고 보고) |
| V8 | Android 배너 테스트 단위 ID(공식 문서 두 곳이 다름: `…/9214589741` 적응형, `…/6300978111` 고정) — 적응형 쪽 사용 |
| V9 | 디버그 빌드(`-BillingTest`)를 지금 테스트 앱 위에 덮어 설치할 수 있는지(같은 서명), 데이터 유지 |
