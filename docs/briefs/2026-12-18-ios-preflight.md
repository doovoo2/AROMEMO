# Aromemo iOS 전환 사전 점검

2026-12-18 · 기준 커밋 `2c0991d` · Flutter 3.50.1 / Dart 3.14.0 · Windows

**첫 Mac 빌드 전에 Firebase 버전을 맞추고, Android에서도 발생할 수 있는 PRO 판정 문제를 먼저 고친다.** Flutter 화면과 로컬 저장소는 그대로 활용할 수 있다. iOS 전환의 주된 작업은 네이티브 기능 연결, 계정·결제·광고 설정, 백업 정책 검증이다. 현재 상태로 양쪽에 동일한 기능을 제공할 수는 없다.

이번 작업은 코드 점검이다. 앱·서버·패키지·서명 설정을 변경하지 않았다. 아래에서 ‘재현’은 Windows Flutter 테스트, ‘코드 확인’은 소스와 설치한 패키지 대조, ‘Mac 확인’은 아직 실행하지 않은 항목을 뜻한다.

## 1. 먼저 해결할 문제

### 첫 빌드 · Firebase iOS SDK 버전 충돌 — 코드 확인

[Runner 프로젝트](<D:/Fragrance Diary/ios/Runner.xcodeproj/project.pbxproj:661>)는 Flutter가 생성하는 Swift 패키지를 참조한다. [잠금 파일](<D:/Fragrance Diary/pubspec.lock:364>)과 같은 버전의 설치된 플러그인에서 `ios/<플러그인>/Package.swift`를 직접 대조했다.

| Flutter 패키지 | 잠긴 버전 | 같은 firebase-ios-sdk에 요구하는 버전 | 선언 행 |
| --- | --- | --- | --- |
| firebase_core | 5.2.0 | 13.2.0 고정 | 11, 22 |
| cloud_functions | 7.1.0 | 13.2.0 고정 | 10, 21 |
| firebase_auth | 7.1.0 | 13.2.0 고정 | 11, 22 |
| firebase_crashlytics | 6.1.0 | 13.2.0 고정 | 10, 21 |
| firebase_remote_config | 7.2.0 | 13.3.0 이상, 14.0.0 미만 | 19 |

[SwiftPM의 버전 선택 규칙](https://docs.swift.org/package-manager/PackageDescription/PackageDescription.html)에 따르면 이 다섯 선언을 그대로 함께 적용할 수 없다. Windows에서 생성된 플러그인 목록의 iOS SwiftPM 플래그는 꺼져 있다. Mac에서 실제로 선택되는 방식과 Xcode 오류는 미확인이다.

- FlutterFire 패키지 중 변경 폭이 작고 같은 SDK 버전을 허용하는 조합을 별도 브랜치에서 찾는다. 로컬 캐시의 `Package.swift`를 직접 고치면 새 환경에서 재현되지 않는다. 잠금 파일 변경 전후에 Android 인증·날씨·오류 보고를 다시 시험한다.
- Mac에서 실제 생성된 패키지, Xcode 의존성 해석 결과와 `Package.resolved`를 대조한다. CocoaPods를 쓰는 경우에는 현재 없는 Podfile과 xcconfig 연동, 아래의 Crashlytics 실행 경로까지 확인한다. [Flutter 패키지 관리 안내](https://docs.flutter.dev/packages-and-plugins/swift-package-manager/for-app-developers)
- 설치 목록에는 iOS 플러그인 19개가 있다. 네이티브 빌드 대상 18개 모두 Swift 패키지와 podspec이 있고, 직접 선언한 iOS 최소 버전은 Runner의 15.0 이하다. 하위 SDK 전체의 호환성은 Mac에서 판정한다.

### 데이터 보호 · 결제 검증 실패 때 컬렉션이 풀림 — 3개 조건에서 재현

[결제 응답 변환](<D:/Fragrance Diary/lib/core/billing/billing_service.dart:62>)은 서명 검증 실패나 해석할 수 없는 만료 시각을 비활성 스토어 응답으로 돌려준다. [무료 확정 판정](<D:/Fragrance Diary/lib/data/pro_membership.dart:78>)이 참이 되고, [컬렉션 정리](<D:/Fragrance Diary/lib/state/providers.dart:583>)가 실행된다. [기존 테스트](<D:/Fragrance Diary/test/billing_test.dart:258>)는 PRO가 꺼지는지만 확인한다.

**재현 방법** · 기존 모의 결제 서비스에 PRO와 향수 8개를 설정한다. 활성 권한이 있지만 ① 검증 실패 ② 잘못된 만료 날짜 ③ 과거 만료일이 담긴 응답을 각각 전달해 새로고침한다. 세 경우 모두 무료로 확정돼 최근 5개만 남고 3개가 해제 목록으로 이동했다. 일기·사진을 삭제하는 경로는 없다. 모의 결제와 테스트 저장소에서 확인했고 실계정은 사용하지 않았다.

**수정 기준** · 검증 실패와 모순된 응답은 재확인 대기로 분류한다. 유료 기능 허용 여부와 컬렉션 정리 여부를 분리한다. 신뢰할 수 있는 무료 응답을 받기 전에는 기존 목록을 유지한다. 정상 만료 때 최신 5개 유지, 재구독 때 복원, 오프라인·계정 전환·중복 응답도 함께 검증한다. [RevenueCat 검증 결과](https://www.revenuecat.com/docs/customers/trusted-entitlements)

### 개인정보 · 자동 클라우드 백업 안내와 iOS 기본 동작 — 코드 확인, 실기기 검증 필요

[설정 안내](<D:/Fragrance Diary/lib/features/settings/settings_sheet.dart:492>)는 3개 언어 모두 자동 클라우드 백업이 꺼져 있다고 표시한다. [Android 설정](<D:/Fragrance Diary/android/app/src/main/AndroidManifest.xml:10>)에는 백업 제한이 있다. [저장소](<D:/Fragrance Diary/lib/data/store/open_diary_store_io.dart:23>)는 SQLite와 사진을 Application Support에 두고, 열기 실패 시 환경설정 저장소를 쓴다. iOS 쪽에 시스템 백업 제외 처리가 보이지 않는다.

[Apple 파일 시스템 안내](https://developer.apple.com/library/archive/documentation/FileManagement/Conceptual/FileSystemProgrammingGuide/FileSystemOverview/FileSystemOverview.html)에 따르면 Application Support와 환경설정은 기본 백업 대상이다. 기기 설정에 따라 일기·사진이 OS 백업에 포함될 수 있다. 실제 업로드 여부는 확인하지 않았다. 운영자 서버 전송과 기기 소유자의 OS 백업을 구분해야 한다.

- 기존 안내를 유지하려면 DB와 WAL·SHM, 사진, 대체 저장본, 환경설정까지 확인한다. 디렉터리 재생성·백업 복원 뒤에도 제외 상태가 유지되는지 빈 테스트 기기에서 검증한다. 제외가 어려운 값은 저장 위치와 안내 문구를 함께 검토한다.
- [기기 키 보호](<D:/Fragrance Diary/lib/core/secure_storage_codec.dart:37>)는 키가 다르거나 키체인을 읽지 못하면 잠금 상태를 유지한다. 키가 '없음'으로 확인되면(새 iPhone으로 옮긴 경우 등) 다시 받을 수 있는 캐시만 지우고 새 키를 만든다(12-18 검수 반영). [Runner 권한](<D:/Fragrance Diary/ios/Runner/Runner.entitlements:4>)과 서명된 실제 권한을 비교한다. 첫 설치·잠금 해제·재설치·타 기기 복원 때 Keychain과 기존 설정이 엇갈려도 키를 덮어쓰거나 기록이 사라지지 않아야 한다. [잠금 안내](<D:/Fragrance Diary/lib/app.dart:35>)도 확인한다.

## 2. iOS에서 현재 빠지는 기능

[Android 구현](<D:/Fragrance Diary/android/app/src/main/kotlin/com/aromemo/app/MainActivity.kt:55>)은 `com.fragrancediary/native`에서 6개 메서드를 처리한다. [AppDelegate](<D:/Fragrance Diary/ios/Runner/AppDelegate.swift:13>)는 자동 생성 플러그인만 등록하고 [SceneDelegate](<D:/Fragrance Diary/ios/Runner/SceneDelegate.swift:4>)에는 추가 구현이 없다. Swift에 필요한 동작은 5개다. 나머지 `sdkInt`는 Android 광고 배너 판단에만 쓰인다.

| 기능과 근거 | 지금의 동작 | iOS 완료 기준 |
| --- | --- | --- |
| [위치·지역명](<D:/Fragrance Diary/lib/data/weather_fetcher_stub.dart:54>) | `getCoarseLocation`과 `reverseGeocode`가 없다. 유효한 날씨 키가 있으면 자동 위치 실패 시 서울을 사용하고, 수동 도시는 별도 경로로 조회할 수 있다. | 앱 사용 중 위치 권한 문구와 요청 시점, 대략적 위치·거부·시간 초과·늦은 허용을 검증한다. 시·구 변환에서 외부 전송 여부를 점검한다. 좌표는 기존처럼 소수 둘째 자리로 반올림해 기기에서 OpenWeather로만 보낸다. 운영자 서버·로그·오류 보고에는 넣지 않는다. |
| [카드 공유](<D:/Fragrance Diary/lib/core/card_share_stub.dart:12>) | `sharePng` 미구현으로 공유 실패를 반환한다. [화면](<D:/Fragrance Diary/lib/widgets/scent_share_sheet.dart:110>)에는 저장 실패로 표시된다. | 기록·통계 카드의 PNG와 문구를 공유한다. 취소와 오류를 분리하고 iPad 팝오버 기준 위치, 큰 이미지 메모리, 임시 파일 정리를 확인한다. |
| [파일 백업](<D:/Fragrance Diary/lib/features/settings/diary_file_buttons.dart:21>) | iOS에서 암호화 파일 버튼이 숨겨진다. JSON 복사·불러오기는 남아 있다. | `saveDiaryFile`과 `openDiaryFile`을 파일 선택기에 연결한다. [기존 형식](<D:/Fragrance Diary/lib/data/diary_archive.dart:16>)을 유지하고 양방향 .aromemo 복원, 취소·오입력·변조·용량 초과·중복 요청을 확인한다. |
| [배너 판단](<D:/Fragrance Diary/lib/core/ads/ads_service_io.dart:121>) | `sdkInt` 실패 시 일반 배너 경로로 떨어질 수 있다. 현재 iOS 광고 자체는 꺼져 있다. | Android SDK 버전 검사는 Android에 한정하고 iOS 배너 크기와 안전 영역을 별도로 시험한다. |

특히 [파일 전달 코드](<D:/Fragrance Diary/lib/features/settings/diary_file_buttons.dart:115>)는 절대 경로 대신 임의 파일 이름만 보낸다. 설치된 path_provider_foundation의 `getTemporaryPath()`는 `NSCachesDirectory`를 쓴다. Swift도 같은 디렉터리를 찾아야 한다. [Android 파일 처리](<D:/Fragrance Diary/android/app/src/main/kotlin/com/aromemo/app/BackupDocuments.kt:18>)와 동일하게 파일명·경로·64 MiB 한도를 검사하고, 복사 완료 뒤 결과를 한 번만 반환한다. 실패하거나 취소하면 기존 기록을 유지한다.

## 3. 로그인·계정 삭제·결제·광고

### 인증과 서버

- [Firebase 초기화](<D:/Fragrance Diary/lib/core/firebase_startup.dart:4>)는 iOS를 지원한다. [인증 연결](<D:/Fragrance Diary/lib/core/auth/firebase_auth_backend.dart:95>)은 Android 외 플랫폼에서 즉시 미지원 상태를 돌려준다. [로그인 화면](<D:/Fragrance Diary/lib/features/auth/login_screen.dart:177>)과 [설정](<D:/Fragrance Diary/lib/features/settings/settings_sheet.dart:224>)에서 소셜 버튼이 빠진다. 현재는 게스트로 진입할 수 있다.
- [언어별 제공자](<D:/Fragrance Diary/lib/data/auth_user.dart:20>)에 맞춰 iPhone 한국어는 Google·Apple·네이버·카카오, 일본어는 Google·Apple·LINE, 영어는 Google·Apple을 시험한다. 만 14세 확인, 로그인 취소, 외부 앱 미설치, 앱 복귀, 재시작, 로그아웃도 포함한다. 아이패드에서 Apple 버튼을 보일지 제품 규칙과 기기 지원 범위를 대조한다.
- [Info.plist](<D:/Fragrance Diary/ios/Runner/Info.plist:29>)에 소셜 URL 스킴과 외부 앱 조회 설정이 없다. Google의 [iOS 설정](https://pub.dev/packages/google_sign_in_ios), 카카오·네이버·LINE의 콜백과 Scene 복귀를 각각 점검한다. 설치된 네이버 플러그인은 등록할 때 필요한 설정이 빠지면 초기화를 건너뛴다. 서버 전용 비밀값을 앱에 옮기지 않는다.
- [Apple 계정 식별](<D:/Fragrance Diary/lib/core/auth/firebase_auth_backend.dart:124>), 지원 판정, 로그인·재인증·탈퇴 처리가 미완성이다. Sign in with Apple 권한도 없다. [서버 탈퇴 함수](<D:/Fragrance Diary/functions/src/index.ts:86>)의 일반 분기는 최근 인증을 확인하고 결제 고객과 Firebase 계정을 삭제한다. 현재 Apple 토큰 해제 단계는 없다. 새 인증 코드로 해제하고 중간 실패·재시도 때 다른 계정을 삭제하지 않는지 확인한다. [Apple 탈퇴 안내](https://developer.apple.com/support/offering-account-deletion-in-your-app/)와 [Firebase Apple 인증](https://firebase.google.com/docs/auth/flutter/federated-auth)
- [서버 공통 옵션](<D:/Fragrance Diary/functions/src/index.ts:36>)은 `enforceAppCheck: false`다. iOS·Android의 검증 토큰과 기존 앱 호환성을 먼저 시험한다. 이미 있는 LINE 토큰 검증과 별도로 서버 요청 재사용 방지를 확인한다. 이번 점검에서 서버 설정을 바꾸지 않았다.

### PRO 결제

- [SDK 활성 조건](<D:/Fragrance Diary/lib/core/billing/billing_service.dart:23>)은 Android와 Google Play 키, 디버그용 테스트 키에 한정된다. iOS에서는 구매·복원이 비활성화된다. [페이월](<D:/Fragrance Diary/lib/widgets/paywall_sheet.dart:94>)에 App Store 문구가 표시돼도 결제 동작을 보장하지 않는다. [RevenueCat 플랫폼별 설정](https://www.revenuecat.com/docs/getting-started/configuring-sdk)을 분리하고 iOS 샌드박스에서 시험한다.
- [상품 매핑](<D:/Fragrance Diary/lib/data/pro_membership.dart:7>)은 Play의 월·연 기본 요금제 식별자에 의존한다. App Store 상품이 실제로 반환하는 값으로 월간·연간·평생 구분, 현지 가격, 구매 복원, 만료, 재구독, 게스트에서 계정 연결을 검증한다. 이번에 상품 ID를 정하거나 등록하지 않았다.
- [구독 관리 링크](<D:/Fragrance Diary/lib/core/billing/subscription_links.dart:5>)는 관리 주소가 없거나 허용되지 않으면 항상 Google Play로 간다. iOS 환경으로 설정한 테스트에서 확인했다. 결제처 정보를 유지하고 실제 구매처에 맞는 관리 경로를 제공한다. 타 플랫폼 구매와 구매처 미확인도 다룬다. [Apple의 구독 관리 안내](https://developer.apple.com/support/offering-account-deletion-in-your-app/)

### 광고와 동의

[광고 설정](<D:/Fragrance Diary/lib/core/ads/ad_config.dart:24>)이 iOS에서 빈 값을 반환한다. 생성된 iOS 등록 코드에는 광고 플러그인이 포함되지만 [Info.plist](<D:/Fragrance Diary/ios/Runner/Info.plist:5>)에는 `GADApplicationIdentifier`가 없다. [Google 설정 안내](https://developers.google.com/admob/flutter/quick-start)에 맞춰 iOS 앱 ID와 테스트 배너를 분리하고 첫 실행과 광고 초기화를 각각 확인한다. 현재 코드가 첫 실행에서 반드시 종료된다는 근거는 없다.

무료·PRO·결제 확인 중·오프라인 각각에서 광고 요청 시점, UMP 동의·철회, 배너 재생성을 확인한다. 추적 여부를 실제 SDK 설정과 대조해 [Apple ATT 적용 조건](https://developer.apple.com/support/user-privacy-and-data-use/)을 판정한다. 추적하지 않는 앱에 일괄적으로 권한을 요청하지 않는다.

## 4. Xcode·저장소·화면 점검

| 확인한 내용 | 다음 검증 |
| --- | --- |
| [Runner 설정](<D:/Fragrance Diary/ios/Runner.xcodeproj/project.pbxproj:386>)은 iOS 15.0, `com.aromemo.app`, iPhone과 iPad를 대상으로 한다. 저장소에 개발 팀 지정은 없다. | Mac에서 서명 팀·프로파일·실제 권한을 확인한다. [기기 방향](<D:/Fragrance Diary/ios/Runner/Info.plist:60>)에 맞춰 회전과 iPad 분할 화면을 포함한다. |
| Firebase iOS 구성 파일은 현재 PC에 있고 [리소스](<D:/Fragrance Diary/ios/Runner.xcodeproj/project.pbxproj:234>)에 등록돼 있다. [Git 제외](<D:/Fragrance Diary/.gitignore:59>) 대상이다. | 새 Mac에는 별도 복구가 필요하다. 올바른 앱에 연결되는지 빌드한 번들에서 확인한다. 구성 파일 값·서명 비밀값은 보고서에 남기지 않는다. |
| [Crashlytics](<D:/Fragrance Diary/lib/core/crash_reporting.dart:75>)는 수집 기본값이 꺼져 있고 Dart 예외 내용을 걸러낸다. [dSYM 스크립트](<D:/Fragrance Diary/ios/Runner.xcodeproj/project.pbxproj:259>)는 실기기용 빌드에서 SwiftPM 체크아웃 경로를 사용한다. | 실제 실행 경로와 dSYM UUID를 확인한다. 동의 전 미전송, 동의 후 테스트 오류, 재실행 후 함수명·줄 번호 복원, 철회 후 미전송을 검증한다. [Firebase 심벌 안내](https://firebase.google.com/docs/crashlytics/get-deobfuscated-reports?platform=ios) |
| [시작 코드](<D:/Fragrance Diary/lib/main.dart:51>)가 글래스 초기화와 설정 읽기를 기다린다. 디버그·프로필에는 조건에 따라 예시 기록이 들어간다. | 서명한 릴리스의 첫 설치에서 빈 컬렉션, 시작 타이틀과 글래스, 네트워크 차단, 앱 복귀를 확인한다. 실기기에서 향수 상세를 반복해서 여닫으며 메모리·프레임·발열을 측정한다. |
| [사진 저장](<D:/Fragrance Diary/lib/data/store/drift_diary_store.dart:1209>)은 DB에 파일명을 보관하고 현재 경로를 다시 만든다. [사진 선택](<D:/Fragrance Diary/lib/core/photo_picker.dart:46>)은 크기를 조정하고 JPEG 메타데이터를 제거한다. | iPhone의 HEIC·세로 사진·부분 접근·권한 거부·촬영 취소와 백업 복원 후 표시, 위치 메타데이터 잔존 여부를 확인한다. [image_picker의 실기기 시험 안내](https://pub.dev/packages/image_picker) |
| 카메라·사진 권한 설명은 한국어만 있다. 앱 전용 `InfoPlist.strings`와 `PrivacyInfo.xcprivacy`가 없다. | 권한 설명을 한국어·영어·일본어로 제공한다. 앱과 내장 SDK의 개인정보 선언, 필수 사유 API, 스토어 표시와 실제 전송을 Xcode 아카이브에서 대조한다. 파일 부재만으로 심사 결과를 단정하지 않는다. [Apple 안내](https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api) |
| [앱 아이콘](<D:/Fragrance Diary/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-60x60@3x.png>)에서 Flutter 기본 로고를 확인했다. [시작 화면](<D:/Fragrance Diary/ios/Runner/Base.lproj/LaunchScreen.storyboard>)은 흰 배경에 1×1 이미지 3종을 사용한다. | Aromemo 아이콘 전체 규격과 시작 배경을 맞춘다. 시스템 시작 화면에서 Flutter 타이틀로 전환할 때 흰 화면이 번쩍이거나 타이틀이 두 번 나오지 않는지 확인한다. |

### 좁은 영어 화면 — 두 곳 재현

- [향수 상세의 평점·리뷰 제목](<D:/Fragrance Diary/lib/features/catalog/perfume_detail_screen.dart:648>)은 별 아이콘과 영어 제목을 한 줄로 배치한다. 폭 320에서 오른쪽으로 18 논리 픽셀 넘쳤다.
- [기록 카드 상단](<D:/Fragrance Diary/lib/features/history/history_screen.dart:855>)은 날짜·문구·공유·삭제 버튼이 한 줄에 있어 같은 폭에서 16 논리 픽셀 넘쳤다.
- iOS와 Android 설정 모두 폭 320·330·335에서 재현했고 339·340에서는 이번 시험을 통과했다. 제목 줄바꿈과 날짜 영역의 유연한 축소를 우선 검토한다. Flutter 테스트 글꼴과 실제 iOS 글꼴이 달라 실기기 경계값은 다시 측정한다.

## 5. 검증 기록

Git 기준 `lib`의 Dart 파일 153개, iOS 파일 41개, 서버 소스 3개를 대상으로 정적 분석과 플랫폼 분기·연동 지점 검색을 수행했다. 시작·저장·인증·결제·광고·공유 흐름과 iOS 프로젝트를 별도로 읽었다. iOS 구성 XML 10개 파싱에 성공했고 pubspec의 에셋 경로 20개를 대소문자까지 대조했다. Git에 있는 에셋 1,603개에서 대소문자만 다른 경로 충돌은 없었다.

| 실행 범위 | 결과 |
| --- | --- |
| `flutter analyze lib tool --no-pub` | 지적 0건 |
| `flutter analyze --no-pub` | 오류 0, 경고 2, 정보 22. 모두 테스트 코드에 있어 명령 종료 코드는 1이다. 경고는 [미사용 변수](<D:/Fragrance Diary/test/drift_store_test.dart:737>)와 [미사용 import](<D:/Fragrance Diary/test/grapheme_persistence_test.dart:7>)다. |
| `flutter test --no-pub --reporter expanded` | 기존 774개 통과, 17개 건너뜀, 실패 0. 탭 대상 불일치 경고가 45회 있었다. |
| `npm.cmd --prefix functions test` | 서버 138개 통과, 건너뜀·실패 0. 실제 계정·배포 서비스 호출은 검증 범위에서 제외했다. |
| iOS 설정으로 화면 7개 크기 × 3개 언어 | 20개 통과, 1개 실패. 영어 320×568에서 첫 넘침을 확인했다. |
| 좁은 영어 화면 추가 재현 | iOS·Android 각각 320×568, 320×1000, 330×700, 335×700에서 실패하고 339×700, 340×700에서 통과했다. 총 4개 통과, 8개 실패. 320×568 진단을 한 번 더 실행해 위 두 소스 행을 확인했다. |
| 기능 분기·컬렉션 보호 추가 시험 | 4개가 현재 제약을 재현했다. 결제 이상 응답에도 8개를 유지하도록 기대한 3개는 실패했다. 미구현 네이티브 호출은 예외를 모의했다. |

화면 시험 크기는 375×667, 390×844, 430×932, 667×375, 768×1024, 1024×768, 320×568이다. [기존 화면 시험](<D:/Fragrance Diary/test/smoke_screens_test.dart:64>)을 바탕으로 플랫폼을 iOS로 지정하고 상하 여백과 통계 시트 열림 확인을 추가했다. 기존 45회 경고 중 42회는 이 원본 파일의 64·98행이다. 테스트의 최초 로그인은 [앱에서 생략](<D:/Fragrance Diary/lib/app.dart:36>)되고 [RunnerTests](<D:/Fragrance Diary/ios/RunnerTests/RunnerTests.swift:7>)는 예제뿐이다. 탭 뒤 목적 화면과 동작을 명시적으로 검증하는 테스트가 더 필요하다.

[추가 화면 시험](<D:/Fragrance Diary/build/ios-audit-20261218/ios_screen_test.dart>) · [폭별 재현](<D:/Fragrance Diary/build/ios-audit-20261218/narrow_test.dart>) · [오류 위치 추적](<D:/Fragrance Diary/build/ios-audit-20261218/trace_test.dart>) · [결제·플랫폼 시험](<D:/Fragrance Diary/build/ios-audit-20261218/gates_test.dart>)은 Git에서 제외되는 임시 빌드 폴더에 두었다. 빌드 폴더를 청소하면 사라진다. 각각 `flutter test --no-pub <해당 파일>`로 다시 실행할 수 있다.

## 6. 진행 순서와 완료 조건

[사업 준비와 iOS 전환 병행 계획](<D:/Fragrance Diary/docs/briefs/2026-12-18-office-ios-plan.md:15>)에 맞춘 권장 순서다. 계정·계약·상품 ID는 이번 점검에서 결정하지 않았다.

1. **Mac 준비 전** — PRO 판정 오류와 두 화면 넘침을 정식 회귀 테스트로 옮겨 수정한다. Firebase SDK 요구 버전이 일치하는 조합을 검증한다. iOS 설치용 구성 파일과 백업 정책 확인 항목을 준비한다.
2. **1월 8일 목표** — Mac에서 Flutter 환경과 iOS 구성 파일을 복구한다. `flutter doctor -v`, `flutter pub get`, `flutter build ios --simulator --debug`로 의존성 해석·컴파일·링크를 점검하고 시뮬레이터에서 게스트 진입과 앱 재시작을 확인한다. 실제 디바이스용 빌드의 dSYM 스크립트는 별도 검증한다.
3. **1월 22일 목표** — iPhone에서 서명·Keychain·사진·백업·날씨·공유를 확인한다. 빈 기기와 가상 데이터로 Android ↔ iOS 파일 복원 전후의 기록 수, 사진, 컬렉션 순서, 아바타를 대조한다. Swift 채널 테스트를 추가한다.
4. **2월 12일 목표** — 소셜 로그인부터 탈퇴, 오류 보고 해독, 샌드박스 구매·복원·만료, 광고 동의와 PRO 광고 차단을 양쪽 플랫폼에서 시험한다.
5. **내부 TestFlight 전** — 다국어 권한·아이콘·시작 화면, iPad 회전과 분할, 개인정보 보고서, 앱 업데이트 후 데이터 유지, 서명된 릴리스의 첫 실행을 검증한다. Android 전체 회귀 결과와 iOS 실기기 결과를 별도 기록한다.

**미검증 범위** · Windows에는 Xcode·Swift·CocoaPods가 없어 실제 iOS 의존성 해석과 빌드, 시뮬레이터·실기기, 서명, OS 백업, 실서비스 로그인·과금·광고, dSYM 업로드, TestFlight를 실행하지 못했다. 지금 단계에서 추가 추론 강도 상향은 필요하지 않다.

## 7. Opus 검수 결과 (12-18, `fix/firebase-ios-sdk` 커밋 6개)

- **고침**: 키가 "이 기기 전용"이 되면서 새 iPhone으로 옮길 때마다 앱이 계속 잠기고, 잠금 안내가 재설치를 권해 새 기기에서 쓴 기록이 지워질 수 있었다.
  이 키로는 PRO 상태·향수 목록 캐시만 암호화하므로, 키가 없으면 그 캐시만 지우고 새 키로 연다. 재설치 안내는 뺐다.
  `test/protected_key_test.dart`가 이 키를 쓰는 파일을 두 곳으로 제한한다.
- **고침**: 테스트 스토어 구매의 "구독 관리"가 안내 문구만 띄우던 것을 지금 기기의 스토어 관리 화면으로 연결.
- **고침**: 스토어 결제 뒤 권한 검증에만 실패하면 "다시 결제하지 말고 잠시 뒤 구매 복원" 안내(`BillingResult.unverified`, 3개 언어).
- **완료(12-19)**: iOS 아이콘이 예전 향수병 그림이었고 Android·앱 안은 일기장 그림이라 서로 달랐다. 사용자 결정으로 일기장 그림으로 통일하고, Antigravity 내장 이미지 도구로 1024px 원본(`docs/store_assets/app_icon_1024.png`, 둥근 모서리 없는 정사각형)을 새로 그려 iOS 15종과 Play 512 아이콘을 만들었다.
- 검증: 전체 테스트 823개 통과·17개 건너뜀, `lib`·`tool` 분석 0건, 전체 분석 기존 24건 그대로. Swift 컴파일과 실기기 동작은 Mac에서 확인.

### 12-18 이어서 한 일

- **권한 설명 3개 언어**: `ios/Runner/{en,ko,ja}.lproj/InfoPlist.strings`(카메라, 사진 보관함, 사진 저장, 위치, 추적 허용 문구). Info.plist 기본 문구는 영어로 바꾸고
  사진 저장(`NSPhotoLibraryAddUsageDescription`, 공유 창의 "이미지 저장"에 필요)과 위치(`NSLocationWhenInUseUsageDescription`)를 추가.
  Android처럼 대략적 위치만 쓰도록 `NSLocationDefaultAccuracyReduced`를 켬. 추적 허용(ATT) 문구는 strings에만 두고, ATT를 구현할 때 Info.plist 키를 넣는다.
- **개인정보 선언 초안**: `ios/Runner/PrivacyInfo.xcprivacy`(앱 자체 코드 몫: 회원 ID, 구매 내역, 충돌 기록, 대략적 위치. 추적 안 함).
  Mac에서 Xcode 개인정보 보고서로 SDK 선언과 합친 결과를 보고 App Store 개인정보 라벨·Play 데이터 보안 답변과 맞춘다.
- 두 파일과 `ko`·`ja` 언어를 Xcode 프로젝트에 등록. `test/ios_permission_strings_test.dart`가 언어별 키 일치, 한국어 섞임, 프로젝트 ID 중복을 확인한다.
- **AAB**: 업로드 키 지문은 문서와 일치. 스토어용 AAB는 RevenueCat Play 키가 생긴 뒤(Play Console 가입 → 앱 등록 → RevenueCat 연결) 만든다.
- **1024 아이콘**: 12-19 완료(위 참고). Android 홈 화면 아이콘(`mipmap-*`)과 앱 안 `assets/app_icon.webp`는 원래 일기장 그림이라 그대로 둠.
