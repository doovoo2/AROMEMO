# 검토: 데이터 손실·크래시·보안·결제 진단(1-astra-core) — Claude Opus 5.6

## 한 줄 결론

16개 모두 코드에 실제로 있는 문제입니다. 다만 **P0는 0개**로 봅니다. 1-01은 둘로 나눠 P1과 P2로 내리고, **1-04는 P2에서 P1로 올립니다**(돈을 내는 월·연 구독자가 갱신 뒤 앱을 열면 무료로 판정되어 컬렉션이 줄어듭니다).

- 기준: `ab1be4f`. 저장소 코드는 고치지 않았습니다.
- 돌린 것: 보고서의 재현 코드 16개(A~P) 모두 통과, 1-04용으로 새로 쓴 재현 1개(Q) 통과. 여기서 "통과"는 **보고된 증상이 그대로 나온다**는 뜻입니다. 전체 테스트와 `flutter analyze`는 돌리지 않았습니다.
- 등급 기준: P0는 데이터 손실, 재현되는 크래시, 돈·개인정보 사고, 스토어 거절이 거의 확실한 것.

## 판정 표

| 번호 | 판정 | 원래 등급 → 내 등급 | 이유와 근거 |
| --- | --- | --- | --- |
| 1-01 가. 시각 수정 | 일부 맞음(의도한 설계, 안내만 없음) | P0 → **P2** | 설계 문서와 테스트가 "시각을 바꾸면 답을 비움"으로 정해 둠. 저장 직후 되돌리기 가능. 아래 "1-01 따로 보기" |
| 1-01 나. 다시 고르기 중단 | 맞음 | P0 → **P1** | 설계에 없는 손실이고 되돌릴 방법이 없음. 잃는 것은 두 번 눌러 고른 답 하나이고 일기 글·사진은 그대로 |
| 1-02 | 맞음(범위는 더 넓음) | P1 → P1 | `_differs`가 답·묻는 시간·사진 내용을 비교하지 않음. 스티커·타이틀·내 사진도 백업 것으로 바뀌는데 안내 문구에 없음 |
| 1-03 | 일부 맞음(켜진 채 보이는 것은 설계) | P1 → **P2** | `docs/briefs/2026-12-27-notifications.md:10–11`이 "켠 채"로 정함. 실제 동의는 OS 권한 창이 받음. 남는 문제는 이 기록만 끄는 것처럼 보이는 스위치가 **모든 샘플의 알림**을 끄는 것 |
| 1-04 | 맞음(영향을 작게 봄) | P2 → **P1** | 오래된 "무료" 응답만이 아니라 **갱신된 유료 구독자**도 걸림. 아래 "1-04를 올린 이유" |
| 1-05 | 맞음 | P2 → P2 | 지금은 소식 파일이 비어 있어 당장 울릴 알림이 없음 |
| 1-06 | 맞음 | P2 → P2 | 첫 예약이 끝나기 전 아주 짧은 순간에만 생김. 다음에 앱을 새로 켜거나 스위치를 다시 만지면 풀림 |
| 1-07 | 맞음 | P2 → P2(낮음) | 다시 시도하지 않는 것은 일부러 정한 것(나중에 바꾼 아바타를 덮지 않으려고). 실패를 알리지 않는 것만 문제 |
| 1-08 | 맞음 | P2 → P2 | 데이터는 남고 백업만 막힘. 도달까지 여러 해. 단, 한도는 **출시 전에 올리는 편이 쌈**(아래) |
| 1-09 | 맞음 | P2 → P2 | 복원이 통째로 취소되어 잃는 것은 없음. 도달까지 9~30년 |
| 1-10 | 맞음 | P2 → P2 | 결과 카드를 닫으면 질문이 나옴 |
| 1-11 | 맞음 | P2 → P2 | "답 세 번이면 그만 묻기" 규칙에서 따라 나온 것. 고치려면 규칙부터 정해야 함 |
| 1-12 | 맞음 | P2 → P2 | 코드보다 비공개 테스트에서 **세 상품을 한 번씩 사 보는 것**이 더 확실함 |
| 1-13 | 맞음 | P2 → P2 | AdMob·Google·네이버는 빌드 때 검사하는데 Apple 로그인과 구매 키는 검사가 없음. 1월 일정에서 빠질 위험 |
| 1-14 | 맞음 | P2 → P2(낮음) | 설정이 실패할 때만 안내가 틀림. 실제 iPhone에서는 확인 못 함 |
| 1-15 | 맞음 | P2 → P2 | 앱으로 돌아올 때 다시 확인하는 것을 늘 등록하면 됨. 한 줄 수준 |
| 1-16 | 맞음 | P2 → P2(드묾) | 사진 DB 쓰기가 실패할 때만 생기고 실패 안내는 뜸. 사진을 잃지는 않음 |

### 데이터 손실이라 올려야 하는 것이 있는지

1-02, 1-07, 1-08, 1-09, 1-16을 따로 봤고 **P0로 올릴 것은 없습니다.** 1-02는 실제로 덮어쓰지만 사용자가 "복원"을 직접 누른 뒤이고, 복원이 휴대폰 내용을 바꾼다는 안내도 나옵니다. 문제는 "모두 이 백업에 있어요"라는 말이 틀릴 수 있다는 것이라 P1이 맞습니다.

## 1-01 따로 보기

| | 가. 기록 시각 수정 | 나. 다시 고르기 중단 |
| --- | --- | --- |
| 설계 | 있음. `docs/briefs/2026-12-26-prelaunch-7/00-design.md:37`, `test/sample_diary_test.dart:96,126` | 버튼이 답을 비우고 다시 묻는 것까지만 적힘(`N2-review-1.md` 11번). 중간에 닫으면 어떻게 되는지는 없음 |
| 언제 | 뿌린 **시각**을 바꿀 때만. 상황(출근 전 등)만 바꾸면 답은 남음 | 다시 고르기를 누르는 순간 `saveWearCheck(id, null)`이 바로 저장됨(`wear_check_card.dart:209–224`) |
| 되돌리기 | 저장 직후 뜨는 "되돌리기"로 답까지 원래대로(`record_sheet.dart:1030–1031`). 물을 수 있는 시간 안이면 질문도 다시 나옴. 그 뒤에는 백업뿐 | ×를 누르면 없음(닫은 기록은 향수 상세에도 안 나옴). ×를 안 누르면 `askUntil`(묻는 시각 + 하루)까지 질문이 남음 |
| 판단 | P2. 알려 주지 않는 것이 아쉬움 | P1, 출시 전에 고침 |

**더 간단한 고치기**
- 가: 답을 무조건 비우지 말고, **새 시각이 답한 시각보다 늦을 때만** 비웁니다. 답한 시각이 따로 저장되어 있고 지속 시간은 그때그때 다시 계산하므로(`sample_verdict.dart:39`) 시각을 고치면 오히려 더 정확해집니다. `saveWearCheck`도 이미 같은 조건을 씁니다(`providers.dart:82`). `sample_diary_test.dart:126`과 설계 문서 37번째 줄을 함께 고쳐야 합니다. AGENTS.md 4장의 확정 결정과는 부딪치지 않습니다.
- 나: 저장된 답은 그대로 두고 카드 안에서만 다시 고르게 한 뒤, 새 답이 완성되면 한 번에 바꿉니다. `test/n2_review1_fixes_test.dart`의 "누르면 null" 기대값을 바꿔야 합니다.

## 1-04를 올린 이유

**순서(월 구독자, 본품 8병, 앱을 일주일에 한 번 여는 경우)**

1. 마지막 응답을 받은 지 7일이 지났고, 그사이 구독이 정상으로 갱신됐습니다.
2. RevenueCat SDK는 앱에 **저장해 둔 옛 응답을 먼저** 주고, 새 응답은 뒤에서 받아 옵니다.
3. 응답이 3일보다 오래되면 SDK는 옛 만료일을 **지금 시각**과 비교합니다. 옛 만료일은 지났으므로 `isActive=false`가 됩니다.
4. `billing_service.dart:83–85`는 비활성이면 만료일을 보지 않고 바로 "스토어가 무료라고 확인함"으로 처리합니다. 86~87번째 줄의 "만료일만 지났으면 기다린다"는 보호가 이 경우에는 닿지 않습니다.
5. 컬렉션이 본품 5병 + 샘플 3개로 줄고, 무료 한도 안내가 뜨고, PRO가 잠깁니다.

**근거**
- Android: 설치된 SDK 11.7.0을 풀어 확인(`DateHelper`의 유예 3일, `getCustomerInfoCachedOrFetched`가 저장본을 먼저 줌).
- iOS: 앱이 고정한 5.107.0 원문도 같은 규칙입니다. [CustomerInfo+ActiveDates.swift](https://raw.githubusercontent.com/RevenueCat/purchases-ios/5.107.0/Sources/Identity/CustomerInfo%2BActiveDates.swift), [CustomerInfoManager.swift](https://raw.githubusercontent.com/RevenueCat/purchases-ios/5.107.0/Sources/Identity/CustomerInfoManager.swift)
- 우리 테스트 `test/collection_release_test.dart:133`과 `billing_controller.dart`의 주석("갱신됐을 수 있으므로 … 무료 확정으로 보지 않습니다")은 반대로 되길 바랍니다. 만료 타이머 쪽만 막았고 이 길은 빠졌습니다.
- 재현 Q(맨 아래): 8병 → 5병, 풀린 목록 3병 → 새 응답 뒤 8병으로 복구.

**영향의 크기(부풀리지 않으면)**
- 영구 손실은 아닙니다. 풀린 목록을 저장해 두었다가 새 응답이 오면 되돌립니다.
- 인터넷이 되면 잠깐이고, **인터넷이 없으면 연결될 때까지** 그대로입니다.
- 컬렉션이 줄어드는 것은 본품 6병 이상이나 샘플 4개 이상일 때만 보입니다. PRO 잠금은 병 수와 상관없습니다.
- 앱을 3일 안에 한 번씩 여는 사람과 평생 구매자는 걸리지 않습니다. 일주일에 한 번 여는 월 구독자는 거의 매달 걸립니다.

**고치는 방법(작음)**
- 비활성인데 `만료일 > 응답 받은 시각(requestDate)`이면 `ProState()`(아직 모름)를 돌려줍니다. 응답을 받을 때는 살아 있던 구독이라는 뜻이라 갱신 여부를 모르는 상태입니다.
- 보고서의 G(권한 항목이 아예 없는 옛 응답)도 `requestDate`가 3일보다 오래됐으면 "아직 모름"으로 둡니다.
- 이 방법으로 막는 것은 **컬렉션 정리와 무료 한도 안내**입니다. "아직 모름"도 PRO는 잠긴 상태라서, 갱신한 구독자가 인터넷이 없으면 PRO 화면은 연결될 때까지 잠겨 있습니다(지금 만료 타이머 쪽도 같음).
- 부작용: 정말 해지한 사람도 다음에 인터넷이 될 때까지 컬렉션이 정리되지 않습니다. "스토어가 무료임을 확인했을 때만 정리"라는 확정 규칙과 맞습니다.
- 주의: `billing_test.dart`의 `_info`는 `requestDate`가 빈 문자열입니다. 날짜를 읽지 못하면 지금처럼 처리해야 기존 테스트가 깨지지 않습니다.

## 실제로 얼마나 자주 생기나

| 조건 | 계산 | 결과 |
| --- | --- | --- |
| 1-09 기록 33,000건 | 하루 3번 → 33,000 ÷ 1,095 | 약 30년 |
| | 하루 10번 → 33,000 ÷ 3,650 | 약 9년 |
| 1-08 사진 501장(병마다 1장 + 내 사진) | 매주 새 향수 2개에 직접 찍은 사진 | 약 4.8년 |
| | 매주 1개 | 약 9.6년 |
| 1-08 직접 등록 501종 | 매주 2개 | 약 4.8년 |
| 1-04 갱신 뒤 무료 판정 | 앱을 7일마다 여는 월 구독자 | 거의 매달 1번 |
| | 앱을 7일마다 여는 연 구독자 | 거의 매년 1번 |
| | 3일 안에 한 번씩 여는 구독자 | 0번 |

1-08과 1-09는 당장 급하지 않습니다. 다만 1-08의 한도는 백업을 **읽을 때도** 검사합니다. 출시 뒤에 올리면 먼저 나간 옛 버전이 큰 백업을 거절하므로, 숫자를 바꿀 생각이면 출시 전이 가장 쌉니다.

## 추가로 찾은 것

| 새 번호 | 등급 | 확인 정도 | 내용 |
| --- | --- | --- | --- |
| N-1 | P1 | 재현함(Q) | 갱신된 유료 구독자의 컬렉션이 줄고 PRO가 잠김. 1-04와 고치는 곳이 같아 1-04에 합침 |
| N-2 | P2 | 코드로 확인, 재현 안 함 | **Android에서 카메라·앨범이 열린 동안 시스템이 앱을 끄면 고른 사진과 쓰던 기록이 사라짐.** `lib/core/photo_picker.dart:69–92`에 `retrieveLostData` 호출이 없음(`lib` 전체 0건). 메모리가 적은 휴대폰에서 생길 수 있음. 저장된 일기는 그대로 |
| N-3 | P2 | 코드로 확인 | **App Check를 켜는 순서가 `deploy-checklist.md`에 없음.** 개발 계획에는 "Play 내부 테스트 때"로 적혀 있어 새 일은 아님. 하지만 앱에 `firebase_app_check` 패키지가 없어서, 서버만 먼저 `true`로 바꾸면(`functions/src/index.ts:36–38`의 주석이 그렇게 안내함) 로그인·계정 삭제·구매 연결이 모두 막힘. "앱 먼저, 서버 나중"을 점검표에 적어야 함 |

**"문제없음"이라던 곳을 다시 본 결과**
- PRO 만료 처리: **문제 있음**(위 1-04).
- 암호화 백업 파일 쓰기·읽기, 복원 중 되돌리기: 코드를 읽은 범위에서 문제 없음.
- 옛 저장 방식에서 SQLite로 옮기기: 코드를 읽은 범위에서 문제 없음.
- 서버 계정 삭제: 코드를 읽은 범위에서 문제 없음. 구독은 따로 해지해야 한다는 안내도 있음.

## 고치는 방법의 부작용과 더 간단한 방법

| 번호 | 더 간단한 방법 | 조심할 것 |
| --- | --- | --- |
| 1-02 | `_differs`에 답과 묻는 시간을 더하고, 사진은 **파일 크기**만 비교. "모두 이 백업에 있어요"를 약하게 바꾸고 스티커·타이틀·내 사진을 목록에 적음 | 사진 내용을 전부 비교하면 사진이 많을 때 창이 늦게 뜸 |
| 1-03 | 스위치 문구를 "모든 샘플 알림"이라는 뜻으로 바꿈 | 기록별로 따로 끄게 만들면 설정 구조가 커짐. 출시 전에는 문구만 |
| 1-05 | 나이 상태를 `&&` 앞에서 먼저 읽음 | 없음 |
| 1-06 | 예약을 **보내기 전에** "쓴 적 있음"을 저장 | 예약이 실패해도 취소 요청이 한 번 더 갈 뿐 |
| 1-07 | 저장에 실패한 항목을 모두 모아 안내 | 자동 재시도는 넣지 않음(나중에 바꾼 아바타를 덮음) |
| 1-09 | 기존 기록을 묶음으로 나눠 지움 | 지금처럼 한 트랜잭션 안에서 해야 실패 때 모두 되돌아감 |
| 1-15 | 앱으로 돌아올 때 확인하는 것을 처음부터 등록 | 없음 |

## 출시 전에 꼭 고칠 묶음(순서대로)

1. **1-04** 구독 갱신 뒤 무료 판정. 돈을 낸 사람이 겪고 고칠 곳이 작음.
2. **1-01 나** 다시 고르기 중단. 되돌릴 수 없는 손실.
3. **1-02** 복원 안내. 틀린 안심 문구를 바로잡음.
4. **1-01 가** 시각 수정 때 답 지키기. 2번과 같은 곳을 다루므로 함께.
5. **알림 네 가지** 1-15, 1-05, 1-06, 1-03 문구. 모두 작아서 한 번에.
6. **1-08 한도 올리기, 1-09 나눠 지우기.** 급하지 않지만 1-08은 출시 전이 가장 쌈.
7. **출시 점검표에 추가**: 상품 3개를 한 번씩 사 보기(1-12), iOS의 Apple 로그인·구매 키 확인(1-13), App Check 켜는 순서(N-3).

1~3번이 필수입니다. 4~6번은 같은 기간에 하면 좋고, 7번은 문서만 고치면 됩니다.
출시 뒤로 미뤄도 되는 것: 1-07, 1-10, 1-11, 1-14, 1-16, N-2.

## 확인 못 한 것

- 실제 휴대폰·iPhone·스토어 결제로는 확인하지 않았습니다. 1-04는 SDK 코드와 가짜 결제로 확인했고, 실제 갱신으로 본 것이 아닙니다.
- 1-04에서 컬렉션이 줄어 보이는 시간이 인터넷이 될 때 정확히 몇 초인지는 재지 않았습니다.
- N-2는 앱을 강제로 끄는 시험을 하지 않았습니다.
- 1-01 가의 되돌리기 안내가 화면에 몇 초 떠 있는지는 재지 않았습니다.
- 1-14는 실제 iCloud 백업으로 확인하지 못했습니다.

## 부록 · 재현 Q(1-04, 갱신된 구독자)

`test/_audit_tmp/renew_test.dart`로 만들어 `flutter test --no-pub --no-test-assets`로 돌렸고 1개 통과했습니다. 끝난 뒤 지웠습니다.

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/billing/billing_service.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:purchases_flutter/purchases_flutter.dart' as rc;
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_auth_backend.dart';
import '../support/fake_billing.dart';

rc.CustomerInfo info({required bool active, required DateTime expiry, required DateTime asked}) =>
    rc.CustomerInfo(
      rc.EntitlementInfos({
        'pro': rc.EntitlementInfo(
          'pro',
          active,
          true,
          '2026-01-01T00:00:00Z',
          '2026-01-01T00:00:00Z',
          'aromemo_pro',
          false,
          productPlanIdentifier: 'monthly-autorenewing',
          expirationDate: expiry.toUtc().toIso8601String(),
          verification: rc.VerificationResult.verified,
        ),
      }, {}, verification: rc.VerificationResult.verified),
      {},
      [],
      [],
      [],
      '',
      '',
      {},
      asked.toUtc().toIso8601String(),
    );

void main() {
  test('Q: renewed subscriber is trimmed by the old cached reply', () async {
    SharedPreferences.setMockInitialValues({AuthController.onboardingKey: true});
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    final auth = FakeAuthBackend();
    final service = FakeBilling();
    addTearDown(auth.close);
    addTearDown(service.updates.close);
    // 7일 전에 받은 응답: 만료일은 2일 전(그 뒤 갱신됨). SDK는 3일 넘은 응답이면 지금 시각으로 다시 재서 inactive로 준다.
    service.current = proFromCustomer(
      info(
        active: false,
        expiry: now.subtract(const Duration(days: 2)),
        asked: now.subtract(const Duration(days: 7)),
      ),
    );
    expect(service.current.source, ProSource.store, reason: '무료로 확정된다');
    await prefs.setStringList(
      PrefsDiaryStore.collectionKey,
      sampleCatalog.take(8).map((e) => e.id).toList(),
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
    expect(c.read(isProProvider), isFalse);
    expect(c.read(collectionProvider), hasLength(5));
    expect(CollectionController.releasedOf(prefs), hasLength(3));

    // 새 응답이 오면 돌아온다.
    service.current = proFromCustomer(
      info(active: true, expiry: now.add(const Duration(days: 28)), asked: now),
    );
    await c.read(billingProvider.notifier).refresh();
    await pumpEventQueue();
    expect(c.read(isProProvider), isTrue);
    expect(c.read(collectionProvider), hasLength(8));
    expect(CollectionController.releasedOf(prefs), isEmpty);
  });
}
```
