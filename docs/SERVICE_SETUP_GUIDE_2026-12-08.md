# 서비스 가입 안내 (2026-12-08)

가입은 본인 인증·결제 수단·비밀번호가 필요해 직접 하셔야 합니다. 아래 순서대로 하고, 각 단계 끝의 **"저에게 넘길 것"**만 주시면 앱 연결은 제가 합니다.

- 앱 이름: `Aromemo: My Fragrance Diary`
- Android 패키지 이름 / iOS 번들 ID: **`com.aromemo.app`** (모든 콘솔에 똑같이 입력)
- 콘솔 화면과 요금은 자주 바뀝니다. 메뉴 이름이 다르면 비슷한 이름을 찾으시고, 요금은 가입 화면의 공지를 기준으로 하세요.
- **비밀번호·비밀 키를 채팅에 붙여 넣지 마세요.** 파일은 아래에 적힌 위치에 직접 넣어 주시면 됩니다. 비밀 값이 든 파일은 깃에 올리지 않게 제가 막아 둡니다.

## 0. 먼저: 업로드 키 만들기 (10분)

Google·카카오·네이버 로그인은 앱 서명의 지문(SHA-1)을 요구합니다. 그래서 키를 먼저 만듭니다.

1. PowerShell에서 실행(비밀번호는 직접 정해서 입력, **잃어버리면 복구 불가** — 따로 적어 두세요):

   ```powershell
   keytool -genkey -v -keystore "$env:USERPROFILE\aromemo-upload.jks" -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```

2. `D:\Fragrance Diary\android\key.properties` 파일을 만들고 아래 네 줄을 적습니다.

   ```
   storePassword=<정한 비밀번호>
   keyPassword=<정한 비밀번호>
   keyAlias=upload
   storeFile=C:/Users/<사용자 이름>/aromemo-upload.jks
   ```

3. 지문 확인(SHA-1, SHA-256 두 줄을 메모장에 복사해 둡니다):

   ```powershell
   keytool -list -v -keystore "$env:USERPROFILE\aromemo-upload.jks" -alias upload
   ```

- `.jks` 파일과 비밀번호는 다른 곳(USB, 비밀번호 관리자)에도 보관하세요.
- 빌드 설정은 이미 연결돼 있어, `key.properties`만 있으면 릴리스 빌드가 그 키로 서명됩니다(없으면 디버그 키로 서명).
- **저에게 넘길 것**: "키 만들었어요" 한마디.

## 1. Firebase (로그인·계정 삭제·충돌 수집)

1. https://console.firebase.google.com → 프로젝트 추가 → 이름 `aromemo`. Google 애널리틱스는 켜도 되고 꺼도 됩니다(켜면 개인정보처리방침에 적어야 함 — 초안에는 아직 없음).
2. **Android 앱 추가**: 패키지 이름 `com.aromemo.app`, 0단계의 SHA-1·SHA-256 입력 → `google-services.json` 내려받기.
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

## 5. X 로그인 (일본어 화면)

1. https://developer.x.com → 개발자 계정 신청(무료 등급) → 프로젝트·앱 만들기.
2. User authentication settings: OAuth 2.0, 앱 유형 Native App, Callback URL은 Firebase 콘솔의 X(Twitter) 로그인 설정 화면에 나오는 주소를 붙여 넣음.
3. Firebase → Authentication → 로그인 방법 → Twitter 사용 설정 → X의 API Key·Secret을 **Firebase 콘솔에 직접** 입력.

- X는 무료 등급 조건이 자주 바뀝니다. 가입 화면에서 로그인 용도가 무료인지 확인하세요. 유료라면 X는 빼는 것을 권합니다.
- **저에게 넘길 것**: "Firebase에 X 켰어요" 한마디.

## 6. Apple 로그인 — 개발자 계정 가입 뒤

Apple Developer 가입(연 99달러) 뒤에 합니다: Identifiers에서 `com.aromemo.app`에 Sign in with Apple 체크 → Firebase에서 Apple 사용 설정. iOS에 다른 소셜 로그인이 있으면 App Store가 Apple 로그인을 요구합니다.

## 7. RevenueCat (구독 확인) — 개발자 계정 가입 뒤

스토어에 상품이 있어야 연결되므로 개발자 계정이 먼저입니다. 지금은 가입만 해 두셔도 됩니다.

1. https://app.revenuecat.com 가입 → Project `Aromemo`.
2. (계정 가입 뒤) Play Console·App Store Connect에 구독 2개(월·연)와 평생권 1개를 만들고, RevenueCat에 앱 2개(Android/iOS)를 추가해 스토어와 연결.
3. Entitlement `pro` 하나를 만들고 세 상품을 묶음.

- 월 매출 2,500달러까지 무료, 넘는 달은 그 달 매출 전체의 1%.
- **저에게 넘길 것**: 공개 SDK 키 2개(Android용 `goog_…`, iOS용 `appl_…` — 앱에 들어가는 공개 값입니다).

## 8. AdMob (배너 광고)

1. https://admob.google.com 가입(수익 지급용 주소·세금 정보 입력).
2. 앱 추가 → Android, "아직 스토어에 없음" → 앱 이름 `Aromemo`. iOS도 같은 방법.
3. 광고 단위 → **배너** 1개씩 만들기.
4. 개인 정보 보호 및 메시지 → **유럽 규정(GDPR) 동의 메시지** 만들기(동의 창에 필요).
5. 출시 뒤: 앱을 스토어와 연결하고 `app-ads.txt`를 개발자 웹사이트에 올려야 광고가 제대로 나옵니다.

- 개발 중에는 Google의 **테스트 광고 ID**만 씁니다. 자기 광고를 눌러 보면 계정이 정지될 수 있습니다.
- **저에게 넘길 것**: 앱 ID 2개(`ca-app-pub-…~…`)와 배너 광고 단위 ID 2개(`ca-app-pub-…/…`).

## 9. 현재 위치 날씨 — 위치기반서비스사업 신고

현재 위치 날씨를 쓰기로 했습니다. 앱은 이미 Android에서 **대략적인 위치**를 한 번 읽어 날씨 조회에만 쓰고 저장하지 않습니다.

- 제가 아는 바로는, 한국에서 개인의 위치 정보를 쓰는 서비스는 **위치기반서비스사업 신고**(방송통신위원회) 대상입니다. 소규모·1인 사업자는 서비스를 시작한 뒤 일정 기간 안에 신고하는 특례가 있는 것으로 알고 있으나, **요건·기한은 제가 확인하지 못했습니다.** 출시 전에 방송통신위원회 위치정보지원센터(https://www.lbsc.kr) 안내를 확인하거나 문의하세요.
- 신고 때 보통 필요한 것: 사업계획서(서비스 내용, 위치 정보 처리 흐름), 위치 정보 보호 조치 설명, **위치기반서비스 이용약관**. 약관 초안은 제가 쓸 수 있습니다.
- iOS에는 위치 권한 문구와 위치 읽기 코드가 아직 없습니다. Mac이 준비되면 넣습니다.

## 순서 요약

| 지금 할 수 있음 | 개발자 계정 가입 뒤 |
| --- | --- |
| 0 업로드 키 → 1 Firebase → 2 카카오 → 3 네이버 → 4 LINE → 5 X → 8 AdMob 가입 | 6 Apple 로그인, 7 RevenueCat 상품 연결, 8 AdMob 스토어 연결 |
