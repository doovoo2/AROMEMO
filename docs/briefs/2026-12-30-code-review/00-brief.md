# 코드 리뷰 지시서 (2026-12-30)

기준: `main` `daa70b8`(앱 코드는 `1363261`과 같음). 비공개 테스트(3월 1일쯤) 전에 **실제로 문제가 되는 곳**을 찾는 읽기 전용 리뷰입니다.
12-28 진단(`8b9f378`) 뒤로 아바타가 통째로 바뀌고 스티커 100장, 폴더블·키보드 대응이 들어왔습니다. 바뀐 곳을 특히 봅니다: `git diff 8b9f378 daa70b8 -- <파일>`.

## 모든 리뷰어 공통

### 먼저 읽을 것
- `AGENTS.md` 4장(반드시 지킬 규칙)과 6장(검증)
- 이미 찾은 문제와 "하지 않음"으로 정한 것: `docs/briefs/2026-12-28-prelaunch-diagnosis.md`(0·3·4·5장), `docs/briefs/2026-12-22-app-audit.md`, `docs/briefs/2026-12-30-foldable-fixes.md`.
  이미 고쳤거나 하지 않기로 한 것은 다시 보고하지 않습니다. 단, 고쳤다는 것이 **실제로는 안 고쳐졌거나 새 문제를 만들었다는 증거**가 있으면 보고합니다.
- 1월에 할 일로 정해진 것(iPhone 결제, Apple 로그인, 법률 페이지 배포, AdMob iOS ID)이 아직 없다는 사실은 문제가 아닙니다.

### 금지
- 앱 소스 수정, 커밋, push, 배포, 패키지 추가·올림. 하위 에이전트 시작. 이미지 생성
- 실서비스 호출(Firebase·RevenueCat·AdMob·OpenWeather·소셜 로그인), 폰·에뮬레이터 접속(`adb`)
- 비밀값 열람·출력: `android/local.properties`, `android/key.properties`, `%USERPROFILE%\.aromemo-signing`, `google-services.json`, `GoogleService-Info.plist`, `ios/Flutter/*.local.*`, `functions/.env*`, API 키
- `D:\aromemo-avatar`와 `D:\Fragrance Diary`의 파일 수정(읽기는 됨). 예외: 자기 보고서 파일 하나
- 다른 리뷰어의 보고서(`docs/briefs/2026-12-30-code-review/`의 다른 파일) 열람. 서로 모르게 봅니다

### 환경
- 각자 별도 워크트리에서 일합니다. Flutter `C:\Users\youni\dev\flutter\bin`, Node `C:\Program Files\nodejs`.
  `.dart_tool`이 없으면 `flutter pub get --offline` 한 번, 그 뒤로는 `flutter test --no-pub <파일>`
- `google-services.json`이 없어 APK는 만들 수 없습니다. 서버 테스트가 필요하면 자기 워크트리의 `functions/`에서 `npm ci`(잠금 파일 그대로)
- 여섯 명이 같은 PC에서 동시에 일합니다. **전체 테스트를 돌리지 말고** 필요한 테스트 파일만, 한 번에 하나씩 돌립니다. 명령 하나는 1~2분 안에 끝나게 나눕니다
- 재현 테스트는 자기 워크트리의 `test/_review_tmp/`에만 만들고 커밋하지 않습니다. 코드는 보고서에 붙입니다

### 판정 규칙
- 부르는 쪽과 막는 쪽 코드까지 끝까지 읽고 확인한 것만 적습니다. 패키지 동작이 근거면 `C:\Users\youni\AppData\Local\Pub\Cache\hosted\pub.dev`의 설치된 버전 소스를 읽습니다
- P0·P1은 가능하면 **실패하는 재현 테스트나 측정값**을 붙입니다. 붙일 수 없으면 까닭을 적습니다
- 개수를 채우지 않습니다. 문제가 없으면 없다고 씁니다. 취향 차이는 적지 않습니다
- 고치면 다른 곳이 나빠질 수 있으면 꼭 적습니다

등급: **P0** 데이터 손실·재현되는 충돌·돈/개인정보 사고·스토어 거절이 거의 확실 / **P1** 많은 사람이 겪고 출시 전에 고쳐야 함 / **P2** 그 밖에 고치면 좋음
근거: 재현함 / 코드로 확인 / 추정

### 보고
전문은 `D:\Fragrance Diary\docs\briefs\2026-12-30-code-review\<번호-이름>.md`에 한국어로 씁니다(쉬운 말, 파일 이름은 자기 범위 제목 그대로).
문제마다: 번호 / 등급 / 근거 / `파일:줄` / 어떤 조작에서 무슨 일이 생기는지 / 근거 코드 / 가장 작은 수정안 / 부작용 / 재현 테스트 코드(있으면).
끝에: 실행한 검증과 결과 수, 보았지만 문제없던 곳, 확인하지 못한 것.
마지막 답변에는 문제 목록(번호·등급·근거·한 줄 요약·`파일:줄`)과 확인하지 못한 것만 적습니다.
지금 effort로 부족하면 추측하지 말고 `effort 상향 필요: <단계> — <이유>`를 적습니다.

---

## 범위 1 — `1-data-money` (Astra, xhigh)
일기 데이터·백업·결제·로그인·서버.
- `lib/data/store/`, `lib/data/backup_service.dart`, `lib/data/diary_archive.dart`, `lib/data/models.dart`, `lib/data/pro_membership.dart`, `lib/state/`, `lib/core/auth/`, `lib/core/billing/`, `lib/core/secure*`·`mobile_secure_storage.dart`, `lib/core/remote_settings.dart`
- `functions/src/`, `firestore.rules`, `firebase.json`
- 볼 것: 일기·사진·컬렉션·아바타를 잃거나 섞는 경로(저장 도중 꺼짐, 복원, 옛 버전 데이터 읽기, 동시에 두 번 저장), PRO 자격이 잘못 풀리거나 공짜로 열리는 경로, 계정 바꾸기·탈퇴 뒤 남는 것, 서버 함수의 인증·입력 검사·요청 제한·재전송, 개인정보가 서버나 로그로 나가는 곳

## 범위 2 — `2-native-release` (Astra, high)
기기 연결부와 출시 빌드.
- `android/`(Kotlin 4개, Manifest, Gradle, ProGuard), `ios/Runner/*.swift`·Info.plist·entitlements·Podfile·project.pbxproj, `lib/core/notifications.dart`, `lib/data/reminder_plan.dart`, `lib/state/notification_settings.dart`, `lib/data/weather_*.dart`, `lib/core/crash_reporting.dart`, `lib/state/ads_controller.dart`, `lib/core/photo_picker.dart`, `lib/core/card_share.dart`, `tool/`
- 볼 것: Dart와 네이티브 사이 약속이 어긋난 곳(이름·값·오류), 권한 거절·앱이 꺼진 동안·재부팅·시간대 변경·서머타임(미국)에서의 알림, 위치 좌표가 날씨 API 밖으로 나가는 곳, 광고 스위치가 꺼졌을 때 광고 SDK가 조금이라도 움직이는 곳, 출시 빌드에서만 깨질 수 있는 것(R8·서명·테스트 ID·디버그 코드), 파일·메모리·리스너가 닫히지 않는 곳

## 범위 3 — `3-new-logic` (Astra, high)
최근 새로 만든 계산과 그림 합성.
- `lib/data/avatar*.dart`(`avatar_art.dart`는 그림 좌표 자료라 형식만), `lib/widgets/avatar_*.dart`, `lib/data/stickers.dart`, `sticker_text.dart`, `lib/state/sticker_book.dart`, `lib/data/scent_character.dart`, `scent_stats.dart`, `sample_verdict.dart`, `sample_logs.dart`, `wear_cost.dart`, `bottle_supply.dart`, `spray_guide.dart`, `weather_recommender.dart`
- 아직 커밋하지 않은 모자 코드: `D:\ComfyUI_dl\avatar_v3_concepts\hats\hat_code.patch`(적용된 파일은 `D:\aromemo-avatar`에서 읽기만). 모자 그림 12장은 자리만 잡은 임시 그림이라 그림 품질은 보지 않습니다
- 볼 것: 옛 아바타·옛 의상·옛 스티커 기록이 새 버전에서 다르게 보이거나 사라지는 곳, 날짜·시간대·월 경계 계산, 0건·1건·아주 많은 기록(3,000건 이상), 조건이 절대 이루어질 수 없거나 바로 이루어지는 스티커, 설명 문구와 실제 조건이 다른 스티커(3개 언어), 그림 합성의 메모리·동시 요청·실패 처리, 랜덤이 막아야 할 조합

## 범위 4 — `4-daily-screens` (Neon, xhigh)
매일 쓰는 화면.
- `lib/features/start/`, `home/`, `record/`, `catalog/`, `verdict/`, `shell/`, `lib/app.dart`, 이 화면들이 쓰는 `lib/widgets/`
- 볼 것: 처음 쓰는 사람이 막히는 곳, 빠르게 두 번 누르기, 창을 여닫는 도중 데이터가 바뀜, `await` 뒤 사라진 화면 사용, 뒤로 가기·끌어내리기로 쓰던 내용을 잃음, 키보드가 가리는 칸, 작은 폰(320×568)·큰 글씨(1.3배, 2배)·접는 폰에서 넘침이나 못 누르는 단추, 빈 상태·오프라인·오류 상태, 화면 읽어 주기(라벨), 필요 없이 자주 다시 그려 끊기는 곳
- 화면은 위젯 테스트로 실제로 그려서 확인합니다(`test/smoke_screens_test.dart`와 `test/support/` 방식). 눈으로 볼 그림이 필요하면 자기 워크트리 안에 PNG로 뽑습니다

## 범위 5 — `5-other-screens-i18n` (Neon, xhigh)
나머지 화면과 3개 언어 전체.
- `lib/features/history/`, `settings/`, `stickers/`, `avatar/`, `character/`, `auth/`, `lib/widgets/paywall_sheet.dart`, `scent_share_sheet.dart`, 이 화면들이 쓰는 `lib/widgets/`
- `lib/core/i18n*.dart`, `lib/data/*_text.dart`, `note_descriptions.dart`, 화면 안의 모든 `tr(...)`
- 볼 것: 범위 4와 같은 화면 문제, 한국어·영어·일본어에서 뜻이 다르거나 어색한 문구(특히 PRO·환불·개인정보 문구가 실제 동작과 다른 곳), 다른 언어가 섞이는 곳, 단수·복수, 날짜·요일·금액 표기, 이름이 긴 언어에서 잘림, 공유 그림에 들어가면 안 되는 정보, "MBTI"·향수 개수·"유일/최초" 같은 금지 표현
- 앱 안에 있는 문구만 봅니다(스토어 문구는 제외)

## 범위 6 — `6-structure-tests` (Opus, high)
코드 구조·속도·테스트의 품질.
- `lib/` 전체와 `test/`
- 볼 것: 한 곳만 고치고 다른 곳을 빠뜨리기 쉬운 중복 규칙(무료 한도, 날짜 계산, 향수 이름·언어 고르기, 저장 키), 층이 섞여 버그를 부르는 곳, 안 쓰는 코드·파일·그림, 앱을 켤 때 하는 일의 양과 큰 목록의 계산(측정값), 기록 3,000건에서 느려지는 화면(측정값)
- 테스트: 늘 통과해서 아무것도 지키지 못하는 테스트, 중요한 동작인데 테스트가 없는 곳(데이터·돈·개인정보 위주), 날짜가 바뀌면 깨질 테스트(시계를 바꾸지 말고 코드로 판단)
- 큰 리팩터링 제안은 하지 않습니다. 버그를 막거나 다음 작업(의상 65벌, 향수 200종 추가, 나중에 네 번째 언어)을 쉽게 하는 작은 정리만 적습니다
