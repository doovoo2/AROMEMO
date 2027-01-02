# 출시 전 개인정보 답안 초안

2026-12-26 기준. A1에서 광고 요청과 SDK 초기화를 막고, N2에서 두 선택 동의를 연결한 정식 모바일 빌드를 전제로 한다. 기존 광고 전제의 답안을 그대로 옮기지 않는다. 이 문서는 콘솔 제출이나 운영 설정 확인 결과를 뜻하지 않는다.

## 1. 이번 변경에 해당하는 답

| 전송 내용 | Google Play 데이터 보안 | App Store 개인정보 표시 |
| --- | --- | --- |
| 동의한 사용 단계와 앱을 처음 연 주, Android 또는 iOS, 앱 언어, 앱 주 버전 | 앱 활동 → 앱 상호작용, 수집 예, 선택, 분석, 일시 처리 아니요 | 사용 데이터 → 제품 상호작용, 분석. 아래 로그 조건을 충족하면 사용자와 연결 안 됨 |
| 35일 안에 구매함 | 금융 정보 → 구매 내역, 분석. 이 전송은 선택이지만 RevenueCat과 합친 답은 필수 | 구매 항목 → 구매 내역, 분석. 결제 시스템과 합친 답은 사용자와 연결됨 |
| 별도로 동의한 오류 보고 | 앱 정보 및 성능 → 비정상 종료 로그, 진단. 선택, 분석, 일시 처리 아니요. 설치 UUID는 기기 또는 기타 ID에도 반영 | 진단 → 충돌 데이터, 기타 진단 데이터 및 식별자 → 기기 ID. 앱 기능과 분석. 설치 단위로 연결할 수 있어 보수적으로 연결됨 |

- **공식 기준**. [Google Play 데이터 보안 안내](https://support.google.com/googleplay/android-developer/answer/10787469?hl=en)는 기기 밖으로 보내는 처리를 조사하고, 지시받은 처리업체에만 제공하는 경우 공유 예외를 인정한다. [Apple 개인정보 표시 기준](https://developer.apple.com/app-store/app-privacy-details/)은 실시간 요청 처리에 필요한 시간보다 오래 접근 가능한 데이터와 SDK의 처리도 본다. 선택 동의와 합계 저장만으로 신고를 생략하지 않는다.
- **구현을 적용한 판단**. 이 집계는 분석 목적이다. Google이 위탁 범위에서만 처리하면 Play 공유 아니요. 타사 광고·광고 측정용 결합이나 데이터 중개업체 제공이 없으면 Apple 추적 아니요. 두 조건은 실제 계약과 연동 설정을 기준으로 다시 확인한다. Apple의 연결 안 됨은 수집 전에 식별자를 빼고 IP·접속 기록·다른 자료로 재연결하지 않는 경우에 한한다.
- 첫 검색의 결과가 없었다는 사실만 보낸다. 검색 내용·검색 이력, 일기·사진·향수·도시·좌표, 계정·설치 번호, 정확한 시각은 집계 요청에 없다. 검색어를 수집하지 않으므로 앱 내 검색 기록 유형을 추가하지 않는 판단은 **추론**이다. 작은 집단이나 접속 로그를 통한 연결 가능성은 별도 확인 대상이다.
- 합계의 만료 기준은 처음 연 ISO 주의 월요일 00시 UTC에서 13개월 뒤다. [Firestore TTL](https://firebase.google.com/docs/firestore/ttl)에 따르면 통상 만료 뒤 24시간 안에 삭제되며 시각은 보장되지 않는다. 철회하면 기기에서 대기 중인 단계도 지운다. 이미 합친 숫자에서 개인 기록만 찾아 지울 수 없다.
- Crashlytics의 설치 식별자와 오류 정보는 집계와 별개다. [Firebase 개인정보 처리 안내](https://firebase.google.com/support/privacy)에 따르면 90일 뒤 삭제 절차가 시작된다. [Flutter Crashlytics 안내](https://firebase.google.com/docs/crashlytics/flutter/customize-crash-reports)에 따라 기존 자동 수집 중지는 다음 실행에 적용된다. 만 14세 미만이라고 답하면 두 기능을 끄고 동의 창과 두 설정을 숨긴다.

## 2. 앱 전체 답안

Play에서 수집 예, 전송 중 암호화 예(HTTPS), 외부 계정 로그인으로 계정 생성 가능, 삭제 방법은 앱 설정과 [계정 삭제 안내](https://aromemo.web.app/ko/delete-account), 방침은 [개인정보처리방침](https://aromemo.web.app/ko/privacy)이다. 일부 데이터 삭제 요청은 이메일로 접수한 후 실제 처리 범위를 확인해야 한다. 독립 보안 검토를 받았다고 표시할 근거는 없다. 광고 표시와 광고 목적의 답은 A1 통합본에서 광고 통신이 없는 조건에서 아니요다.

| 유형 | Play에서 수집하는 목적과 선택 여부 | Apple에서 수집하는 목적과 연결 여부 |
| --- | --- | --- |
| 이름, 이메일 | 선택 로그인, 계정 관리 | 연락처 정보, 앱 기능, 연결됨. 실제 제공되는 로그인 수단에 한함 |
| 사용자 ID, 소셜 회원 번호, 로그인에 연결된 결제 ID | 선택 로그인, 계정 관리·앱 기능 | 사용자 ID, 앱 기능, 연결됨 |
| Google 프로필 사진 주소 | 기타 개인정보, 선택, 계정 관리로 분류하는 안 | 기타 데이터, 앱 기능, 연결됨으로 분류하는 안. URL만 보관하는지 확인 |
| 구매 내역 | 필수, 앱 기능·분석, 일시 처리 아니요 | 구매 내역, 앱 기능·분석, 연결됨 |
| 앱 상호작용 | 위의 집계만 있으면 선택, 분석 | 제품 상호작용, 분석, 위의 조건부 연결 안 됨 |
| 비정상 종료 로그와 진단 | 위의 오류 보고만 있으면 선택, 분석 | 충돌 및 기타 진단 데이터, 앱 기능·분석, 연결됨으로 보는 안 |
| 기기 또는 기타 ID | Firebase 설치 ID 등, 필수, 앱 기능. 오류 보고에 쓰이면 분석도 포함 | 기기 ID, 앱 기능·분석, 연결됨으로 보는 안 |
| 대략적인 위치 | 기기에서 날씨 API로 보내는 좌표는 선택, 앱 기능, 일시 처리. IP 기반 국가 등을 상시 처리·보관하면 전체 답은 필수, 일시 처리 아니요로 변경하고 실제 목적 추가 | 실시간 날씨 처리만이면 수집 제외 가능. IP에서 추정한 국가 등을 보관하면 대략적인 위치, 앱 기능 또는 분석, 식별자와 결합 시 연결됨 |

- [Firebase Android](https://firebase.google.com/docs/android/play-data-disclosure) 및 [Firebase Apple](https://firebase.google.com/docs/ios/app-store-data-collection) 문서에서 설치 ID, Remote Config의 기기·지역 관련 정보와 Crashlytics 진단 항목을 확인했다. Firebase Auth 및 소셜 로그인은 선택이다. 카카오·네이버·LINE에는 회원 식별자만 요청한다. Firebase Hosting 방문 로그와 집계 함수의 로그는 별개다.
- [RevenueCat Play 안내](https://www.revenuecat.com/docs/platform-resources/google-platform-resources/google-plays-data-safety) 및 [Apple 안내](https://www.revenuecat.com/docs/platform-resources/apple-platform-resources/apple-app-privacy)에 따라 구매 내역을 포함한다. 앱은 로그인과 연결 가능한 결제 ID를 사용한다. IP 기반 국가 추정, 고객 속성, 광고 ID, 외부 연동은 콘솔 및 실기기에서 미확인이다. 직접 결제 카드 번호를 받지 않는다.
- [OpenWeather 방침](https://openweather.co.uk/privacy-policy)에 따르면 API 요청 매개변수, IP와 사용자 에이전트는 저장하지 않는다. 날씨 좌표는 기기에서 직접 전송한다. Android는 대략적 위치 권한만 사용한다. 좌표의 자릿수만으로 Play의 정밀도 분류를 확정할 수 없어 최종 기기별 정확도와 도시 선택 경로를 확인한다. 다른 SDK가 보관하는 국가 정보도 합쳐 판단한다.
- 위 표는 각 유형별 제안이다. 위탁 외 목적 이용, 소셜 로그인, 사용자가 직접 요청한 외부 전송 등은 Play 공유 예외 요건과 대조한다. 제3자 제공이나 추적은 계약과 최종 바이너리를 확인하기 전 일괄 확정할 수 없다. 광고 ID 권한, iOS 개인정보 보고서·추적 관련 설정, 광고 SDK 자동 시작, 다른 SDK가 추가로 보내는 기기 정보·이벤트를 특히 확인한다.

- **제출 직전에 확인(27-01-03)**: 운영 노트에서 RevenueCat으로 이용자 수·구매·매출 합계를 봅니다. 구매 내역에는 이미 "분석"이 있습니다. 이용자 수는 결제 ID(비로그인은 익명 ID)로 세므로 사용자 ID와 기기 또는 기타 ID의 목적에도 "분석"을 더할지 RevenueCat의 두 안내를 다시 열어 정합니다. 익명 ID는 로그인하지 않은 사람에게도 생기므로 "선택"이라는 답도 함께 봅니다.

## 3. 배포 전 확인 사항

아래 작업은 실행하지 않았다. 실제 프로젝트와 승인 범위를 확인한 뒤 별도로 진행한다.

1. **로그 보관 확인 전 정식 전송 보류**. [Cloud Run 요청 로그](https://docs.cloud.google.com/run/docs/logging)는 자동 생성될 수 있고 [LogEntry](https://docs.cloud.google.com/logging/docs/reference/v2/rest/v2/LogEntry)에는 IP·URL·시각을 담을 수 있다. 함수 코드에서 로그를 쓰지 않는 것만으로 IP의 일시 처리만 보장할 수 없다. 실제 2세대 함수 서비스 이름을 확인해 [로그 라우팅](https://docs.cloud.google.com/logging/docs/routing/overview)의 `_Default`와 별도·상위 내보내기 대상에서 이 함수의 요청 로그 저장을 제외할 수 있는지 검증한다. 예시 필터는 `resource.type="cloud_run_revision" AND resource.labels.service_name="countusage" AND log_id("run.googleapis.com/requests")`이다. 테스트 프로젝트에서 정상·거부·오류 요청을 넣고 다른 자동 로그, 추적 및 감사 기록도 확인한다. 플랫폼 내부 처리 자체가 사라지는 것은 아니다. 저장된다면 전송을 보류하고 고지와 스토어 답을 다시 검토한다.
2. **되돌리기 어려움**. 새 데이터베이스의 [Firestore 위치](https://firebase.google.com/docs/firestore/locations)는 만든 뒤 바꿀 수 없다. 기존 기본 DB와 위치를 먼저 확인한다. 함수 리전은 서울이다. DB 위치와 국외 처리 범위는 별도 미확인이다. 위치 선택은 이번 작업에서 확정하지 않는다.
3. [Firestore 규칙](https://firebase.google.com/docs/firestore/security/get-started)은 클라이언트 전체 차단이다. 운영 중인 다른 컬렉션의 규칙과 인덱스가 있다면 덮어쓰기 전에 검토한다. 서버 Admin SDK의 별도 IAM 권한을 확인한다. [인덱스 JSON 형식](https://firebase.google.com/docs/firestore/query-data/configure-indexes-json)으로 연결한 `usage.expiresAt` TTL이 실제로 활성 상태인지 확인한다. **되돌리기 어려움**. TTL을 켜면 기존 만료 문서도 삭제 대상이며 삭제 비용이 생긴다. 만료 시각과 정책 적용 상태를 함께 확인한다.
4. [Firebase callable SDK](https://firebase.google.com/docs/functions/callable)가 로그인·설치 관련 토큰을 붙일 수 있어 앱은 [공식 HTTPS 호출 형식](https://firebase.google.com/docs/functions/callable-reference)을 직접 사용한다. 프로젝트에서 토큰 없이 호출 가능한지, 금지 필드 거절, 주별 합계와 만료일을 확인한다. 서버는 버전 1만 받는다. 주 버전을 올릴 때 허용 목록을 먼저 검토한다. 테스트 APK와 비공개 테스트는 창과 저장만 시험한다.
5. 허용 목록, 과거 60주부터 다음 주까지의 범위, 최대 인스턴스 2개·동시 요청 8개·제한 시간 10초를 적용했다. 공개 함수라 정상 모양의 반복 호출을 구분할 수 없다. 예산 경보와 호출·쓰기 급증 지표를 설정하고, 이상 시 호출 중지와 할당량 조정 절차를 정한다. 경보는 지출 상한이 아니다. 식별자 없이 중복을 피하려고 연결 후 본문 전송 직전에 기기에 보낸 단계로 기록한다. 연결 전 실패는 재시도하고 그 뒤 실패하면 집계가 누락될 수 있다.
6. 동의 화면은 사용 숫자와 오류 보고를 각각 거절할 수 있게 한다. 목적, 항목, 보관 기간, 거절해도 불이익 없음과 철회 방법을 선택 전에 볼 수 있게 한다. [개인정보 보호법 제15·16·22·22조의2](https://www.law.go.kr/lsLinkCommonInfo.do?lsJoLnkSeq=1006183947) 및 [제28조의8](https://law.go.kr/lsLinkCommonInfo.do?chrClsCd=010202&lsJoLnkSeq=1029331979)을 확인했다. 선택 집계의 개인정보 해당 여부, 실제 처리국·수탁 범위와 오류 보고를 포함한 별도 국외 이전 동의 필요성은 **미확인**이다. 계약 이행에 필요하다는 근거를 선택 분석에 자동 적용하지 않는다. 배포 전에 이 판단에 맞춰 화면과 방침을 확정한다.
