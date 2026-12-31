# 광고 SDK를 앱에서 뺀 기록과 다시 넣는 법 (2026-12-31)

사용자 결정(12-31): 출시 앱에서는 광고를 **끄는 것이 아니라 뺍니다.** 코드는 따로 보관했다가 나중에 업데이트로 넣습니다.
출시 때 수익은 인앱결제(월·연 구독, 평생)뿐입니다.

## 왜 뺐나

| 이유 | 근거 |
| --- | --- |
| Apple은 숨겨졌거나 잠들어 있는 기능을 금지 | [심사 지침](https://developer.apple.com/app-store/review/guidelines/) 2.5.19(예전 번호 2.3.1). **공식 원문.** 꺼 둔 광고 SDK로 반려된 실제 사례는 찾지 못함 |
| 아이폰에서는 꺼 두어도 SDK가 스스로 움직임 | 12-22·12-25 빌드는 iOS 광고가 꺼져 있었는데도, 앱 ID가 없으면 앱을 종료시키고 시작 2초 뒤 충돌 처리기를 바꿈(`I-CLS000000`). **우리 실측.** 데이터를 보냈는지는 재지 않음 |
| Google 데이터 보안 답변이 단순해짐 | 실제로 보낸 데이터만 신고하면 되지만, Google은 광고 SDK가 "자동으로" 수집한다고만 하고 시작하지 않은 경우는 설명하지 않음([양식 안내](https://support.google.com/googleplay/android-developer/answer/10787469), [SDK 안내](https://developers.google.com/admob/android/privacy/play-data-disclosure)). 양식은 배포 중인 **모든 버전을 합쳐** 적으므로 첫 비공개 테스트 AAB 전에 뺌 |
| 잃는 돈이 거의 없음 | 한 달 사용자 1,000명이면 배너는 월 약 2만 원(추정). AdMob은 100달러가 쌓여야 지급([공식](https://support.google.com/admob/answer/2772208)) |

## 보관한 곳

- 태그 `ads-ready-2026-12-31`(Windows PC) = GitHub `main` 기록의 커밋 **`e8bf1b9`**. 광고가 들어 있는 마지막 상태입니다.
- 설계와 규칙: `docs/briefs/2026-12-15-stage3-S3-ads.md`, `docs/briefs/2026-12-15-stage3-monetization-design.md` 5장.
- 그대로 둔 것: AdMob 계정, `hosting/public/app-ads.txt`, PC의 `android/local.properties`에 있는 광고 ID(앱은 읽지 않음),
  광고용 권한을 막는 매니페스트 네 줄(다른 SDK가 더해도 들어가지 않게).

## 뺀 것

- 패키지 `google_mobile_ads`(함께 오던 웹뷰 4개도 빠짐)
- `lib/core/ads/`, `lib/state/ads_controller.dart`, `lib/widgets/ad_banner.dart`, 홈·향수·향수 상세의 광고 자리
- 원격 스위치 `ads_enabled`, 설정의 "광고 개인정보 설정", PRO 화면의 "광고 삭제" 혜택
- Android 광고 앱 ID, iPhone 광고 앱 ID와 그 검사 단계. **iPhone 정식 빌드에 AdMob iOS 앱 ID가 더는 필요 없음**
- 개인정보처리방침 3개 언어의 광고 SDK 안내(일본어 외부 송신 목록은 4곳으로)

`test/no_ads_test.dart`와 `tool\build_release.ps1`(AAB 검사)이 광고 SDK가 다시 들어오면 막습니다.

시험 빌드로 확인한 것(12-31, ARM64 테스트 APK): 매니페스트의 광고 항목 9줄 → 0, 광고 앱 ID·광고 화면 코드 0, 크기 66.2MB → 63.9MB.
광고 SDK와 함께 오던 WorkManager도 빠졌습니다. 앱을 켜면 스스로 시작하던 부품이라 첫 실행은 실기기에서 확인합니다.
**남은 것 하나**: 결제 도구 RevenueCat이 광고 ID를 읽는 작은 부품(`play-services-ads-identifier` 17.0.1)을 함께 가져옵니다.
앱이 `collectDeviceIdentifiers()`를 부를 때만 쓰이는데 우리는 부르지 않고, 광고 ID 권한도 막아 두었습니다. 부르는 코드를 넣지 않습니다.

## 다시 넣을 때

한 달 사용자가 1만 명쯤 됐을 때 실제 숫자를 보고 정합니다(제안). 순서:

1. 사용자 승인(패키지 추가, 광고 위치, 첫 7일은 광고 없음 여부).
2. 코드 되살리기. 그동안 바뀐 화면이 많으므로 통째로 되돌리지 말고 파일별로 가져옵니다.
   `git checkout e8bf1b9 -- lib/core/ads lib/state/ads_controller.dart lib/widgets/ad_banner.dart test/support/fake_ads.dart test/ad_banner_test.dart test/ads_*_test.dart test/catalog_ad_test.dart`
   나머지는 `git show <광고를 뺀 커밋>`을 거꾸로 보며 옮깁니다. `google_mobile_ads`는 그때의 최신판을 확인합니다.
3. iPhone: AdMob iOS 앱 ID 만들기, 추적 허용 창(ATT)이 필요한지 확인, `disableSDKCrashReporting()` 넣기(Crashlytics와 부딪힘).
4. 개인정보처리방침 3개 언어를 먼저 고치고 앱 안에서도 알립니다(약관에 약속한 내용).
5. Play "광고 포함" 예, 광고 ID 답, 데이터 보안 양식, App Store 개인정보 항목을 **배포 전에** 고칩니다.
6. AdMob 지급 정보, 국세청 사전답변(영세율)을 그때 진행합니다.
7. 심사 메모에 광고를 새 기능으로 적습니다.
8. 텍사스 법은 새 광고를 "큰 변경"으로 봅니다. 배포 전에 스토어에 알리고, 미성년 사용자는 부모 동의를 다시 받아야 합니다([빠져 있던 것](2026-12-31-launch-gaps.md) 1장).
