# 스토어 제출 점검표와 심사 메모 (2026-12-28)

출시 전 진단(`docs/briefs/2026-12-28-prelaunch-diagnosis.md`)에서 나온 "심사에서 막힐 수 있는 것"을 제출할 때 하나씩 지우는 문서입니다.
설명 문구는 `docs/STORE_LISTING_2026-12-08.md`, Play 콘솔 답은 `docs/PLAY_CONSOLE_PREP_2026-12-15.md`, 배포 순서는 `docs/briefs/2026-12-26-prelaunch-7/deploy-checklist.md`에 있습니다.
콘솔 화면은 아직 보지 못했습니다. 칸 이름과 순서는 다를 수 있습니다.

- 출시 국가: **한국·일본·미국**. 다른 나라는 나중에 따로 정합니다.
- 출시 순서(27-01-01 사용자 결정): **먼저 준비되는 스토어부터** 냅니다. 목표는 아이폰 2월 중순, 안드로이드 2월 말~3월 초이고, 홍보 영상은 안드로이드 출시에 맞춥니다.
- 비공개 테스트: **준비되는 대로, 목표는 1월 말~2월 초에 시작**(27-01-01에 당김, 전에는 2월 초·중순). 설 연휴(2/6~9) 때문에 2월 5일까지 못 하면 2월 10일 뒤로 봅니다. 시작 전에 Play 계정과 테스트 트랙이 있어야 합니다.

## 1. 1월에 할 일

| 할 일 | 메모 | 상태 |
| --- | --- | --- |
| 법률 페이지 배포(3개 언어) | 사업자 정보, App Store 결제 기록, iPhone 위치·주소 변환, Apple 로그인을 함께 적음. 선택 기능(사용 숫자·오류 보고)의 국외 이전은 "동의"로 나눠 적음. 탈퇴 안내는 앱 없이도 요청할 수 있게 문장을 고침. 배포는 따로 승인 | ⬜ |
| **통신판매업 신고번호** | 비워 두면 비공개 테스트 심사도 막힌 사례가 있음(2026-11-24, 우리와 같은 조건). **사업자등록증이 나오면 바로 정부24에서 신고(사용자 결정 12-31).** 근거는 [가입 순서](briefs/2026-12-16-after-office-checklist.md)의 "가입 주간" | ⬜ |
| Play 신규 개인 계정 필수 확인 | Play Console 앱으로 휴대폰 확인, 집 주소 증빙(등본), 판매자(Trader) 여부 신고(유럽·영국에 내지 않으면 "판매자 아님" 가능, 가입 직전에 문구 확인) | ⬜ |
| Apple 로그인 켜기 | 코드는 27-01-01에 **꺼 둔 채** 넣음. 켤 때 `appleSignInReady`와 권한(entitlement)을 **함께** 켬. 한쪽만 켜면 `test/ios_release_features_test.dart`가 실패. 탈퇴 때 토큰을 취소하려면 Firebase에 Services ID와 키를 넣어야 하고, 한국 개발자는 Services ID를 등록할 때 서버 알림 주소를 내야 함. 순서: [로그인 설계](briefs/2026-12-13-login-design.md) 9장 | 🔄 가입 승인 대기 |
| 결제 연결(두 스토어) | **1-1장의 순서대로.** 앱은 두 스토어의 상품 이름을 모두 알아봄(27-01-01). 01-02에 iPhone 시뮬레이터에서 RevenueCat 시험 상점(돈이 나가지 않음)으로 구매·취소·복원·갱신·만료를 확인함. App Store를 거치는 구매는 아직 시험하지 않았음 | 🔄 가입 승인 대기 |
| **Google 로그인 창의 이름** | 지금은 로그인 창에 `project-…`가 보임(12-22 시뮬레이터에서 확인). [Google 브랜딩 화면](https://console.cloud.google.com/auth/branding?project=aromemo)에 앱 이름·로고·홈페이지·처리방침 주소를 넣고 확인을 받음. 로고를 넣으면 심사가 필요하고, `aromemo.web.app`으로 도메인 확인이 되는지는 **미확인**. 게시 상태가 "테스트"가 아닌지도 봄. 법률 페이지 배포 뒤에 진행 | ⬜ |
| Apple 개인정보 답변과 앱 안 명세 맞추기 | 최종 빌드의 Xcode 개인정보 보고서와 대조 | ⬜ |
| Play 데이터 보안의 "대략적 위치" | 결제 도구가 접속 IP로 나라를 알아내므로 "필수"로 답할지 다시 확인 | ⬜ |
| **미국 나이 신호 기능** | 텍사스는 적용 중, 캘리포니아는 2027-01-01부터. 앱 코드는 12-31에 들어감(`65bed88`). **남은 것**: iPhone은 나이대 권한(`com.apple.developer.declared-age-range`) 켜기, Play Console은 직접 정하는 나이 구간(14, 18. **1년에 한 번만 바꿀 수 있어 입력 전에 사용자 확인**), 앱 안 상품에도 나이 등급 넣기. **다 되기 전에는 미국을 열지 않음(12-31 사용자 결정).** 근거: [빠져 있던 것](briefs/2026-12-31-launch-gaps.md) 1장 | 🔄 가입 승인 대기 |
| **일본 판매자 표시 페이지** | 「特定商取引法に基づく表記」. 27-01-01에 초안을 만듦(`hosting/public/ja/tokushoho/index.html`, 일본어 PRO 화면에서 연결). 이름과 이메일만 싣고 주소·전화는 "요청하면 바로 알려 드림". **남은 것**: 사업자등록 뒤 사용자 확인, 법률 페이지와 함께 배포. 배포 전에는 앱의 링크가 열리지 않음 | 🔄 초안 |
| Play 수수료 15% 등급 신청 | 평생 이용권에 필요. 첫 판매 전에(같은 문서 3장) | ⬜ |
| **Apple 한국 세금 양식: 영문 사업자등록증명** | 사업자등록번호와 함께 **90일 안에 발급한 영문 증명**을 냄([공식](https://developer.apple.com/help/app-store-connect/manage-tax-information/provide-tax-information), 27-01-01에 찾음). 홈택스에서 발급. 이 양식이 끝나야 유료 상품을 팔 수 있어 보임(추론) | ⬜ |
| 미국 세금 서류(W-8BEN) | Google·Apple 결제 정보에서 각각 작성(같은 문서 3장) | ⬜ |
| **App Check를 첫 출시 판에 넣기** | 아직 앱에 없음(`firebase_app_check` 패키지는 12-14에 승인). 첫 판에 **기록만 하는 상태**로 넣어야 나중에 서버에서 강제할 수 있음. 빠진 채로 내면 그 판을 쓰는 사람은 강제하는 날 로그인·탈퇴·구매 연결이 막힘. Play 계정이 생겨야 시험할 수 있음. 강제는 옛 판이 거의 없어진 뒤 따로 승인 | ⬜ |

### 1-1. 결제를 연결할 때 빠뜨리기 쉬운 것 (27-01-01 점검)

상품 이름은 [결제 설계](briefs/2026-12-15-stage3-monetization-design.md) 4-1에 있습니다. 만든 뒤에는 바꿀 수 없으니 그대로 복사해 넣습니다. 키 파일과 비밀 키는 채팅·Git에 올리지 않고, 콘솔에는 사용자가 직접 넣습니다.

| 순서 | 할 일 | 빠지면 | 근거 |
| --- | --- | --- | --- |
| 1 | Apple **유료 앱 계약**을 맺고 은행·세금까지 끝냄 | 시험 구매도 안 됨 | [공식](https://www.revenuecat.com/docs/getting-started/entitlements/ios-products) |
| 2 | App Store Connect에 구독 그룹 하나(월간·연간)와 평생 상품(비소모성)을 만들고, 상품마다 **3개 언어 이름·설명과 PRO 화면 스크린샷**을 넣음. 구독 그룹에도 언어별 이름이 필요 | 심사에 낼 수 없음 | [공식](https://www.revenuecat.com/docs/getting-started/entitlements/ios-products) |
| 3 | Apple **앱 내 구입 키**(`.p8`)를 만들어 RevenueCat에 올리고 Issuer ID도 입력. App Store Connect → 사용자 및 액세스 → 통합 → 앱 내 구입. **한 번만 내려받을 수 있으니** `%USERPROFILE%\.aromemo-signing`에 둠 | **결제는 되는데 PRO가 열리지 않음** | [공식](https://www.revenuecat.com/docs/service-credentials/itunesconnect-app-specific-shared-secret/in-app-purchase-key-configuration) |
| 4 | Play 서비스 계정을 RevenueCat에 연결(반영까지 최대 36시간) | 구매가 확인되지 않음 | [공식](https://www.revenuecat.com/docs/service-credentials/creating-play-service-credentials) |
| 5 | RevenueCat에 두 스토어 상품을 넣고 권한 `pro`와 Offering `default`의 패키지 3개에 연결. 평생은 두 스토어 모두 **non-consumable** | 가격이 안 보이거나 PRO가 안 열림 | 결제 설계 4-1 |
| 6 | **스토어 알림**을 RevenueCat으로 보냄. Apple은 RevenueCat 앱 설정의 "Apply in App Store Connect", Google은 Pub/Sub 주제를 Play Console의 수익 창출 설정에 넣고 "구독, 무효화된 구매, 모든 일회성 제품"을 고름 | 평생 이용권을 환불해도 그 사람이 앱을 다시 열기 전까지 반영되지 않음 | 공식([Apple](https://www.revenuecat.com/docs/platform-resources/server-notifications/apple-server-notifications), [Google](https://www.revenuecat.com/docs/platform-resources/server-notifications/google-server-notifications)) |
| 7 | 그대로 둘 설정 두 가지: "Track new purchases from server-to-server notifications"는 **끔**, 구매 복원 방식은 **Transfer to new App User ID** | 구매가 엉뚱한 익명 사용자에게 붙거나, 다른 계정으로 복원이 안 됨 | 공식(위 두 문서, [복원 방식](https://www.revenuecat.com/docs/projects/restore-behavior)) |
| 8 | 공개 키 넣기: iPhone `appl_…`(`--dart-define`), Play `goog_…`(`android/local.properties`의 `revenuecat.playKey`) | 결제가 "준비 중"으로 보임. 출시 빌드는 키가 없으면 멈춤 | 3장 |
| 9 | 실제 구매 시험: 월간·연간·평생, 취소, 복원, 환불, **iPhone에서 사고 안드로이드에서 로그인**(반대도) | - | - |

서버 함수의 실행 환경 Node 22는 2027-04-30에 지원이 끝나고 2027-10-31부터는 고쳐 올릴 수 없습니다([공식](https://cloud.google.com/functions/docs/runtime-support)). 여름에 Node 24로 올립니다.

## 2. 제출 직전 점검

**두 스토어 공통**
- [ ] 이용약관·개인정보처리방침·탈퇴 안내 링크가 3개 언어 모두 열림. 일본어 PRO 화면의 「特定商取引法に基づく表記」도 열림
- [ ] 서버 함수와 원격 설정(날씨 키) 확인
- [ ] 스토어 판을 새로 설치해 PRO 화면에 가격 3개가 나옴. "—"나 "결제를 준비하고 있어요"가 보이면 제출하지 않음
- [ ] 월간·연간·평생을 한 번씩 사 보고, 구독 갱신 뒤에도 PRO가 유지되는지 확인. **갱신될 무렵에 앱을 켜 둔 채로도, 나갔다가 돌아와서도** 봄(01-02 시험에서 한 번 2분 넘게 무료로 보여 고침. 갱신될 예정이던 구독은 만료 뒤 한 시간까지 PRO로 두고 확인함, `test/billing_renewal_test.dart`). 설정 카드에 산 요금제 이름이 보이고, 연간은 "사계절을 함께" 스티커가 바로 붙음
- [ ] 평생 이용권을 시험으로 환불해 PRO가 풀리는지 확인(1-1장 6번 스토어 알림)
- [ ] Google 로그인 창에 `project-…`가 아니라 Aromemo로 보임
- [ ] 예시 기록만 든 백업 파일을 그때 판으로 만들어 심사 메모에 첨부(실제 일기는 넣지 않음). 비밀번호는 콘솔에만 적음

**Google Play**
- [ ] 구글의 주소 공개 정책을 다시 확인하고, 집 주소를 공개하며 유료로 낼지 사용자가 마지막으로 정함(12-30). **통신판매업 신고와 비공개 테스트 전에** 정함(12-31: 그때부터 주소가 보일 수 있음)
- [ ] 배포 국가는 한국·일본·미국만. 유럽경제지역·영국이 꺼져 있는지 확인
- [ ] 폴더블 스크린샷 3장씩 3개 언어(1:1, 4:3 가로, 10:16 세로) 올리기. 그림은 12-29에 새 아바타로 만들어 둠(`docs/store_assets/promo/<언어>/play_fold_*`)
- [ ] 구글 폴더블 에뮬레이터 두 종류에서 접고 펴기, 회전, 화면 분할
- [ ] Play 설명에 "만 14세 이상" 문장이 없음. 대상 연령 18세 이상. "미성년자 접근 제한"은 켜지 않음
- [ ] AI로 만든 스토어 그림을 그림마다 신고
- [ ] 심사용 계정에서 PRO가 실제로 열리고 2단계 인증을 묻지 않음
- [ ] 계정 삭제 웹 주소, 광고 "아니요", 광고 ID "아니요"
- [ ] 정확한 알람 권한(`SCHEDULE_EXACT_ALARM`) 신고를 콘솔이 요구하는지 확인. 요구하면 "사용자가 시각을 고른 기록 알림과 샘플 알림, 사용자가 휴대폰 설정에서 직접 켬"으로 답함(12-31, [근거](briefs/2026-12-31-samsung-frozen-alarms.md))
- [ ] 비공개 테스트 12명 이상, 14일 연속. 테스트 중 업데이트 1번 이상, 받은 의견과 고친 점을 적어 둠(신청할 때 물음)

**App Store**
- [ ] 설명 끝에 이용약관·개인정보처리방침·Apple 표준 EULA 링크, 개인정보처리방침은 전용 칸에도 입력
- [ ] 구독 그룹, 구독 2개, 평생 상품을 **앱 버전과 한 묶음으로** 제출. 첫 구독은 앱과 따로 낼 수 없음. 상품 이름이 결제 설계 4-1과 글자까지 같은지 저장 전에 다시 봄
- [ ] 출시 빌드 검사 통과(3장)
- [ ] 암호화 질문: "표준 암호화 사용"(4장)
- [ ] 연령 등급을 **16+**로 올림. 약관이 만 14세 이상이고 등급은 4+·9+·13+·16+·18+뿐임
- [ ] 고객 지원 주소(실제 연락처가 있는 페이지)
- [ ] 스크린샷: 큰 iPhone, 13형 iPad, iPhone Duo. 요구하면 6.3형(1206×2622)
- [ ] 한국 판매자 정보(이메일, 전화번호 인증, 사업자등록번호)

## 3. iPhone 출시 빌드 검사 (12-28 추가)

`com.aromemo.app`을 Release로 만들 때 아래가 하나라도 없으면 Xcode 빌드가 멈춥니다. Debug·Profile과 시험용 앱 ID는 검사하지 않습니다.

| 검사 | 어디서 |
| --- | --- |
| 네이버 비밀값, Google 로그인 설정 | 전부터 있던 검사(AdMob iOS 앱 ID 검사는 12-31에 광고와 함께 뺌) |
| RevenueCat Apple 공개 키(`appl_`) | `ios/Flutter/validate_release_features.sh` |
| Apple 로그인 권한과 앱 코드 | 같은 파일 |
| 나이대 권한(`com.apple.developer.declared-age-range`) | 같은 파일(12-31 추가) |

```bash
flutter build ipa --release --dart-define=AROMEMO_USAGE_MAJOR=1 --dart-define=AROMEMO_RC_KEY=<RevenueCat Apple 공개 키>
```

## 4. 암호화 신고 (12-05 문서를 바꿈)

앱이 백업 파일을 직접 암호화합니다(AES-256, Argon2id). 그래서 "HTTPS만 쓴다"고 답하면 사실과 다릅니다.
App Store Connect에는 **애플 운영체제 밖의 표준 암호화를 쓴다**고 답합니다. 프랑스 암호화 신고서는 [프랑스에 배포할 때만](https://developer.apple.com/help/app-store-connect/reference/app-information/export-compliance-documentation-for-encryption) 필요합니다.
한국·일본·미국에만 내므로 지금은 필요 없습니다. 콘솔이 알려 주는 값을 그때 `Info.plist`에 넣습니다. 미국 쪽 신고 의무가 더 있는지는 확인하지 못했습니다.

## 5. 심사 메모 (영어)

두 스토어에 따로 붙여 넣습니다. 기능이 바뀌면 함께 고칩니다. 계정과 비밀번호는 콘솔에만 적습니다.
27-01-01에 앱(`0b149c5`)의 화면 이름·동작과 하나씩 대조했습니다. 샘플을 세 번째 기록할 때 저절로 열리는 PRO 화면, 나이 확인, 위치, PRO 스티커를 더했습니다.
App Store 메모 칸은 4,000바이트까지입니다([공식](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information), 아래 글은 약 2,800).

### App Store "App Review 정보 → 메모"

```text
Aromemo is a personal fragrance diary. No sign-in is needed: tap "Skip for now" or choose any
perfumes on the first screen.

HOW TO SEE EACH FEATURE
- Scent Character (Diary tab): appears once there are 15 logs and the oldest is at least 30 days old.
  To see it right away: log any perfume 15 times, then open one log > "..." > Edit this log, and move
  its time to 31 days ago. You can also open the attached sample
  backup in Settings > Open a backup file.
- Buy or skip?: add a perfume as a Sample and log it. You choose when to be asked (10 minutes to 24
  hours). Answer on the Today tab. The verdict appears after three answers for the same sample.
  The first two verdicts are free.
- PRO screen after a sample: in the free version it opens by itself after the third and each later
  log of the same sample. The log is already saved. Close it with the X and keep logging for free.
- Notifications: all off by default. In Settings > Notifications, turn on Diary reminder and set the
  time a few minutes ahead (it is skipped if you have already logged today). They are scheduled on
  the device; there is no push server.
- Backup: the file is encrypted on the device with a password you set, using standard AES-256.

PRO (auto-renewable subscriptions and one lifetime purchase)
- Open Settings > the PRO card. Purchases work without an account. "Restore purchase" is on the same
  screen, with links to the Terms of Use and Privacy Policy.
- PRO unlocks unlimited perfumes, all-time stats, the character details, PRO stickers, layering, and
  every verdict.

SIGN-IN (optional)
- It only links purchases to an account. The diary is never uploaded. Sign in with Apple is offered in
  every language; Google in every language; Naver and Kakao in Korean; LINE in Japanese.
- An account can be deleted in Settings, or on the web: https://aromemo.web.app/en/delete-account

AGE AND LOCATION
- Aromemo is for people aged 14 and older. Where US state law requires it, the app asks the App Store
  for the declared age range. If it is under 14, sign-in, usage counts, crash reports and the
  automatic PRO screen stay off. The age range itself is never stored or sent.
- Location is optional and only for the weather. Approximate coordinates go from the device straight
  to OpenWeather, never to our server. You can pick a city instead.

ADS
- This version contains no ads and no advertising SDK.

BRANDS
- The catalog names real perfumes only so users can identify what they wore. All bottle pictures are
  our own illustrations, with no logos or official photos. We are not affiliated with any brand, do
  not sell perfume, and have no affiliate or paid links. A perfume page may have a plain link to the
  brand's own official website. If a rights holder objects, we can replace a picture remotely.
```

제출 전에 메모의 화면 이름이 그때 앱과 같은지 봅니다. **Apple 로그인과 결제 문장은 그 기능이 실제로 들어간 뒤에만 씁니다.**

### Google Play "앱 액세스 권한" 안내

```text
No sign-in is required. All free features work without an account. On first launch, choose any perfumes
or tap "Skip for now".

To review PRO features: Settings > Sign in > Google, confirm you are 14 or older, and use the account
provided above. PRO is already active on it.

- Scent Character (Diary tab) appears once there are 15 logs and the oldest is at least 30 days old.
  To see it right away: log any perfume 15 times, then open one log > "..." > Edit this log, and move
  its time to 31 days ago.
- Buy or skip?: add a perfume as a Sample and log it, choose when to be asked (10 minutes to 24 hours),
  and answer on the Today tab. The verdict appears after three answers.
- Without PRO, the PRO screen opens by itself after the third and each later log of the same sample.
  The log is already saved. Close it with the X and keep logging for free.
- Notifications are off by default and scheduled on the device only (Settings > Notifications).
  "Right on time" is optional: it opens the phone's own alarm permission screen.
- Sign-in options depend on the app language: Google (all), Naver and Kakao (Korean), LINE (Japanese).
- This version contains no ads and no advertising SDK.
```
