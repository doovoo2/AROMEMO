# AROMEMO 백업과 출시 준비 · 2026-12-13

기준 커밋은 `c289810`이다. 12월 11일 개발 계획과 인수인계 문서는 해당 커밋 전의 기록이다. APK 업데이트 때마다 사용자가 실제 기기에서 확인하고 있다. 이번 작업에서는 Android용 파일 백업과 모바일 보안 저장소, 테스트 서명과 업로드 서명 분리를 구현했다.

## 1. 다음 APK 업데이트에서 확인할 내용

이전 앱을 지우지 말고 테스트 APK를 덮어 설치한다. 설치 실패 시 기존 앱을 삭제하지 않는다. 앱을 두 번 열어 일기와 병 사진, 기존 로그인·PRO 상태를 확인한다. 보안 저장소 경고가 보이면 잠금을 해제하고 앱을 다시 연다. 키 이전 후 이전 버전 APK를 다시 설치하면 계정·PRO 상태를 읽지 못할 수 있다.

1. 설정 → 내 일기 지키기 → **백업 파일 만들기**를 누른다. 다른 곳에 쓰지 않는 12자 이상의 긴 비밀번호를 두 번 입력한다. 앱에는 비밀번호 복구 기능이 없다. 비밀번호 관리 앱에 따로 기록한다.
2. 시스템 파일 선택기로 앱 외부의 폴더에 `.aromemo` 파일을 저장한다. 기기 분실에 대비하려면 별도 저장 장치에도 복사한다. 저장 완료 창에 기록 수·사진 수·크기가 표시되는지 확인한다. 저장한 파일을 다시 읽어 SHA-256이 일치해야 성공으로 표시한다. 다시 읽기를 지원하지 않는 저장소에서 실패하면 로컬 폴더에 먼저 저장한다.
3. **백업 파일 불러오기**를 누르고 비밀번호와 파일을 지정한다. 해독 후 표시되는 기록 수와 사진 수를 확인하고 **취소**한다. 여기까지는 현재 일기를 바꾸지 않는다. 비밀번호가 다르거나 파일이 잘렸을 때 복원 확인이 뜨지 않아야 한다.
4. 전체 복원은 비어 있는 별도 테스트 기기에서 먼저 확인한다. **복원하기**는 현재 기록과 사진을 교체한다. 재실행 후 새로 만든 기록, 과거 기록, 병 사진, 보관 향수, 조합, 아바타, 테마를 비교한다. 원본 기기의 데이터를 지우기 전에 이 검증을 마친다.

### 파일 범위와 한도

- 기록·기록 사진·병 사진·컬렉션·병 설정·직접 등록 및 보관 향수·레이어링 조합·아바타·컬러 프리셋이 대상이다. 로그인과 PRO, 기기 보안 키, 업로드 키는 포함하지 않는다.
- Android에서 정상적으로 열린 SQLite 저장소에 제공한다. iOS의 파일 선택기는 후속 작업이다. 기존 클립보드 JSON은 평문이고 사진이 제외될 수 있다.
- 파일 1 GB(12-26에 64 MiB에서 늘림), 본문과 사진 순서 정보 15 MiB, 개별 사진 1 MiB까지 허용한다. 기존 수량 한도도 유지한다. 불러올 때 기록 사진은 메모리에 올리지 않고 앱 전용 임시 폴더에 한 장씩 풀었다가 사진 폴더로 옮긴다. 한도는 `DiaryArchive.maxBytes`, `BackupDocuments.kt`, `DiaryTransfer.swift` 세 곳이 같아야 한다.
- 누락된 사진, 읽지 못한 DB 행, 미저장 변경, 이전 과정에서 따로 보존한 불량 사진이 있으면 완전한 파일 백업을 중단한다. 사진이 빠진 파일로 자동 전환하지 않는다. 파일 검증은 바이트 무결성을 다룬다. 모든 이미지가 화면에 정상 표시되는지는 기기에서 확인한다.
- `AROMEMO1` 헤더와 무작위 16바이트 salt를 쓴다. 비밀번호의 UTF-8 바이트에서 Argon2id(19 MiB, 2회, 병렬도 1)로 파일별 256비트 키를 유도한다. AES-256-GCM으로 본문과 사진을 각각 인증·암호화한다. 프레임마다 12바이트 순번 nonce, 헤더를 AAD로 사용한다. 길이, 순서와 끝까지 확인한 뒤 기존 SQLite 교체 트랜잭션을 실행한다. [OWASP 키 유도 권장값](https://cheatsheetseries.owasp.org/cheatsheets/Password_Storage_Cheat_Sheet.html)과 [인증 암호화 지침](https://cheatsheetseries.owasp.org/cheatsheets/Cryptographic_Storage_Cheat_Sheet.html)을 참고했다.
- 모바일에서 기존 계정·PRO·일부 캐시용 키를 flutter_secure_storage로 옮긴다. 저장한 키를 다시 읽어 검증한 다음 기존 SharedPreferences의 키를 지운다. 키 저장소가 잠겨 있으면 원래 암호문을 보호하고 일기를 열어 둔다. 이때 계정과 PRO 변경은 유지되지 않는다. 일기 DB와 기기 내부 사진 자체에는 이번 암호화가 적용되지 않는다.

## 2. Google Play 업로드 키 보관

업로드 키를 이 PC에 생성했다. 다시 만들 필요가 없다. [Play App Signing](https://developer.android.com/studio/publish/app-signing)에서는 개발자가 업로드 파일에 서명하고 Google Play가 배포 앱에 서명한다. 휴대폰 업데이트에 쓰는 현재 테스트용 인증서는 그대로 유지한다.

1. 파일 탐색기 주소창에 `%USERPROFILE%\.aromemo-signing`을 입력한다. `upload.p12`를 **암호화된 외장 저장 장치**에 별도 복사한다. 원본을 이동하거나 이름을 바꾸지 않는다. 키의 별칭은 `upload`이다.
2. 화면 공유와 녹화를 끄고 현재 Windows 계정의 PowerShell에서 다음 명령을 실행한다. 보기 버튼을 누르는 동안만 표시되는 비밀번호를 비밀번호 관리 앱에 옮긴다. 키와 비밀번호는 채팅·이메일·Git에 올리지 않는다.

```powershell
Set-Location -LiteralPath 'D:\Fragrance Diary'
& '.\tool\view_upload_password.ps1'
```

3. `password.dpapi`는 Windows 계정에 연결된 [DPAPI 보호 파일](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.security/convertfrom-securestring)이다. 운영체제 재설치나 다른 PC에 대비해 **실제 비밀번호를 따로 보관**한다. 외장 장치의 사본으로 아래 검증을 실행하고 비밀번호 관리자에 보관한 값을 직접 입력한다. 예시의 경로를 실제 사본 위치로 바꾼다.

```powershell
& "$env:ProgramFiles\Android\Android Studio\jbr\bin\keytool.exe" '-J-Duser.language=en' '-J-Duser.country=US' -list -v -keystore 'E:\backup\upload.p12' -alias upload
```

인증서 SHA-256은 `FE:2E:17:C2:91:AD:02:71:EF:CA:A3:19:EA:A2:75:81:E7:35:0B:90:10:CB:A6:2B:AA:56:38:FF:95:CD:6C:E9`이다. 사본의 지문과 비교한다.

### 빌드와 운영

- `tool\build_release.ps1 -Copy 'D:\Fragrance Diary\build'`는 기존 디버그 서명의 ARM64 테스트 APK(`-test-FREE`)를 생성한다. `-BillingTest`를 붙이면 시험 결제로 PRO를 켤 수 있는 `-test-PRO`가 나온다. 배포할 때는 둘 다 만든다(27-01-02). Android 테스트 서명의 SHA-1은 `AC:A6:DE:B4:3B:F4:96:AD:77:F0:69:EA:38:3A:CB:C0:5C:54:9C:DB`이다.
- 이 테스트 APK에만 ARM64 네이티브 라이브러리 압축을 적용한다. 빌드 스크립트는 복사 전에 앱과 Flutter 엔진의 압축 여부, 다른 아키텍처의 혼입 여부를 확인한다. 일반 개발 빌드와 Play용 AAB에는 이 설정을 적용하지 않는다.
- `3fc268f`와 같은 앱 코드로 비교했을 때 APK는 66.4 MiB에서 54.5 MiB로 줄었다. [Android가 설치 시 라이브러리를 별도로 추출](https://developer.android.com/guide/practices/page-sizes)하므로 APK와 추출 파일을 합친 용량은 기존보다 약 9.1 MiB 늘어날 수 있다. 실제 설치 용량은 기기에서 확인한다.
- 스토어에는 소스 변경을 커밋한 뒤 `tool\build_release.ps1 -Store`로 만든 AAB를 사용한다. `android/key.properties`에는 경로와 별칭만 기록했다. 스크립트가 같은 Windows 계정에서 빌드할 때 암호를 읽어 프로세스 환경으로 전달한다. 새 PC에서는 기존 키 파일을 복원하고 경로와 별칭을 지정한다. 보호 파일이 없으면 스크립트가 암호를 묻는다.
- 빌드마다 `symbols/` 하위의 타임스탬프 폴더에 심벌과 결과 파일의 SHA-256을 남긴다. 출시 APK 또는 AAB와 함께 보존한다. Play 배포 버전 로그인에는 Play Console의 **앱 서명 인증서** 지문도 등록한다.

### Firebase Crashlytics

- Firebase 프로젝트 `aromemo`에 Android와 iOS를 각각 `com.aromemo.app`으로 등록했다. 새 PC에서는 [프로젝트 설정](https://console.firebase.google.com/project/aromemo/settings/general)에서 두 구성 파일을 받아 `android/app/google-services.json`과 `ios/Runner/GoogleService-Info.plist`에 둔다. 두 파일은 Git에서 제외한다. Google 로그인 설정을 바꾸면 Android 구성 파일을 다시 받는다.
- [오류 보고](https://firebase.google.com/docs/crashlytics/flutter/customize-crash-reports)는 기기별로 기본 꺼짐이다. 설정에서 켜면 Firebase Crashlytics가 충돌 정보를 전송한다. 끈 뒤에는 앱을 완전히 종료하고 다시 연다. 꺼진 상태로 시작할 때 SDK의 미전송 보고서 삭제를 요청한다. Flutter 코드에서는 예외 본문·사용자 ID·진단 로그를 첨부하지 않고 오류 유형과 필터링한 호출 스택만 전달한다. 네이티브 SDK가 만드는 보고서도 실기기에서 별도로 확인한다.
- Android는 Gradle 플러그인으로 R8 매핑을 처리한다. **각 APK·AAB 빌드 직후, 첫 오류 전송 전에** 빌드가 출력한 심벌 폴더로 아래 명령을 실행한다. `-WhatIf`를 붙이면 로컬 변환과 보관까지만 실행한다. [Flutter 심벌 업로드](https://firebase.google.com/docs/crashlytics/flutter/get-started)에 쓰는 Breakpad 파일에서 개발 PC의 사용자·프로젝트 경로를 제거하고 파일 번호와 주소를 유지한다. 원본 `.symbols`는 로컬에 둔다. 원본 폴더를 Firebase CLI에 직접 넘기면 경로 제거를 건너뛰게 된다.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\tool\upload_crashlytics_symbols.ps1 -Symbols 'symbols\<해당 빌드 폴더>'
```

1. 기존 테스트 앱 위에 새 APK를 설치한 뒤 설정 → **오류 보고 보내기**를 켠다. **테스트 오류 기록**을 한 번 누르고, 앱을 완전히 종료한 뒤 다시 연다. 이 버튼은 빌드 스크립트의 테스트 APK에서만 표시된다.
2. [Crashlytics 콘솔](https://console.firebase.google.com/project/aromemo/crashlytics)에서 Android 앱의 비치명적 오류 `AromemoTestReport`를 찾는다. 호출 위치가 해독되고 일기 내용·사진 경로·키·위치가 없는지 확인한다. 버튼의 성공 안내는 기기에서 기록했다는 뜻이며 서버 수신은 콘솔에서 확인한다.
3. iOS는 Runner에 plist를 포함하고 Swift Package Manager용 dSYM 업로드 단계를 추가했다. Mac에서 기기용 빌드 및 [dSYM 처리](https://firebase.google.com/docs/crashlytics/ios/get-deobfuscated-reports)를 확인한다. 테스트할 때만 `--dart-define=AROMEMO_TEST_REPORT=true`를 사용하고 배포 빌드에서는 생략한다.
   - iOS 정식 스토어 빌드에만 `--dart-define=AROMEMO_USAGE_MAJOR=1`을 넘긴다. 테스트 빌드는 생략하고, 앱 주 버전이 오르면 서버 허용 목록과 함께 갱신한다.

#### Android 스택에 주소만 표시될 때

Dart 3.14의 새 심벌명이 포함된 보고서가 해독되지 않는 [FlutterFire 사례](https://github.com/firebase/flutterfire/issues/18993)가 있다. Android에서 Crashlytics로 전달하는 프레임 중 `abs`·`virt`·오프셋을 모두 가진 `_kDartSnapshotText`만 기존 이름 `_kDartIsolateSnapshotInstructions`로 바꾼다. 주소와 빌드 ID는 그대로 유지한다. 새 APK에서 생성한 이벤트로 콘솔 표시를 확인한다. SDK 또는 서버에서 새 형식이 지원되면 호환 처리 제거를 검토한다.

콘솔의 스택 추적 탭에서 TXT를 내려받아 아래 명령으로 로컬 해독할 수 있다. 앱 버전이 같아도 빌드가 다르면 주소가 달라진다. `SHA256.txt`로 배포한 APK를 대조하고 해당 기기 ABI의 `.sym`을 고른다. 스택에 빌드 ID가 있으면 도구가 일치 여부를 검사한다. 결과는 `virt` 주소 기준이며 줄 정보가 없으면 `unresolved`로 표시한다.

```powershell
dart tool/crashlytics_symbols.dart decode 'symbols\<해당 빌드 폴더>\breakpad\<해당 ABI 파일>.sym' 'build\trace.txt'
```

## 3. 무료 상업용 날씨 API 검토

기기에서 직접 조회하는 기존 설계를 유지한다. 이번 APK의 통신 대상은 여전히 Open-Meteo다. [무료 API 약관](https://open-meteo.com/en/terms)은 광고·구독이 있는 앱을 상업적 사용으로 분류하므로 수익 기능 출시 전에 전환하거나 상업 계약을 확보한다.

| 후보 | 공식 안내와 판단 |
| --- | --- |
| [OpenWeather Current Weather](https://openweathermap.org/price) | 첫 검증 후보. 무료 플랜은 분당 60회, 월 100만 회다. 상업 이용 시 출처 표시와 ODbL 조건을 검토한다. 사용량에 따라 비용이 발생하는 One Call은 선택하지 않는다. |
| [WeatherAPI.com](https://www.weatherapi.com/pricing) | 무료 상업용 월 10만 회. [API 약관](https://www.weatherapi.com/terms)의 현재 날씨 캐시 60분 제한과 면책 안내 의무가 있다. 일기에 기온·날씨 종류를 장기 보관하고 공유할 수 있는지 공급자 확인이 필요하다. |
| [MET Norway](https://api.met.no/doc/TermsOfService) | 앱에서 직접 호출하는 방식을 권장하지 않고, 트래픽이 커지면 캐싱 프록시를 요구한다. 좌표를 운영자 서버에 보내지 않는 현재 원칙과 충돌할 수 있다. |

### OpenWeather 연결 확인

1. [무료 계정](https://home.openweathermap.org/users/sign_up)을 만들고 [API Keys](https://home.openweathermap.org/api_keys)에서 테스트 키를 준비한다. 유료 상품이나 One Call은 신청하지 않는다.
2. 프로젝트 루트의 PowerShell에서 `& '.\tool\check_openweather.ps1'`을 실행한다. 키는 가려진 입력창에만 입력한다. 서울 고정 좌표로 HTTPS 요청 한 번을 보내며 기기의 위치를 읽지 않는다. `-WhatIf`로 실행하면 네트워크를 사용하지 않는다. 401이면 키와 활성화 여부를, 429이면 할당량을 확인한다.
3. [현재 날씨 응답](https://openweathermap.org/api/current)의 섭씨·습도·풍속과 관측 시각을 확인한다. metric 풍속은 m/s이므로 3.6을 곱해 km/h로 변환한다. [상태 코드](https://openweathermap.org/weather-conditions)는 현재 WMO 코드와 달라 별도 변환이 필요하다. 기온 0도와 무풍을 허용하고, 값 누락 및 만료는 저장하지 않는다.
4. 앱 전환 전 키 사용 제한·회전·쿼터 대응, 일기 장기 보관과 공유 카드의 라이선스 범위, 출처 표기, 개인정보처리방침 3개 언어와 위치 테스트를 함께 확인한다. APK에 공용 비밀키를 넣지 않는다. 공급자 전환 후에도 두 곳에 좌표를 동시에 보내거나 실패 시 다른 제공자로 자동 전송하지 않는다.
