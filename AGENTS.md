# AGENTS.md — Aromemo 공동 작업 규칙

Aromemo: My Fragrance Diary(Flutter, 앱 ID `com.aromemo.app`)를 여러 AI 도구가 함께 만듭니다.
이 파일은 모든 도구가 작업 전에 읽는 공통 규칙입니다. 진행 상황과 일정은 `docs/DEV_PLAN_2026-12-11.md`,
빌드·서명·백업·Crashlytics 절차는 `docs/RELEASE_PREP_2026-12-13.md`를 봅니다.

## 1. 역할

| 도구 | 맡는 일 |
| --- | --- |
| **Claude Opus 5.5** (T3 Code, Claude) | 전체 설계·계획·작업 지시서·검수. 법·개인정보·보안 판단 |
| **ChatGPT 6.3 Astra** (T3 Code, Codex `gpt-6.3-astra`) | 코딩. 검증이 중요한 기반 작업 위주 |
| **Antigravity Neon** (T3 Code, Antigravity `gemini-4-neon`) | 코딩. 화면·시각 작업과 홍보물 위주 |
| **Antigravity NB3** (Nano Banana 3) | 이미지 생성(아바타 의상, 노트 그림, 홍보 그림 소재) |

### 작업 배정 기준

아래는 이 저장소에서 지금까지 나온 결과를 보고 정한 기준입니다. 써 보면서 조정합니다.

| 작업 | 1순위 | 이유 |
| --- | --- | --- |
| 로그인(Firebase Auth·맞춤 토큰 서버 함수)·계정 삭제·결제(RevenueCat)·광고 동의(UMP) | Astra | 돈·계정·개인정보가 걸린 작업. Astra는 서명·Crashlytics 심벌·암호화 백업에서 재현 테스트와 해시 대조로 꼼꼼히 검증함 |
| 빌드·서명·Crashlytics·APK 배포 스크립트, 데이터 이전, 날씨 API 전환(OpenWeather) | Astra | 같은 이유. PowerShell 도구와 Drive 업로드 경험이 있음 |
| iOS 네이티브(Swift 채널, 서명, dSYM) | Astra | Mac 준비 뒤 |
| 새 화면, 화면 다듬기, 애니메이션, 로그인·페이월 화면의 디자인 | Neon | 넓은 화면 기능을 빠르게 만들어 왔음(레이어링·통계·공유 카드·로그인 화면) |
| 홍보 이미지 배치, 스토어 스크린샷, 스토어 문구 3개 언어 | Neon | NB3와 같은 Antigravity 안에서 이미지 소재를 바로 다룰 수 있음 |
| 이미지 생성 | NB3 | 비용 규칙(5장)을 지킴 |
| 카탈로그 향수 데이터 초안 | Neon | 사실 정확도는 Opus가 검수 |
| 설계, 리뷰, 출시 전 감사 | Opus | |

Neon 결과에서 예전에 자주 나온 문제(검수 때 특히 봄): 확인 안 된 카탈로그 데이터, 쓰지 않는 이미지 파일,
영어·일본어 화면에 한국어가 섞임, 작은 화면에서 넘침.
Astra 결과에서 볼 점: 분석·테스트 결과를 어느 범위로 돌렸는지 보고서에 정확히 적기.

## 2. Effort(추론 강도)

| 도구 | 기본 | 올려야 할 때 |
| --- | --- | --- |
| Opus | high | **xhigh**: 단계 설계(로그인·결제·계정 삭제), 보안·개인정보 리뷰, 원인 찾기 어려운 버그. **max**: 출시 직전 전체 감사 |
| Astra | **high**(T3 Code 기본값이 low라 반드시 지정) | **xhigh**: 인증·결제·계정 삭제·암호화·DB 이전 구현, 재현이 어려운 버그. **max** 이상: 사용자 승인 뒤에만 |
| Neon | high | **xhigh**: 여러 화면에 걸친 구조 변경, 3개 언어 전체 점검 |
| NB3 | 5장 비용 규칙 | 의상 합성처럼 어려운 생성만 high |

작업 중 지금 강도로는 부족하다고 판단되면 추측으로 진행하지 말고 멈춘 뒤 보고서에
`effort 상향 필요: <xhigh|max> — <이유>`를 적습니다. Opus가 사용자에게 상향을 요청합니다.

## 3. T3 Code 작업 흐름

1. **지시서**: Opus가 작업마다 지시서를 씁니다(범위, 바꿀 파일, 지킬 규칙, 완료 기준 테스트, 담당 도구와 effort).
   길면 `docs/briefs/YYYY-MM-DD-<주제>.md`에 둡니다.
2. **전달**: 사용자가 Astra·Neon 스레드에 붙여 넣거나, Opus가 T3 Code의 `delegate_task`로 보냅니다.
   `delegate_task`로 보낼 때는 모델과 effort를 반드시 지정합니다(Astra `reasoningEffort: high`, Neon `thought_level: high`).
3. **브랜치**
   - 두 도구 이상이 동시에 일하면 각자 별도 워크트리와 브랜치(`feature/<주제>`, `fix/<주제>`)에서 합니다.
     같은 파일을 두 도구가 동시에 고치지 않습니다.
   - 사용자가 한 스레드에서 바로 요청한 작은 수정은 `main`에 커밋해도 됩니다.
   - 단계 작업(로그인, 결제, 날씨 전환, iOS)은 브랜치에서 하고 Opus 검수 뒤 `main`에 fast-forward로 합칩니다.
4. **보고**: 작업을 마치면 아래 형식으로 보고합니다.
   - 바꾼 파일과 이유
   - 실행한 검증과 결과 수(통과·건너뜀·실패, 분석 범위)
   - 확인하지 못한 것(실기기, iOS 등)
   - 사용자가 정할 것, effort 상향 필요 여부
5. **검수**: Opus가 지시서와 비교해 diff를 읽기 전용으로 검토하고 문제 목록을 냅니다. 고친 뒤 합칩니다.
6. **배포**: 사용자가 요청하면 7장 절차로 APK를 만들어 올립니다.

커밋·APK 업로드는 사용자가 요청할 때만 합니다. 원격 저장소는 없습니다(push 없음).

## 4. 반드시 지킬 규칙

### 개인정보·보안
- **위치 좌표는 기기에서 날씨 API로만 보냅니다.** 운영자 서버(Firebase 함수·Firestore·로그·분석·Crashlytics 포함)에
  위도·경도를 절대 넣지 않습니다. 서버를 거치면 위치기반서비스사업 신고 대상이 됩니다(위치정보법 제9조).
  `test/location_privacy_test.dart`가 지킵니다. 날씨 API 키는 Firebase Remote Config로 내려 주고 바꿀 수 있게 합니다(12-13 확정).
- 충돌 보고에는 예외 본문·일기 내용·사진 경로·사용자 ID·위치를 넣지 않습니다(`lib/core/crash_reporting.dart`).
- 비밀값을 Git·채팅에 올리지 않습니다: `upload.p12`, `password.dpapi`, `android/key.properties`의 비밀번호,
  `google-services.json`, `GoogleService-Info.plist`, API 키. 원본 업로드 키는 `%USERPROFILE%\.aromemo-signing`에 그대로 둡니다.
- 새 패키지는 사용자 승인 뒤에만 추가합니다.
- 가짜 로그인(`AuthController.signInWith`)과 가짜 구매는 출시 전 제거 대상입니다. 새 코드가 여기에 기대지 않게 합니다.

### 확정된 제품 결정(바꾸지 않음)
- 무료 한도: 컬렉션 5종, 통계 1주일, 레이어링 잠금. PRO는 광고 없음.
- PRO 가격: 월 ₩4,900 / $3.99, 연 ₩39,000 / $29.99, 평생 ₩79,000 / $59.99. 무료 체험 없음(12-15 삭제).
- 환불: 결제 즉시 PRO 시작 → 청약철회 제한, 부분 환불 없음, 법정 예외만 환불(12-15).
  근거와 표시 문구: `docs/briefs/2026-12-15-stage3-legal-review.md`.
- 로그인 버튼: 한국어 Google·Apple·네이버·카카오 / 일본어 Google·Apple·LINE / 영어 Google·Apple.
  Apple은 iPhone에서만 보임. Facebook·X 없음(12-13). 설계: `docs/briefs/2026-12-13-login-design.md`.
- 로그인: 처음 로그인할 때 한 번 "만 14세 이상" 확인. 서버에는 Firebase 로그인 기록만 두고 일기는 기기에만 저장.
- 연령: 앱은 만 14세 미만을 대상으로 하지 않음(게스트 포함), Play 대상 연령 18세 이상(12-15, 광고 때문).
  카카오·네이버·LINE은 회원 식별자만 받음(이름·이메일 요청 안 함).
- 개인정보처리방침·이용약관·탈퇴 안내 페이지는 Firebase Hosting(`aromemo.web.app`)에 3개 언어로 둠.
- 아바타는 v2(깔끔한 선 2D) 종이인형 방식. 지금 아바타 아이템은 전부 무료, 출시 뒤 계절 스페셜만 PRO.
- 날씨: OpenWeather 기기 직접 호출, 출처 표기("Weather data provided by OpenWeather" + 링크 + 로고) 필수.

### 디자인
- 숫자 차트보다 일기·기분·문장 중심. 사용자는 20~30대.
- 의상은 20~30대가 실제로 입는 요즘 일상복. 판타지·RPG 의상 금지. 40대 얼굴도 늙어 보이지 않게.
- 장면은 기록한 순간에 맞게(취침 전 침실, 샤워 뒤 욕실, 운동 뒤 헬스장 등).
- 브랜드 제품 사진처럼 저작권 있는 이미지를 앱에 넣지 않습니다. 홍보 이미지의 실제 향수는
  `test/promo_art_test.dart`의 `_promoIds`에 있는, 앱에 포함된 병 그림만 씁니다.

### 다국어
- 화면 문구는 한국어·영어·일본어 모두 넣습니다. 영어·일본어 화면에 한국어가 섞이지 않게 합니다.
  `test/i18n_test.dart`, `test/i18n_ja_coverage_test.dart`가 지킵니다. 일본어는 원어민 검수 전입니다.

## 5. 이미지 생성(NB3) 비용 규칙

- 여러 장 작업은 **Batch API**가 기본입니다(50% 할인). 한 장 시험, 여러 번 고치기, 사용자가 실시간을 요청한 경우만 예외이며
  실시간으로 돌리기 전에 먼저 알립니다.
- `thinking_level`: 크로마키·색 보정 같은 단순 편집은 `minimal` 또는 `medium`, 의상 합성·복잡한 배치만 `high`.
- 비용 추정은 실측값 기준(Batch 2K 약 $0.07/장). 프롬프트 문서에 API 방식과 단계별 `thinking_level`을 적습니다.
- 아바타 작업 폴더는 `D:\ComfyUI_dl\avatar_v2_pilot`, 앱으로 내보내기는 그 폴더의 `tools\v2_export_app.py`입니다.

## 6. 코드와 검증

- Flutter 앱. 기록은 SQLite(drift) + 사진 파일(`lib/data/store/`). 테이블을 바꾸면 `dart run build_runner build`.
- 포맷: `dart format`(줄 길이 100, `analysis_options.yaml`).
- 끝내기 전에: `flutter analyze`(`lib/`·`tool/` 0건 유지), `flutter test` 전부 통과.
  12-13 기준 320개 통과, 17개 건너뜀. 테스트 파일의 기존 경미한 경고 24건은 새로 늘리지 않습니다.
- 화면을 바꾸면 작은 폰과 폴더블에서 넘침이 없어야 합니다(`test/smoke_screens_test.dart`의 7개 크기).
- 버그를 고칠 때는 먼저 재현 테스트를 쓰고, 고친 뒤 통과를 확인합니다.
- 커밋 메시지는 한국어 한 줄로 무엇을 왜 바꿨는지 씁니다.
- 사용자에게는 한국어로, 쉬운 말로 보고합니다.

## 7. 테스트 APK 배포

1. 커밋한 상태에서 `tool\build_release.ps1 -Copy 'D:\Fragrance Diary\build'` (ARM64 테스트 APK, 기존 테스트 서명).
2. 서명 인증서가 기존 설치본과 같은지 확인합니다. 사용자는 **지우지 않고 위에 덮어 설치**합니다.
3. 빌드가 만든 `symbols\<빌드 폴더>`로 `tool\upload_crashlytics_symbols.ps1 -Symbols ...`를 실행해 심벌을 Firebase에 올립니다.
   원본 `.symbols`를 Firebase CLI에 직접 넘기지 않습니다(개발 PC 경로 제거를 건너뜀).
4. `G:\내 드라이브\Fragrance Diary APK`(Drive for desktop 동기화 폴더)에 복사하고, 같은 이름 파일을 덮어쓰지 않습니다.
   올라간 파일의 크기·SHA-256을 원본과 대조한 뒤 링크를 사용자에게 줍니다.
5. 스토어용은 `tool\build_release.ps1 -Store`(AAB, 업로드 키). 사용자 요청과 Opus 검수 뒤에만 만듭니다.
