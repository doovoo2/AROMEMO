# Aromemo iOS 시뮬레이터 첫 빌드와 실행

2026-12-22 · Mac mini (arm64) · `main`의 `f438ecf`에서 만든 `feature/ios-first-build`

**iPhone 18 Pro 시뮬레이터에서 꽃잎과 로고가 뜬 뒤 한국어 로그인 화면으로 넘어갔다.** 처음에는 빌드에 성공해도 앱이 바로 종료됐다. 시뮬레이터 디버그 빌드에 Google의 공개 테스트 앱 ID를 넣은 뒤 두 번 실행해 모두 로그인 화면까지 확인했다.

**실제 iPhone용 빌드에는 앱 ID가 아직 없다.** 실기기에서 같은 종료 문제가 생길 수 있다. 서명 후 처음 실행하기 전에 실기기용 설정을 준비해야 한다.

## 첫 화면

- 시작 화면을 `/tmp/aromemo_ios_splash.png`에, 로그인 화면을 `/tmp/aromemo_ios_first.png`에 저장했다. 둘 다 저장소 밖의 1206 × 2622 PNG다.
- 연한 꽃잎 배경에 일기장과 향수병 그림, AROMEMO 로고, ‘오늘의 향기를 기록하다’가 나온다. 이어서 한국어·EN·日本語 선택, ‘로그인 없이 게스트로 둘러보기’, 기기 저장 안내, 개인정보처리방침과 이용약관이 보인다.
- 현재 iOS에서 소셜 로그인이 꺼져 있어 소셜 버튼은 보이지 않았다. 게스트를 포함해 버튼을 누르거나 권한을 허용하지 않았다. 홈 화면은 확인하지 않았다.
- 첫 성공 때는 로그인 화면을 캡처했다. 앱을 완전히 종료하고 같은 빌드로 다시 실행해 연속 캡처 5·6번째에서 시작 화면, 7·18번째에서 로그인 화면을 확인했다. 두 번째 실행도 `q`로 정상 종료했다. 시뮬레이터는 켜 뒀다.

## 원인과 변경 파일

첫 실행에서 Runner가 `GADInvalidInitializationException`으로 종료됐다. 앱의 iOS 배너가 꺼져 있어도 Google Mobile Ads SDK가 시작할 때 앱 ID를 확인했다. 수정 전에 빌드한 앱의 `Info.plist` 검사에서도 ID 누락을 재현했다. [Google iOS SDK 설정 안내](https://developers.google.com/admob/ios/quick-start#update_your_infoplist_file)의 공개 샘플을 사용했다.

| 파일 | 변경 이유 |
| --- | --- |
| `ios/Flutter/Debug.xcconfig` | 시뮬레이터 SDK를 쓰는 Debug 구성에만 `AROMEMO_GAD_APP_ID`를 지정했다. |
| `ios/Runner/Info.plist` | `GADApplicationIdentifier`가 위 빌드 설정을 읽도록 했다. 광고 표시와 동의 처리는 바꾸지 않았다. |
| `ios/Runner.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved` | Xcode가 프로젝트에서 기존 Swift 패키지 22개의 해석 결과를 기록했다. |
| `ios/Runner.xcworkspace/xcshareddata/swiftpm/Package.resolved` | 워크스페이스에서 생성된 잠금 파일이다. 두 파일의 SHA-256이 같고 Firebase iOS SDK는 13.3.0이다. |
| `docs/briefs/2026-12-22-ios-first-build.md` | 재현 과정과 검증 결과, 실기기에서 남은 일을 기록했다. |

Swift Package Manager로 빌드돼 Podfile과 Podfile.lock은 생기지 않았다. Flutter가 바꾼 `project.pbxproj`는 줄바꿈만 달라 원래대로 돌렸다. 최소 iOS 15.0을 유지했다. Android, Dart 코드, pubspec과 기존 잠금 파일을 바꾸지 않았다. Firebase 구성 파일은 Git 제외와 앱 번들 포함 여부만 확인했다. 커밋과 push는 하지 않았다.

## 실행과 검증

Flutter 3.50.1 · Dart 3.14.0 · Xcode 27.3 · iOS 27.3 · CocoaPods 1.17.0 설치됨

| 명령 또는 검사 | 결과 |
| --- | --- |
| `git switch -c feature/ios-first-build main` | 깨끗한 main에서 분기했다. |
| `xcrun simctl boot 700F4D36-CA0F-4E85-B7D3-7F597966033D`, `xcrun simctl bootstatus` | iPhone 18 Pro 한 대 부팅 완료 |
| `flutter build ios --simulator --debug` | 수정 전후 모두 성공했다. Xcode 빌드 시간은 각각 80.5초, 54.5초였다. |
| `flutter run -d 700F4D36-CA0F-4E85-B7D3-7F597966033D --debug` | 수정 전에는 앱이 종료돼 대기 중인 명령을 중단했다. 수정 후에는 로그인 화면과 핫 리스타트를 확인했다. 같은 명령에 `--use-application-binary=build/ios/iphonesimulator/Runner.app`을 더해 앱을 다시 시작해도 성공했다. |
| `xcrun simctl io booted screenshot /tmp/aromemo_ios_first.png` | 로그인 화면 저장 및 육안 확인 |
| 앱 번들 임시 검사와 `plutil -lint ios/Runner/Info.plist` | 수정 후 6개 검사 통과. 앱 ID `com.aromemo.app`, 시뮬레이터 플랫폼, 최소 버전, Crashlytics 기본 수집 꺼짐, Firebase 설정 파일 존재, 샘플 앱 ID를 확인했다. plist 문법도 정상이다. |
| `xcodebuild -showBuildSettings -json` | 4개 조합 통과. 시뮬레이터 Debug에만 샘플 ID가 있고 실기기 Debug·Profile·Release에는 값이 없었다. 실기기는 설정만 조회했다. |
| `flutter analyze lib tool` | 수정 전후 각각 지적 0건 |
| `flutter analyze --no-pub` | 저장소 전체 분석은 종료 코드 1. 기존 테스트 파일에서 경고 2건과 안내 22건이 나왔다. 오류 0건. |
| `flutter test --reporter expanded` | 수정 전후 각각 840개 통과, 17개 건너뜀, 0개 실패. Windows 경로 관련 실패 없음. 위젯을 탭한 위치가 목표에 닿지 않았다는 경고가 실행마다 46회 나왔다. 테스트는 변경하지 않았다. |

## 실행 로그와 남은 확인

`flutter run`과 `xcrun simctl spawn booted log show`에서 Runner 프로세스의 로그를 확인했다.

- 수정 후 두 번 모두 FirebaseCore가 초기에 아직 앱이 구성되지 않았다고 기록했다(`I-COR000005`). 첫 성공 때 Remote Config는 새 설정 DB 생성과 기본값 초기화를 기록했다(`I-RCN000072`). Firebase 연결 성공 여부는 별도로 검증하지 않았다.
- 두 번 모두 Crashlytics가 처리되지 않은 예외를 받는 함수로 `GADRegisterExceptionHandler`가 등록돼 있다고 경고했다(`I-CLS000000`). 충돌 보고의 누락 여부는 확인하지 못했다. 수집을 켜거나 테스트 오류를 보내지 않았다.
- LiquidGlass 초기화 완료를 확인했다. 수정 뒤에는 광고 SDK의 시작 예외, `MissingPluginException`, `PlatformException`이나 처리되지 않은 Dart 예외가 관찰되지 않았다.
- 시뮬레이터에서 CoreTelephony 연결 오류 4099, UIKit 복원 표시 파일 생성 및 화면 방향 API 경고, 포커스 캐시 제한, 캐시 파일 열기 실패와 Metal 컴파일 경고가 있었다. 화면 전환은 완료됐다.

## 다음 단계

1. 실기기용 광고 앱 ID 설정과 서명 팀·프로파일을 준비하고 iPhone에서 시작 화면을 다시 확인한다. Crashlytics는 수집 동의 전후와 dSYM 처리, 광고 SDK와 함께 있을 때의 충돌 보고를 별도로 검증한다.
2. Apple 로그인과 다른 소셜 로그인, RevenueCat 샌드박스 결제·복원, 광고 동의와 테스트 배너를 각각 연결해 시험한다.
3. Swift 채널의 위치·지역명, 카드 공유, 백업 파일 저장·열기를 별도 작업으로 구현하고 확인한다.

이번 범위에서 추가 사용자 결정이나 effort 상향은 필요하지 않다.

## Opus 검수 (2026-12-22)

판정: **합칠 수 있음(사용자 커밋 요청 뒤)**. 바뀐 것은 시뮬레이터 Debug에만 Google 공개 샘플 광고 앱 ID를 넣는 설정 2줄과 Info.plist 참조 1개, Xcode가 만든 Swift 패키지 잠금 파일 2개뿐이다. Dart·Android·pubspec 변경 없음, 비밀값 없음, 최소 iOS 15.0 유지. 같은 저장소에서 Mac 테스트 840개 통과·17개 건너뜀·0개 실패, `lib`·`tool` 분석 0건(전체 분석 24건은 PC와 같은 기존 경고).

다음 작업 전에 고칠 것
1. **실기기·Release 빌드의 광고 앱 ID가 비어 있음** → 지금 상태로 iPhone에 설치하면 시뮬레이터처럼 시작하자마자 종료된다. Android와 같은 방식으로 정한다: 테스트용 iPhone 빌드(Debug·Profile, 실기기 포함)는 Google 샘플 앱 ID, 스토어 Release만 실제 iOS AdMob 앱 ID(커밋하지 않는 로컬 설정에서 주입, 샘플 ID면 빌드 실패). 이 규칙을 `test/ads_config_test.dart`처럼 테스트로 지킨다.
2. **Crashlytics 경고 `I-CLS000000`**: 광고 SDK가 예외 처리기를 먼저 등록해 Crashlytics가 일부 충돌을 놓칠 수 있다. 실기기에서 수집을 켠 상태로 시험 충돌을 보내 콘솔에 들어오는지 확인한다(4단계 dSYM 확인과 함께).
3. `Package.resolved`는 워크스페이스 쪽 파일만 있어도 되지만 두 파일 내용이 같아 둘 다 커밋해도 문제없다.

다음 순서(제안): ① 위 1번 광고 앱 ID 규칙 → ② 무료 Apple ID로 실제 iPhone 첫 실행 → ③ Swift 채널(위치·지역명, 카드 공유, 백업 저장·열기) → ④ 유료 개발자 계정 뒤 Apple 로그인·결제(StoreKit 샌드박스)·광고 동의(ATT·UMP).

## 광고 앱 ID 규칙

2026-12-22 · Mac mini · `feature/ios-first-build` · 기준 커밋 `8c38583`

Opus 검수 1번을 반영했다. 앞서 비어 있던 실제 iPhone용 Debug·Profile에도 Google의 iOS 샘플 앱 ID를 지정했다. Release는 이 Mac에 실제 ID를 준비하기 전까지 빌드를 차단한다. iOS 배너는 계속 꺼져 있다.

### 변경 파일

| 파일 | 변경 이유 |
| --- | --- |
| `ios/Flutter/Debug.xcconfig` | 시뮬레이터 전용 SDK 조건을 없앴다. |
| `ios/Flutter/Profile.xcconfig`, `ios/Runner.xcodeproj/project.pbxproj` | Flutter 3.50.1 템플릿과 기존 Runner 모두 Profile이 Release 설정을 공유했다. Profile을 전용 설정으로 분리하고, Runner의 첫 빌드 단계에 매번 실행되는 검사를 추가했다. |
| `ios/Flutter/Release.xcconfig`, `ios/.gitignore`, `ios/Flutter/AdMob.local.xcconfig.example` | Release에서만 Git이 무시하는 로컬 파일을 선택적으로 읽는다. 예시에는 숫자 자리에 X와 Y를 넣어 그대로 복사하면 검사를 통과하지 못하게 했다. |
| `ios/Flutter/validate_admob_app_id.sh` | Release에서 누락, 형식 오류, Google 샘플 발행자, 로컬 파일과 다른 빌드 설정을 거부한다. 오류에는 값이 노출되지 않는다. |
| `test/ads_config_test.dart` | Info.plist와 구성 연결, Archive 검사 단계, Git 제외, 스크립트 동작을 확인한다. 저장소의 광고 ID 검사에 iOS를 포함했다. |
| 이 보고서 | 구성별 값과 실제 빌드 결과, 출시 전 할 일을 기록했다. |

기존 `ios/Runner/Info.plist`의 `GADApplicationIdentifier = $(AROMEMO_GAD_APP_ID)` 참조를 유지했다. Android, Dart 앱 코드, 패키지, Firebase 설정은 바꾸지 않았다.

### 로컬 파일이 없을 때 Xcode 설정

`xcodebuild -showBuildSettings -json`으로 Runner의 SDK와 `AROMEMO_GAD_APP_ID`를 확인했다. 여섯 조합 모두 예상과 일치했다.

| 구성 | 시뮬레이터 (iphonesimulator) | 실제 iPhone용 (iphoneos) |
| --- | --- | --- |
| Debug | `ca-app-pub-3940256099942544~1458002511` | `ca-app-pub-3940256099942544~1458002511` |
| Profile | `ca-app-pub-3940256099942544~1458002511` | `ca-app-pub-3940256099942544~1458002511` |
| Release | 비어 있음 | 비어 있음 |

### 빌드와 실행

`flutter build ios --release --no-codesign` 네 번 모두 예상대로 동작했다. 한 번 성공했고 세 번 의도적으로 차단됐다.

| 로컬 설정 | 결과 |
| --- | --- |
| 파일 없음 | 종료 코드 1, `Missing local app ID.` |
| 숫자가 모두 0인 임시 값 | 종료 코드 0, 완성된 앱의 Info.plist 값과 대조해 일치했다. 형식 검사만을 위한 값이다. |
| Google iOS 샘플 ID | 종료 코드 1, `Google sample publisher is not allowed.` |
| 형식 오류 | 종료 코드 1, `Invalid format.` |

임시 파일은 각 빌드 직후 삭제했다. 실제 AdMob ID는 만들지 않았다.

- 서명을 끈 `xcodebuild archive`에서도 Runner 스킴의 기본 Release로 로컬 파일 없이 실행했다. 같은 `Missing local app ID.` 오류로 차단됐다(종료 코드 65).
- `flutter build ios --profile --no-codesign`과 `flutter build ios --simulator --debug`가 모두 성공했다. 두 앱의 Info.plist에서 iOS 샘플 ID를 확인했다.
- iOS 27.3의 iPhone 18 Pro 시뮬레이터에서 `simctl install`과 `simctl launch`로 Debug 앱을 실행했다. 한국어 로그인 화면과 게스트 버튼을 확인하고 앱을 종료했다. 캡처는 `/tmp/aromemo-gad.e2QRht/login.png`에 저장했다. 로그인과 게스트 진입은 시도하지 않았다.

### 분석과 테스트

| 검사 | 결과 |
| --- | --- |
| `flutter test --no-pub test/ads_config_test.dart --reporter expanded` | 새 테스트 작성 직후 3개 통과·4개 실패로 재현했다. 수정 후 7개 통과·0개 건너뜀·0개 실패. Bash 실행 검사는 Mac에서 수행했고 Windows에서는 등록하지 않는다. |
| `flutter analyze lib tool` | 지적 0건 |
| `flutter analyze --no-pub` | 전체 분석은 기존과 같은 오류 0건·경고 2건·안내 22건으로 종료 코드 1. 변경한 테스트의 지적은 0건이다. |
| `flutter test --reporter expanded` | 843개 통과·17개 건너뜀·0개 실패. 기존 위젯 탭 위치 경고 46회. |
| `plutil -lint`, `bash -n` | Runner의 Info.plist·project.pbxproj와 검사 스크립트 문법 통과 |

### 남은 확인과 실제 ID 설정

- 실제 iPhone 실행, 서명, TestFlight·App Store 제출, 실제 광고 ID의 유효성은 확인하지 않았다. 성공한 실기기용 Profile과 임시 값 Release 빌드에서 기존 Crashlytics dSYM 단계가 실행됐다. Firebase 수신 여부와 검수 2번의 충돌 보고는 확인하지 않았다.
- 실제 iOS AdMob 앱 ID가 생기면 빌드하는 Mac에서 `ios/Flutter/AdMob.local.xcconfig.example`을 같은 폴더의 `AdMob.local.xcconfig`로 복사한다. `AROMEMO_GAD_APP_ID`에 물결표(`~`)가 들어간 앱 ID를 한 줄로 직접 적는다. 슬래시(`/`)가 들어간 배너 단위 ID는 사용할 수 없다. 로컬 파일은 커밋하지 않는다.
- 제출 전에 실제 앱 ID와 빌드한 앱의 Info.plist 값을 로컬에서 대조하고 서명한 iPhone에서 시작 화면을 확인한다. 빌드 검사는 발급 여부나 앱 소유권까지 확인하지 않는다.

이번 작업에 추가 결정이나 effort 상향은 필요하지 않다. 커밋과 push는 하지 않았다.

### Opus 검수 (광고 앱 ID 규칙)

판정: **통과, 커밋**. Debug·Profile은 모든 기기에서 Google 샘플 ID, Release(Archive 포함)는 Git 제외 로컬 파일의 실제 ID만 허용하고 비었거나 형식 오류·샘플 발행자·설정 불일치면 빌드 실패. 실제 ID는 커밋되지 않고, `ios` 폴더도 테스트 ID 외 값 검사 범위에 들어갔다. 참고: 셸 검사 테스트는 Windows에서 건너뛰므로 PC에서는 843개보다 1개 적게 통과로 나올 수 있다. 실제 iOS AdMob 앱을 만들면 `ios/Flutter/AdMob.local.xcconfig.example`을 복사해 값만 넣는다(커밋 금지).
