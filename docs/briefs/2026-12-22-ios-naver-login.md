# iOS 네이버 로그인 2차 작업 보고서

2026-12-22 · 브랜치 `feature/ios-naver-login` (기준 커밋 `b6341d4c`) · Flutter 3.50.1 / Xcode 27.3 / iOS 27.3 시뮬레이터(`iPhone 18 Pro`)

iOS 한국어 로그인 화면에 **네이버 로그인**을 연결했습니다. 로그인·로그아웃·계정 삭제 모두 Android와 같은 서버 흐름(`exchangeSocialToken`, `deleteMyAccount`)을 타며, Apple 로그인은 계속 꺼 두고 Android 동작은 건드리지 않았습니다.

> **Client Secret 안내**: 빌드된 앱 번들(`Runner.app/Info.plist`) 안에 `NidClientSecret`이 들어가는 것은 네이버 모바일 SDK 구조상 피할 수 없으며 Android(`resValue`)와 같습니다. 다만 저장소·xcconfig·빌드 로그·채팅·테스트 출력에는 넣지 않고, Git에서 제외된 로컬 파일(`ios/Flutter/Naver.local.properties`)에서 빌드 단계 스크립트가 빌드 산출물에만 주입합니다.

---

## 1. 바꾼 파일과 이유

| 파일 | 구분 | 이유 |
| --- | --- | --- |
| `ios/Runner/Info.plist` | 수정 | 네이버 공개 설정(`NidClientID`, `NidAppName`, `NidUrlScheme`), 콜백 URL 스킴(`aromemonaver`) 추가. `NidClientSecret`과 네이버 조회 스킴은 넣지 않았고(8장), 시스템 로그인 확인창에 나오는 `CFBundleName`을 `Aromemo`로 바꿨으며(8장), `FlutterDeepLinkingEnabled = false`는 유지 |
| `ios/.gitignore` | 수정 | `Flutter/Naver.local.properties`를 Git 제외 목록에 추가(`git check-ignore` 확인) |
| `ios/Flutter/Naver.local.properties.example` | 신규 | 사용자가 로컬 비밀값 파일을 만들 때 참고할 예시 파일(예시 문구만 포함) |
| `ios/Flutter/configure_naver_login.sh` | 신규 | 로컬 `ios/Flutter/Naver.local.properties`에서 `naver.clientSecret`을 직접 읽어 빌드된 `Runner.app/Info.plist`에만 `NidClientSecret`을 멱등적으로 주입(`plutil` 사용, `set -x` 미사용, 값 미출력). 파일 누락·빈 값·공백·`$(`·예시 값·중복 키가 있으면 Release는 빌드 실패(`exit 1`), Debug·Profile은 이전 빌드에 남은 `NidClientSecret`까지 지우고 경고만 낸 뒤 네이버만 비활성화 |
| `ios/Runner/NaverLoginConfig.swift` | 신규 | 번들 `Info.plist`에 네이버 4개 값(`NidClientID`, `NidClientSecret`, `NidAppName`, `NidUrlScheme`)이 모두 유효하게 있고 `NidUrlScheme`이 `CFBundleURLTypes`에 등록됐는지 검사(비밀값은 Dart로 전달하지 않음) |
| `ios/Runner/AppDelegate.swift` | 수정 | 기존 `com.fragrancediary/native` 채널에 `isNaverLoginConfigured` 메서드 추가 |
| `ios/Runner.xcodeproj/project.pbxproj` | 수정 | `NaverLoginConfig.swift`를 `Runner` 소스에 등록하고 `Configure Google Sign-In` 뒤에 `Configure Naver Login` 빌드 단계 추가(`alwaysOutOfDate = 1`, `showEnvVarsInLog = 0`, `inputPaths`에 빌드 `Info.plist` 지정) |
| `lib/core/auth/naver_client.dart` | 수정 | `flutter_naver_login` 2.2.0 iOS 플러그인이 `status: error` + `error.localizedDescription`으로 보내는 취소(`User canceled the request.`), URLSession 네트워크 오류, 설정·앵커 누락 오류를 `AuthOutcome`으로 변환(원문 오류·프로필 `account` 미사용, Android 동작 무변경) |
| `lib/core/auth/firebase_auth_backend.dart` | 수정 | `connect()`에서 iOS 네이버를 켜고, iOS에서는 `isNaverLoginConfigured`가 `true`일 때만 `initSdk({'loginBehavior': 'web'})`로 인앱 브라우저 로그인을 지정한 뒤 `isLoggedIn()`을 호출(미설정 시 SDK 미호출·버튼 숨김, Android 동작 무변경) |
| `ios/RunnerTests/RunnerTests.swift` | 수정 | `NaverLoginConfig`의 정상·누락·빈 값·공백·미치환 변수·스킴 불일치 단위 테스트 추가 |
| `test/ios_naver_login_test.dart` | 신규 | 위험 1 재현(기본 앱 우선 모드에서 미복귀 시 `pendingResult` 잠김 → 이후 요청 `"Another request is in progress"` 실패) 및 해결(`initSdk` `web` 설정 후 취소·재로그인·로그아웃 정상), iOS 오류 문자열 3개 언어 대응 변환, Android 무변경 테스트 |
| `test/ios_login_config_test.dart` | 수정 | `Info.plist` 네이버 공개값·네이버 조회 스킴 없음·`CFBundleName`·`NidClientSecret` 저장소 비포함·`Naver.local.properties` gitignore·Xcode 단계 등록·`configure_naver_login.sh` Release 차단/Debug 비활성/재실행 멱등성/값 미출력 테스트로 갱신 |
| `test/firebase_auth_backend_test.dart` | 수정 | iOS 지원 수단(ko Google·네이버·카카오 / ja Google·LINE / en Google, Apple 제외, 비밀값 없을 때 네이버만 숨김), iOS 네이버 로그인·로그아웃·탈퇴(불일치 시 기기 토큰 정리 포함), iPhone SE(320×568·375×667)·iPad 가로(1024×768) 3개 언어 화면 검증 갱신 |

> `ios/Runner/Runner.entitlements`, `lib/core/secure_storage_codec.dart`, Android 파일은 건드리지 않았습니다.

---

## 2. 설정값별 근거

| 항목 | 설정값 / 규칙 | 근거 (파일:줄) |
| --- | --- | --- |
| `NidClientID` | `Y7SdyT0Bv06LOIp3qCAq` | `lib/core/auth/provider_keys.dart:7` (`ProviderKeys.naverClientId`), `flutter_naver_login-2.2.0/ios/flutter_naver_login/Sources/flutter_naver_login/FlutterNaverLoginPlugin.swift:74` |
| `NidAppName` | `Aromemo` | 지시서 확정 값, `FlutterNaverLoginPlugin.swift:76` |
| `NidUrlScheme` 및 URL 스킴 | `aromemonaver` (`CFBundleURLName = com.aromemo.naver-login`) | 지시서 확정 값(네이버 콘솔 등록), `FlutterNaverLoginPlugin.swift:77`, `naveridlogin-sdk-ios-swift/Projects/NidThirdPartyLogin/Sources/NidLogin/Data/Requests/URLRequest/WebAuthCodeRequest.swift:32` (`urlScheme + "://authorize"`) |
| `NidClientSecret` | 빌드 시 `ios/Flutter/Naver.local.properties`(`naver.clientSecret=값`)에서 `Runner.app/Info.plist`에만 주입 | `FlutterNaverLoginPlugin.swift:75`, `ios/Flutter/configure_naver_login.sh:1-81`, `android/app/build.gradle.kts:83`과 동일 형식 |
| `LSApplicationQueriesSchemes` | 네이버 스킴을 넣지 않음(검수에서 `naversearchthirdlogin` 제거, 8장) | `naveridlogin-sdk-ios-swift/.../NidCore/Constant.swift:12` (`naverAppThirdLoginScheme = "naversearchthirdlogin"`), `NidOAuth/NidOAuth.swift:240-248` (`canOpenURLScheme("\(Constant.naverAppThirdLoginScheme)://")`는 앱 우선 방식일 때만 조회하고, `web`에서는 조회하지 않음). SDK 5.2.0 Swift 소스 전체에 `naversearchapp` 호출 없음(구 v4 README/샘플 잔재) |
| `FlutterDeepLinkingEnabled` | `false` 유지 | `ios/Runner/Info.plist:65-66` (1차 검수 결정 유지) |
| iOS 취소 문자열 | `'User canceled the request.'` → `AuthOutcome.canceled` | `FlutterNaverLoginPlugin.swift:203` (`sendError(message: error.localizedDescription)`), `NidCore/NidError.swift:11,31,68-74` (`LocalizedError.errorDescription` 고정 영문 문자열, `NSLocalizedString`·`.lproj`·`.strings` 없음), `WebAuthenticationService.swift:62-64`, `DefaultWebAuthorizationCodeRepository.swift:60,76-77` |
| iOS 네트워크 오류 문자열 | `'Network error. Detailed error description: URLSession internal error.'` 접두사 → `AuthOutcome.network` | `NidCore/NidError.swift:54-56`, `NetworkKit/NetworkError.swift:24`, `NetworkKit/Network.swift:37`, `DefaultLoginResultRepository.swift:48,79,110`, `DefaultOpenAPIRepository.swift:57`. 내부 `NSError` 설명은 기기 언어에 따라 달라질 수 있지만 앞부분 영문 접두사는 ko·en·ja 모두 동일하며, JSON 디코딩 실패(`Decoding to ... failed.`)와는 구분됨 |
| iOS 설정·앵커 오류 문자열 | `NidError.ClientErrorDetail` 설정·앵커 문구 5종 및 플러그인 `Info.plist` 누락 문구 → `AuthOutcome.unavailable` | `NidCore/NidError.swift:27-35`, `FlutterNaverLoginPlugin.swift:145` |
| iOS 인앱 브라우저 전환 | `MethodChannel('flutter_naver_login')`의 `initSdk({'loginBehavior': 'web'})` | `FlutterNaverLoginPlugin.swift:140-179` (`case "web": NidOAuth.shared.setLoginBehavior(.inAppBrowser)`), `NidOAuth.swift:107-110` (재호출 시 크래시 없이 로그만 남기고 `setLoginBehavior` 적용) |

---

## 3. 위험 1~4 검토 결론과 근거

### 위험 1: 네이버 앱 전환 후 로그인 없이 그냥 돌아올 때 → **iOS에서 인앱 브라우저(`loginBehavior: web`) 적용으로 해결**
- **원인 확인(원본 코드)**:
  - `flutter_naver_login` 2.2.0은 등록 시 `NidOAuth.shared.setLoginBehavior(.appPreferredWithInAppBrowserFallback)`를 설정합니다(`FlutterNaverLoginPlugin.swift:89`).
  - 네이버 iOS SDK 5.2.0의 앱 전환 로그인(`DefaultAppAuthorizationCodeRepository.swift:48-65`)은 `UIApplication.shared.open(...)`으로 네이버 앱을 연 뒤 `naverAppOpened == true`이면 아무 콜백도 부르지 않으며, SDK 전체에 `didBecomeActive`·`willEnterForeground`·`UIScene` 복귀 감지가 없습니다(`PerformAppLogin.swift:128-145`는 콜백 URL이 와야만 완료, `AppAuthCodeRepositoryTest.swift:12`의 취소 테스트도 빈 상태).
  - 게다가 `FlutterNaverLoginPlugin.swift:54,109-114`의 `private var pendingResult`가 해제되지 않아, Dart에서 시간초과로 취소 처리하더라도 **이후의 로그인·로그아웃·토큰 조회까지 모두 `"Another request is in progress. Please wait"`로 실패**해 앱을 강제 종료하기 전에는 복구되지 않습니다. 또한 플러그인의 `logIn()` 한 번에 앱 전환·0.3초 대기(`PerformAppLogin.swift:79`)·토큰 요청·프로필 조회가 모두 묶여 있어 외부에서 느린 통신과 미복귀를 안전하게 구분할 수 없습니다.
- **적용한 해결 방법과 달라지는 점**:
  - 플러그인을 수정하거나 새 패키지를 추가하지 않고, iOS 연결 시 `initSdk({'loginBehavior': 'web'})`로 `NidOAuth.shared.setLoginBehavior(.inAppBrowser)`를 적용했습니다(`lib/core/auth/firebase_auth_backend.dart`).
  - **달라지는 점**: iPhone에 네이버 앱이 설치되어 있어도 네이버 앱으로 화면이 넘어가지 않고 앱 안 시스템 브라우저(`ASWebAuthenticationSession`, `withEphemeralSession: false`)에서 네이버 로그인 화면(`nid.naver.com`)이 열립니다. Safari에 네이버가 이미 로그인돼 있으면 쿠키를 공유해 빠르게 진행할 수 있고, 상단 `X`/취소 버튼이나 웹 동의 거부를 누르면 `ASWebAuthenticationSession`이 항상 취소 콜백을 돌려줘 `pendingResult`가 깨끗이 해제되므로 바로 다시 로그인·로그아웃할 수 있습니다.
  - **검증**: `test/ios_naver_login_test.dart`에서 기본 모드 잠김 재현과 `web` 전환 해결을 확인했고, `iPhone 18 Pro` 시뮬레이터에 `naversearchthirdlogin` 스킴을 등록한 임시 앱을 설치한 상태에서도 임시 앱으로 넘어가지 않고 `nid.naver.com` 인앱 브라우저가 열림 → 취소 후 오류 토스트 없이 복귀 → 두 번째 탭에서 즉시 다시 열리고 취소되는 것을 확인했습니다(임시 앱 삭제 완료).

### 위험 2: 다른 로그인 URL 가로채기 및 비로그인 상태 `aromemonaver://` 충돌 → **안전 확인**
- **원본 코드 근거**: `FlutterNaverLoginPlugin.swift:95-105` → `NidOAuth.swift:143-145` → `PerformLogin.swift:51-53` → `PerformAppLogin.swift:128-132,255-261`. `PerformAppLogin.handleURL`은 진행 중인 `AppLoginProcess`(`process != nil`)가 있고 스킴이 `aromemonaver`, 호스트가 `thirdPartyLoginResult`일 때만 `true`를 반환합니다.
- `kakao…://oauth`, `line3rdp.com.aromemo.app://authorize`, Google 리버스 스킴은 스킴·호스트 모두 불일치하고, `loginBehavior: 'web'`에서는 `PerformAppLogin.process`가 아예 `nil`이므로 항상 `false`를 반환합니다. 로그인 중이 아닐 때 들어온 `aromemonaver://…`도 `process == nil`이라 충돌하지 않으며 `FlutterDeepLinkingEnabled = false` 덕분에 Flutter 경로 오류도 나지 않습니다.
- **시뮬레이터 확인**: 네이버 SDK가 초기화된 상태에서 `xcrun simctl openurl`로 카카오·LINE·Google·`aromemonaver://thirdPartyLoginResult?code=2`·`aromemonaver://authorize?code=fake_test&state=fake_state`를 모두 보냈을 때 앱이 종료되거나 경로 오류가 나지 않았습니다.

### 위험 3: 계정 삭제·로그아웃 및 저장된 토큰 재사용 → **iOS에서도 Android와 동일 동작 확인**
- **저장된 토큰 재사용**: `PerformWebLogin.swift:72-88`은 `authType == .default`이고 키체인에 `refreshToken`이 있으면 로그인 화면 없이 `updateAccessToken`으로 갱신합니다(갱신 실패 시에만 웹 로그인 화면으로 폴백). Android 네이버 SDK와 같은 동작입니다.
- **불일치 시 정리(`deleteAccount`)**: `lib/core/auth/firebase_auth_backend.dart:454-462`의 `accountMismatch` 분기에서 `_naver?.logOut()`을 호출하면 iOS에서는 `NidOAuth.shared.logout()` → `PerformLogout.execute` → `DefaultTokenRepository.removeToken`으로 키체인의 `accessToken`과 `refreshToken`을 모두 지웁니다(`FlutterNaverLoginPlugin.swift:208-211`, `PerformLogout.swift:20-25`, `DefaultTokenRepository.swift:106-114`). 따라서 다음 탈퇴 시도에서 다른 계정의 저장 토큰이 반복 재사용되지 않습니다(단, Safari 웹 쿠키 자체는 별도이므로 웹 화면에서 계정 전환이 필요할 수 있음).
- **로그아웃·삭제 완료 후 정리**: 서버 `deleteMyAccount` 성공 후 `logOut()`으로 기기 토큰만 지우고 `logOutAndDeleteToken()`(`disconnect`)은 부르지 않아 서버 폐기 흐름과 일치합니다.

### 위험 4: 키체인(`-34018`) 및 권한 파일 → **오류 없음, 파일 무변경**
- `ios/Runner/Runner.entitlements`(빈 `keychain-access-groups`)와 `lib/core/secure_storage_codec.dart`는 수정하지 않았습니다.
- 네이버 SDK 5.2.0의 `KeychainStorage.swift:145-150`은 `kSecAttrAccessGroup`을 지정하지 않고 앱 기본 그룹을 사용하며(`DefaultStorage.swift:48-58`은 실패 시 메모리 저장소 폴백 로직도 포함), 시뮬레이터에서 네이버 SDK 초기화·`isLoggedIn()`·로그인 창 열기·취소·재열기 전 과정의 `Runner`·`securityd` 로그를 점검한 결과 `Runner` 프로세스의 `-34018`(`errSecMissingEntitlement`), `Keychain error`, `Switched to secondary storage` 로그가 **0건**이었습니다.

---

## 4. 검증 명령과 결과

| 검증 항목 | 명령 | 결과 |
| --- | --- | --- |
| 위험 1 선행 실패 테스트(수정 전) | `flutter test --no-pub test/ios_naver_login_test.dart` | **예상대로 2건 실패** (`loginBehavior`가 기본값 `appPreferredWithInAppBrowserFallback`으로 남아 잠김 + iOS 취소 문자열이 `unknown`으로 변환됨) |
| 앱·도구 정적 분석 | `flutter analyze lib tool --no-pub` | **0건** (통과) |
| 전체 정적 분석 | `flutter analyze --no-pub` | **24건** (기존 테스트 파일 24건 유지, 신규 0건) |
| 전체 Flutter 테스트 | `flutter test --no-pub --reporter compact` | **890 통과 / 17 건너뜀 / 0 실패** (시작 884 대비 +6 통과; `configure_naver_login.sh` 임시 폴더 테스트 포함) |
| iOS 단위 테스트 (`RunnerTests`) | `xcodebuild test -project ios/Runner.xcodeproj -scheme Runner -destination 'id=700F4D36-CA0F-4E85-B7D3-7F597966033D' -only-testing:RunnerTests CODE_SIGNING_ALLOWED=NO` | **12 통과 / 0 실패** (`testNaverLoginConfigValidation` 포함) |
| Profile 무서명 빌드(비밀값 없음) | `flutter build ios --profile --no-codesign --no-pub` | **성공** (`build/ios/iphoneos/Runner.app`, `Info.plist`에 `NidClientSecret` 미포함 확인) |
| Debug 시뮬레이터 빌드(비밀값 없음·임시 가짜값·최종 정리) | `flutter build ios --simulator --debug --no-pub` | **모두 성공** (가짜값 빌드에서 `NidClientSecret` 주입 확인, 임시 파일 삭제 후 재빌드에서 잔여 `NidClientSecret` 자동 제거 확인) |
| 시뮬레이터 UI 검증 (`iPhone 18 Pro`) | 저장소 밖 임시 XCUITest + 임시 `naversearchthirdlogin` 앱 (종료 후 모두 삭제) | **통과** — (가) 비밀값 없음: 네이버만 숨고 Google·카카오·LINE 유지 (나) 임시 가짜값 + `naversearchthirdlogin` 임시 앱 설치: ko 버튼 순서 Google→네이버→카카오, `nid.naver.com`("AROMEMO 로그인 중") 열림, 취소 시 오류 토스트 없이 복귀, 두 번째 재열기·취소 성공, 4개 제공사 URL 무충돌, `Runner` `-34018` 0건 |
| 최종 시뮬레이터 설치 | `xcrun simctl install 700F4D36-CA0F-4E85-B7D3-7F597966033D build/ios/iphonesimulator/Runner.app` | 비밀값 파일 없이 만든 깨끗한 Debug 빌드를 `iPhone 18 Pro`에 덮어 설치 완료(시뮬레이터 초기화·앱 삭제 없음) |

---

## 5. 확인하지 못한 것

- **실제 네이버 계정으로 로그인 완료까지**: 정책상 실제 계정 로그인은 실행하지 않았습니다. 실제 `NidClientSecret`을 넣은 뒤 `nid.naver.com` 로그인 완료 → 토큰 발급 → `exchangeSocialToken` → 홈 진입 → 로그아웃 → 계정 삭제(및 다른 계정 선택 불일치 정리)는 사용자가 직접 확인해야 합니다.
- **서명된 iPhone 실기기 키체인 저장·재실행 유지**: 시뮬레이터에서는 초기화·열기·취소 시 `-34018`이 없었으나, 실제 로그인 완료 후 키체인에 토큰이 저장되고 앱 재실행 뒤에도 유지되는지, 그리고 앱 삭제 후 재설치 동작은 서명된 iPhone 실기기에서 확인해야 합니다.
- **Release 실제 아카이브(유료 Apple 서명)**: 현재는 Debug 시뮬레이터·Profile 무서명 빌드와 스크립트의 `CONFIGURATION=Release` 단위 테스트로 검증했습니다.

---

## 6. 사용자가 Mac에서 비밀값을 넣는 방법

1. **파일 위치**: `/Users/yoonseok/dev/AROMEMO/ios/Flutter/Naver.local.properties`
   - 이 파일은 `ios/.gitignore`에 등록되어 Git에 올라가지 않습니다.
2. **파일 형식** (예시 파일 `ios/Flutter/Naver.local.properties.example` 참고, 따옴표·공백 없이 한 줄):
   ```properties
   naver.clientSecret=네이버_개발자_콘솔의_Client_Secret_값
   ```
   - `android/local.properties`에 들어 있는 `naver.clientSecret=...` 줄과 같은 형식입니다.
   - 앞뒤·중간 공백이나 `$(...)`·예시 문구가 들어가면 빌드가 값을 거부합니다.
3. **넣은 뒤 확인하는 법**:
   ```bash
   cd /Users/yoonseok/dev/AROMEMO
   git status --short                              # Naver.local.properties가 안 나와야 정상
   flutter build ios --simulator --debug --no-pub  # 경고 없이 성공해야 정상
   plutil -extract NidClientSecret raw build/ios/iphonesimulator/Runner.app/Info.plist >/dev/null && echo "OK"
   ```
   - `iPhone 18 Pro` 시뮬레이터에 덮어 설치(`xcrun simctl install 700F4D36-CA0F-4E85-B7D3-7F597966033D build/ios/iphonesimulator/Runner.app`) 후 앱을 열면 한국어 화면에 **Google로 계속하기 → 네이버로 계속하기 → 카카오 로그인**이 보이고, 실제 네이버 계정으로 로그인·로그아웃·계정 삭제를 시험할 수 있습니다.
   - **주의**: 위 `plutil` 확인 시 `>/dev/null`을 빼면 터미널에 비밀값이 출력되니 값을 화면에 찍지 않도록 주의하세요.

---

## 7. 사용자가 정할 것

1. **iOS 인앱 브라우저(`loginBehavior: web`) 방식 유지 여부**:
   - 현재 `flutter_naver_login 2.2.0` + `naveridlogin-sdk-ios-swift 5.2.0` 조합에서는 네이버 앱 전환 후 로그인하지 않고 돌아올 때 플러그인 `pendingResult`가 영구 잠기는 문제가 있어 iOS에서만 인앱 브라우저 방식을 적용했습니다. 향후 플러그인이나 네이버 SDK가 앱 미복귀 취소를 지원할 때까지 이 방식을 유지할지 확인해 주세요.
2. **iOS 로그인 시스템 알림의 앱 이름 표시 (`fragrance_diary` vs `Aromemo`)**:
   - 시뮬레이터에서 `ASWebAuthenticationSession` 알림창에 `'fragrance_diary'이(가) 'nid.naver.com'을(를) 사용하여 로그인하려고 합니다.`라고 표시됐습니다(`ios/Runner/Info.plist`의 `CFBundleName`이 `fragrance_diary`이기 때문, `CFBundleDisplayName`은 `Aromemo`). 이번 범위 밖이라 건드리지 않았습니다. 출시 전 `CFBundleName`을 `Aromemo`로 바꿀지 결정해 주세요(Google·카카오 웹 로그인 알림에도 동일하게 적용됩니다). → 검수에서 바꿈(8장).

---

## 8. Opus 검수 (2026-12-22)

**결론: 통과.** 앱이 꺼지거나 비밀값이 새는 문제는 찾지 못했습니다. 아래 두 가지만 검수하면서 고쳤습니다. 새 패키지와 Android 동작 변경은 없습니다.

### 고친 것

| 내용 | 이유 |
| --- | --- |
| `LSApplicationQueriesSchemes`에서 `naversearchthirdlogin` 제거 | `web` 방식에서는 SDK가 이 스킴을 조회하지 않아 쓸모가 없음(`NidOAuth.shouldUseApp()`). 없으면 SDK 기본값(앱 우선)에서도 네이버 앱을 못 찾아 인앱 브라우저로 가므로, 로그인 화면이 잠기는 문제를 한 번 더 막음 |
| `CFBundleName`을 `fragrance_diary`에서 `Aromemo`로 변경 | iOS가 띄우는 로그인 확인창에 개발용 이름이 보였음. 홈 화면 이름(`CFBundleDisplayName`)은 원래 `Aromemo` |

### 확인한 것

- Mac의 변경 파일 14개를 PC에서 복원해 `git hash-object`로 모두 같은 파일임을 확인하고, 네이버 SDK 5.2.0과 플러그인 2.2.0 원본 코드와 비교했습니다.
- 앱 전환 뒤 잠김: SDK의 앱 로그인에는 복귀를 감지하는 코드가 없고 플러그인의 `pendingResult`가 남는 것이 원본 코드와 맞습니다. 인앱 브라우저 방식은 취소를 항상 알려 줍니다.
- 비밀값이 없는 빌드: SDK 설정을 읽는 함수는 초기화 전에 부르면 앱이 꺼지지만(`fatalError`), 앱은 네이티브 확인을 통과할 때만 부릅니다. 다른 로그인 주소가 들어올 때 불리는 `handleURL`은 설정을 읽지 않아 안전합니다.
- 취소·네트워크 오류 문구는 SDK에 영어로 고정돼 있어 기기 언어와 상관없이 맞습니다. 원문은 화면·로그로 보내지 않습니다.
- 앱을 지웠다가 다시 깔면 SDK가 첫 실행 때 키체인에 남은 네이버 토큰을 지웁니다(`DefaultTokenRepository.validatePreconditions`). Firebase 로그인은 별개입니다.
- 네이버 SDK의 개인정보 선언 파일(`PrivacyInfo.xcprivacy`)은 수집 항목과 추적이 없다고 되어 있습니다. 플러그인은 로그인할 때 프로필을 조회하지만 앱은 쓰지 않고 버립니다(Android와 같음).

### 고친 뒤 검증

- PC: 고치기 전 원본으로 전체 테스트 887 통과·17 건너뜀, 고친 뒤 로그인·위치 테스트 108 통과, `lib`·`tool` 분석 0건.
- Mac(고친 뒤): 전체 테스트 890 통과·17 건너뜀·실패 0, `RunnerTests` 12 통과, 분석 0건(전체 24건 유지), Debug 시뮬레이터 빌드 성공. 비밀값 없이 빌드한 앱에 `NidClientSecret` 없음.
- `iPhone 18 Pro` 시뮬레이터(가짜 비밀값, 확인 뒤 삭제): 버튼 순서 Google→네이버→카카오, 확인창 문구 `'Aromemo'이(가) 'nid.naver.com'을(를) 사용하여 로그인하려고 합니다.`, 네이버 로그인 화면 열림, 취소 뒤 다시 열림.
- 화면 자동 시험에서 확인창이 안 뜬 적이 있어 반복 시험했습니다. 시작 화면(`AppSplashOverlay`, 약 2초)이 덮고 있을 때 누른 탭은 막히고, 걷힌 뒤에는 매번 바로 떴습니다. 확인창이 뜬 상태에서 XCUITest가 앱을 누르면 확인창을 스스로 넘깁니다. 앱 문제는 찾지 못했습니다. 다음 자동 시험은 시작 화면이 걷힌 뒤에 누르고, 확인창은 `springboard`에서만 확인합니다.

### 남은 확인

- 실제 네이버 계정으로 로그인, 로그아웃, 다시 로그인, 계정 삭제.
- **계정 바꾸기**: 브라우저에 네이버 로그인이 남아 있어, 로그아웃한 뒤 다시 누르면 같은 계정으로 바로 들어갈 수 있습니다. 다른 계정을 쓰려면 Safari에서 네이버를 로그아웃해야 할 수 있어 실제 계정으로 봐야 합니다. 계정 삭제 때 다른 계정이 선택된 경우도 같습니다.
- 서명한 iPhone에서 다시 켰을 때 로그인 유지, 스토어용 빌드.
