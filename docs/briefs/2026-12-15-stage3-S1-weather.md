# S1 지시서 — 날씨 OpenWeather 전환 + Remote Config 키 + 출처 표기

- **담당**: Antigravity Neon, effort **xhigh** (T3 Code: Antigravity `gemini-4-neon`, `thought_level: xhigh`).
  설계 8장은 Astra high였으나, 사용자가 Astra 사용량 때문에 Neon을 선호해서 설계 8장의 대안대로 Neon xhigh로 보냄. 위치 규칙이 걸린 작업이라 xhigh
- **브랜치**: `feature/weather-openweather` (main에서 시작). 끝나면 Opus 검수 뒤 fast-forward로 합침
- **같이 진행되는 작업**: S2 결제(`feature/billing`, Astra)가 동시에 진행됩니다. **`lib/state/providers.dart`, `lib/widgets/paywall_sheet.dart`, `functions/`, `tool/build_release.ps1`은 건드리지 않습니다.**
  `pubspec.yaml`·`pubspec.lock`·`lib/core/i18n_ja.dart`는 둘 다 고칠 수 있어 합칠 때 Opus가 정리합니다(그 파일에서는 필요한 줄만 추가하고 다른 줄의 순서·형식을 바꾸지 않음)
- **먼저 읽을 것**: `AGENTS.md`, `docs/briefs/2026-12-15-stage3-monetization-design.md`(2장 OpenWeather·Remote Config 행, **3장 전체**, 9장 V7), 이 문서
- **지금 코드 기준**: `lib/data/weather_fetcher_stub.dart`(기기), `weather_fetcher_web.dart`(웹 미리보기), `weather_recommender.dart`(`WeatherKind`, `WeatherSnapshot.fromCurrent`),
  `weather_service.dart`(`WeatherController`), 날씨 화면 `lib/features/home/home_screen.dart`(날씨 카드), `lib/features/record/record_weather_row.dart`, `lib/widgets/weather_location_sheet.dart`,
  Firebase 시작 `lib/core/firebase_startup.dart`, 테스트 `test/location_privacy_test.dart`·`weather_response_test.dart`·`weather_status_test.dart`·`weather_recording_test.dart`·`diary_weather_test.dart`
- **패키지 승인(12-15)**: `firebase_remote_config` — `firebase_remote_config: ^7.2.0`(다른 Firebase 패키지와 같은 `^` 방식). `firebase_core ^5.2.0`과 맞는지 `flutter pub get` 결과로 확인. 다른 패키지는 추가하지 않음
- **배포·콘솔 변경을 하지 않습니다.** Remote Config 매개변수 등록과 키 입력은 검수 뒤 사용자가 합니다. 약관 페이지(`hosting/`)도 이번에 고치지 않습니다(S5에서 한 번에)

## 반드시 지킬 것(위치·비밀)

1. **위치 좌표는 기기에서 `api.openweathermap.org`로만** 보냅니다. 소수 둘째 자리(약 1km)로 반올림. 운영자 서버·로그·Crashlytics·Remote Config 조건에 좌표를 넣지 않습니다
2. **키가 없으면 위치를 읽지 않습니다.** 키를 먼저 확인하고, 비어 있거나 형식이 틀리면 GPS 조회·위치 권한 창 없이 바로 실패(계절 기본 날씨, `WeatherFetchStatus.failed`)
3. **키·요청 주소·응답 본문을 어디에도 남기지 않습니다**(print·debugPrint·log·Crashlytics·예외 메시지·화면). 요청 주소에 키가 들어가므로 HTTP 예외는 잡아서 버림(지금처럼 `catch (_)`)
4. 키는 비밀로 취급하지 않지만(Remote Config 값은 사용자가 볼 수 있음 — Firebase 공식 안내) 코드·Git·채팅에도 넣지 않습니다. 앱 기본값은 빈 문자열

## 할 일

### 1. 키 받기 — Remote Config(`lib/core/` 새 파일, 예: `remote_settings.dart`)

- 작은 인터페이스(예: `WeatherKeySource` — `Future<String?> openWeatherKey()`)를 두고 Firebase 구현과 테스트용 가짜를 분리. `WeatherController`가 provider로 받아 씀(테스트에서 override)
- Firebase 구현:
  - `supportsNativeFirebase`가 false(웹·데스크톱·테스트)면 바로 null
  - `await firebaseApp` → `FirebaseRemoteConfig.instance` → `setConfigSettings(RemoteConfigSettings(fetchTimeout: 5초, minimumFetchInterval: 1시간))`
    → `setDefaults({'openweather_api_key': ''})` → `fetchAndActivate()`
  - **앱 실행당 한 번만** 가져옴(Future를 저장해 두고 재사용). 가져오기가 실패·시간 초과여도 `getString('openweather_api_key')`를 읽음
    (전에 활성화된 값이 기기에 남아 있으면 오프라인에서도 동작) — 이 동작이 7.2.0에서 맞는지 공식 문서로 확인해 보고(R-c)
  - 값은 `trim()` 뒤 `^[A-Za-z0-9]{16,64}$`일 때만 사용, 아니면 null(형식 근거 R-b)
  - 예외는 모두 잡아 null. Firebase 설정이 없는 빌드에서도 앱이 멈추지 않아야 함
- 실시간 업데이트 리스너(`onConfigUpdated`)는 쓰지 않음(필요 없음, 연결 유지 비용)

### 2. 기기 날씨 조회(`weather_fetcher_stub.dart`)

- `fetchCurrentLocationWeather`에 키를 인자로 받게 바꿈(예: `required String? apiKey`). 키가 null이면 **위치를 읽기 전에** null 반환
- 요청: `Uri.https('api.openweathermap.org', '/data/2.5/weather', {'lat': lat.toStringAsFixed(2), 'lon': lon.toStringAsFixed(2), 'appid': apiKey, 'units': 'metric'})`
  - `lang`은 보내지 않음(설명 문구를 쓰지 않음). `name`(지명) 필드는 쓰지 않음 — 지명은 지금처럼 기기 운영체제(`reverseGeocode`)
  - 지금의 안전장치 유지: 리디렉션 금지, 응답 64KB 제한, 8초 제한, 연결 실패·시간 초과만 1번 재시도, 200이 아니면 재시도 없이 null(401 키 무효·429 한도 포함)
- 파일 머리 주석의 Open-Meteo 설명을 OpenWeather로 고침(위치 규칙 문장은 유지)

### 3. 응답 → 우리 형식(`weather_recommender.dart`)

- `WeatherSnapshot.fromCurrent`(Open-Meteo 형식)를 OpenWeather 형식으로 교체(예: `fromOpenWeather(Map json, …)`). 읽는 값:
  - `main.temp`(°C), `main.humidity`(%, 0~100), `wind.speed`(m/s, 0 이상) → **km/h로 ×3.6**(화면 단위 유지), `weather[0].id`(정수 200~899)
  - 하나라도 없거나, 숫자가 아니거나, 유한하지 않거나, 범위 밖이면 null(지금처럼 임의 값으로 채워 기록하지 않음)
- `WeatherKind.fromWmoCode`를 `fromOpenWeatherId`로 교체(설계 3장 2번):

  | id | WeatherKind |
  | --- | --- |
  | 200~299 | storm |
  | 300~399, 500~599(511 포함) | rain |
  | 600~699 | snow |
  | 771, 781 | storm |
  | 700~799의 그 밖 | fog |
  | 800 | clear |
  | 801, 802 | partlyCloudy |
  | 803, 804 | cloudy |
  | 그 밖(정의되지 않은 값) | 응답 거부(null) |

- `WeatherKind` 주석(“Open-Meteo WMO”)도 고침. **enum 이름·순서·라벨은 바꾸지 않음** — 기존 기록의 `weatherKind` 문자열이 그대로 읽혀야 함
- Open-Meteo 형식 처리 코드는 남기지 않음

### 4. 웹 미리보기(`weather_fetcher_web.dart`)

- 배포하지 않는 개발용이고 웹에는 Remote Config 설정이 없음 → **웹은 날씨를 끔**: 위치(`geolocation`)도 읽지 않고 네트워크도 부르지 않고 바로 null
- Open-Meteo 주소·`fetch` JS 연동·도시 근접 매칭 등 더는 쓰지 않는 코드는 지움(조건부 import가 요구하는 함수 모양만 남김)

### 5. 출처 표기

OpenWeather 무료 요금제 조건: "Weather data provided by OpenWeather" + `https://openweathermap.org/` 링크 + 로고(설계 2장, 공식 가이드).
- 표시 위치: **홈 날씨 카드**, **기록 화면 날씨 줄**(`record_weather_row.dart`), **날씨 위치 시트**(`weather_location_sheet.dart`). 실제 날씨를 받았을 때만 보여도 되고 항상 보여도 됨(선택 근거 보고)
- 문구는 3개 언어 모두 영어 원문 그대로 "Weather data provided by OpenWeather"(공식 가이드가 번역을 허용하면 번역해도 됨 — 근거 보고). 누르면 `openExternal`로 `https://openweathermap.org/`
- **로고(V7)**: OpenWeather 공식 사이트·공식 브랜드 자료에서 받은 원본만 `assets/brand/`에 넣음. 직접 그리거나 다른 곳에서 받지 않음.
  공식 파일을 찾지 못하거나 사용 조건이 불분명하면 **로고 없이 문구 + 링크까지만 하고 보고**(Opus가 정함). 쓰지 않는 파일은 넣지 않음
- 작게, 본문 흐름을 해치지 않게. 7개 화면 크기(`test/smoke_screens_test.dart`) × 3개 언어에서 넘침 없음. 누르기 영역은 다른 버튼과 겹치지 않게

### 6. 날씨 상태 흐름(`weather_service.dart`)

- `refresh()`: 키를 먼저 받음 → null이면 조회하지 않고 `failed`. 키가 있으면 지금처럼 조회
- 키 provider는 앱 실행 중 한 번 받은 값을 재사용(매 새로고침마다 Remote Config를 부르지 않음. 위 1번의 "실행당 한 번")
- 화면 안내 문구는 지금 것을 그대로 씀(키 없음과 네트워크 실패를 구분해 보여 주지 않음 — 사용자가 할 수 있는 일이 같음)

### 7. 위치 규칙 테스트(`test/location_privacy_test.dart`)

- 기기 위치를 읽는 파일: `weather_fetcher_stub.dart` **하나뿐**(웹은 이제 읽지 않음)
- 기기 파일의 외부 호스트: `{'api.openweathermap.org'}`만. `'lat': lat.toStringAsFixed(2)`, `'lon': lon.toStringAsFixed(2)` 확인, `http://` 없음
- 웹 파일: `https://` 주소가 하나도 없고 `geolocation`·`fetch` 호출이 없음
- 나머지 검사(날씨 파일 밖 좌표 키 금지, 운영자 서버 코드·서버 함수에 좌표 없음)는 그대로 유지. 새 Remote Config 파일에도 좌표 키가 없어야 함
- 새로 추가: 날씨 조회 파일과 Remote Config 파일에 `print(`·`debugPrint(`·단어 경계가 있는 `log(`(정규식 `\blog\(` — `showDialog(` 같은 이름은 걸리지 않게)·`recordError`·`FirebaseCrashlytics`가 없음(키·주소 누출 방지)

## 확인할 것(보고서에 공식 문서 주소와 함께)

- **R-a** `/data/2.5/weather` 응답 필드(`main.temp`·`main.humidity`·`wind.speed`·`weather[0].id`)와 `units=metric`일 때 단위(풍속 m/s) — 공식 문서
- **R-b** OpenWeather API 키 형식(길이·문자). 위 정규식이 실제 키를 거부하지 않는지(사용자 키 값은 묻지 말고 문서·예시로)
- **R-c** `firebase_remote_config` 7.2.0: `fetchAndActivate` 실패 때 전에 활성화된 값이 남는지, 첫 실행 오프라인이면 기본값(빈 문자열)인지, Android 추가 설정(매니페스트·Gradle) 필요 여부
- **R-d (V7)** OpenWeather 로고 파일 출처 주소와 표기 규칙(크기·색·링크). 찾지 못했으면 찾아본 곳
- **R-e** OpenWeather 오류 응답 코드(401·404·429)와 무료 요금제 한도 초과 때 동작 — 문서 근거

## 완료 기준(테스트)

1. 응답 변환 테스트(`weather_response_test.dart` 갱신): 정상 응답 → 기온·습도·풍속(m/s×3.6)·종류 / 필드 빠짐·문자열 숫자·NaN·습도 101·음수 풍속·`weather` 빈 배열 → null / 위 표의 경계값 전부(200, 299, 300, 511, 599, 600, 701, 741, 771, 781, 800, 801, 802, 803, 804, 900 → null)
2. 키 흐름 테스트(가짜 키 공급자): 키 null·빈 값·형식 위반 → **위치를 읽지 않고**(가짜 위치 채널 호출 0회) `failed` / 키 정상 → 조회. 키 공급자는 실행당 한 번만 불림
3. 기존 날씨 테스트(`weather_status_test`·`weather_recording_test`·`diary_weather_test`) 통과. 기존 기록의 `weatherKind` 문자열 7개가 그대로 읽힘
4. 출처 표기 위젯 테스트: 홈 카드·기록 날씨 줄·위치 시트에 문구가 있고 누르면 `https://openweathermap.org/`을 엶. 7개 크기 × 3개 언어 넘침 없음
5. `test/location_privacy_test.dart`(위 7번대로 갱신) 통과. 저장소 전체(`lib/`·`test/`·`tool/`)에 `open-meteo` 주소가 남지 않음(`hosting/`·`docs/`는 S5 대상이라 제외)
6. `flutter analyze`: `lib/`·`tool/` 0건(테스트 파일 기존 경고 24건을 늘리지 않음). `flutter test` 전부 통과(통과·건너뜀 수 보고)
7. 테스트 APK 빌드 성공(`tool\build_release.ps1`, 네이버 비밀값이 PC에 없으면 T3b처럼 임시 가짜 값으로 빌드만 확인하고 **바로 지움**), `zipalign -c -P 16 4` 통과, 서명 인증서가 기존과 같음

## 하지 않을 것

약관·개인정보 페이지 수정(S5), Remote Config 콘솔 등록·키 입력·배포, 날씨 예보(시간별·주간) 추가, 지명 API 사용, 결제·광고 코드, main 병합, APK 업로드, `functions/`·`providers.dart`·`paywall_sheet.dart`·`build_release.ps1` 수정

## 보고

`AGENTS.md` 3장 4번 형식. 추가로:
- R-a~R-e 결과와 공식 문서 주소
- 출처 표기 위치·모양(스크린숏이 있으면 경로), 로고 출처 또는 로고를 넣지 못한 이유
- 바뀐 패키지 버전(`pubspec.lock`의 `firebase_remote_config`·딸린 패키지)
- 사용자가 할 일: Firebase 콘솔 Remote Config에 매개변수 `openweather_api_key`(문자열) 추가 → 값에 OpenWeather 키 → 게시. 테스트 기기에서 확인하는 방법
- 설계와 다르게 한 부분과 이유
