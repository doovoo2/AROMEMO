# 서비스 가입 안내 (2026-12-08, 12-15 갱신)

가입은 본인 인증·결제 수단·비밀번호가 필요해 직접 하셔야 합니다. 아래 순서대로 하고, 각 단계 끝의 **"저에게 넘길 것"**만 주시면 앱 연결은 제가 합니다.

- 앱 이름: `Aromemo: My Fragrance Diary`
- Android 패키지 이름 / iOS 번들 ID: **`com.aromemo.app`** (모든 콘솔에 똑같이 입력)
- 콘솔 화면과 요금은 자주 바뀝니다. 메뉴 이름이 다르면 비슷한 이름을 찾으시고, 요금은 가입 화면의 공지를 기준으로 하세요.
- **12-15 현재**: 0~4번은 끝났습니다(기록으로 남겨 둠). 다만 네이버 검수 요청(3번)과 LINE 채널 Published 전환(4번)은 비공개 테스트 전에 해야 합니다. 5번 X 로그인은 쓰지 않기로 했습니다. 남은 것은 6·7·8번입니다.
- **비밀번호·비밀 키를 채팅에 붙여 넣지 마세요.** 파일은 아래에 적힌 위치에 직접 넣어 주시면 됩니다. 비밀 값이 든 파일은 깃에 올리지 않게 제가 막아 둡니다.

## 0. 업로드 키 보관 (12월 13일 갱신)

업로드 키는 이미 생성했습니다. [키와 비밀번호 백업 절차](RELEASE_PREP_2026-12-13.md)를 따르세요. 새 키를 다시 만들지 마세요.
테스트 APK는 기존 디버그 인증서를 유지하며 스토어용 AAB는 빌드 스크립트의 `-Store` 옵션으로 별도 서명합니다.
소셜 로그인은 실제로 설치된 앱의 서명 지문을 등록합니다. 테스트 APK는 디버그 인증서, Play 배포 버전은 Play Console의 앱 서명 인증서를 확인하세요.

## 1. Firebase (로그인·계정 삭제·충돌 수집)

1. https://console.firebase.google.com → 프로젝트 추가 → 이름 `aromemo`. Google 애널리틱스는 켜도 되고 꺼도 됩니다(켜면 개인정보처리방침에 적어야 함 — 초안에는 아직 없음).
2. **Android 앱 추가**: 패키지 이름 `com.aromemo.app`, 0단계에서 구분한 설치 앱의 SHA-1·SHA-256 입력 → `google-services.json` 내려받기.
3. **iOS 앱 추가**: 번들 ID `com.aromemo.app` → `GoogleService-Info.plist` 내려받기. (Apple 개발자 계정이 없어도 등록은 됩니다.)
4. 빌드 → Authentication → 시작하기 → 로그인 방법에서 **Google** 사용 설정. Apple·X는 개발자 계정·키가 생긴 뒤에 켭니다(5·6번).
5. **요금제를 Blaze(종량제)로 올리기**: 카카오·네이버·LINE 로그인에 필요한 서버 함수(Cloud Functions)가 Blaze에서만 됩니다. 결제 카드 등록이 필요합니다.
6. **예산 알림 꼭 설정**: Google Cloud 콘솔 → 결제 → 예산 및 알림 → 월 예산(예: 1만 원)과 50%·90%·100% 알림. 알림은 결제를 멈추지 않고 메일만 보냅니다.

- 예상 비용: 가입자 5만 명(월 활성)까지 로그인 무료, 서버 함수도 무료 구간 안일 것으로 봅니다(`docs/PHASE1_FOLLOWUP_2026-12-08.md` 2장).
- **저에게 넘길 것**: `google-services.json` → `D:\Fragrance Diary\android\app\`, `GoogleService-Info.plist` → `D:\Fragrance Diary\ios\Runner\`. 그리고 Firebase 패키지 내려받기 승인.

## 2. 카카오 로그인 (한국어 화면)

1. https://developers.kakao.com → 내 애플리케이션 → 애플리케이션 추가(앱 이름 `Aromemo`, 사업자명은 개인 이름).
2. 앱 설정 → 플랫폼 → Android: 패키지 `com.aromemo.app`, **키 해시** 등록(0단계 키에서 뽑는 값 — 제가 명령을 드립니다). iOS: 번들 ID `com.aromemo.app`.
3. 제품 설정 → 카카오 로그인 → 활성화 ON.
4. 동의 항목: **닉네임만**(필수 아님으로). 이메일은 비즈 앱 전환이 필요하고, 우리 앱은 이메일이 없어도 됩니다.
5. 보안 → Client Secret 발급(서버 함수에서 씀).

- **저에게 넘길 것**: 네이티브 앱 키(앱 안에 들어가는 공개 값). REST API 키·Client Secret은 채팅에 쓰지 말고, 제가 안내하는 Firebase 비밀 저장 명령에 직접 입력.

## 3. 네이버 로그인 (한국어 화면)

1. https://developers.naver.com → Application → 애플리케이션 등록 → 사용 API **네이버 로그인**.
2. 제공 정보: **별명**만 선택(이메일·이름·생일 등은 고르지 않음 — 적게 받을수록 검수가 쉽습니다).
3. 환경: Android(패키지 `com.aromemo.app`, 다운로드 URL은 출시 전이라 Play 예정 주소를 적음), iOS(URL Scheme `aromemo`).
4. 등록 직후에는 "개발 중" 상태로, 등록한 테스터 아이디만 로그인됩니다. 출시 전에 **검수 요청**을 내야 모든 사람이 쓸 수 있습니다.

- **저에게 넘길 것**: Client ID. Client Secret은 2번과 같이 직접 입력.

## 4. LINE 로그인 (일본어 화면)

1. https://developers.line.biz/console → Provider 만들기(`Aromemo`) → **LINE Login** 채널 만들기. 앱 유형: Mobile app(+ Web app).
2. LINE Login 탭 → Android 패키지 `com.aromemo.app`, iOS 번들 ID `com.aromemo.app`.
3. 채널은 처음에 "Developing"입니다. 출시 전에 **Published**로 바꿔야 다른 사람이 로그인됩니다.
4. 이메일 권한은 신청하지 않습니다.

- **저에게 넘길 것**: Channel ID. Channel secret은 직접 입력.

## 5. X 로그인 — 쓰지 않음(12-13 결정)

사용량에 따라 요금이 나와 뺐습니다. 아래는 예전 안내이며 따라 하지 않아도 됩니다.

1. https://developer.x.com → 개발자 계정 신청(무료 등급) → 프로젝트·앱 만들기.
2. User authentication settings: OAuth 2.0, 앱 유형 Native App, Callback URL은 Firebase 콘솔의 X(Twitter) 로그인 설정 화면에 나오는 주소를 붙여 넣음.
3. Firebase → Authentication → 로그인 방법 → Twitter 사용 설정 → X의 API Key·Secret을 **Firebase 콘솔에 직접** 입력.

- X는 무료 등급 조건이 자주 바뀝니다. 가입 화면에서 로그인 용도가 무료인지 확인하세요. 유료라면 X는 빼는 것을 권합니다.
- **저에게 넘길 것**: "Firebase에 X 켰어요" 한마디.

## 6. Apple 로그인 — 개발자 계정 가입 뒤

Apple Developer 가입(연 99달러) 뒤에 합니다: Identifiers에서 `com.aromemo.app`에 Sign in with Apple 체크 → Firebase에서 Apple 사용 설정. iOS에 다른 소셜 로그인이 있으면 App Store가 Apple 로그인을 요구합니다.

## 7. RevenueCat (결제 확인) — 지금 가입 가능

Play 개발자 계정이 없어도 **Test Store**(RevenueCat이 주는 시험용 상점)로 결제 화면을 먼저 시험할 수 있습니다. 실제 돈은 나가지 않습니다.

1. https://app.revenuecat.com 가입 → 프로젝트 이름 `Aromemo`. 새 프로젝트에는 Test Store가 자동으로 생깁니다.
   없으면 왼쪽 **Apps and providers** → Test configuration에서 만듭니다.
2. **Product catalog → Products**에서 Test Store 상품 3개를 만듭니다. 식별자는 아래와 글자까지 같아야 합니다.

   | 식별자 | 기간 | 가격 |
   | --- | --- | --- |
   | `monthly` | 1개월 | 3.99 USD |
   | `annual` | 1년 | 29.99 USD |
   | `lifetime` | 기간 없음(한 번 구매) | 89.99 USD (12-27에 바꿈. 이미 59.99로 만든 시험 상품은 고칠 수 없으니 시험에만 씀) |

   저장한 상품은 식별자·기간·가격을 고칠 수 없습니다. 자동으로 만들어진 상품이 표와 다르면 새로 만들고 옛 상품은 쓰지 않습니다.
   **무료 체험(Free trial)과 할인 혜택은 넣지 마세요.**
3. **Entitlements**에서 `pro`를 만들고 세 상품을 모두 연결합니다.
4. **Offerings**에서 식별자가 `default`인 묶음에 패키지 3개를 넣습니다: Monthly(`$rc_monthly`), Annual(`$rc_annual`), Lifetime(`$rc_lifetime`).
5. **Project Settings → API keys**에서 Test Store 공개 키를 복사해 `D:\Fragrance Diary\android\local.properties`에 한 줄로 넣습니다.

   ```text
   revenuecat.testStoreKey=<복사한 키>
   ```
6. 같은 화면에서 **V1 비밀 키**(`sk_`로 시작)를 만듭니다. 채팅에 붙이지 말고, 아래 명령이 값을 물을 때 직접 넣습니다.

   ```powershell
   firebase.cmd functions:secrets:set REVENUECAT_SECRET_KEY --project aromemo
   ```

- **저에게 넘길 것**: "5번, 6번 했어요" 한마디. 그러면 서버 함수 배포와 결제 시험 APK를 진행합니다.
  서버에는 `BILLING_ID_KEY`도 필요한데, 값을 화면에 보이지 않고 만들어 넣는 명령을 그때 드립니다.
- Test Store 키는 **결제 시험 APK(디버그 빌드)에만** 들어갑니다. 출시용 빌드에 들어가면 RevenueCat SDK가 앱을 일부러 종료시킵니다.
  빌드 스크립트와 앱 코드가 둘 다 막고 있습니다.
- 시험 구독은 1개월이 5분, 1년이 1시간마다 갱신되고 다섯 번 뒤에 끝납니다.
- 월 매출 2,500달러까지 무료, 넘는 달은 그 달 매출 전체의 1%(12-08 기준이라 가입 화면에서 다시 확인하세요).
- **Play 개발자 계정을 만든 뒤**: 실제 상품 3개를 만들고 공개 키(`goog_…`)로 바꿉니다. 상품 이름은
  `docs/briefs/2026-12-15-stage3-monetization-design.md` 4-1에 있습니다.

## 8. AdMob (배너 광고)

1. https://admob.google.com 가입(수익 지급용 주소·세금 정보 입력).
2. 앱 추가 → Android, "아직 스토어에 없음" → 앱 이름 `Aromemo`. iOS도 같은 방법.
3. 광고 단위 → **배너** 1개씩 만들기.
4. 개인 정보 보호 및 메시지 → **유럽 규정(GDPR) 동의 메시지** 만들기(동의 창에 필요).
5. 출시 뒤: 앱을 스토어와 연결하고 `app-ads.txt`를 개발자 웹사이트에 올려야 광고가 제대로 나옵니다.

- 개발 중에는 Google의 **테스트 광고 ID**만 씁니다. 자기 광고를 눌러 보면 계정이 정지될 수 있습니다.
- Android 값은 `D:\Fragrance Diary\android\local.properties`에 넣습니다. 스토어용 빌드에만 쓰이고 테스트 APK는 계속 테스트 광고를 씁니다.

  ```text
  admob.appId=ca-app-pub-…~…
  admob.bannerUnitId=ca-app-pub-…/…
  ```
- **저에게 넘길 것**: "AdMob 값 넣었어요" 한마디. iOS 값은 Mac 작업 때 받습니다.

## 9. 현재 위치 날씨 — 신고 없이 가는 구조(12-13 결정)

현재 위치 좌표는 **기기에서 OpenWeather로 바로** 가고, 우리 서버는 받지도 저장하지도 않습니다.
우리 서버가 좌표를 거치면 위치기반서비스사업 신고 대상이 되므로 이 구조를 바꾸지 않습니다.
비교와 근거는 `docs/DEV_PLAN_2026-12-11.md` 5장에 있습니다.

- 이 판단은 변호사 검토 전입니다. 출시 전 법률 검토 때 함께 확인합니다.
- iOS에는 위치 권한 문구와 위치 읽기 코드가 아직 없습니다. Mac이 준비되면 넣습니다.

## 순서 요약

| 지금 할 수 있음 | 개발자 계정 가입 뒤 |
| --- | --- |
| 7 RevenueCat 가입과 Test Store → 8 AdMob 가입 | 6 Apple 로그인, 7 실제 상품 연결, 8 AdMob 스토어 연결, `docs/PLAY_CONSOLE_PREP_2026-12-15.md` 입력 |
