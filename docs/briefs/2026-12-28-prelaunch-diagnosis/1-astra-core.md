# 데이터 손실·크래시·보안·결제 진단 — ChatGPT 6.3 Astra

## 한 줄 결론

출시 전에 샘플 답을 편집 중에 잃는 두 경로부터 막아야 합니다. 복원 안내와 실제로 덮어쓰는 내용도 일치시키고, 처음 알림을 받을 때는 사용자가 직접 켜게 해야 합니다.

## 문제 목록

| 번호 | 등급 | 근거 | 무엇 | 어디(파일:줄 또는 화면) | 작업량 |
| --- | --- | --- | --- | --- | --- |
| 1-01 | P0 | 재현함 A·I | 기록 시각만 고치거나 ‘다시 고르기’ 도중 닫으면 기존 답이 사라짐 | lib/data/models.dart:819–825, lib/features/home/wear_check_card.dart:209–224 | 보통 |
| 1-02 | P1 | 재현함 B·C | 복원 안내가 달라진 답·묻는 시간·사진을 놓치고 실제로 덮어씀 | lib/features/settings/restore_notice.dart:97–105,139–150 | 보통 |
| 1-03 | P1 | 재현함 F | 첫 샘플에서 시간만 정해도 알림 권한을 요청하고 다음 기록에서 끄면 앞 예약도 취소됨 | lib/features/record/ask_time_sheet.dart:62–70,93–98 | 작음 |
| 1-04 | P2 | 재현함 G·공식 문서 | 오래된 무료 응답으로도 컬렉션을 정리함 | lib/core/billing/billing_service.dart:72–87,183 | 보통 |
| 1-05 | P2 | 재현함 D | 새 옷 소식을 켜고 만 14세 미만이라고 답하면 스위치만 숨고 예약은 남음 | lib/state/notification_settings.dart:74–87,148–162 | 작음 |
| 1-06 | P2 | 재현함 E | 첫 예약 처리 중 알림을 끄면 취소 요청이 빠짐 | lib/state/notification_settings.dart:253–258,309–312 | 보통 |
| 1-07 | P2 | 재현함 H | 복원 때 타이틀 등 설정 저장이 실패해도 성공으로 안내하고 재시도 정보가 사라짐 | lib/data/store/drift_diary_store.dart:171–180, lib/data/backup_service.dart:488–490 | 보통 |
| 1-08 | P2 | 재현함 J·N | 병 사진과 내 사진 합계 501장부터 파일 백업이 막히고 직접 등록 501종이면 글자 백업도 막힘 | lib/data/backup_service.dart:97–104,119–129,552–555 | 보통 |
| 1-09 | P2 | 재현함 M·공식 문서 | 기존 기록 3만 3천 건을 한 번에 지우려다 복원이 취소됨 | lib/data/store/drift_diary_store.dart:1196,1261–1264 | 작음 |
| 1-10 | P2 | 재현함 K | 다른 향수의 결과 카드가 누른 알림의 질문을 가림 | lib/features/home/wear_check_card.dart:239–249 | 작음 |
| 1-11 | P2 | 재현함 L | 같은 향수의 세 번째 답을 기다리는 동안 다음 기록의 시간 선택이 빠질 수 있음 | lib/data/sample_verdict.dart:81–86, lib/features/record/ask_time_sheet.dart:47–48 | 보통 |
| 1-12 | P2 | 코드로 확인 | 판매 칸에 다른 상품이 연결돼도 갱신 주기와 실제 상품을 대조하지 않음 | lib/core/billing/billing_service.dart:196–208 | 보통 |
| 1-13 | P2 | 코드로 확인 | iOS 배포 검사에서 Apple 로그인과 구매·복원 준비 누락을 걸러내지 못함 | ios/Runner.xcodeproj/project.pbxproj:291–371, lib/core/billing/billing_service.dart:23–32 | 작음 |
| 1-14 | P2 | 코드로 확인·공식 문서 | iOS에서 자동 백업 제외 설정에 실패해도 제외됐다고 안내함 | lib/data/store/open_diary_store_io.dart:25–41, lib/features/settings/settings_sheet.dart:573–583 | 보통 |
| 1-15 | P2 | 재현함 O | 알림을 처음 켠 뒤 휴대폰에서 권한을 끄면 앱에 차단 안내가 뜨지 않음 | lib/state/notification_settings.dart:74–97 | 작음 |
| 1-16 | P2 | 재현함 P | 내 사진 교체 저장에 실패하면 숨겨 둔 예전 사진이 다시 표시됨 | lib/widgets/my_photo.dart:284–288, lib/state/sticker_book.dart:252–262 | 보통 |

작음은 반나절, 보통은 1~3일, 큼은 그 이상입니다. 기준은 2026-12-27의 `ab1be4f`입니다. Android 파일명만 적은 곳은 `android/app/src/main/kotlin/com/aromemo/app/`, iOS는 `ios/Runner/` 아래입니다. A~P는 아래 재현 코드의 검사 이름입니다.

## 문제별 설명

### 1-01 · 저장한 답을 편집 도중 잃음

- **시각 수정 A**　세 번 답한 샘플에서 사흘 전 기록의 시각만 1분 앞당겨 저장합니다. 향수와 답한 시각은 유효한데 답 수가 3에서 2로 줄고 결과를 다시 볼 수 없습니다. 임시 SQLite 파일을 닫았다 다시 열어도 2개입니다. 잠깐 보이는 되돌리기가 지나면 이미 답변 기한이 끝나 같은 기록에 다시 답할 수 없습니다.
- **다시 고르기 I**　홈에서 세 번째 답을 남기고 ‘다시 고르기’를 누른 뒤 새 선택을 끝내지 않고 ×를 누릅니다. 저장소를 다시 읽으면 답은 2개이고 그 기록은 질문에서도 빠져 있습니다. 앱을 종료해도 이미 지운 원래 답은 돌아오지 않습니다.
- **근거**　`lib/features/record/when_sheet.dart:76–86,245`는 같은 날 과거 시각을 허용하고 다른 날의 날씨 삭제만 안내합니다. `record_sheet.dart:961–998,1001–1032`가 그 시각을 넘기면 `lib/data/models.dart:819–825,898`에서 시각이 정확히 일치할 때만 답을 남깁니다. 두 번째 경로는 `lib/features/home/wear_check_card.dart:280–290,564–577,209–224`에서 단추를 누르는 순간 null을 저장합니다. 새 답은 두 가지를 모두 골라야 저장됩니다(130–149). ×는 그 기록을 닫은 목록에 넣습니다(194–202,265 및 `lib/state/diary_prompts.dart:46–58,67–74`). ‘다시 고르기’로 비우는 동작은 `docs/briefs/2026-12-26-prelaunch-7/N2-review-1.md:26`에 있습니다. 중도 취소 시 원본이 사라지는 결과를 이번에 확인했습니다.
- **저장과 차단**　두 경로 모두 `lib/state/providers.dart:70–85,109–112,132–136`에서 기존 기록을 교체합니다. `lib/data/store/drift_diary_store.dart:932–946,1380–1386`은 새 내용으로 같은 행을 갱신합니다. `lib/data/sample_verdict.dart:24–35,67–86`은 답이 없으면 세지 않고 닫았거나 기한이 지난 기록은 묻지 않습니다. 기한은 `models.dart:709–717`에서 묻는 시각부터 하루입니다. 원래 일기 본문은 남습니다.
- **설계에 있는 동작과 위험**　`docs/briefs/2026-12-26-prelaunch-7/00-design.md:37`에 시각 수정 시 답을 비우라고 명시돼 있습니다. `record_sheet.dart:183–197`에서 변경 목록에 답 삭제를 알리지 않고, ‘다시 고르기’도 취소하면 기존 답을 잃는다는 안내가 없습니다. 두 경우 모두 사용자가 답 삭제를 확인하지 않은 채 기한이 지나면 복구할 수 없다는 점을 P0로 봤습니다.
- **수정과 부작용**　시각 변경 때는 답과 결과가 사라진다는 점을 저장 전에 알리고 취소할 수 있게 합니다. 다시 고르는 동안 원본을 유지하고 새 답이 완성될 때 한 번만 교체합니다. 수정 도중 기한이 지나거나 새 질문이 들어와도 원본과 수정 대상을 섞지 않아야 합니다.

### 1-02 · 복원 확인창의 ‘모두 이 백업에 있어요’가 잘못 뜸

- **조작과 결과**　백업 후 같은 기록에 답을 추가하거나, 묻는 시간을 바꾸거나, 사진 한 장을 다른 사진으로 교체합니다. 세 경우 모두 바뀐 기록 수가 0으로 나오며 안심시키는 문구가 뜹니다. 별도로 시험용 PNG 두 장과 실제 암호화 백업 파일을 사용해 복원하자 새 답이 없어지고 바꾼 사진 파일도 지워졌습니다. 복원된 사진의 내용은 예전 PNG와 일치했습니다. 하단에 교체와 되돌릴 수 없다는 일반 경고가 있어 P1로 분류했습니다.
- **근거**　`lib/features/settings/restore_notice.dart:47–52,88–118,139–150`은 답과 묻는 시간을 비교하지 않고 사진은 존재 여부만 봅니다. 파일과 글자 복원 모두 이 창을 거칩니다(`diary_file_buttons.dart:375–391`, `settings_sheet.dart:982–1036`). `lib/data/backup_service.dart:476–486`과 `lib/data/store/drift_diary_store.dart:1200–1218,1253–1265,1328–1335`는 기존 행과 더 쓰지 않는 사진을 교체·정리합니다. 사진 없는 백업에서 같은 기록의 사진을 남기는 예외는 정상입니다.
- **수정과 부작용**　답과 시간을 비교하고 사진은 내용 비교가 안 되면 ‘사진은 바뀔 수 있음’을 명시합니다. 큰 사진을 전부 읽어 비교하면 확인창이 늦게 뜰 수 있습니다.

### 1-03 · 첫 알림 선택과 실제 적용 범위가 다름

- **조작과 결과**　알림이 모두 꺼진 상태에서 첫 샘플에 ‘이 시간으로 정하기’만 누르면 권한 요청이 한 번 발생합니다. 허용 후 두 번째 샘플에서 ‘그 시간에 알림 받기’를 끄면 앞 기록의 예약까지 1건에서 0건으로 줄어듭니다. 운영체제의 권한 거부를 우회하지는 않습니다.
- **근거**　`docs/briefs/2026-12-27-notifications.md:10–11`은 모두 기본 꺼짐을 정했습니다. `lib/features/record/ask_time_sheet.dart:93–98,201–218,229–237`은 첫 미결정 상태를 켬으로 그립니다. 62–70에서 결과를 공통 스위치로 저장합니다. `lib/state/notification_settings.dart:109–136,250–256,283–291`과 `lib/data/reminder_plan.dart:159–162`가 공통 값에 따라 예약 전체를 다시 만듭니다. `lib/core/notifications.dart:111–112`는 Android `MainActivity.kt:180–208`, iOS `DiaryNotifications.swift:70–81`에 권한 요청을 전달합니다. 이전에 권한을 정했다면 운영체제 창이 새로 뜨지 않을 수 있습니다.
- **수정과 부작용**　처음에는 꺼 두고, 여기서 켜거나 끄면 시간을 정한 다른 샘플에도 적용된다고 표시합니다. 기존에 직접 정한 값은 유지합니다. 사용자가 첫 알림을 원하면 한 번 더 눌러야 합니다.

### 1-04 · 예전 무료 판정을 새 확인으로 취급

- **조작과 결과**　이전에 무료였던 기기에서 더 많은 향수가 든 백업을 열고 최신 자격 확인이 안 되는 상황을 가정했습니다. 검증 표시가 있고 조회일이 2024년인 빈 자격 응답을 가짜 결제 서비스로 주면 본품 7병 중 5병만 남고 2병은 풀린 목록으로 넘어갑니다. 일기는 남고 PRO가 다시 확인되면 복구할 수 있습니다.
- **근거**　설치본 `purchases_flutter-12.2.0/lib/purchases_flutter.dart:927–932`와 `lib/models/customer_info_wrapper.dart:35`에는 캐시 반환과 요청 날짜가 있습니다. [RevenueCat 공식 캐시 설명](https://www.revenuecat.com/docs/test-and-launch/debugging/caching)(2026-12-28 확인)에 따르면 기본 조회는 오래된 저장값도 반환합니다. `lib/core/billing/billing_service.dart:72–87,183`은 검증 실패 등은 거르나 이전 응답인지 확인하지 않습니다. `lib/state/billing_controller.dart:133–138,207–227` → `lib/data/pro_membership.dart:131` → `lib/state/providers.dart:365–381,387–416,530–537`에 따라 무료 확정으로 정리합니다. 통신 예외를 던지는 경우와 앱 자체 캐시만 읽은 경우는 이 경로를 타지 않습니다.
- **수정과 부작용**　화면 표시용 자격과 컬렉션을 정리해도 되는 최신 확인을 구분합니다. 현재 계정에서 새로 받은 무료 응답이 확인될 때만 정리하면 오프라인에서 정리가 늦어집니다. 실제 스토어의 캐시 반환은 시험하지 않았습니다.

### 1-05 · 나이를 확인한 뒤에도 남는 새 옷 소식

- **조작과 결과**　게스트가 새 옷 소식을 처음 켠 뒤 첫 로그인 연령 확인에서 아니요를 누릅니다. 설정 줄은 사라져도 새 옷 예약은 그대로입니다. 현재 `assets/news/avatar_news.json`은 비어 있어 내일 공개할 가상 소식 한 건을 넣어 재현했습니다.
- **근거**　`lib/features/auth/login_screen.dart:107–125` → `lib/state/providers.dart:751–765`에서 연령 표시를 바꿉니다. `lib/state/notification_settings.dart:81`에서 처음 소식이 꺼져 있으면 뒤의 연령 감시를 실행하지 않습니다. 148–162도 그 순간의 값만 읽습니다. `lib/features/settings/notification_settings_group.dart:130,171`은 줄을 숨기지만 예약 생성부(알림 상태 파일 246–256,292–304)는 이전 값을 씁니다. Android의 `DiaryNotifications.kt:148–161`도 업데이트 시 저장한 동의 값을 봅니다.
- **수정과 부작용**　연령은 항상 감시하고 권한 요청 복귀 후에도 재확인합니다. 해당될 때 양쪽 기기에 취소 계획을 보냅니다. 나이를 잘못 답한 사용자가 다시 받으려면 재동의가 필요할 수 있습니다.

### 1-06 · 처음 켜자마자 끄면 예약 취소가 빠짐

- **조작과 결과**　첫 기록 알림 예약의 기기 응답을 늦추고 그 사이 마지막 스위치를 끕니다. 화면은 꺼져 있지만 마지막으로 기기에 보낸 목록에는 알림이 남습니다.
- **근거**　`lib/state/notification_settings.dart:214–237,253–258,309–312`는 성공 응답 뒤에만 예약 이력을 기록합니다. 그 전에는 ‘모두 꺼짐’을 처음부터 쓰지 않은 상태로 보고 취소 계획을 대기열에 넣지 않습니다. `lib/features/settings/notification_settings_group.dart:31–49`의 연속 조작 방지는 설정 저장까지만 기다립니다. 기기 예약은 별도로 진행됩니다. Android `MainActivity.kt:134–140`과 `ios/Runner/DiaryNotifications.swift:103–150` 모두 비동기로 처리합니다. iOS에서 일부만 예약되고 실패를 돌려주는 경우도 있습니다.
- **수정과 부작용**　전송 중이거나 일부라도 예약됐을 수 있으면 마지막 빈 목록까지 보내고 취소 성공 뒤에만 이력을 지웁니다. 기기 호출과 재시도가 조금 늘어납니다.

### 1-07 · 일부 설정의 복원 실패가 가려짐

- **조작과 결과**　타이틀 한 항목만 쓰기에 실패시키면 오류 통지가 없고 다음 적용 때도 저장되지 않습니다. 원본 백업은 남습니다.
- **근거**　`lib/data/store/diary_store.dart:138–152`에서 항목별 실패를 모읍니다. `drift_diary_store.dart:171–180`은 실패 목록이 있어도 대기 행을 지웁니다. `lib/data/backup_service.dart:488–490,498–515`와 `lib/features/settings/settings_sheet.dart:1055–1069`는 아바타와 테마만 알립니다. 다음 실행의 `lib/data/store/open_diary_store_io.dart:41`도 반환값을 사용하지 않습니다. 스티커, 타이틀, 내 사진 표시와 위치 등이 해당합니다.
- **수정과 부작용**　빠진 항목을 알려 주고 실패한 값만 다시 적용할 방법을 둡니다. 복원 뒤 사용자가 바꾼 설정을 자동 재시도가 덮지 않도록 해야 합니다.

### 1-08 · 용량이 작아도 개수로 백업이 막힘

- **조작과 결과**　병 사진 500장에 내 사진 1장을 보태면 파일 백업 준비가 실패합니다. 글자 백업에는 사진이 빠집니다. 별도 시험에서 직접 등록 501종은 사진이 없어도 파일과 글자 백업이 모두 실패했습니다.
- **근거**　`lib/features/catalog/custom_perfume_screen.dart:165–185`, `lib/state/providers.dart:142–162`는 직접 등록 수를 제한하지 않습니다. `lib/features/catalog/perfume_detail_screen.dart:1357–1378`, `lib/widgets/my_photo.dart:284–286`, `lib/state/sticker_book.dart:163`은 병과 내 사진을 같은 목록에 넣습니다. `lib/data/backup_service.dart:49–52,97–104,119–129,139–153,552–555`는 직접 등록과 보관 목록을 각각 500종, 병과 내 사진 합계를 500장으로 제한합니다. `lib/features/settings/diary_file_buttons.dart:71–81,96–101,432`은 이 형식 오류에 사진 제외 재시도를 제안하지 않습니다. 441–444행의 앱 재시작 안내를 따라도 개수는 줄지 않습니다.
- **수정과 부작용**　저장·내보내기·읽기 한도를 맞추고 초과하면 무엇이 몇 개 초과했는지와 가능한 대안을 알려 줍니다. `lib/data/diary_archive.dart:252–272`는 일기 사진은 한 장씩 파일에 쓰지만 병 사진은 문자열로 모두 들고 있습니다. 한 장당 최대 1 MiB(`lib/data/models.dart:634–635`)로 500장을 채우면 문자열 길이 합계가 약 6억 9900만 자입니다. 1 GB 파일 한도 이내라도 여유 메모리는 별개입니다. 메모리 부족에 의한 실제 종료는 확인하지 못했습니다. 이전 앱의 읽기 한도도 고려해야 합니다.

### 1-09 · 기록이 많은 기기 위로 복원 실패

- **조작과 결과**　빈 저장소에 33,000건을 넣은 뒤 1건짜리 백업을 복원하면 Windows SQLite에서 `too many SQL variables`가 발생합니다. 기존 33,000건은 남습니다. 사용자는 저장 공간을 확인하라는 안내를 받습니다.
- **근거**　`lib/data/backup_service.dart:49`는 50,000건까지 허용합니다. `lib/data/store/drift_diary_store.dart:1196,1253–1264`에서 교체 직전 기존 번호를 한 문장에 넣습니다. 설치본 `drift-2.35.4/lib/src/runtime/query_builder/expressions/expression.dart:159–160`은 번호마다 변수를 한 개 만듭니다. [SQLite 공식 한도 9항](https://www.sqlite.org/limits.html)(2026-12-28 확인)의 기본 한도는 3.32.0 이후 32,766개이며 빌드마다 달라질 수 있습니다. 오류 문구는 `lib/features/settings/settings_sheet.dart:1037–1048`입니다.
- **수정과 부작용**　한 트랜잭션 안에서 기존 번호를 작은 묶음으로 나눠 지웁니다. 읽지 못한 기존 행을 보호하는 처리를 유지합니다. 쿼리 횟수가 늘어납니다.

### 1-10 · 누른 알림의 기록이 완료 카드 뒤에 숨음

- **조작과 결과**　A의 세 번째 답을 저장한 뒤 완료 카드를 남겨 둡니다. B의 알림으로 돌아온 상태를 만들면 B가 맨 앞 질문으로 지정돼 있어도 홈에는 A의 결과가 보입니다. A를 닫으면 B의 선택지가 나타납니다.
- **근거**　`lib/features/shell/app_shell.dart:177–203`에서 우선 번호를 설정하고 `lib/state/diary_prompts.dart:97–101`도 B를 선택합니다. `lib/features/home/wear_check_card.dart:163–166,239–249,274–291`에서 A의 결과가 준비됐으면 질문을 숨깁니다. `docs/briefs/2026-12-27-notifications.md:43`의 누른 기록 우선 원칙과 다릅니다.
- **수정과 부작용**　유효한 알림을 직접 눌렀을 때만 그 질문을 먼저 보여 줍니다. A를 다시 고칠 수 있는 기회는 유지해야 합니다.

### 1-11 · 답을 받기 전에 질문 수를 제한함

- **조작과 결과**　이미 답이 두 개인 향수를 다시 뿌리고 1시간 뒤 묻기로 합니다. 30분 뒤 같은 향수를 또 뿌리면 아직 답은 두 개인데 방금 기록한 건은 시간 선택 대상에서 빠집니다. 앞 질문을 닫으면 새 기록은 기본 시간으로 돌아오며 정한 시간이 없어 기기 알림은 빠집니다.
- **근거**　`lib/features/record/record_sheet.dart:1071–1084`에서 시간을 물으러 갑니다. `lib/data/sample_verdict.dart:66–87`이 남은 답 수만큼만 시간순으로 뽑습니다. `lib/features/record/ask_time_sheet.dart:45–50`은 그 안에 없으면 바로 나갑니다. `lib/data/reminder_plan.dart:159–162`는 시간을 직접 정한 기록만 예약합니다.
- **수정과 부작용**　답 세 개가 모이기 전에는 각각 시간을 고를 수 있도록 하고 세 번째 답이 저장되면 남은 예약을 취소합니다. 자주 뿌린 경우 대기 중인 질문과 기기 예약이 늘어납니다.

### 1-12 · 연결된 상품과 결제 안내를 대조하지 않음

- **조건과 결과**　스토어 연결 작업 때 연간 판매 칸에 월간 상품을 잘못 붙이는 경우입니다. 현지 가격은 월간 상품에서 읽지만 구매 단추와 자동 갱신 설명은 연간으로 표시하고, 구매 요청은 실제로 연결된 상품으로 보냅니다. 실제 연결 오류나 오결제는 확인하지 않았습니다.
- **근거**　`lib/data/pro_membership.dart:16–33`은 판매 칸과 상품 번호를 따로 정의합니다. 설치본 `purchases_flutter-12.2.0/lib/models/offering_wrapper.dart:57–60`의 getPackage는 판매 칸의 식별자로 찾습니다. 같은 패키지의 `store_product_wrapper.dart:13,37,54`에는 상품 번호·유형·기간 정보가 있습니다. `lib/core/billing/billing_service.dart:196–202`는 칸과 가격 문자열만 봅니다. `lib/widgets/paywall_sheet.dart:113–125,288,661–680,725–732`는 칸에 따라 결제 주기를 표시합니다. `lib/state/billing_controller.dart:248–269`의 중복 구매·계정 검사 뒤에도 실제 구매는 `billing_service.dart:206–208`로 그대로 갑니다.
- **수정과 부작용**　기존에 정한 상품과 기간을 플랫폼별로 대조하고 맞지 않는 칸의 구매만 막습니다. 연결이 뒤바뀐 예시를 배포 전 검사에 넣습니다. 플랫폼별 식별자 차이와 기간이 비어 있는 정상 상품을 구분하지 않으면 올바른 상품도 숨을 수 있습니다.

### 1-13 · iOS 출시 준비 누락을 걸러낼 검사가 없음

- **조건과 결과**　1월 예정 작업 가운데 광고 ID 등 빌드 조건만 먼저 충족해도 Apple 로그인이나 구매·복원이 비활성인 상태를 저장소의 iOS 배포 검사에서 구별하지 못합니다. 예정된 연결 작업 자체를 결함으로 세지 않았습니다.
- **근거**　`ios/Runner.xcodeproj/project.pbxproj:291–371`의 별도 검사는 광고와 Google·네이버 설정 등에 걸려 있습니다. `lib/core/auth/firebase_auth_backend.dart:257–265,392–393,502–503`는 Apple 지원과 로그인·탈퇴를 사용할 수 없게 합니다. `lib/core/billing/billing_service.dart:23–32,148–153`은 Android만 허용합니다. `lib/state/billing_controller.dart:87,256–259`와 `lib/widgets/paywall_sheet.dart:103–108,288,326–331`에서는 구매와 복원을 막습니다. `docs/DEV_PLAN_2026-12-11.md:61`의 일정은 있으나 배포 누락을 자동으로 차단하지는 않습니다.
- **수정과 부작용**　스토어 제출용 사전 검사에 iOS용 실제 연결 코드의 지원 여부, Apple 로그인·재인증·탈퇴, 세 요금제와 구매 복원 확인을 넣습니다. 일반 개발 빌드에는 적용하지 않습니다. 작업량은 누락 검사 추가 기준이며 미완 기능 구현 시간은 제외했습니다. 시험 환경 장애로 제출 확인이 늦어질 수 있습니다.

### 1-14 · iCloud 제외 설정의 성공 여부를 반영하지 않음

- **조건과 결과**　SQLite는 정상으로 열리지만 iOS의 파일 속성 설정이 계속 실패하는 경우입니다. 설정 화면에서 복수의 시도가 성공했는지와 무관하게 일기와 사진이 자동 백업에서 제외됐다고 확정해서 알려 줍니다. 실제로 파일이 전송됐다는 증거는 없습니다.
- **근거**　`ios/Runner/AppDelegate.swift:23,65–66,80–114`는 속성 쓰기에 실패하면 false를 돌려줍니다. [Apple의 백업 제외 속성 설명](https://developer.apple.com/documentation/foundation/urlresourcevalues/isexcludedfrombackup)(2026-12-28 확인)도 이 속성으로 제외를 지정한다고 설명합니다. `lib/data/store/ios_backup_exclusion.dart:10–17` 역시 채널 오류에 false를 돌려줍니다. `open_diary_store_io.dart:25–41`, `drift_diary_store.dart:127–132,155–160`에서 여러 번 시도해도 결과를 사용하지 않습니다. `lib/features/settings/settings_sheet.dart:573–583`은 기기 종류만 봅니다. 지난 12월 22일 S6의 `lib/features/shell/app_shell.dart:435–452` 경고는 DB 열기 실패 때만 보입니다.
- **수정과 부작용**　최종 성공 여부를 남겨 재시도하고, 확인되지 않으면 단정적인 문구 대신 현재 확인 상태를 알립니다. 일기 접근은 계속 허용합니다. 일시적 실패 때 불필요한 경고가 뜨지 않도록 재시도 후 판단합니다.

### 1-15 · 알림 권한을 바꿔도 이전 상태가 남음

- **조작과 결과**　모든 알림이 꺼진 상태로 시작해 첫 기록 알림을 허용합니다. 휴대폰 설정에서 알림을 차단하고 앱으로 돌아오면 계속 허용된 것으로 인식합니다. 가짜 기기 권한으로 앱 중단·복귀를 실행한 뒤 강제로 새로 조회하자 차단 상태가 정상 표시됐습니다.
- **근거**　`lib/app.dart:52`로 시작하는 `lib/state/notification_settings.dart:74–97`은 초기값 중 켜진 것이 있을 때만 앱 복귀 시 권한 조회를 등록합니다. 처음 켜는 동작(109–116,130–136)은 상태만 갱신합니다. 258행의 복귀 처리는 예약 계획을 다시 만듭니다. 차단 판정(44행)은 옛 권한을 계속 보고 `lib/features/settings/notification_settings_group.dart:183–193`의 안내와 설정 바로가기가 빠집니다.
- **수정과 부작용**　복귀 처리를 한 번 등록하고 복귀 시 켜진 알림이 있는지 보고 권한을 조회합니다. 설정으로 이동했다 돌아올 때 기기 호출 한 번이 추가됩니다.

### 1-16 · 내 사진 교체가 실패해도 표시 설정이 먼저 켜짐

- **조작과 결과**　사진 A를 넣고 ‘아바타로 보기’로 숨깁니다. B를 골라 바꾸는 시점에 사진 DB 쓰기만 실패시키고 재시도 전에 저장소를 닫았다 엽니다. 화면용 데이터는 B에서 숨겼던 A로 돌아가고 표시 설정은 켜져 있습니다. 공유할 때 사진을 따로 끄지 않았다면 향기 캐릭터 공유 미리보기에도 A가 들어갈 수 있습니다. 기기 밖으로 자동 전송되는 동작은 없습니다.
- **근거**　`lib/widgets/my_photo.dart:198–217,280–288`은 사진 저장 완료를 기다리지 않고 새 위치·표시 설정과 성공 안내를 처리합니다. `lib/state/providers.dart:693–705`와 `lib/data/store/drift_diary_store.dart:1112–1137,956–984,1026–1047`에서 실제 저장은 나중에 끝납니다. 실패하면 이전 DB 행을 유지해 다음 시작 때 그 파일을 읽습니다(574–592). `lib/features/shell/app_shell.dart:455–464`의 일반 저장 오류·재시도 안내는 있지만 이전 표시 설정을 되살리지는 않습니다. `lib/state/sticker_book.dart:156–158,238–243,252–262`, `lib/state/diary_prompts.dart:274–284`, `lib/features/character/scent_character_screen.dart:126`, `lib/widgets/scent_share_sheet.dart:252–259`가 이 값을 읽습니다.
- **수정과 부작용**　새 사진이 저장됐다는 확인을 받은 뒤 위치와 표시 설정을 바꾸고 성공을 알립니다. 실패하면 이전 숨김 상태를 지키고 새 사진을 다시 저장할 수 있게 합니다. 큰 사진을 처리하는 동안 완료 안내가 늦어질 수 있습니다.

## 보았지만 문제없던 곳

- **저장과 이전**　`lib/data/store/diary_database.dart:79–86`은 첫 SQLite 버전인 1을 유지합니다. 이 파일의 이력에는 도입 커밋 한 개만 있어 버전 2 이상으로 올리는 단계는 없습니다. `drift_diary_store.dart:127–138,309–375`에서 예전 설정 저장소의 기록·사진을 먼저 준비하고, DB에 저장한 건수를 확인한 뒤 이전한 키를 치웁니다. 이미 이전된 기기의 남은 항목은 별도로 확인합니다. 직접 저장한 일기를 지우는 흐름과 편집 직후의 되돌리기도 읽었습니다.
- **백업 파일과 중단**　`lib/data/diary_archive.dart:23–42,87–109,139–179,208–256`에서 파일 크기, 비밀번호 길이, Argon2id와 AES-GCM을 사용하는 기존 처리, 읽을 수 없는 형식 거절과 사진 순서를 확인했습니다. `lib/data/backup_service.dart:255–263`은 지원 버전보다 큰 값을 거절합니다. `lib/features/settings/diary_file_buttons.dart:344–375`에서 복원 확인 전까지 임시 폴더에 두고 취소·종료 뒤 정리합니다. 앱 시작 때도 `lib/main.dart:116`에서 임시 사본 정리를 요청합니다. 기기에 보관된 DB와 별도 파일을 교체할 때 트랜잭션 및 미사용 파일 정리 경로가 있습니다.
- **PRO와 만료**　본품 5병과 샘플 3개를 종류별로 최근 순서로 남기며, 풀린 항목은 먼저 저장하고 복귀 때 DB 저장과 오류를 확인한 뒤 목록을 지웁니다(`lib/state/providers.dart:365–436`). `billing_controller.dart:96–113,133–138,165–202,256–282`에서 계정 전환 전의 늦은 응답, 중복 구매, 복원 결과를 확인했습니다. `lib/core/billing/billing_cache.dart:63–89`는 사용자·테스트 환경·만료일을 구분합니다. `lib/core/billing/billing_service.dart:47–60,72–100`에서 결제 보류·취소·네트워크 오류를 구분하고 검증 실패를 무료로 확정하지 않습니다. `lib/app.dart:25`는 앱 복귀 때 재조회합니다. 요금제 유예나 가족 공유를 앱이 직접 심사하지 않으며, 앱은 SDK의 활성 자격과 만료일을 사용합니다. 서버 함수는 결제용 식별자 발급과 탈퇴 시 고객 삭제를 맡습니다. `tool/build_release.ps1:44–45,92–109`와 `billing_service.dart:23–32`에서 테스트 결제 연결이 Android 스토어용으로 허용되는 경로는 찾지 못했습니다.
- **인증과 탈퇴**　Google은 `lib/core/auth/firebase_auth_backend.dart:368–369,429–432`에서 Firebase에 인증·재인증을 맡깁니다. `functions/src/social.ts:148–188,228–243`과 `functions/src/index.ts:63–84,88–145`에서 카카오 앱과 회원 번호, LINE 발급자·대상·일회성 값·만료·토큰 소유자, 네이버 프로필의 회원 번호, 탈퇴 요청자의 로그인 상태 및 대상 일치 검사를 추적했습니다. 서버 응답을 실제로 받아 보지는 않았습니다.
- **위치·사용 숫자·충돌 보고**　`lib/data/weather_fetcher_stub.dart:47–82,104–117`은 기기에서 OpenWeather를 부르고 기기 주소 변환 기능에도 반올림한 좌표를 전달합니다. 운영자 함수·사용 숫자·오류 보고로 좌표를 보내는 경로를 찾지 못했습니다. `lib/core/usage/usage.dart:284–323`은 전송 직전 동의·연령과 허용 상태를 다시 확인합니다. `usage_io.dart:66–89`와 `functions/src/usage.ts:4–8,37–88`은 단계 10가지와 전송 항목 5개로 제한하고 합계·만료 시각을 씁니다. `firestore.rules:3–6`에서 직접 읽기·쓰기를 모두 거절합니다. `lib/core/crash_reporting.dart:91–103,125–140`은 Dart 오류 본문 대신 유형과 정리한 호출 경로를 사용합니다.
- **공유와 잠금 화면**　`lib/widgets/scent_share_sheet.dart:140–190,252–260,298,1375–1376`에서 카드 영역만 이미지로 만들고 향기 캐릭터의 가라앉은 기분·장소·사진 선택을 반영합니다. `lib/data/reminder_plan.dart:144–162`의 샘플 알림 문구에 뿌린 시각은 들어가지만 향수 이름과 메모는 들어가지 않습니다. 예약은 기기 안에서 처리합니다.
- **비동기 처리와 사진**　`lib/core/photo_picker.dart:69–98`은 사진의 가로·세로 900 제한을 요청하고 취소·권한 실패를 나누며 JPEG 메타데이터를 제거합니다. `lib/widgets/my_photo.dart:260–283,293–304`와 `lib/features/home/wear_check_card.dart:144–159,209–230`에서 대기 후 화면 생존 확인과 이미지 해제 경로를 보았습니다. Android `BackupDocuments.kt:76–89`와 iOS `DiaryDocuments.swift:10,77–88`은 큰 파일 복사를 별도 작업으로 처리합니다. 알림도 Android의 별도 작업 스레드와 iOS의 비동기 예약을 사용합니다.
- 이미 연 결과와 닫은 질문 목록은 `docs/briefs/2026-12-26-prelaunch-7/00-design.md:66–67`에서 기기에만 두도록 정해져 있습니다. 알림 권한도 다른 기기로 복사하지 않습니다.

## 확인하지 못한 것

- **검토 범위**　`d612526..ab1be4f`의 `lib`, `functions`, `android`, `ios` 변경 내역과 지정된 기존 점검 문서를 기준으로 위험한 경로를 골라 읽었습니다. 제공된 한국어 기록 편집·설정·PRO 화면을 대조했습니다. 전체 파일의 모든 분기나 모든 화면 조합을 실행한 검사는 아닙니다.
- **실기기와 중단**　휴대폰·Mac·시뮬레이터를 사용하지 않았습니다. 양방향 기기 이전, 실제 iCloud 백업, 카메라·앨범·파일 선택 도중 프로세스 종료, 저장소가 완전히 찬 상태, 1 GB 실파일, 저사양 기기 메모리와 접었다 펼 때의 멈춤은 확인하지 못했습니다. 기기에서 발생하는 크래시를 재현했다고 볼 근거는 없습니다. 1-16은 의도적으로 임시 DB의 사진 쓰기 한 종류만 거부해 본 경우입니다.
- **결제와 서버**　실서비스와 사용자 데이터에 접근하지 않았습니다. 구매 도중 종료·보류 승인·환불·유예 기간·가족 공유·다른 기기로 계정 전환 후 복원의 실제 반환값과 갱신 시점은 미확인입니다. 1-12와 1-13은 출시 준비 검사에 관한 판단입니다. 스토어 심사 결과를 예측하지 않았습니다.
- **운영 시 남는 위험**　`functions/src/usage.ts:61–87`의 인스턴스 2개와 동시 처리 8개 제한은 요청 총량이나 과금의 상한이 아닙니다. 허용한 모양을 갖춘 반복 요청까지 구분할 수 없다는 점은 `docs/briefs/2026-12-26-prelaunch-7/A2-usage-consent.md:24–25`에 이미 기록돼 있어 새 결함으로 세지 않았습니다. Firestore의 실제 만료 삭제 설정, 서버 로그 보존과 예산 알림, 부하 및 비용도 확인하지 않았습니다. 이전 검토에서 수용한 오프라인 평생권 환불 반영 지연과 시작할 때 병 사진을 모두 읽는 동작도 다시 세지 않았습니다.
- 임시 파일 하나에서 재현 검사 16개 통과, 건너뜀 0개, 실패 0개입니다. 현재 증상이 실제로 나타나면 통과하도록 만든 검사입니다. 전체 테스트와 정적 분석은 실행하지 않았습니다. 최종 실행의 SQLite 오류 메시지는 P에서 의도한 저장 실패로, 해당 검사는 이전 사진이 복귀하는 것까지 확인했습니다.

### 부록 · 재현 코드

자기 워크트리의 `test/_audit_tmp/core_test.dart` 한 파일만 실행했습니다. 설치된 의존성을 오프라인으로 사용하고 Windows의 winsqlite3 메모리 DB·임시 파일 DB와 가짜 설정·알림·결제를 썼습니다. 임시 폴더에 기존 의존성·잠금 파일을 사용해 앱 리소스를 제외한 테스트 환경을 만들고, 설치된 패키지는 `dart pub get --offline --enforce-lockfile`로 연결했습니다. 임시 패키지 설정에서 앱의 경로만 원래 워크트리의 코드로 지정하고 sqlite3은 시스템 winsqlite3을 쓰도록 했습니다. 임시 폴더에서 실행한 명령은 `flutter --no-version-check test --no-pub --no-test-assets -r expanded core_test.dart`입니다.

```dart
import 'package:fragrance_diary/data/diary_archive.dart';

import 'dart:convert';
import 'dart:async';
import 'dart:io';

import 'package:fragrance_diary/features/home/wear_check_card.dart';
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/billing/billing_service.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/notifications.dart';
import 'package:fragrance_diary/data/backup_service.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/sample_verdict.dart';
import 'package:fragrance_diary/data/avatar_news.dart';
import 'package:fragrance_diary/data/store/diary_database.dart';
import 'package:fragrance_diary/data/store/drift_diary_store.dart';
import 'package:fragrance_diary/features/record/ask_time_sheet.dart';
import 'package:fragrance_diary/features/settings/restore_notice.dart';
import 'package:fragrance_diary/state/notification_settings.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:purchases_flutter/purchases_flutter.dart' as rc;
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_auth_backend.dart';
import '../support/fake_billing.dart';
import '../support/fake_notifications.dart';

class Delayed extends FakeNotifications {
  final gate = Completer<void>();
  @override
  Future<bool> schedule(Map<String, Object?> plan) async {
    await super.schedule(plan);
    await gate.future;
    return true;
  }
}

class NoWrite implements SharedPreferences {
  @override
  dynamic noSuchMethod(Invocation call) => Future<bool>.value(
    call.memberName != #setString ||
        call.positionalArguments.first != StickerTitleController.storageKey,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final at = DateTime(2026, 12, 25, 12);
  final id = sampleCatalog.first.id;
  final now = at.add(const Duration(days: 3));
  final settings = {id: const BottleSetting(kind: BottleKind.sample)};
  SprayLog log(int n, {int? delay = 20, String? perfume}) => SprayLog(
    id: 'l$n',
    perfumeId: perfume ?? id,
    sprayedAt: at.add(Duration(minutes: n)),
    occasion: Occasion.beforeWork,
    points: const {BodyPart.wristL: 1},
    askAfterMinutes: delay,
  );
  final answer = WearCheck(
    stay: ScentStay.soft,
    again: WearAgain.yes,
    answeredAt: at.add(const Duration(hours: 1)),
  );
  DiaryBackupData backup(List<SprayLog> logs, {Map<String, String> extras = const {}}) =>
      DiaryBackupData(
        exportedAt: at,
        logs: logs,
        collection: {id},
        bottleSettings: settings,
        customPerfumes: const [],
        archivedPerfumes: const [],
        perfumePhotos: const {},
        extras: extras,
      );
  late SharedPreferences prefs;
  setUp(() async {
    SharedPreferences.setMockInitialValues({AuthController.onboardingKey: true});
    prefs = await SharedPreferences.getInstance();
    L.current = AppLang.ko;
  });
  Future<DriftDiaryStore> db() async {
    final store = await DriftDiaryStore.open(
      db: DiaryDatabase(NativeDatabase.memory()),
      photoDir: Directory('audit-photos'),
    );
    addTearDown(store.close);
    return store;
  }

  ProviderContainer boot(
    FakeNotifications bridge, {
    AvatarNews news = AvatarNews.none,
    DateTime? clock,
  }) {
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        notificationBridgeProvider.overrideWithValue(bridge),
        diaryClockProvider.overrideWithValue(() => clock ?? now),
        avatarNewsProvider.overrideWith((_) async => news),
      ],
    );
    addTearDown(c.dispose);
    c.listen(notificationSchedulerProvider, (_, _) {});
    return c;
  }

  const oldPng =
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';
  const newPng =
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';
  test('A: time edit / persisted answer count', () async {
    final dir = await Directory.current.createTemp('answer-');
    Future<DriftDiaryStore> open() => DriftDiaryStore.open(
      db: DiaryDatabase(NativeDatabase(File('${dir.path}/test.sqlite'))),
      photoDir: Directory('${dir.path}/files'),
    );
    final s = await open();
    final logs = [for (var n = 0; n < 3; n++) log(n).withCheck(answer)];
    await backup(logs).restoreTo(s, prefs);
    final old = logs.first;
    final edit = old.edited(
      perfumeId: id,
      layeredPerfumeIds: [],
      points: old.points,
      perfumePoints: {},
      sprayedAt: at.subtract(const Duration(minutes: 1)),
      occasion: old.occasion,
      tags: [],
      memo: null,
      keepPhoto: true,
    );
    final c = ProviderContainer(overrides: [diaryStoreProvider.overrideWithValue(s)]);
    addTearDown(c.dispose);
    expect(sampleVerdictFor(id, s.readLogs()).total, 3);
    expect(await c.read(logsProvider.notifier).updateAndWait(edit), true);
    await s.close();
    final reopened = await open();
    addTearDown(reopened.close);
    final saved = reopened.verifiedFileBackupLogs();
    expect(sampleVerdictFor(id, saved).total, 2);
    expect(openWearChecks(saved, settings, now), isEmpty);
  });
  testWidgets('B: restore notice misses each change', (t) async {
    final original = log(0).withPhoto(oldPng);
    for (final current in [
      original.withCheck(answer),
      original.withAskAfter(30),
      original.withPhoto(newPng),
    ]) {
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RestoreNotice(backup: backup([original]), current: [current], summary: '-'),
          ),
        ),
      );
      final text = t
          .widgetList<RichText>(find.byType(RichText))
          .map((w) => w.text.toPlainText())
          .join()
          .replaceAll(RegExp('[\u2060\u200b]'), '')
          .replaceAll('\u00a0', ' ');
      expect(text, contains('모두 이 백업에 있어요'));
    }
  });
  test('C: replacement drops phone-only data', () async {
    final s = await db();
    await backup([log(0).withCheck(answer).withPhoto(newPng)]).restoreTo(s, prefs);
    final path = s.readLogs().single.photoFile!;
    expect(File(path).existsSync(), true);
    final tmp = await Directory.current.createTemp('archive-');
    final file = File('${tmp.path}/test.aromemo');
    final pass = 'fixture-${DateTime.now().microsecondsSinceEpoch}';
    await DiaryArchive.write(file, backup([log(0).withPhoto(oldPng)]), pass);
    final decoded = await DiaryArchive.read(file, pass, photoDir: Directory('${tmp.path}/photos'));
    await decoded.restoreTo(s, prefs);
    expect(base64Encode(await File(s.readLogs().single.photoFile!).readAsBytes()), oldPng);
    expect(s.readLogs().single.check, isNull);
    expect(File(path).existsSync(), false);
  });
  test('D: news set before declining age', () async {
    final b = FakeNotifications();
    final label = {for (final l in AppLang.values) l: 'test'};
    final c = boot(
      b,
      news: AvatarNews([
        AvatarRelease(
          id: 1,
          opens: now.add(const Duration(days: 1)),
          looks: {},
          hairs: {},
          title: label,
          body: label,
        ),
      ]),
    );
    await pumpEventQueue();
    await c.read(notificationSettingsProvider.notifier).setNews(true);
    await pumpEventQueue();
    await c.read(under14Provider.notifier).set(true);
    await pumpEventQueue();
    expect(c.read(notificationSettingsProvider).news, true);
    expect(b.lastItems.single['kind'], 'news');
  });
  test('E: turn off while first schedule is in flight', () async {
    final b = Delayed();
    final c = boot(b);
    await pumpEventQueue();
    final n = c.read(notificationSettingsProvider.notifier);
    await n.setReminder(true);
    await pumpEventQueue();
    expect(b.lastItems, isNotEmpty);
    await n.setReminder(false);
    await pumpEventQueue();
    b.gate.complete();
    await pumpEventQueue();
    expect(c.read(notificationSettingsProvider).reminder, false);
    expect(b.lastItems, isNotEmpty);
  });
  testWidgets('F: first time picker default', (t) async {
    final b = FakeNotifications();
    await backup([log(0, delay: null), log(1, delay: null)]).restoreToPrefs(prefs);
    final c = boot(b, clock: at.add(const Duration(minutes: 1)));
    late BuildContext ctx;
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          theme: ThemeData(splashFactory: NoSplash.splashFactory),
          home: Scaffold(
            body: Builder(
              builder: (context) {
                ctx = context;
                return const SizedBox();
              },
            ),
          ),
        ),
      ),
    );
    expect(c.read(notificationSettingsProvider).reask, false);
    for (final n in [0, 1]) {
      final picked = pickAskTime(ctx, 'l$n');
      await t.pumpAndSettle();
      final toggle = find.byKey(const Key('ask_time_notify'));
      expect(t.widget<SwitchListTile>(toggle).value, true);
      if (n == 1) await t.tap(toggle);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('ask_time_done')));
      await t.pumpAndSettle();
      await picked;
      expect(b.requests, 1);
      expect(b.lastItems.length, n == 0 ? 1 : 0);
    }
    await t.pumpWidget(const SizedBox());
  });
  test('G: old free reply triggers release of excess', () async {
    final auth = FakeAuthBackend();
    final service = FakeBilling();
    addTearDown(auth.close);
    addTearDown(service.updates.close);
    final info = rc.CustomerInfo(
      const rc.EntitlementInfos({}, {}, verification: rc.VerificationResult.verified),
      {},
      [],
      [],
      [],
      '',
      '',
      {},
      '2024-01-01T00:00:00Z',
    );
    service.current = proFromCustomer(info);
    await prefs.setStringList(
      PrefsDiaryStore.collectionKey,
      sampleCatalog.take(7).map((e) => e.id).toList(),
    );
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        ...authTestOverrides(auth),
        billingServiceProvider.overrideWithValue(service),
      ],
    );
    addTearDown(c.dispose);
    c.listen(collectionLimitProvider, (_, _) {});
    await pumpEventQueue();
    expect(c.read(collectionProvider).length, 5);
    expect(CollectionController.releasedOf(prefs).length, 2);
  });
  test('H: failed title is not reported or retried', () async {
    final s = await db();
    final failed = <String>{};
    const title = StickerTitleController.storageKey;
    await backup(
      [],
      extras: {title: 'chosen'},
    ).restoreTo(s, NoWrite(), onPreferenceSaveError: failed.add);
    expect(failed, isEmpty);
    await s.applyRestoredSettings(prefs);
    expect(prefs.getString(title), isNull);
  });
  testWidgets('I: change then close loses saved answer', (t) async {
    await backup([for (var n = 0; n < 3; n++) log(n).withCheck(answer)]).restoreToPrefs(prefs);
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        diaryClockProvider.overrideWithValue(() => at.add(const Duration(hours: 1))),
      ],
    );
    addTearDown(c.dispose);
    c.read(wearCheckAnsweredProvider.notifier).set(WearCheckAnswered(perfumeId: id, logId: 'l2'));
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          theme: ThemeData(splashFactory: NoSplash.splashFactory),
          home: const Scaffold(body: SingleChildScrollView(child: WearCheckCard())),
        ),
      ),
    );
    expect(sampleVerdictFor(id, PrefsDiaryStore(prefs).readLogs()).total, 3);
    await t.tap(find.byKey(const Key('wear_check_repick_button')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('wear_check_close')));
    await t.pumpAndSettle();
    expect(sampleVerdictFor(id, PrefsDiaryStore(prefs).readLogs()).total, 2);
    expect(c.read(dueWearChecksProvider), isEmpty);
    await t.pumpWidget(const SizedBox());
  });
  test('J: 500 bottles and one portrait', () async {
    final s = PrefsDiaryStore(prefs);
    final photos = {for (final p in sampleCatalog.take(500)) p.id: oldPng};
    s.writePerfumePhotos(photos);
    await s.flush();
    expect(DiaryBackupData.fileSnapshot(s, prefs, []).perfumePhotos.length, 500);
    s.writePerfumePhotos({...photos, 'my_photo': newPng});
    await s.flush();
    expect(() => DiaryBackupData.fileSnapshot(s, prefs, []), throwsFormatException);
    expect((await DiaryBackupData.fromStore(s, prefs)).photosIncluded, false);
  });
  testWidgets('K: tap for B after third answer for A', (t) async {
    final other = sampleCatalog[1].id;
    await backup([
      for (var n = 0; n < 3; n++) log(n).withCheck(answer),
      log(4, perfume: other, delay: 60),
    ]).restoreToPrefs(prefs);
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        diaryClockProvider.overrideWithValue(() => at.add(const Duration(minutes: 65))),
      ],
    );
    addTearDown(c.dispose);
    c
        .read(bottleSettingsProvider.notifier)
        .set(other, const BottleSetting(kind: BottleKind.sample));
    c.read(wearCheckAnsweredProvider.notifier).set(WearCheckAnswered(perfumeId: id, logId: 'l2'));
    c.read(askFirstProvider.notifier).set('l4');
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: const MaterialApp(
          home: Scaffold(body: SingleChildScrollView(child: WearCheckCard())),
        ),
      ),
    );
    expect(c.read(pendingWearCheckProvider)?.id, 'l4');
    expect(find.byKey(const Key('wear_check_repick_button')), findsOneWidget);
    final choice = find.byKey(const Key('wear_check_stay_soft'));
    expect(choice, findsNothing);
    c.read(wearCheckAnsweredProvider.notifier).clear();
    await t.pumpAndSettle();
    expect(choice, findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
  test('L: second pending log loses its own time picker', () async {
    final logs = [
      log(0).withCheck(answer),
      log(1).withCheck(answer),
      log(120, delay: 60),
      log(150, delay: null),
    ];
    final when = at.add(const Duration(minutes: 150));
    expect(sampleVerdictFor(id, logs).ready, false);
    expect(openWearChecks(logs, settings, when).map((e) => e.id), ['l120']);
    expect(openWearChecks(logs, settings, when, dismissed: {'l120'}).map((e) => e.id), ['l150']);
  });
  test('M: restore over a large diary', () async {
    final s = await db();
    final large = backup([for (var n = 0; n < 33000; n++) log(n)]);
    expect(large.toJsonString().length, lessThan(DiaryBackupData.maxRawChars));
    await large.restoreTo(s, prefs);
    expect(s.readLogs().length, 33000);
    Object? error;
    try {
      await backup([log(1)]).restoreTo(s, prefs);
    } catch (e) {
      error = e;
    }
    expect(error?.toString().contains('too many SQL variables'), true);
    expect(s.readLogs().length, 33000);
  });
  test('N: too many custom perfumes fail both exports', () async {
    final s = await db();
    final list = [
      for (var n = 0; n < 501; n++)
        Perfume.fromJson({...sampleCatalog.first.toJson(), 'id': 'custom-$n'}),
    ];
    s.writePerfumes(list, archived: false);
    await s.flush();
    expect(s.readPerfumes(archived: false).length, 501);
    expect(() => DiaryBackupData.fileSnapshot(s, prefs, []), throwsFormatException);
    expect(await copyBackupToClipboard(prefs, store: s, write: (_) async {}), isNull);
  });
  testWidgets('O: revoke OS permission after enabling for first time', (t) async {
    final b = FakeNotifications();
    final c = boot(b);
    await t.pumpAndSettle();
    final ctrl = c.read(notificationSettingsProvider.notifier);
    await ctrl.setReminder(true);
    await t.pumpAndSettle();
    expect(c.read(notificationSettingsProvider).permission, NotificationPermission.granted);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    b.permission = NotificationPermission.denied;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(c.read(notificationSettingsProvider).blocked, false);
    await ctrl.refreshPermission();
    expect(c.read(notificationSettingsProvider).blocked, true);
  });
  test('P: hidden old photo reappears after failed replacement and restart', () async {
    final dir = await Directory.current.createTemp('portrait-');
    final file = File('${dir.path}/test.sqlite');
    final photos = Directory('${dir.path}/files');
    final sqlite = DiaryDatabase(NativeDatabase(file));
    final store = await DriftDiaryStore.open(db: sqlite, photoDir: photos);
    ProviderContainer use(DriftDiaryStore s) => ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        diaryStoreProvider.overrideWithValue(s),
      ],
    );
    final c = use(store);
    c.read(perfumePhotosProvider.notifier).set(kMyPhotoId, oldPng);
    await store.flush();
    expect(store.lastWriteError, isNull);
    await c.read(showMyPhotoProvider.notifier).set(false);
    expect(c.read(myPhotoProvider), isNull);
    await sqlite.customStatement(
      "CREATE TRIGGER fail_portrait BEFORE INSERT ON perfume_photo_rows BEGIN SELECT RAISE(ABORT, 'test write failed'); END",
    );
    c.read(perfumePhotosProvider.notifier).set(kMyPhotoId, newPng);
    await c.read(myPhotoFrameProvider.notifier).set(MyPhotoFrame.initial(1.0));
    await c.read(showMyPhotoProvider.notifier).set(true);
    await store.flush();
    expect(store.lastWriteError, isNotNull);
    expect(base64Encode(c.read(myPhotoProvider)!.bytes), newPng);
    c.dispose();
    await store.close();
    final reopened = await DriftDiaryStore.open(
      db: DiaryDatabase(NativeDatabase(file)),
      photoDir: photos,
    );
    final d = use(reopened);
    expect(base64Encode(d.read(myPhotoProvider)!.bytes), oldPng);
    expect(d.read(shareMyPhotoProvider), true);
    d.dispose();
    await reopened.close();
  });
}
```
