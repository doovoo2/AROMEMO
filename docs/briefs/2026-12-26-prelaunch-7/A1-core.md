# A1 — 데이터·한도·저장·백업 권유·광고 끄기 (Astra, xhigh)

먼저 읽기: `D:\Fragrance Diary\docs\briefs\2026-12-26-prelaunch-7\00-design.md`, 저장소의 `AGENTS.md`.
화면 디자인은 뒤에 Neon이 만듭니다. 여기서는 **값·규칙·Provider와 꼭 필요한 연결**만 만듭니다.

## 할 일
1. **새 칸**: 설계의 데이터 부분 전부(병 설정, 기록의 답, 결과 계산, 한 번 쓰는 값, 통화 표시).
2. **종류별 한도**: `ProState`, `CollectionController.applyLimit`/`_release`, `lib/widgets/record_gate.dart`, `add_perfume_screen.dart`·`catalog_screen.dart`·`perfume_detail_screen.dart`·`collection_toggle.dart`·`custom_perfume_screen.dart`의 담기 판단.
   - 담을 때 종류를 함께 저장하는 길 하나로 모읍니다. 예: `CollectionController.addAs(String id, BottleKind kind)`(한도 확인 결과를 돌려줌), 여러 개를 한 번에 담는 `addAll(Map<String, BottleKind>)`(한도를 넘는 것은 담지 않고 알려 줌), `changeKind(String id, BottleKind kind)`.
   - 컬렉션과 병 설정은 따로 저장되므로, 한쪽만 저장된 채 꺼져도 향수나 기록을 잃지 않는 순서로 씁니다.
   - 향수를 컬렉션에서 빼도 병 설정(산 값·답)은 남깁니다.
   - 풀린 향수 안내 문구가 "5개"라고 단정하지 않게 고칩니다.
3. **결과 여는 권한**: `openedVerdictsProvider`(연 향수 목록)와 `canOpenVerdict`. 이미 연 향수는 다시 열 수 있고, 무료는 향수 2개까지. 권한을 먼저 확인하고, 화면이 실제로 뜰 때 목록에 적습니다.
4. **다시 묻기 상태**: `pendingWearCheckProvider`(닫은 기록 반영). 시간이 지나 대상이 바뀌는 것은 앱을 다시 앞으로 가져올 때와 기록이 바뀔 때 다시 셉니다. 1초·1분 타이머를 새로 만들지 않습니다.
5. **저장 뒤 확인**: 새 기록과 고친 기록 모두, 기기 저장이 끝난 뒤에만 "기록했어요"·"기록을 고쳤어요"를 띄웁니다(`record_sheet.dart`의 `_save`·`_saveEdit`).
   - `LogsController`에 저장 결과를 기다리는 함수를 만듭니다. 시트는 지금처럼 바로 닫히고, 토스트만 저장 뒤에 나옵니다. 실패하면 성공 토스트를 띄우지 않고 이미 있는 "다시 시도" 안내가 보입니다. 임시 저장소(`isFallback`)일 때도 성공이라고 하지 않습니다.
   - 저장이 끝나기 전에 앱이 꺼지는 경우, 연속으로 두 번 저장하는 경우, 사진이 든 기록을 테스트합니다.
6. **백업 권유**: 마지막 백업 시각을 파일 저장이 **성공했을 때만** 적습니다(`diary_file_buttons.dart`; iOS 공유 창을 취소하면 적지 않음). 백업을 불러온 뒤에는 그 파일을 만든 날짜를 적습니다(날짜를 모르면 적지 않음).
   - `backupReminderProvider`: 기록 10개 이상이고, 마지막 백업이 없거나 30일이 지났고, 닫은 지 30일이 지났고, 마지막 백업 뒤 새 기록이 있을 때 true. `lastBackupAtProvider`도 만듭니다.
7. **로그인 카드 상태**: `loginNudgeProvider`: 기록 3개 이상, 로그인 안 함, 닫은 적 없음.
8. **광고 끄기**: Remote Config `ads_enabled`(기본 false)를 `remote_settings.dart`에서 읽습니다. true로 확인되기 전에는 UMP 동의 창, AdMob 초기화, 광고 요청, 광고 자리(빈 칸 포함)가 하나도 생기지 않아야 합니다. 원격 값을 못 받으면 꺼짐입니다. 이미 켜진 뒤의 기존 광고 규칙은 그대로 둡니다.
9. **백업 한도**: 컬렉션 2,000개는 카탈로그가 늘면 PRO 회원이 자기 백업을 못 여는 원인이 됩니다. 만들 수 있는 백업은 반드시 불러올 수도 있게 맞춥니다(컬렉션·병 설정·기록 한도). 파일 용량 한도는 그대로 둡니다.

## 하지 말 것
- 새 화면·카드 만들기, 결제 화면 문구 바꾸기(PaywallFeature 값과 최소 제목만), `functions/`·`hosting/`·충돌 보고 고치기(A2가 함), 향수 이름 검색 별칭(N1이 함).

## 완료 기준(테스트)
- 옛 병 설정·옛 기록·옛 백업(파일·글자 둘 다)이 그대로 열리고, 새 칸이 든 백업이 왕복됨. 칸 하나만 깨졌을 때 나머지가 삶.
- 본품 5병+샘플 10개 경계, 종류 바꾸기, PRO 종료·복귀, 백업 복원 뒤 한도.
- 2시간·24시간·자정·시간대 경계의 다시 묻기. 레이어링 제외. 답 3개와 그 이상.
- 한 번 쓰는 값: 새 병을 연 뒤, 지난달 0회, 원·달러 표시.
- 광고: 기본·오프라인·false에서 광고 서비스 호출 0회.
- 저장 실패·임시 저장소에서 성공 토스트 0회.
