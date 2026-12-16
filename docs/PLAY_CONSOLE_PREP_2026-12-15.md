# Play 콘솔 입력 준비 (2026-12-15)

Google Play 개발자 계정을 만든 뒤 "앱 콘텐츠" 메뉴에 그대로 옮겨 적을 답변 초안입니다.
스토어 문구는 `docs/STORE_LISTING_2026-12-08.md`에 있습니다.

- 기준: 커밋 `815c53f`의 실제 동작 + **출시 때 켜질 RevenueCat 결제와 실제 AdMob 광고**.
  패키지·권한·서버 함수가 바뀌면 이 문서부터 다시 확인합니다.
- 콘솔 화면은 아직 보지 못했습니다. 질문 문구와 순서는 다를 수 있습니다.
- ⚠️ 표시는 공식 자료만으로 정해지지 않아 제가 판단한 항목입니다. 제출 전에 한 번 더 봅니다.

## 0. 계정 만들기 (12-16 추가)

| 항목 | 답 |
| --- | --- |
| 계정 유형·결제 프로필 | **개인**(조직 아님. 이유: `docs/IRREVERSIBLE_DECISIONS.md`) |
| 개발자 이름 | 상호나 브랜드 이름 가능. 실명은 따로 표시됨 |
| 판매자(Trader) 신고 | **판매자**. 유럽에도 배포하고 결제·광고 수익이 있음 |
| 공개되는 정보 | 실명, 전체 주소, 이메일, 전화번호 |
| 비공개 테스트 | 12명 이상, 14일 연속 |

## 1. 앱 콘텐츠 답변

| 항목 | 답 | 이유·메모 |
| --- | --- | --- |
| 개인정보처리방침 | `https://aromemo.web.app/ko/privacy` | 페이지 위에서 영어·일본어로 바꿀 수 있음 |
| 광고 | **예, 광고 있음** | 배너 광고 SDK 사용. 스토어에 "광고 포함"이 표시됨 |
| 광고 ID 사용 | **예** — 광고, 분석, 사기 방지 | 앱에 `AD_ID` 권한이 들어 있음(광고 SDK가 추가) |
| 로그인 세부정보(심사용) | 로그인 없이 쓸 수 있음 + **PRO를 열어 볼 방법 안내** | 아래 4장. 유료 기능도 심사자가 볼 수 있게 안내해야 함 |
| 타겟층 | **만 18세 이상만** | 12-15 결정. 약관의 "만 14세 이상"보다 높게 잡은 것은 맞춤형 광고 때문 |
| 콘텐츠 등급 설문 | 폭력·성·도박·약물 없음, 사용자끼리 대화·공유 없음, 위치를 다른 사용자와 공유하지 않음, **디지털 상품 구매 있음** | 질문은 콘솔에서 확인 |
| 뉴스·금융·건강·정부 앱 | 모두 해당 없음 | 콘솔에 질문이 나오면 |
| 권한 신고 | 예상 없음 | 위치는 "대략적 위치", 앱을 쓰는 동안만. 사진은 시스템 사진 선택기라 권한 없음. AAB를 올렸을 때 콘솔이 요구하면 확인 |

## 2. 데이터 보안 양식

### 2-1. 전체 질문

| 질문 | 답 | 근거 |
| --- | --- | --- |
| 사용자 데이터를 수집하거나 공유하나요? | **예** | SDK가 보내는 것도 앱의 수집으로 봄 |
| 전송할 때 모두 암호화하나요? | **예** | 앱은 HTTPS만 허용(`usesCleartextTraffic="false"`). AdMob·RevenueCat 공식 문서도 전송 암호화를 명시 |
| 계정을 만들 수 있나요? | **예** — 다른 서비스 계정으로 로그인(OAuth) | Google·카카오·네이버·LINE |
| 계정 삭제 주소 | `https://aromemo.web.app/ko/delete-account` | 앱 안 삭제 + 앱 없이 이메일 요청, 둘 다 안내됨 |
| 계정은 두고 일부 데이터만 삭제 요청할 수 있나요? | **예**(이메일) ⚠️ | 방침 7번에 이메일 삭제 요청이 있음. 광고 SDK가 모은 정보는 Google 설정에서 관리 |
| 독립 보안 검토 | 받지 않음 | 선택 항목 |

### 2-2. 선택할 데이터 유형

"공유"는 **처리를 맡긴 회사가 아닌 곳**으로 보내는 것입니다. Firebase와 RevenueCat은 우리 대신 처리하는 회사라 공유가 아니고,
AdMob은 Google이 광고에 직접 쓰므로 공유로 적습니다.
"필수"는 사용자가 끌 수 없다는 뜻입니다. 무료 사용자에게는 광고 SDK가 항상 동작하므로 광고 쪽 항목은 모두 필수입니다.

| 데이터 유형 | 수집 | 공유 | 필수/선택 | 목적 | 어디서 나오나 |
| --- | --- | --- | --- | --- | --- |
| 대략적인 위치 | ✅ | ✅ | 필수 | 앱 기능, 광고, 분석, 사기 방지 | AdMob이 IP로 추정. 위치를 허용하면 약 1km로 반올림한 좌표가 OpenWeather로 감 |
| 이름 | ✅ | — | 선택 | 계정 관리 | Google 로그인 때 Firebase가 저장 |
| 이메일 주소 | ✅ | — | 선택 | 계정 관리 | 위와 같음. 카카오·네이버·LINE에는 요청하지 않음 |
| 사용자 ID | ✅ | — | 선택 | 계정 관리, 앱 기능 | Firebase 계정 번호, 소셜 회원 식별자, 로그인 계정의 결제 ID |
| 기타 정보(개인 정보) ⚠️ | ✅ | — | 선택 | 계정 관리 | Google 프로필 사진의 **주소**. 사진 파일을 받지 않으므로 "사진" 대신 여기에 적음 |
| 구매 내역 | ✅ | — | 필수 | 앱 기능, 분석 | RevenueCat. 공식 안내가 "필수, 앱 기능 + 분석"으로 적으라고 함 |
| 앱 상호작용 | ✅ | ✅ | 필수 | 광고, 분석, 사기 방지 | AdMob: 앱 실행, 탭, 광고 조회 |
| 비정상 종료 로그 | ✅ | ✅ | 필수 | 분석, 광고, 사기 방지 | AdMob이 자동 수집. Crashlytics는 사용자가 켤 때만이지만, 하나라도 필수면 필수로 적음 |
| 진단 | ✅ | ✅ | 필수 | 분석, 광고, 사기 방지 | AdMob: 실행 시간, 멈춤 비율, 전력 사용 |
| 기기 또는 기타 ID | ✅ | ✅ | 필수 | 앱 기능, 광고, 분석, 사기 방지 | AdMob: 광고 ID, 앱 세트 ID. Firebase 설치 ID. 비로그인 사용자의 RevenueCat 익명 ID ⚠️ |

모든 항목에서 "일시적으로만 처리(ephemeral)"는 **아니요**로 답합니다. OpenWeather는 요청 내용을 저장하지 않는다고 밝혔지만,
같은 "대략적인 위치"에 AdMob 몫이 섞여 있어 전체를 일시 처리라고 할 수 없습니다.

### 2-3. 선택하지 않을 데이터 유형

| 데이터 유형 | 이유 |
| --- | --- |
| 정확한 위치 | 권한을 요청하지 않음(`ACCESS_COARSE_LOCATION`만) |
| 사진, 기타 사용자 제작 콘텐츠(일기·메모) | 기기에만 저장. 공유 카드는 사용자가 직접 보낼 때만 나감 |
| 파일 및 문서 | 백업 파일은 사용자가 고른 곳에만 저장 |
| 인앱 검색 기록 | 검색은 기기 안에서만 처리 |
| 결제 정보(카드 번호 등) | Google Play가 처리. 앱과 RevenueCat은 받지 않음 |
| 전화번호, 주소, 연락처, 건강, 메시지, 캘린더, 설치된 앱, 웹 방문 기록 | 다루지 않음 |

## 3. 제출 전에 다시 확인할 것

1. **카카오·네이버·LINE SDK**: 이 회사들의 Play 데이터 보안 안내를 검색했지만 찾지 못했습니다.
   SDK가 기기 정보를 따로 보낸다면 위 "기기 또는 기타 ID"에 이미 들어가지만, 공유 여부는 확인이 필요합니다.
2. **스토어용 빌드의 권한 목록**: 표는 테스트 APK `815c53f`로 확인했습니다. AAB를 만든 뒤 다시 봅니다.
3. ~~개인정보처리방침 보완~~ → 12-15 반영: "만 14세 미만"이라고 답한 기기에는 맞춤형이 아닌 광고만 요청하고,
   그 답은 기기에만 저장하며 Google에 아동 취급 설정을 전달한다는 내용(3개 언어).
4. 방침·데이터 보안 양식·스토어 문구 세 곳이 서로 맞는지 마지막에 함께 봅니다.

## 4. 심사자가 PRO를 볼 방법

Google은 유료 기능이 있으면 심사자가 **제한 없이 열어 볼 수 있는 방법**을 영어로 안내하라고 합니다.
안내는 언제나 쓸 수 있고 2단계 인증 없이 동작해야 합니다.

- 기본안: 심사 전용 Google 계정을 하나 만들고, RevenueCat에서 그 계정에 `pro` 권한을 직접 줍니다.
  심사자는 그 계정으로 로그인하면 PRO가 열립니다.
- 남은 일: RevenueCat 가입 뒤 이 방식으로 앱의 PRO가 실제로 열리는지 시험합니다(아직 확인 안 됨).
  Google 계정이 낯선 기기에서 본인 확인을 요구할 수 있어 그 대비도 필요합니다.
- 계정 비밀번호는 Play 콘솔에만 적고 Git·채팅에는 넣지 않습니다.

콘솔에 넣을 안내문 초안:

```text
No sign-in is required. All free features work without an account.
On first launch, finish the short onboarding to reach the home screen.

To review PRO features (no ads, unlimited collection, layering, all-time stats):
1. Open Settings and tap Sign in, then choose Google.
2. Confirm that you are 14 or older when asked.
3. Use the account provided above. PRO is already active on it.
```

## 5. 근거

- 데이터 보안 양식의 정의: https://support.google.com/googleplay/android-developer/answer/10787469
- 앱 콘텐츠 준비: https://support.google.com/googleplay/android-developer/answer/9859455
- 심사용 로그인 정보 요건: https://support.google.com/googleplay/android-developer/answer/15748846
- 계정 삭제 요건: https://support.google.com/googleplay/android-developer/answer/13327111
- AdMob SDK 데이터 공개: https://developers.google.com/admob/android/privacy/play-data-disclosure
- Firebase SDK 데이터 공개: https://firebase.google.com/docs/android/play-data-disclosure
- RevenueCat 데이터 보안 안내: https://www.revenuecat.com/docs/platform-resources/google-platform-resources/google-plays-data-safety
