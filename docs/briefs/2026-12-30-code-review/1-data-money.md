# 범위 1 · 일기 데이터, 백업, 결제, 로그인, 서버 함수

기준은 `daa70b8`입니다. P0 0건, P1 1건, P2 7건입니다. 12월 28일 진단 이후 지정한 파일의 변경과 연결된 호출부, 이전 버전 데이터를 읽고 쓰는 경로를 함께 봤습니다. 지정 파일 중 `8b9f378` 이후 바뀐 부분은 `lib/data/models.dart`의 향수 검색입니다. 재현에는 직접 만든 일기와 테스트용 저장소를 쓰고 인증과 결제가 필요한 곳에는 모의 응답을 넣었습니다. 실패는 지켜야 할 동작을 기대값으로 둔 테스트에서 현재 코드가 다른 결과를 낸 경우입니다.

## 1-01 · P2 · 재현함 · 복원 중 결제 응답이 오면 예전 컬렉션이 새 일기에 남음

- 위치 — `lib/state/providers.dart:365-381,400-417,530-538`, `lib/app.dart:24-27`, `lib/features/shell/app_shell.dart:380`, `lib/data/store/drift_diary_store.dart:865-889,1097-1102,1153-1178,1254-1284,1311`, `lib/data/backup_service.dart:477-489,522-538`, `lib/features/settings/settings_sheet.dart:1009-1055`.
- 조작과 영향 — 기존 본품 7병이 있는 상태에서 다른 2병과 기록 1건이 든 백업을 복원합니다. 스토어의 무료 확인이 복원 직전에 끝나면 화면이 읽는 상태와 다시 연 DB 모두 새 2병입니다. 같은 응답이 복원 시작 직후에 도착하면 새 일기는 들어오지만 컬렉션은 양쪽 모두 이전 목록의 5병입니다. 반대로 기존 5병과 풀린 2병이 있을 때 복원 도중 PRO 확인이 도착하면 이전 7병이 전부 돌아오고 백업의 2병은 모두 빠집니다. PRO 응답도 먼저 끝난 대조군에서는 새 2병만 남습니다. 정상 종료 후 다시 열어도 섞입니다. 원본 백업으로 다시 복원할 수 있고 응답 시점이 겹쳐야 합니다.
- 근거 — 복원 창은 사용자 입력을 막지만 결제 응답은 계속 옵니다. `collectionLimitProvider`가 이전 목록을 기준으로 한도를 적용하고 `_release`가 `_save(state.difference(cut))`를 호출합니다. PRO 복귀 때도 옛 목록과 풀린 목록을 합쳐 `_save(listed)`를 호출합니다. 복원 시작 뒤에 받은 쓰기는 더 최신인 것으로 처리합니다. `_collectionRevision <= cutoff`가 거짓이므로 메모리 교체를 건너뛰고 대기한 쓰기가 복원된 DB 목록을 덮습니다. 이후 공급자를 새로 읽어도 이미 옛 목록입니다.
- 최소 수정안 — 일기 교체를 시작하기 전에 한도 적용을 잠시 보류하고 이미 시작한 목록 정리도 기다리거나 무효화합니다. 복원과 설정 적용, 공급자 갱신을 끝낸 뒤 최신 결제 상태로 한 번 다시 계산합니다.
- 주의 — 실패하거나 창이 닫혀도 보류를 해제해야 합니다. 복원 중 모든 쓰기를 무시하면 사용자가 실제로 추가한 기록도 사라질 수 있습니다.
- 재현 코드 — 부록 A의 `reply before restore`와 `reply during restore` 4건.

## 1-02 · P2 · 재현함 · 게스트 구매 연결 실패 후 다시 실행하면 재시도 없이 무료로 확정

- 위치 — `lib/state/billing_controller.dart:55-57,86-93,107-112,184-203,207-227`, `lib/core/billing/billing_cache.dart:63-70`, `lib/state/providers.dart:380-381,400-417`.
- 조작과 영향 — 게스트 PRO로 본품 8병을 담은 채 기존 계정으로 로그인합니다. 로그인은 성공하지만 구매가 자동으로 따라오지 않고 기기 구매 동기화가 한 번 실패하는 조건입니다. 연결이 회복됐을 때 같은 실행에서 다시 확인하면 동기화 누계 2회, PRO, 8병입니다. 같은 설정과 로그인 상태를 두고 앱의 상태 관리 객체를 다시 만들면 동기화 누계 1회, 무료 확정, 5병입니다. 3병은 풀린 목록에 남아 있습니다. 결제 취소나 영구 소실은 확인되지 않았습니다.
- 근거 — 12월 22일 S1·A2에서 추가한 재시도 조건 `_guestWasPro`는 메모리에만 있습니다. 로그인 직후 실패하면 유지되지만 다음 시작의 기본값은 거짓입니다. 게스트 캐시는 계정이 달라 읽지 않고, 이미 연결된 계정이면 새 로그인도 생략합니다. 이때 계정의 무료 응답을 바로 받아들입니다. 기존 `test/billing_test.dart:236-252`는 같은 실행에서만 다시 확인합니다.
- 최소 수정안 — 구매 연결 대기 중임을 대상 계정과 함께 기존 보호된 캐시에 표시하고 같은 계정에서만 재시도합니다. 성공, 명시적 로그아웃, 계정 변경, 탈퇴 때 정리합니다. 실패가 계속되면 구매 복원 경로를 안내합니다.
- 주의 — 다른 계정까지 자동 동기화하면 의도하지 않은 계정으로 구매가 옮겨질 수 있습니다. 대기 표시만으로 PRO를 무기한 부여해서도 안 됩니다. 실제 스토어의 자동 연결 여부는 미확인입니다.
- 재현 코드 — 부록 B.

## 1-03 · P1 · 재현함 · iOS에서도 사진을 고를 때 일기 초안과 기존 사진이 일반 앱 설정에 저장됨

- 위치 — `lib/features/record/record_sheet.dart:226-243,938-946,955-958`, `lib/features/record/record_sheet_diary.dart:52,127,164`, `lib/features/record/lost_record.dart:38-49,59-67,86-88`, `lib/data/models.dart:1095-1103`, `ios/Runner/AppDelegate.swift:82-105`, `lib/features/settings/settings_sheet.dart:574-585`.
- 조작과 영향 — 메모를 적고 사진 한 장을 붙인 뒤 바꾸려고 사진 칸을 다시 누릅니다. 카메라가 열린 동안 iOS로 설정한 위젯 테스트에서 일반 설정의 `record_draft_v1`에 메모와 기존 사진 문자열이 모두 있었습니다. 취소하고 돌아오면 키가 지워졌습니다. 그 사이 앱이 종료되면 다음 실행에서 읽고 지우는 구조입니다. 사진을 처음 고를 때도 적어 둔 메모가 들어간 것을 확인했습니다.
- 근거 — 12월 28일 Android 복구를 위해 추가한 `_draft.save(prefs)`에 플랫폼 조건이 없습니다. `log.toJson()`을 그대로 넣습니다. 설치된 `shared_preferences-2.5.6/lib/src/shared_preferences_legacy.dart:180,202-211`과 `shared_preferences_foundation-2.6.2/darwin/shared_preferences_foundation/Sources/shared_preferences_foundation/SharedPreferencesPlugin.swift:39-40`에서 iOS의 대상은 `UserDefaults.standard`입니다. 앱이 제외하는 일기 DB·사진 디렉터리 밖입니다. 설정 화면은 기본 설정만 기기 백업에 포함될 수 있다고 알리고, `lib/features/shell/app_shell.dart:454-459`도 임시 저장소에서는 이 점을 안내합니다. 여기서는 DB가 정상으로 열려도 같은 위치에 초안을 씁니다.
- 등급 근거 — 사진을 고르는 일반 경로에 공통으로 적용되고, 백업 제외가 성공한 경우에도 안내와 저장 위치가 다릅니다. 12월 28일에 보류한 제외 설정 실패와 별개입니다. 재현 범위는 설정에 저장되는 내용까지입니다. 실제 iCloud 전송이나 제삼자 노출은 확인하지 않았습니다.
- 최소 수정안 — Android에서만 기존 설정 기반 임시 저장을 하거나, iOS에서도 초안 복구가 필요하면 백업에서 제외한 일기 전용 위치에 저장합니다.
- 주의 — Android에서 사진을 고르는 동안 앱이 종료된 경우의 복구를 유지합니다. iOS에 이전 버전이 남긴 초안은 한 번 읽고 정리할 수 있어야 합니다.
- 재현 코드 — 부록 C의 `draft when picking again`. iOS 실기기 대신 플랫폼 설정, 가짜 사진 선택기와 모의 설정 저장소를 썼습니다.

## 1-04 · P2 · 재현함 · 무료로 바뀐 뒤에도 이어 연 초안을 새 레이어링 기록으로 저장할 수 있음

- 위치 — `lib/features/record/record_sheet.dart:104-110,199-224,635-638,1044-1052,1188-1214`, `lib/widgets/record_gate.dart:20-24`, `lib/data/pro_membership.dart:154`.
- 조작과 영향 — PRO일 때 두 향수를 골라 사진을 선택하던 중 앱이 종료되고, 다음 실행에서 무료가 된 경우입니다. 두 병 모두 무료 컬렉션에 남아 있으면 복구한 새 기록의 저장을 눌러 두 향수의 분사 내역을 그대로 추가할 수 있습니다. PRO와 무료 양쪽에서 새 레이어링 기록이 생겼습니다.
- 근거 — 향수를 추가할 때는 레이어링 이용권을 검사합니다. 초안을 이어 열면 `_fill(log)`가 선택을 복구합니다. 저장 직전 `_canRecordAll`은 향수마다 `isPro || collection.contains(id)`만 검사합니다. 두 향수 이상인지는 검사하지 않고 `layeredPerfumeIds`를 저장합니다.
- 최소 수정안 — 새 기록을 쓰기 직전에 실제로 뿌린 향수가 두 개 이상이면 레이어링 자격을 확인합니다. 잠겼을 때는 입력 내용을 보존하고 향수 하나로 바꿔 저장할 수 있게 합니다.
- 주의 — PRO 때 이미 저장한 기록의 열람과 메모 수정까지 막지 않아야 합니다. 결제 조회 중에도 초안을 버리지 않습니다.
- 재현 코드 — 부록 C의 `save recovered layered draft`. 저장 직전부터 무료인 경우와 PRO인 경우를 비교했습니다.

## 1-05 · P2 · 재현함 · 옛 향수 두 ID가 하나로 합쳐질 때 세 향수 기록과 조합의 분사 수 감소

- 위치 — `lib/data/models.dart:31-49,1141-1165`, `lib/data/layering_combo.dart:62-95`, `lib/data/store/drift_diary_store.dart:516,549`, `lib/data/backup_service.dart:295,403`.
- 조작과 영향 — 옛 목록에서 `lelabo_fleur_doranger_27`에 왼쪽 목 1회, `lelabo_fleur_doranger27`에 오른쪽 손목 2회, `creed_aventus`에 가슴 1회를 넣습니다. 텍스트 백업에서 읽은 기록·조합과 닫았다 다시 연 SQLite의 기록·조합이 모두 4회에서 3회로 줄었습니다. 옛 자료를 다시 저장하거나 백업하면 빠진 부위가 다음 사본에도 남지 않습니다. 현재 목록에서 새로 만들 수 있는 조합은 아닙니다.
- 근거 — `8407acd^`의 향수 목록에는 세 ID가 모두 있었고 당시 기록 화면은 세 ID를 함께 쓸 수 있었습니다. 지금은 앞의 두 ID가 하나입니다. `withCurrentPerfumeIds`가 같은 키의 현재 ID 쪽 값만 남기고, 세 번째 향수 덕분에 여전히 레이어링이므로 줄어든 내역으로 합계를 다시 계산합니다. 두 ID만 합쳐 단일 기록이 되는 기존 시험과 조건이 다릅니다.
- 최소 수정안 — 분사 내역에 한해서만 ID를 바꾸며 같은 향수의 부위별 횟수를 합산합니다. 기록과 저장 조합에 같은 규칙을 씁니다.
- 주의 — 병 설정과 사진은 지금처럼 현재 ID를 우선해야 합니다. 한 향수로 줄어드는 기록과 총 횟수 제한도 그대로 검사합니다.
- 재현 코드 — 부록 A의 `two aliases and a third perfume`.

## 1-06 · P2 · 재현함 · 임시 저장소에서 글자 백업을 복원하면 원래 일기와 섞이고 PRO 복귀 목록도 지워짐

- 위치 — `lib/data/store/open_diary_store_io.dart:44-50`, `lib/data/store/diary_store.dart:102-105,123-133,398-426`, `lib/features/settings/settings_sheet.dart:597-602,724-752,981-988,1033-1066`, `lib/data/backup_service.dart:477-505`, `lib/data/store/drift_diary_store.dart:376-396,440-442,471-490`.
- 조작과 영향 — 원래 일기 DB에 기록 2건과 본품 5병, 설정에 PRO 만료로 풀린 1병이 있습니다. DB가 열리지 않은 날 설정에서 글자로 붙여 넣기 복원을 합니다. 백업에는 같은 ID의 수정된 기록 1건, 새 기록 1건과 다른 향수 2병이 있습니다. 임시 저장소에서 2건과 2병으로 교체된 뒤 정상 DB를 다시 여니 원래 2건에 새 기록만 더해져 3건이 됐습니다. 같은 ID의 수정본은 빠지고 컬렉션은 옛 5병 그대로이며 풀린 1병은 사라졌습니다.
- 근거 — `lib/features/settings/diary_file_buttons.dart:242-256`은 파일 복원을 막지만 붙여 넣기에는 같은 검사가 없습니다. 임시 저장소의 `replaceAllFromBackup`이 성공하므로 확인창에 나온 건수대로 성공을 알립니다. `settings`가 원래 일기의 `releasedKey`와 `releasedOrderKey`를 지웁니다. 정상 DB를 다시 열 때 `_absorbStragglers`는 없는 ID만 가져오고 이미 있는 컬렉션은 건너뜁니다. 그 뒤 임시 데이터를 지웁니다.
- 12월 16일에 보류한 일반적인 임시 컬렉션 변경은 홈에서 경고합니다. 여기서는 복원 성공을 별도로 알리면서 원래 일기에 속한 복귀 목록까지 지웁니다. 12월 22일 D9의 `lib/state/providers.dart:367` 검사는 자동 한도 적용만 막습니다.
- 최소 수정안 — `store.isFallback`이면 글자 붙여 넣기 복원도 막고 정상 DB를 다시 열도록 파일 복원과 같은 안내를 합니다. 실제 적용 직전에도 한 번 검사합니다.
- 주의 — 임시로 적은 일기를 밖으로 복사하는 기능과 웹에서 정상적으로 쓰는 설정 기반 저장소는 유지합니다.
- 재현 코드 — 부록 A의 `text restore while the real database is unavailable`. DB 열기 실패 자체는 강제로 만들지 않고 해당 실패 시 반환되는 저장소를 직접 썼습니다.

## 1-07 · P2 · 재현함 · 메모를 고친 뒤 되돌리면 그사이에 저장한 살까 말까 답까지 지워짐

- 위치 — `lib/features/history/history_screen.dart:293-294`, `lib/features/record/record_sheet.dart:1165-1185`, `lib/state/providers.dart:76-86,108-112`, `lib/features/home/wear_check_card.dart:147-152,178-181`, `lib/widgets/app_toast.dart:43,118-126`.
- 조작과 영향 — 답할 시간이 된 샘플 기록 하나를 두고 기록 탭에서 메모만 고쳐 저장합니다. 오늘 탭으로 가서 잔향과 다시 뿌릴지를 모두 누른 뒤, 앞서 뜬 메모 수정 안내의 ‘되돌리기’를 누릅니다. 저장소에서 다시 뿌리겠다는 답이 실제로 저장된 것을 확인했는데, 되돌린 뒤 메모는 원래대로 돌아가고 답은 `null`이 됐습니다. 이 답은 살까 말까 결과의 세 번에 포함되지 않습니다.
- 근거 — 버튼이 있는 안내는 보통 5초, 화면 읽기 설정에서는 15초 남습니다. 다음 질문이 없으면 답을 저장해도 새 안내가 뜨지 않아 기존 버튼을 누를 수 있습니다. `saveWearCheck`는 최신 기록을 읽어 답만 바꾸지만 되돌리기는 `logs.update(before!)`로 같은 ID의 기록 전체를 덮어씁니다. 12월 28일에 고친 ‘다시 고르기’와 관계없이 첫 답도 사라집니다.
- 최소 수정안 — 되돌리기 직전에 최신 기록과 수정 직후의 기록을 비교합니다. 메모만 되돌릴 때는 이후 답을 보존합니다. 바뀐 향수·시각 등과 충돌하면 이전 기록 전체로 덮지 말고 되돌릴 수 없음을 알립니다.
- 주의 — 수정으로 사진이 바뀌었을 때 이전 사진을 되살리는 처리와 이미 삭제한 기록을 되살리지 않는 처리는 유지합니다.
- 재현 코드 — 부록 D. 실제 앱의 탭과 편집 화면, 질문 카드, 되돌리기 버튼을 쓴 위젯 테스트입니다. 저장소는 모의 앱 설정입니다.

## 1-08 · P2 · 재현함 · 처음 꾸민 아바타의 옷이 지난 일기 5건에 들어가 입지 않은 날의 스티커까지 받음

- 위치 — `lib/features/start/first_record_sheet.dart:74-87`, `lib/features/record/record_sheet.dart:1206-1226`, `lib/state/providers.dart:116-119,624-631`, `lib/data/stickers.dart:307-315,503-513`, `lib/state/sticker_book.dart:41-58`.
- 조작과 영향 — 아바타를 한 번도 저장하지 않은 채 5일 동안 일기를 씁니다. 처음으로 요가복을 저장하고 새 기록 없이 가디건으로 다시 바꿉니다. 요가복 차림으로 남긴 기록이 0건인데 저장소의 지난 기록 5건 모두에 `w_yoga_set`이 들어갔습니다. 애슬레틱 차림 집계가 0일에서 5일로 바뀌고 ‘땀보다 향기’도 받았습니다.
- 근거 — 첫 기록과 일반 기록 모두 아직 꾸미지 않았으면 아바타에 `null`을 씁니다. 일기 카드는 저장된 모습이 없으면 현재 아바타나 기본값을 보여 줍니다(`lib/features/history/diary_entry_card.dart:41`). 첫 저장은 `previous == null`이라 지난 모습을 고정하지 않습니다. 두 번째에 `keepAvatar(previous)`가 빈 기록을 첫 의상으로 모두 채웁니다. 스티커북은 그 기록을 실제 착용한 날로 세고, 받은 스티커를 계속 보관합니다.
- 기존 `test/log_avatar_test.dart:68-102`는 옛 기록의 빈 값을 이렇게 채우는 것을 기대합니다. 이번 문제는 현재 버전으로 새로 쓴 기록도 같은 경로를 타고, 꾸미기만 해도 새 스티커를 받는다는 점입니다. `docs/briefs/2026-12-27-sticker-book.md:34`와 `lib/data/sticker_text.dart:449-451`은 그 옷으로 기록한 날을 세도록 합니다.
- 최소 수정안 — 첫 기록과 일반 기록을 새로 쓸 때 당시 화면에 보이던 기본값까지 포함해 아바타를 저장합니다. 예전 백업에 아바타 값이 없을 때의 호환 처리는 따로 유지합니다.
- 주의 — 기본 차림도 스타일 집계에 들어갑니다. 직접 꾸민 경우만 세려면 당시 기본 차림이었다는 표시가 따로 필요합니다. 이미 첫 옷이 덮인 기록을 일괄 변경하면 실제로 그 옷을 입은 기록도 바뀔 수 있습니다.
- 재현 코드 — 부록 E. 앞의 4일은 기록을 직접 넣고 다섯 번째는 기록 화면의 ‘옷’과 ‘저장’을 눌렀습니다. 옷 변경에는 편집 화면이 호출하는 `AvatarController.save`를 사용했습니다.

## 재현 테스트 코드

### 부록 A · `test/_review_tmp/restore_test.dart`

```dart
import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/backup_service.dart';
import 'package:fragrance_diary/data/layering_combo.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/store/diary_database.dart';
import 'package:fragrance_diary/data/store/drift_diary_store.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_auth_backend.dart';
import '../support/fake_billing.dart';

class DelayedBilling extends FakeBilling {
  final started = Completer<void>();
  final answer = Completer<ProState>();

  @override
  Future<ProState> customerInfo() {
    if (!started.isCompleted) started.complete();
    return answer.future;
  }
}

DiaryBackupData backup(
  Set<String> ids,
  List<SprayLog> logs, [
  List<LayeringCombo> combos = const [],
]) => DiaryBackupData(
  exportedAt: DateTime(2026, 12, 15),
  logs: logs,
  collection: ids,
  bottleSettings: const {},
  customPerfumes: const [],
  archivedPerfumes: const [],
  perfumePhotos: const {},
  layeringCombos: combos,
);

void main() {
  late Directory dir;
  late SharedPreferences prefs;
  Future<DriftDiaryStore> open() => DriftDiaryStore.open(
    db: DiaryDatabase(NativeDatabase(File('${dir.path}/test.db'))),
    photoDir: Directory('${dir.path}/photos'),
    legacyPrefs: prefs,
  );
  setUp(() async {
    dir = Directory('test/_review_tmp').createTempSync('diary_');
    SharedPreferences.setMockInitialValues({AuthController.onboardingKey: true});
    prefs = await SharedPreferences.getInstance();
  });
  tearDown(() => dir.deleteSync(recursive: true));

  for (final pro in [free, paid]) {
    for (final outcome in ['before', 'during']) {
      test('pro = ${pro.isPro}, reply $outcome restore', () async {
        final ids = sampleCatalog.take(9).map((p) => p.id).toList();
        final old = ids.take(7).toSet(), restored = ids.skip(7).toSet();
        final store = await open();
        if (pro.isPro) {
          await prefs.setStringList(CollectionController.releasedKey, old.take(2).toList());
          await prefs.setStringList(CollectionController.releasedOrderKey, old.toList());
        }
        store.writeCollection(pro.isPro ? old.skip(2).toSet() : old);
        await store.flush();
        final service = DelayedBilling();
        final auth = FakeAuthBackend();
        final c = ProviderContainer(
          overrides: [
            ...authTestOverrides(auth),
            sharedPreferencesProvider.overrideWithValue(prefs),
            diaryStoreProvider.overrideWithValue(store),
            billingServiceProvider.overrideWithValue(service),
          ],
        );
        c.listen(collectionLimitProvider, (_, _) {});
        await service.started.future;
        final input = backup(restored, [
          SprayLog(
            id: 'log-1',
            perfumeId: ids.last,
            sprayedAt: DateTime(2026),
            occasion: Occasion.custom,
            points: const {BodyPart.chest: 1},
            photoBase64: 'AQID',
          ),
        ]);
        if (outcome == 'before') {
          service.answer.complete(pro);
          await c.read(billingProvider.notifier).refresh();
          await Future<void>.delayed(Duration.zero);
          await store.flush();
        }
        final task = input.restoreTo(store, prefs);
        if (outcome == 'during') service.answer.complete(pro);
        await task;
        invalidateBackupProviders(c);
        await c.pump();
        await store.flush();
        final displayed = c.read(collectionProvider);
        c.dispose();
        await auth.close();
        await service.updates.close();
        await store.close();
        final again = await open();
        final written = again.readCollection();
        final logs = again.readLogs();
        await again.close();
        expect(logs.single.perfumeId, ids.last);
        expect((displayed.length, written?.length, written?.intersection(old).length), (2, 2, 0));
        expect(written, restored);
        expect(displayed, restored);
      });
    }
  }
  test('text restore while the real database is unavailable', () async {
    final ids = sampleCatalog.take(8).map((p) => p.id).toList();
    SprayLog entry(String id, String memo) => SprayLog(
      id: id,
      perfumeId: ids.first,
      sprayedAt: DateTime(2026),
      occasion: Occasion.beforeWork,
      points: const {BodyPart.chest: 1},
      memo: memo,
    );
    final store = await open();
    store.writeCollection(ids.take(5).toSet());
    store.writeLogs([entry('same-id', 'original'), entry('old-id', 'old')]);
    await store.close();
    await prefs.setStringList(CollectionController.releasedKey, [ids[5]]);
    final temporary = PrefsDiaryStore(prefs, isFallback: true);
    final input = DiaryBackupData.parse(
      backup(ids.skip(6).toSet(), [
        entry('same-id', 'changed'),
        entry('new-id', 'new'),
      ]).toJsonString(),
    );
    await input.restoreTo(temporary, prefs);
    expect(temporary.readCollection(), input.collection);
    expect(temporary.readLogs().map((l) => l.memo), unorderedEquals(['changed', 'new']));
    final again = await open();
    final written = again.readCollection()!;
    final memos = again.readLogs().map((l) => l.memo).toSet();
    final released = CollectionController.releasedOf(prefs);
    await again.close();
    expect(
      (
        written.length,
        written.intersection(input.collection).length,
        memos.length,
        memos.contains('changed'),
        memos.contains('new'),
        memos.contains('old'),
        released.length,
      ),
      (2, 2, 2, true, true, false, 0),
    );
  });

  test('two aliases and a third perfume, backup and database', () async {
    const a = 'lelabo_fleur_doranger_27', b = 'lelabo_fleur_doranger27', c = 'creed_aventus';
    const points = {
      a: {BodyPart.neckL: 1},
      b: {BodyPart.wristR: 2},
      c: {BodyPart.chest: 1},
    };
    final log = SprayLog(
      id: 'log-1',
      perfumeId: a,
      sprayedAt: DateTime(2026),
      occasion: Occasion.custom,
      points: SprayLog.mergePerfumePoints(points),
      layeredPerfumeIds: const [b, c],
      perfumePoints: points,
    );
    final combo = LayeringCombo(
      id: 'combo-1',
      name: 'test',
      perfumeIds: const [a, b, c],
      points: points,
      createdAt: DateTime(2026),
    );
    final parsed = DiaryBackupData.parse(backup({a, b, c}, [log], [combo]).toJsonString());
    final store = await open();
    store.writeLogs([log]);
    store.writeCombos([combo]);
    await store.close();
    final again = await open();
    final now = again.readLogs().single;
    final saved = again.readCombos().single;
    await again.close();
    expect(
      [parsed.logs.single.total, parsed.layeringCombos.single.total, now.total, saved.total],
      [4, 4, 4, 4],
    );
    expect(now.totalFor(b), 3);
  });
}
```

### 부록 B · `test/_review_tmp/billing_test.dart`

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/auth_user.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_auth_backend.dart';
import '../support/fake_billing.dart';

void main() {
  for (final restart in [false, true]) {
    test('guest sync retry, restart = $restart', () async {
      final ids = [for (final p in sampleCatalog.take(8)) p.id];
      SharedPreferences.setMockInitialValues({
        AuthController.onboardingKey: true,
        PrefsDiaryStore.collectionKey: ids,
      });
      final prefs = await SharedPreferences.getInstance();
      final auth = FakeAuthBackend();
      final service = FakeBilling()
        ..current = paid
        ..loginKeepsPurchase = false
        ..syncFails = true
        ..syncResult = paid;
      addTearDown(auth.close);
      addTearDown(service.updates.close);
      ProviderContainer start() {
        final c = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            ...authTestOverrides(auth),
            billingServiceProvider.overrideWithValue(service),
            billingIdSourceProvider.overrideWithValue((_) async => 'am_${'a' * 32}'),
          ],
        );
        c.listen(collectionLimitProvider, (_, _) {});
        return c;
      }

      var c = start();
      await Future<void>.delayed(Duration.zero);
      expect(c.read(isProProvider), isTrue);
      auth.emit(const AuthAccount(uid: 'test-user', provider: SocialProvider.google));
      await Future<void>.delayed(Duration.zero);
      expect(service.syncs, 1);
      expect(c.read(billingProvider).connection, BillingConnection.retry);
      expect(c.read(collectionProvider).length, 8);
      service.syncFails = false;
      if (restart) {
        c.dispose();
        c = start();
      }
      addTearDown(c.dispose);
      await c.read(billingProvider.notifier).refresh();
      await c.pump();
      await Future<void>.delayed(Duration.zero);
      final result = (
        service.syncs,
        c.read(isProProvider),
        c.read(proProvider).isConfirmedFree,
        c.read(collectionProvider).length,
        CollectionController.releasedOf(prefs).length,
      );
      expect(result, (2, true, false, 8, 0));
    });
  }
}
```

### 부록 C · `test/_review_tmp/draft_test.dart`

```dart
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/photo_picker.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/features/record/lost_record.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
// ignore: depend_on_referenced_packages
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_billing.dart';
import '../support/record_harness.dart';

const png =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';
const second = 'mm_lazy_sunday';

class Picker extends ImagePickerPlatform {
  final first = Completer<XFile?>();
  final secondPick = Completer<XFile?>();
  int count = 0;
  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) {
    return ++count == 1 ? first.future : secondPick.future;
  }
}

Widget opener(LostRecord lost) => Builder(
  builder: (context) => Scaffold(
    body: TextButton(onPressed: () => resumeLostRecord(context, lost), child: const Text('open')),
  ),
);

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('draft when picking again on $platform', (tester) async {
      final picker = Picker();
      final old = ImagePickerPlatform.instance;
      ImagePickerPlatform.instance = picker;
      debugDefaultTargetPlatformOverride = platform;
      try {
        final c = await bootScreen(tester, recordOpener(), collection: {ownedPerfume}, pro: free);
        await openRecordSheet(tester);
        dynamic memo() => tester.widget(
          find.byWidgetPredicate(
            (w) => w.runtimeType.toString() == '_MemoCard',
            skipOffstage: false,
          ),
        );
        Future<void> choose() async {
          (memo().onChoosePhoto as VoidCallback)();
          await settle(tester, 4);
          await tester.tap(find.text('카메라 촬영'));
          await settle(tester, 3);
        }

        (memo().controller as TextEditingController).text = 'sample-memo';
        final prefs = c.read(sharedPreferencesProvider);
        await choose();
        expect(picker.count, 1);
        final firstRaw = prefs.getString(RecordDraft.storageKey) ?? '';
        picker.first.complete(
          XFile.fromData(base64Decode(png), mimeType: 'image/png', name: 'p.png'),
        );
        await settle(tester);
        expect(memo().photo, isNotNull);
        expect(prefs.containsKey(RecordDraft.storageKey), isFalse);
        await choose();
        expect(picker.count, 2);
        final raw = prefs.getString(RecordDraft.storageKey) ?? '';
        picker.secondPick.complete(null);
        await settle(tester);
        expect(prefs.containsKey(RecordDraft.storageKey), isFalse);
        await closeScreen(tester);
        final android = platform == TargetPlatform.android;
        expect(
          (firstRaw.contains('sample-memo'), raw.contains('sample-memo'), raw.contains(png)),
          (android, android, android),
        );
      } finally {
        debugDefaultTargetPlatformOverride = null;
        ImagePickerPlatform.instance = old;
      }
    });
  }

  for (final pro in [paid, free]) {
    testWidgets('save recovered layered draft, pro = ${pro.isPro}', (tester) async {
      final draft = RecordDraft(
        log: SprayLog(
          id: '',
          perfumeId: ownedPerfume,
          sprayedAt: DateTime.now(),
          occasion: Occasion.beforeWork,
          points: const {BodyPart.wristL: 1, BodyPart.chest: 2},
          layeredPerfumeIds: const [second],
          perfumePoints: const {
            ownedPerfume: {BodyPart.wristL: 1},
            second: {BodyPart.chest: 2},
          },
        ),
      );
      final c = await bootScreen(
        tester,
        opener(LostRecord(draft, Future.value(const PhotoPickResult(PhotoPickStatus.cancelled)))),
        collection: {ownedPerfume, second},
        pro: pro,
      );
      await openRecordSheet(tester);
      await tester.tap(shown('저장 · 3회'));
      await settle(tester);
      final saved = c.read(logsProvider).any((l) => l.isLayered);
      await closeScreen(tester);
      expect(saved, pro.isPro);
    });
  }
}
```

### 부록 D · `test/_review_tmp/undo_test.dart`

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/notifications.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/features/shell/app_shell.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_billing.dart';
import '../support/fake_notifications.dart';
import '../support/record_harness.dart';

void main() {
  testWidgets('undo memo after answering a due sample question', (tester) async {
    final now = DateTime.now();
    final c = await bootScreen(
      tester,
      const AppShell(),
      collection: {ownedPerfume},
      pro: free,
      overrides: [
        notificationBridgeProvider.overrideWithValue(FakeNotifications()),
        diaryClockProvider.overrideWithValue(() => now),
      ],
    );
    c
        .read(bottleSettingsProvider.notifier)
        .set(ownedPerfume, const BottleSetting(kind: BottleKind.sample));
    c
        .read(logsProvider.notifier)
        .add(
          SprayLog(
            id: 'wear',
            perfumeId: ownedPerfume,
            sprayedAt: now.subtract(const Duration(minutes: 30)),
            occasion: Occasion.goingOut,
            points: const {BodyPart.wristL: 1},
            askAfterMinutes: 10,
            memo: 'before',
          ),
        );
    await settle(tester, 14);
    await tester.tap(find.text('기록').last);
    await settle(tester);
    await tester.tap(find.byTooltip('더 보기'));
    await settle(tester);
    await tester.tap(find.text('이 기록 고치기'));
    await settle(tester);
    final memo = find.descendant(
      of: find.byWidgetPredicate((w) => w.runtimeType.toString() == '_MemoCard'),
      matching: find.byType(TextField),
    );
    await tester.enterText(memo, 'after');
    await settle(tester, 2);
    await tester.tap(find.text('저장'));
    await settle(tester, 4);
    expect(c.read(logsProvider).single.memo, 'after');
    await tester.tap(find.text('오늘').last);
    await settle(tester, 4);
    final yes = find.byKey(const Key('wear_check_again_yes')).last;
    await Scrollable.ensureVisible(tester.element(yes), alignment: 0.5);
    await settle(tester, 2);
    await tester.tap(find.byKey(const Key('wear_check_stay_soft')).last);
    await settle(tester, 2);
    await tester.tap(yes);
    await settle(tester, 3);
    final store = c.read(diaryStoreProvider);
    await store.flush();
    expect(store.readLogs().single.check?.again, WearAgain.yes);
    await tester.tap(find.text('되돌리기'));
    await settle(tester, 3);
    await store.flush();
    final log = store.readLogs().single;
    await closeScreen(tester);
    expect(log.memo, 'before');
    expect(log.check?.again, WearAgain.yes);
  });
}
```

### 부록 E · `test/_review_tmp/avatar_test.dart`

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/stickers.dart';
import 'package:fragrance_diary/state/providers.dart';

import '../support/fake_billing.dart';
import '../support/record_harness.dart';

void main() {
  testWidgets('two avatar saves without any logs in between', (tester) async {
    final c = await bootScreen(tester, recordOpener(), collection: {ownedPerfume}, pro: free);
    expect(c.read(avatarProvider), isNull);
    final now = DateTime.now();
    for (var i = 1; i <= 4; i++) {
      c
          .read(logsProvider.notifier)
          .add(
            SprayLog(
              id: 'old-$i',
              perfumeId: ownedPerfume,
              sprayedAt: DateTime(now.year, now.month, now.day - i, 12),
              occasion: Occasion.goingOut,
              points: const {BodyPart.wristL: 1},
              avatar: c.read(avatarProvider),
            ),
          );
    }
    await openRecordSheet(tester);
    await tester.ensureVisible(find.text('옷'));
    await settle(tester, 2);
    await tester.tap(find.text('옷'));
    await settle(tester, 2);
    await tester.tap(find.text('저장 · 1회'));
    await settle(tester);
    expect(c.read(logsProvider).length, 5);
    int days() => c.read(stickerProgressProvider)[Sticker.gymBuddy]!.have;
    expect(days(), 0);
    expect(c.read(stickerBookProvider).containsKey(Sticker.gymBuddy), isFalse);
    final controller = c.read(avatarProvider.notifier);
    controller.save(const Avatar(lookId: 'w_yoga_set'));
    await settle(tester, 2);
    expect(days(), 0);
    controller.save(const Avatar(lookId: 'w_cardigan_jeans'));
    await settle(tester, 2);
    final store = c.read(diaryStoreProvider);
    await store.flush();
    final yoga = store.readLogs().where((l) => l.avatar?.lookId == 'w_yoga_set').length;
    final earned = c.read(stickerBookProvider).containsKey(Sticker.gymBuddy);
    final result = (yoga, days(), earned);
    await closeScreen(tester);
    expect(result, (0, 0, false));
  });
}
```

## 실행한 검증

지정한 Flutter SDK로 `flutter pub get --offline`을 처음에 한 번 실행했습니다. 아래는 `flutter test --no-pub <파일> -r expanded`로 한 파일씩 실행한 결과입니다. 보완 전 같은 시험을 반복한 횟수는 빼고, 부록에 실은 최종 코드 기준으로 셌습니다.

| 구분 | 범위 | 통과 | 건너뜀 | 실패 |
| --- | --- | ---: | ---: | ---: |
| 부록 A | 복원 시점, 임시 저장소, 옛 ID | 2 | 0 | 4 |
| 부록 B | 게스트 구매 재시도 | 1 | 0 | 1 |
| 부록 C | 사진 선택 중 초안, 레이어링 | 2 | 0 | 2 |
| 부록 D | 수정 후 답하고 되돌리기 | 0 | 0 | 1 |
| 부록 E | 아바타와 지난 기록 | 0 | 0 | 1 |
| 기존 `test/billing_test.dart` | `--plain-name '새 폰·재설치에서 PRO가 계정에서 떨어지지 않는다'` | 6 | 0 | 0 |
| 기존 `test/replaced_perfume_test.dart` | `--plain-name '예전 기록과 조합을 읽으면 남긴 향수로 바뀌고 횟수는 그대로다'` | 1 | 0 | 0 |
| 합계 | 21건 | 12 | 0 | 9 |

임시 재현 테스트 14건 중 대조군 5건은 통과했고 기대와 다른 결과가 9건이었습니다. 1-01에서 무료·PRO 응답을 각각 재현해 문제 수는 8건입니다. 기존에 선별한 7건은 모두 통과했습니다. 임시 테스트만 `dart format -l 100`으로 정리했습니다. `git diff --check`에서 오류는 없었고 워크트리에 추가된 파일은 `test/_review_tmp/` 아래 다섯 개입니다. 앱·서버 소스와 기존 테스트에는 변경이 없습니다.

## 확인한 범위에서 추가 문제가 없던 곳

- 일반적인 저장·복원에서는 일기와 사진의 연결, 복원 도중 중단됐을 때 설정을 마저 적용하는 코드, 사진을 뺀 파일로 복원할 때 기존 사진을 남기는 처리, 같은 기록을 연달아 쓸 때의 저장 순서를 따라갔습니다. 위 경로 외에 추가로 확인한 손실은 없습니다. 검색 변경에서도 새 저장 형식 문제를 찾지 못했습니다.
- 로그인·탈퇴는 계정 변경 뒤의 이전 응답 무시, 결제 캐시 분리, 소셜 본인 확인, 탈퇴 요청과 로그인 계정 대조, 서버가 삭제할 대상을 정하는 근거를 봤습니다. 기기의 일기·사진이 남는 것은 `lib/features/settings/settings_sheet.dart:97-101`의 안내와 일치합니다. `functions/src/index.ts:93-149`에서 소셜 계정은 공급자 확인 결과를 대조하고 그 외에는 최근 인증을 검사합니다. 결제 쪽의 이미 없는 고객과 Firebase의 이미 없는 사용자에 대한 처리가 있습니다.
- 함수 입력 검사, 직접 접근을 막는 `firestore.rules`, 설정과 기기 내 보호 저장 코드에서 일기·사진·좌표를 운영 서버에 보내는 경로는 찾지 못했습니다. `lib/core/usage/usage.dart:287-324`는 동의 상태를 보고 전송 전 기기에 단계를 기록합니다. `functions/src/usage.ts:29-56,61-88`은 허용한 필드와 값을 검사하고 합계와 만료 시각을 씁니다.
- 서버의 요청 수와 재전송은 구분했습니다. 일반 함수 최대 인스턴스는 10개이고 사용 숫자는 최대 2개, 인스턴스당 동시 처리 8건입니다. 이 값은 호출자별 횟수 제한을 보장하지 않습니다. 익명 집계의 중복 방지는 기기 쪽에 있고 서버는 같은 입력을 받아도 합계에 더합니다. 기기 식별자를 두지 않고 합계만 남기기로 한 `docs/briefs/2026-12-26-prelaunch-7/A2-usage-consent.md:7-15`의 설계를 감안했습니다. 이미 일정에 있는 App Check 전환은 새 문제로 세지 않았습니다.

## 확인하지 못한 것

- 휴대폰·에뮬레이터에서 운영체제가 앱을 종료하는 상황, 실제 iOS 설정 파일과 iCloud·Finder 백업 내용, 실기기에서 두 동작이 겹치는 빈도는 확인하지 않았습니다.
- 실결제·환불·갱신, 서로 다른 기기 사이의 실제 구매 이전과 재로그인, 실제 소셜 로그인·탈퇴, 운영 서버의 응답·요청 제한·보관 기간 적용은 확인하지 않았습니다. 결제 재실행 시험은 같은 모의 서비스와 설정을 두고 앱 상태를 다시 만들었습니다.
- 서버 함수는 코드로만 검토했습니다. 서버 테스트, 전체 Flutter 테스트, 전체 정적 분석, APK·iOS 빌드는 실행하지 않았습니다.
