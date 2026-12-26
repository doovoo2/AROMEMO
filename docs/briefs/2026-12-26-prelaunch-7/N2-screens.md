# N2 — 새 화면과 결제 화면 (Neon, xhigh) — A1·A2·N1을 합친 뒤 시작

먼저 읽기: `00-design.md`, 저장소의 `AGENTS.md`. 시안: `mockup.png`(모양), `mockup-template.html`(정확한 문구와 간격).
값과 규칙은 A1·A2가 만든 Provider만 씁니다. 화면 안에서 한도·날짜·횟수를 다시 계산하지 않습니다.
(Provider 이름과 쓰는 법은 이 문서 맨 아래 "A2가 만든 것", "A1이 만든 것"에 있습니다.)

**두 번에 나눠 합니다.** 1차: 1~6장(시작 화면·첫 기록·다시 묻기·결과·내 병·컬렉션 표시). Opus 검수 뒤 2차: 7~10장(백업 권유·동의 창·로그인 카드·PRO 화면). 1차에서 7~10장을 미리 만들지 않습니다.

## 1. 시작 화면 (`lib/features/start/start_screen.dart`)
- `onboardingDone`이 false일 때 로그인 화면 대신 보임. 오른쪽 위 "로그인"은 지금 로그인 화면을 위에 여는 길. 로그인하면 시작 화면으로 돌아오지 않고 앱으로 들어감.
- 세 칸 그림판: 여러 브랜드를 섞은 인기 향수 24개(`lib/data/starter_perfumes.dart`, 한국어·영어·일본어 순서만 다르게). **같은 브랜드가 첫 아홉 칸에 두 번 나오지 않게.** 원격으로 숨긴 병 그림(`hidden_bottles`)은 기존 규칙을 따름.
- 찾기: 전체 카탈로그에서 기존 순서(`Perfume.rankByQuery`)로 찾고, 고른 것은 찾기를 지워도 남음. 없으면 "직접 등록하기".
- 누르면 본품으로 골라지고, 칸 안에서 본품/샘플을 바꿈. 한 번 더 누르면 풀림. 단추는 48dp 이상으로 눌리게.
- 무료 한도(본품 5·샘플 10)를 넘기면 결제 화면을 띄우지 않고 한 줄 안내만.
- 아래 단추 "N개 담고 시작하기"(0개면 눌리지 않음), 그 아래 "지금은 건너뛰기"와 "백업 불러오기"(앱으로 들어가 설정의 백업 자리를 엶).
- 시작하면 담기 → 앱 → 첫 기록 창이 이어서 열림. 중간에 앱이 꺼져도 담은 향수가 남음.

## 2. 첫 기록 창
- 시작 화면에서 고른 향수가 있을 때 한 번만. 첫 병과 "손목 2번"(왼·오른 손목 1번씩)이 골라져 있음.
- 목 2번 / 옷 1번 / 직접 고르기(지금 쓰는 기록 창이 그 향수로 열림). 고른 병이 많으면 옆으로 넘김.
- 저장은 A1의 저장 함수와 기존 날씨·아바타·상황 기본값을 그대로 씀. 위치 권한을 새로 묻지 않음.
- 그냥 닫아도 다시 띄우지 않음.

## 3. 다시 묻기 카드 (홈, 오늘 카드 바로 아래)
- `pendingWearCheckProvider`가 있을 때만. 두 질문에 모두 답하면 저장되고, 카드가 "고마워요" 없이 조용히 다음 상태(남은 횟수 점, 또는 "결과 보기")로 바뀜.
- 오른쪽 위 닫기. 답 하나만 하고 닫으면 저장하지 않음.
- 답이 3개가 되면 "결과 보기" → 권한 확인 → 결과 화면 또는 결제 화면(`PaywallFeature.verdict`).

## 4. 살까 말까 결과 (A안: 일기장 종이)
- 기록 탭의 종이·고리·손글씨(`diary_book.dart`, `HandwrittenText`)를 다시 씀. 새 종이 모양을 만들지 않음.
- 문장(횟수는 세 언어 모두 자연스럽게. 한국어는 "세 번 중 두 번"처럼 10까지 한글 수사):
  - 또 쓸래요가 절반보다 많음: "세 번 중 두 번,\n또 뿌리고 싶었어요"
  - 안 맞아요가 절반보다 많음: "세 번 중 두 번은\n손이 가지 않았어요"
  - 그 밖: "아직은 마음이\n반반이에요"
  - 향: "4시간 뒤에도 은은하게 남았어요" / 남았다는 답이 하나도 없으면 "다시 물었을 때는 향이 남지 않았어요"
- 아래에 날짜·상황·기온·답 줄(최근 5개, 더 있으면 "이전 기록 더 보기").
- 단추: "본품으로 사고 싶어요" / "샘플로 충분해요" / "안 맞아요" → `BottleDecision` 저장, 다시 바꿀 수 있음. 사라고 권하는 말, 판매처 링크는 넣지 않음.
- "내 기록으로만 정리했어요." 작은 글씨. 공유 아이콘은 기존 공유 카드 방식(`card_share.dart`)과 AROMEMO 로고를 씀.
- 들어가는 길: 홈 카드, 향수 상세의 샘플 칸("결과 보기" 또는 "두 번 더 답하면 나와요").

## 5. 내 병 (향수 상세의 "남은 양 예상" 자리와 합침)
- 컬렉션에 담은 향수에만. 구분(본품/샘플), 용량, 산 날, 산 값, 남은 양, "다 쓰면 또 살까요?"(본품만).
- 산 값과 횟수가 있으면 "한 번 쓸 때 12,300원", 지난달보다 내려갔을 때만 손글씨 줄. 값이 없으면 "산 값을 적으면 한 번 쓸 때 값을 볼 수 있어요" 한 줄.
- 값 넣기: 숫자 키보드, 통화는 앱 언어에 맞춰 먼저 고르고 바꿀 수 있음(₩ $ ¥ € £). 잘못된 값은 저장하지 않음.
- "산 값은 공유 카드에 나오지 않아요." 공유 카드에 실제로 안 나오는지 테스트.
- 지금 있는 새 병 열기·남은 양 기능은 모두 유지.

## 6. 컬렉션 표시
- 향수 탭의 내 컬렉션과 기록 창에서 샘플은 "샘플", 사고 싶다고 한 향은 "사고 싶어요" 작은 표시. 개수 표시는 "본품 3/5 · 샘플 2/10".

## 7. 백업 권유
- 기록 탭 맨 위 카드(시안 문구). "백업 파일 만들기"는 설정의 기존 저장 과정을 그대로 엶. "나중에"는 30일.
- 설정의 "내 일기 지키기" 맨 위에 "마지막 백업 · 12월 26일" 또는 "아직 없어요".

## 8. 동의 창
- `usageConsentAskProvider`가 true이고 다른 창이 없을 때만. 첫 기록 토스트가 보인 뒤 띄움.
- 보내는 것: "첫 기록을 했는지, 30일 뒤에도 쓰는지" / "PRO 화면을 열었는지, 백업했는지" / "앱이 멈췄을 때의 오류 종류". 보내지 않는 것: "일기, 사진, 향수 이름" / "위치, 이름, 이메일". 실제 A2가 보내는 것과 다르면 A2에 맞춤.
- 두 단추("보내지 않을게요"/"보낼게요")는 크기와 색이 같음. "따로 고르기"를 누르면 두 개를 따로 켬. 밖을 눌러 닫으면 거절이 아니라 다음에 앱을 열 때 한 번 더 묻고, 그때도 닫으면 끔으로 둠.
- 개인정보처리방침 링크.

## 9. 로그인 카드
- 홈에서 다시 묻기 카드가 없을 때만. "로그인해 두면 PRO를 다른 휴대폰에서도 이어 써요. 일기는 이 휴대폰에만 저장돼요." 로그인 / 닫기.

## 10. PRO 화면 (`lib/widgets/paywall_sheet.dart`)
- 시안 순서: 제목 → 내 기록으로 만든 작은 종이 두 장(없으면 예시, "예시"라고 적음) → 혜택 4줄 → 가격 카드 → 법정 안내 → 단추.
- "광고 삭제" 혜택은 뺌(광고가 원격으로 켜졌을 때만 다섯 번째 줄로 보임). `PaywallFeature.removeAds`로 들어오는 길도 광고가 켜졌을 때만.
- 연간이 먼저 골라져 있음(지금과 같음). **가격, 할인율, 자동 결제·해지·환불·예외 문구, 구매·복원 동작은 한 글자도 바꾸지 않음.** 법정 안내는 구매 단추를 누르기 전에 보여야 함.
- 들어온 이유에 맞춰 첫 줄이 바뀌는 지금 방식을 유지(결과, 컬렉션, 레이어링, 통계).

## 완료 기준
- 새 화면 모두 `test/smoke_screens_test.dart`의 7개 크기 × 밝음·어두움 × 3개 언어에서 넘침 0건, 글자 200%에서 단추를 누를 수 있음.
- 시작 → 첫 기록까지 누르는 횟수 3번인지 테스트. 화면 읽기 기능(TalkBack·VoiceOver) 이름표.
- 쉬는 화면에서 계속 그리지 않음(`test/idle_frames_test.dart`).
- 화면 그림을 저장소 밖 폴더에 뽑아 경로를 보고.

---

## A2가 만든 것 — 동의 창과 숫자 (합쳐져 있음)
`import '../../core/usage/usage.dart';`, `import '../settings/usage_setting.dart';`(짧은 글·긴 글)

| 쓰는 법 | 뜻 |
| --- | --- |
| `ref.watch(usageConsentAskProvider)` | true이면 동의 창을 한 번 띄움. 답하거나 닫으면 스스로 false가 됨 |
| `await usage.answer(usage: …, crash: …)` | 두 단추·따로 고르기의 답 저장. `final usage = ref.read(usageProvider.notifier);` 돌려주는 값은 저장 성공 여부 |
| `await usage.dismiss()` | 밖 누르기·뒤로 가기. 처음은 보류, 두 번째는 거절로 스스로 처리하므로 화면에서 횟수를 세지 않음 |
| `usageSummary()` / `usageDetails()` | 동의 창의 짧은 글 / "자세히" 안의 긴 글. **글을 새로 쓰지 말고 이것을 씀** |
| `usage.mark(UsageMilestone.sampleRechecked)` | 샘플에 다시 답한 것이 **저장된 뒤** 한 번 |
| `usage.mark(UsageMilestone.verdictOpened)` | 결과 화면이 실제로 보였을 때 |
| `usage.needsSearch`, `usage.searchChanged(empty: …)` | 시작 화면의 찾기에도 연결(`add_perfume_screen.dart`와 같은 방식. 빈 검색어는 null) |

- 8장의 "보내는 것" 문구보다 `usageSummary()`가 우선입니다. 오류 보고는 따로 설명합니다. `lib/features/settings/crash_reporting_setting.dart`의 "보내는 내용" 글(기기·앱 정보, 설치 식별자, 오류 기록)을 함수로 꺼내 그대로 함께 씁니다. "오류 종류만 보낸다"처럼 줄여 쓰면 사실과 달라집니다.
- 오류 보고를 이미 켠 사람에게는 오류 보고 줄을 켜진 채로 보여 주고, 이 창에서 끄지 않습니다.
- 만 14세 미만이라고 답한 기기에서는 `usageConsentAskProvider`가 늘 false입니다.
- 위젯 테스트에서는 꺼져 있으므로, 창을 시험하려면 `usageSessionProvider`를 바꿔 끼웁니다(`test/usage_consent_test.dart` 참고).

---

## A1이 만든 것 — 데이터·한도·저장 (합쳐져 있음)

| 쓰는 법 | 뜻 |
| --- | --- |
| `final c = ref.read(collectionProvider.notifier);` `c.canAdd(id, kind: …)` / `c.addAs(id, kind)` / `c.changeKind(id, kind)` / `c.remove(id)` | 담기·종류 바꾸기. 돌려주는 값이 false면 한도에 막힌 것 |
| `c.addAll({id: kind, …})` | 시작 화면에서 한꺼번에 담기. 한도 때문에 **못 담은 id**를 돌려줌(비어 있으면 모두 담김) |
| `collectionCount(ids, settings, kind)`, `freeLimitFor(kind)` | "본품 3/5 · 샘플 2/10"의 두 숫자. 5와 10을 화면에 직접 적지 않음. PRO는 "/5" 없이 개수만 |
| `ref.watch(bottleSettingsProvider)[id] ?? const BottleSetting()` | 병 설정. `.kind .price .boughtOn .decision .rebuy .ml .openedAt` |
| `await ref.read(bottleSettingsProvider.notifier).set(id, setting)` | 저장 성공 여부(false면 "저장하지 못했어요"를 보임) |
| `setting.copyWith(…, clearPrice: true / clearBoughtOn / clearDecision / clearRebuy)` | 값을 비우는 길 |
| `BottlePrice.isValidAmount(수)` | 산 값 검사. 화면에서 따로 만들지 않음 |
| `ref.watch(pendingWearCheckProvider)` | 지금 물을 기록(없으면 null). 답하거나 닫으면 스스로 바뀜 |
| `await ref.read(logsProvider.notifier).saveWearCheck(log.id, WearCheck(stay: …, again: …, answeredAt: 지금))` | 두 답 저장. true가 돌아온 뒤에만 다음 상태로 바꾸고 `usage.mark(UsageMilestone.sampleRechecked)` |
| `ref.read(wearCheckDismissedProvider.notifier).dismiss(log.id)` | 카드 닫기 |
| `sampleVerdictFor(id, logs)` | `.ready .wears .yes .no .total .stayed` |
| `canOpenVerdict(ref.watch(proProvider), ref.watch(openedVerdictsProvider), id)` | 단추를 눌렀을 때 결과 화면인지 결제 화면인지 가르는 확인 |
| `ref.read(openedVerdictsProvider.notifier).markOpened(id)` | 결과 화면의 **첫 프레임이 보인 뒤** 한 번. 이미 연 향수도 true를 돌려주므로, `usage.mark(UsageMilestone.verdictOpened)`는 부르기 전 목록에 없었고 true가 돌아왔을 때만 |
| `kVerdictWears`(3), `kFreeVerdicts`(2) | "두 번 더 답하면 나와요"의 셈 |
| `wearCostFor(id, logs, setting, ref.read(diaryClockProvider)())` | null이면 문구 없음. `.uses .perUse .lastMonthPerUse .currency`. 지난달 줄은 `lastMonthPerUse != null && perUse < lastMonthPerUse`일 때만 |
| `formatPrice(금액, 통화)` (`lib/core/format.dart`) | 통화 표시. 화면에서 기호를 따로 붙이지 않음 |
| `ref.watch(diaryClockProvider)()` | 지금 시각. 화면에서 `DateTime.now()` 대신 써야 테스트에서 시각을 바꿀 수 있음 |
| `backupReminderProvider`, `lastBackupAtProvider`, `backupReminderDismissedAtProvider.notifier.dismiss()` | (2차) 백업 권유 |
| `loginNudgeProvider`, `loginNudgeClosedProvider.notifier.close()` | (2차) 로그인 카드 |
| `adsEnabledProvider` (`lib/state/ads_controller.dart`) | (2차) PRO 화면의 광고 줄을 보일지 |

- 기록 저장은 `logsProvider.notifier.addAndWait(log)`가 true를 돌려준 뒤에만 "기록했어요"를 보입니다. 첫 기록 창도 `record_sheet.dart`가 쓰는 방식 그대로(숫자 집계의 `afterLogWrite` 연결 포함) 씁니다.
- 고른 두 답 중 하나만 답한 상태는 화면 안에만 둡니다.
- "답이 저장됨" 뒤에는 `pendingWearCheckProvider`가 null이 되므로, 남은 횟수·"결과 보기" 상태는 카드가 방금 답한 향수 id를 들고 있어야 보입니다. 카드를 닫거나 결과를 연 뒤에는 사라집니다.
- 이미 앱을 쓰던 사람(`onboardingDone == true`)에게는 시작 화면이 나오면 안 됩니다.

## 함께 고칠 낡은 문구
- (1차) 새로 생기는 "본품" 표시는 일본어로 **フルボトル**, 샘플은 **サンプル**. 現品은 쓰지 않습니다. 영어는 Full bottle / Sample.
- (2차) `lib/data/pro_membership.dart`의 `PaywallFeature.unlimitedCollection` 제목과 `lib/widgets/paywall_sheet.dart:130`의 "무료 5개 … 최근에 담은 5개만"을 본품 5병·샘플 10개로. 세 언어 모두.
- (2차) `PaywallFeature.verdict`의 일본어 "すべての香水の購入判定を見る"는 딱딱하므로 "すべての香りの「買う？やめる？」が見られます"처럼 말하듯 바꿉니다.
