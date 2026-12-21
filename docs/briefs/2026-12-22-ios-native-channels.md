# Aromemo iOS 위치·지역명·공유·백업 연결

2026-12-22 · Mac mini · Flutter 3.50.1 · Xcode 27.3 · iOS 27.3 시뮬레이터 · 최소 지원 iOS 15.0

## 작업 기준

처음 `feature/ios-sim-check`에는 추적되지 않은 시뮬레이터 보고서 한 개만 있었다. `git fetch origin` 뒤 줄바꿈과 줄 끝 공백을 제외하고 비교하니 로컬 90줄이 `origin/main`의 첫 90줄과 같았다. 원격본에는 ‘후속 조치’가 추가돼 있었다. 로컬 사본은 원본 그대로 `~/aromemo-sim-captures/native.OvGjtg/2026-12-22-ios-sim-check.md`로 옮겼다. `main`을 `e9ead5f`에서 `438ba8e`로 fast-forward한 뒤 `feature/ios-native-channels`를 만들었다.

## 바꾼 파일과 이유

| 파일 | 변경 이유 |
| --- | --- |
| `ios/Runner/AppDelegate.swift`, `ios/Runner.xcodeproj/project.pbxproj` | 기존 백업 제외 기능을 유지하고 `com.fragrancediary/native`의 다섯 메서드를 기능별 Swift 파일 네 개에 연결했다. |
| `ios/Runner/WeatherLocation.swift` | 사용 중 대략적 위치 권한과 조회를 함께 기다린다. 30분 이내 위치는 바로 쓰고, 새 위치를 찾는 12초는 권한 허용 뒤에 시작한다. 실패하면 오래된 위치에만 `stale` 표시를 붙인다. 거부·제한 시에는 이전 위치도 주지 않는다. 지역명은 Dart가 반올림한 좌표로 CLGeocoder에 요청한다. |
| `ios/Runner/CardShare.swift` | Android와 같은 파일명 정리·15 MiB 제한을 적용했다. 공유할 때 하루 지난 PNG만 정리하고 iPad에는 창 기준점을 지정했다. 파일 창과 공유 창은 UIKit의 표시 완료를 기다린다. |
| `ios/Runner/DiaryDocuments.swift` | 파일 앱과 연결해 선택·취소·쓸어 닫기를 처리한다. 작업이 끝나기 전 두 번째 요청은 `invalid`로 돌려준다. 파일 작업은 별도 큐에서, 화면 표시와 응답은 메인 스레드에서 한다. |
| `ios/Runner/DiaryTransfer.swift` | 앱 캐시의 지정된 임시 이름만 허용한다. 링크를 따라가지 않고 새 파일만 만든다. 암호화 파일의 표식을 확인하고 64 KiB씩 최대 64 MiB까지 읽는다. 내보내기는 사본을 이동한 뒤 저장된 파일을 다시 읽어 원본과 SHA-256이 같을 때만 성공한다. 암호 해제와 인증은 기존 Dart 코드에서 한다. |
| `lib/features/settings/diary_file_buttons.dart` | iOS에서도 파일 버튼을 보인다. iOS가 복사 전에 걸러 낸 일반 파일은 비밀번호와 파일을 확인하라는 기존 안내로 연결한다. |
| `ios/Runner/Info.plist`, `ios/Runner/{ko,en,ja}.lproj/InfoPlist.strings` | 날씨와 지역 이름을 표시하는 이유를 세 언어로 밝혔다. 대략적 위치 기본값과 사용 중 권한만 유지했다. |
| `ios/Runner/PrivacyInfo.xcprivacy` | 파일 앱에서 선택한 외부 파일의 종류와 크기를 `fstat`으로 확인하므로 FileTimestamp에 `3B52.1`을 추가했다. 앱 내부의 카드 정리에는 기존 `C617.1`을 쓴다. [Apple의 API 사용 사유 목록](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitypereasons)을 확인했다. |
| `ios/RunnerTests/RunnerTests.swift`, `test/ios_native_channels_test.dart`, `test/diary_file_buttons_test.dart`, `test/location_privacy_test.dart` | Swift 로직, Dart 호출과 응답, Android·iOS 세 언어 버튼, Swift의 좌표 전송·저장·로그 금지를 검사한다. Flutter 테스트에서는 Xcode를 호출하지 않는다. |

설치된 `path_provider_foundation` 2.6.0의 `lib/src/path_provider_foundation_real.dart`에서 `getTemporaryPath()`가 `NSCachesDirectory`를 쓰는 것을 확인했다. 시뮬레이터에서도 두 기기 모두 `Library/Caches`였다. Swift에서 내보내기용 사본을 정리하고 Dart는 원본과 가져온 임시 파일을 정리한다. [Apple 파일 선택기 문서](https://developer.apple.com/documentation/uikit/uidocumentpickerviewcontroller)에 따라 외부 파일 접근을 시작·종료하고 NSFileCoordinator로 읽는다. iCloud에서 아직 받지 않은 파일은 다운로드를 요청한다.

## 시뮬레이터 결과

새로 만든 iPhone 18 Pro 세로와 iPad mini (A20 Pro) 가로에서 확인했다. 임시 Dart 진입점에서 실제 채널과 파일 버튼·비밀번호 대화상자·공유 카드, Drift 저장소, DiaryArchive, restoreTo를 사용했다. 테스트 입력과 Flutter 버튼은 콜백으로, iOS 시스템 창은 XCUITest로 조작했다. 로그인부터 설정까지 전체 화면을 차례로 누른 시험은 하지 않았다. 사진은 앱의 카페 예시 사진, 기록은 가상 기록 한 건을 썼다. 캡처는 시뮬레이터 화면만 저장소 밖에 보관했다.

| 항목 | 결과 | 확인한 내용 |
| --- | --- | --- |
| 서울시청 모의 위치·늦은 허용 | 통과 | iPhone에서 요청 3개를 동시에 보냈다. 권한 창 하나를 약 34초 뒤 허용하니 모두 같은 새 서울 위치를 받았다. 이미 허용된 상태에서도 다시 확인했다. |
| 거부·이후 허용 | 통과 | iPad에서 권한을 거부하니 3개가 모두 nil이었다. 다시 요청해도 nil이었다. 시뮬레이터 권한을 허용한 뒤 재실행하니 3개 모두 새 서울 위치를 받았다. |
| 오래된 위치·중복 응답 | 단위 검사 통과, OS 시간 초과 미확인 | 만들어 낸 30분 초과 위치, 새 위치로 교체, 이전 위치 없이 실패, 거부, 응답 중복을 검사했다. iPad에 두 시간 전 시각의 모의 위치를 지정했지만 채널은 새 위치로 응답했다. OS가 실제로 오래된 위치만 주고 12초간 응답하지 않는 상황과 기기 전체 위치 서비스 끄기는 재현하지 못했다. |
| 지역명 | 통과 | 서울시청과 도쿄 프리셋을 반올림한 두 지점에서 언어별로 확인했다. 아래 표 참고. |
| 공유 창·취소 | 두 기기 통과 | 기록 카드 PNG를 표시했다. iPad 가로에서도 팝오버가 열렸다. 다른 창이 열린 동안 공유는 false였다. 외부 전송 없이 취소한 뒤 앱이 계속 응답했다. 하루 지난 PNG만 없어지고 최근 PNG와 다른 형식 파일은 남았다. |
| 저장과 검증 | 두 기기 통과 | ‘나의 iPhone’과 ‘나의 iPad’에 `Aromemo-yyyyMMdd-HHmmss.aromemo`로 저장해 완료 문구를 확인했다. 앱과 별개로 저장 전 원본, 이동용 사본, 파일 앱에 저장된 결과를 대조해 모두 일치했다. 파일 창이 열린 상태의 두 번째 파일 요청은 `invalid`였다. |
| 복원과 재시작 | 두 기기 통과 | 기록과 컬렉션을 0개로 바꾸고 백업을 열어 교체를 확인했다. 기록 한 건의 전체 JSON, 사진 바이트, 컬렉션 한 종이 원래와 같았다. 앱 재시작 뒤에도 같았다. |
| 취소 | 버튼은 두 기기 통과, 쓸어 닫기는 iPhone 통과 | iPhone에서 열기 창을 아래로 쓸어 닫고 저장 창은 취소 버튼으로 닫았다. iPad에서는 저장·열기 취소 버튼을 확인했다. iPad 가로에서 저장 창을 아래로 쓸어도 창이 닫히지 않아 해당 동작은 미확인이다. |
| 비밀번호·용량·다른 파일 | 두 기기 통과 | 틀린 비밀번호, 64 MiB보다 1바이트 큰 파일, 일반 텍스트 파일에서 모두 복원이 중단됐다. 기존 상태는 바뀌지 않았고 용량 초과는 별도 안내가 나왔다. 일반 파일에 대한 안내를 고친 뒤 두 기기에서 문구와 정상 파일 열기를 다시 확인했다. |
| 임시 파일 | 두 기기 통과 | 성공·취소·오류 뒤 캐시의 백업 임시 파일과 내보내기용 사본은 모두 0개였다. 공유용 PNG는 수신 앱이 읽을 수 있도록 하루 동안 유지한다. |

### Apple이 반환한 이름과 최종 표시

콘솔이나 보고서에 기기 좌표를 남기지 않았다. 아래는 고정 시험 지점의 세 필드다. `locality` → `subAdministrativeArea` → `administrativeArea` 순서로 빈 값을 건너뛴다.

| 지점·요청 언어 | locality | subAdministrativeArea | administrativeArea | 채널 결과 |
| --- | --- | --- | --- | --- |
| 서울 · 한국어 | 서울특별시 | 없음 | 서울특별시 | 서울특별시 |
| 서울 · 영어 | Seoul | 없음 | Seoul | Seoul |
| 서울 · 일본어 | 서울특별시 | 없음 | 서울특별시 | ソウル |
| 도쿄 · 한국어 | 스기나미구 | 없음 | 도쿄 | 스기나미구 |
| 도쿄 · 영어 | Suginami | 없음 | Tokyo | Suginami |
| 도쿄 · 일본어 | 杉並区 | 없음 | 東京都 | 杉並区 |

Apple은 `ja_JP`와 `ja` 모두 서울을 한글로 반환했다. 앱의 기존 번역에 맞춰 서울은 ‘ソウル’로 표시한다. 영어·일본어에 다른 한글 지명이 돌아오면 다음 필드를 확인하고, 쓸 수 있는 값이 없으면 Dart의 현지화된 ‘내 위치’ 문구를 쓴다. 다른 지역 전체의 번역 품질은 미확인이다.

## 검증

| 범위 | 결과 |
| --- | --- |
| `xcodebuild test` · RunnerTests | iPhone 17 시뮬레이터에서 10개 통과, 건너뜀·실패 0개. 파일명·크기, 링크와 덮어쓰기 방지, 재검증 오류, 취소 정리, 지명 선택, 위치 새로고침·중복 응답을 확인했다. |
| `flutter build ios --no-pub --debug --simulator` | 일반 앱 빌드 성공 |
| `flutter build ios --no-pub --profile --no-codesign` | 서명 없는 기기용 Profile 빌드 성공. 138.6 MB, 실기기 설치는 하지 않았다. |
| `plutil -lint` | Info.plist, 권한 설명 3개, PrivacyInfo.xcprivacy, Xcode 프로젝트 등 6개 통과 |
| `flutter analyze --no-pub lib tool` | 지적 0건 |
| `flutter analyze --no-pub` | 기존 테스트 파일 24건 유지. 경고 2건, 정보 22건. 바꾼 파일 지적 0건 |
| `flutter test --no-pub --reporter expanded` | 855개 통과, 17개 건너뜀, 0개 실패. 기존 탭 위치 경고 46회. 별도 실행한 부분 검사는 합산하지 않았다. |

임시 진입점은 시험 후 저장소에서 제거했다. 이번 시험을 위해 만든 시뮬레이터 세 대는 점검이 끝난 뒤 정리했다. 일반 Debug 빌드는 `lib/main.dart`로 되돌려 iPhone에서 첫 화면까지 확인했다. 빌드된 앱의 최소 버전 15.0, 대략적 위치 기본값, 권한 리소스 세 언어, 파일 접근 사유 두 개를 확인했다. 캡처는 `~/aromemo-sim-captures/native.OvGjtg/` 아래 기기별 `pro-`와 `pad-`로 시작하는 파일에 있다. 주요 파일의 끝은 `gps.png`, `shared.png`, `verified.png`, `restore.png`, `wrong.png`, `big.png`, `other-final.png`이다. 웹용 파일 버튼은 기존처럼 별도 구현을 사용한다.

처음에는 iOS 버튼과 위치 코드가 없어 추가한 검사 두 개가 실패했다. 시뮬레이터에서는 UIKit이 파일 창을 연결하기 전에 실패로 판단해 사본을 지우는 문제를 재현했다. 창이 표시되는 시점에 확인하도록 고쳤다. 또한 파일 제공자가 내보낸 사본의 크기를 한도보다 크게 바꾸면 검증 실패가 `size`로 나오는 것을 Swift 테스트에서 재현했다. 가져오기 용량 초과는 `size`, 저장 후 확인 실패는 `io`로 구분했다.

## 개인정보처리방침의 수정 제안

Hosting은 수정하지 않았다. 한국어·영어 2절의 214~215행, 일본어 3절의 200~201행에서 날씨 권한 괄호와 지역 이름 표시 문장을 아래처럼 바꾸는 안이다. 기존 Google 방침 링크는 유지하고 [Apple 개인정보 처리방침](https://www.apple.com/legal/privacy/) 링크를 함께 둔다. Apple은 [CLGeocoder의 지역명 변환 요청](https://developer.apple.com/documentation/corelocation/clgeocoder/reversegeocodelocation(_:preferredlocale:completionhandler:))이 서버를 사용한다고 설명한다.

- 한국어 권한 표기는 ‘Android의 ACCESS_COARSE_LOCATION, iOS의 앱 사용 중 대략적인 위치’로 넓힌다. 지역 이름 설명은 ‘지역 이름(시·구)을 표시하려고 Android에서는 Google 등 운영체제 제공자의 Geocoder를, iOS에서는 Apple의 CLGeocoder를 사용합니다. 위와 같이 반올림한 좌표가 기기에서 해당 제공자의 서버로 전송될 수 있습니다. 운영자는 좌표를 받지 않으며, 처리에는 해당 제공자의 개인정보처리방침이 적용됩니다.’
- 영어 권한 표기는 ‘ACCESS_COARSE_LOCATION on Android, approximate location while using the app on iOS’로 바꾼다. 지역 이름 설명은 ‘To display your city or district, the app uses Android’s Geocoder or Apple’s CLGeocoder on iOS. Your device may send the same rounded coordinates to the operating system provider, such as Google or Apple. The Operator does not receive them. The provider’s privacy policy applies.’
- 일본어 권한 표기는 ‘Android の ACCESS_COARSE_LOCATION、iOS のアプリ使用中のおおよその位置情報’로 바꾼다. 지역 이름 설명은 ‘地域名（市区町村）の表示には、Android では Geocoder、iOS では Apple の CLGeocoder を使用します。上記と同じ丸めた座標が端末から Google や Apple などの OS 提供者のサーバーに送信されることがあります。運営者はこの座標を受け取りません。取り扱いには各提供者のプライバシーポリシーが適用されます。’

## 남은 확인과 판단

- 실기기와 사용자 iCloud 계정은 사용하지 않았다. 실제 iCloud Drive 다운로드·동기화와 다른 파일 제공자의 읽기 권한, 실기기에서의 위치 정확도·서비스 중단, iOS 15에서의 동작은 미확인이다. 파일 앱에서 다시 읽지 못하면 저장 완료로 표시하지 않는다.
- 이 시험은 위치 채널과 OS 주소 변환까지 확인했다. 운영 OpenWeather의 실제 응답과 네트워크 패킷은 미확인이다. 코드 검사는 실제 패킷을 관찰한 결과가 아니다.
- 사용자 결정이 필요한 기능 변경은 없다. 처리방침의 최종 문구와 반영 시점은 검수 뒤 정할 수 있다. Apple이 지원 중단 예정으로 표시한 CLGeocoder는 지시서와 iOS 15 지원에 맞춰 유지했다.
- 패키지 추가, Android 네이티브·Hosting·콘솔 변경, 배포용 서명·배포, 커밋·push는 하지 않았다. effort 상향은 필요하지 않았다.

## Opus 검수 (12-22)

- 결과: 통과. Swift 파일 4개와 Dart·테스트·설정 diff를 지시서와 Android 구현에 대조했다. 막는 문제는 없었다. 빌드와 테스트는 Astra의 실행 결과이며 검수에서 다시 돌리지 않았다.
- 좌표는 OpenWeather와 OS 주소 변환으로만 가고, 로그·파일·운영자 서버로 가지 않는다. 자동 검사가 Swift 파일까지 본다.
- 저장은 파일을 다시 읽어 SHA-256이 같을 때만 성공으로 처리한다. 일반 파일을 골랐을 때의 안내 문구도 Android와 같다.
- 남은 일: iOS 공개 전에 개인정보처리방침 세 언어에 Apple 주소 변환 문장을 반영한다(배포는 사용자 승인 뒤). 실제 iPhone, iCloud Drive 파일, iOS 15를 확인한다.
