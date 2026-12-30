# 코드 리뷰 보고서 — 범위 5 (`5-other-screens-i18n`)

- 기준 커밋: `main` `daa70b8`
- 검토 범위: 기록 탭(`lib/features/history/`), 설정(`lib/features/settings/`), 스티커북(`lib/features/stickers/`), 아바타 꾸미기(`lib/features/avatar/`), 이달의 향기 캐릭터(`lib/features/character/`), 로그인(`lib/features/auth/`), PRO 결제 시트(`lib/widgets/paywall_sheet.dart`), 9:16 공유 시트(`lib/widgets/scent_share_sheet.dart`), 이 화면들이 쓰는 공용 위젯, 그리고 앱 전체 3개 언어 문구(`lib/core/i18n*.dart`, `lib/data/*_text.dart`, `note_descriptions.dart`, `day_phrase.dart`, `avatar_looks.dart`, 전체 `tr(...)`).
- 요약: **P0 0건 · P1 4건 · P2 9건** (총 13건). 재현 테스트는 자기 워크트리의 `test/_review_tmp/review_scope5_repro_test.dart`에 작성해 10건 모두 현재 코드에서 실패로 재현을 확인했습니다.

---

## 문제 목록

### 1. 사용 숫자·오류 보고 첫 동의 창: 오류 보고 저장 실패(미초기화 포함) 시 창이 영구 잠기고 사용 숫자 동의가 몰래 켜짐

- **번호**: 1
- **등급**: P1
- **근거**: 재현함
- **파일:줄**:
  - `lib/core/usage/usage.dart:131-157`
  - `lib/features/settings/usage_consent_sheet.dart:61-76`
  - `lib/core/crash_reporting.dart:62-64`
- **어떤 조작에서 무슨 일이 생기는지**:
  1. 앱을 켤 때 `CrashReporting.instance.initialize()`는 `unawaited`로 비동기 실행되고(`lib/main.dart:29`), 초기화가 아직 끝나지 않았거나 Firebase 설정·SDK 초기화에 실패하면 `CrashReporting._sdk == null`(`available == false`)이 되어 `CrashReporting.setEnabled(true)`가 즉시 `false`를 돌려줍니다(`crash_reporting.dart:62-64`).
  2. 이 상태에서 사용자가 첫 기록 뒤 열린 `UsageConsentSheet`에서 `[보낼게요]`(`consent_accept_button`) 또는 `[따로 고르기 → 오류 보고 켬 → 선택 저장]`을 누르면:
     - `UsageConsentController.answer()`가 먼저 `await setEnabled(usage)`를 실행해 `state.consent`를 `UsageConsent.enabled`로 바꾸고 디스크에 `"consent":"enabled"`를 저장하며 전송(`_drain()`)까지 시작합니다.
     - 그다음 `await _crash.setEnabled(true)`가 `false`를 반환해 `answer()`가 `false`를 돌려줍니다.
     - `UsageConsentSheet._submit()`은 시트를 닫지 않고 `"설정을 저장하지 못했어요"` 오류 토스트를 띄운 뒤 `_saving = false`로 풀어 줍니다.
     - 그런데 이미 `state.consent`가 `UsageConsent.unknown`에서 `UsageConsent.enabled`로 바뀐 뒤이므로, 이후 사용자가 `[보내지 않을게요]`, `[보낼게요]`, `[선택 저장]` 중 **어떤 버튼을 눌러도** `usage.dart:132`의 `if (... || state.consent != UsageConsent.unknown) return false;`에 걸려 영원히 `"설정을 저장하지 못했어요"`만 뜨며 시트를 닫을 수 없습니다(뒤로 가기나 바깥 터치로만 탈출).
     - 더욱이 사용자가 오류를 보고 마음을 바꿔 `[보내지 않을게요]`를 눌렀더라도 이미 저장된 `UsageConsent.enabled`는 해제되지 않고 그대로 켜져 남습니다.
  3. 같은 이유로 `setEnabled()`(`usage.dart:151-153`)도 `_persist(next)`가 실패하기 전에 `state`를 먼저 바꿔 버리고 실패 시 되돌리지 않아, 저장 일시 실패 뒤 재시도 역시 영구 차단됩니다.
- **근거 코드**:
  ```dart
  // lib/core/usage/usage.dart:131-137
  Future<bool> answer({required bool usage, required bool crash}) async {
    if (!state.available || state.consent != UsageConsent.unknown) return false;
    final saved = await setEnabled(usage);
    if (!ref.mounted || ref.read(under14Provider)) return false;
    if (crash && !_crash.enabled) return await _crash.setEnabled(true) && saved;
    return saved;
  }

  // lib/core/usage/usage.dart:150-156
  final next = enabled ? UsageConsent.enabled : UsageConsent.disabled;
  state = UsageState(next, available: !ref.read(under14Provider));
  final generation = _generation;
  final saved = await _persist(next);
  if (!ref.mounted || generation != _generation || !saved) return false;
  ```
  ```dart
  // lib/core/crash_reporting.dart:62-64
  Future<bool> setEnabled(bool value) async {
    final sdk = _sdk;
    if (sdk == null || _changing || (value && _under14)) return false;
  ```
- **가장 작은 수정안**:
  1. `UsageConsentController.setEnabled()`에서 `_persist(next)` 성공 뒤에만 `state`를 확정하거나, 실패 시 `previous` 상태로 롤백합니다.
  2. `UsageConsentController.answer()`에서:
     - `crash`를 켜야 할 때 `_crash.available`이 `false`이면 오류 보고 실패로 동의 창 전체를 실패 처리하지 않거나(사용 숫자 동의는 정상 저장·종료하고, 오류 보고는 설정에서 나중에 켤 수 있게 둠),
     - 반대로 오류 보고 실패를 창에서 알릴 정책이라면 `_crash.setEnabled(true)`를 `setEnabled(usage)`보다 **먼저** 시도해 실패 시 `state.consent`가 `unknown`으로 남게 합니다.
  3. `UsageConsentSheet`의 `따로 고르기`에서 `!crash.available`이면 `CrashReportingSetting`처럼 오류 보고 스위치를 비활성 처리합니다.
- **부작용**:
  - `_crash.setEnabled(true)`를 먼저 실행하는 방식을 택하면, 오류 보고만 켜진 뒤 `setEnabled(usage)` 저장이 실패했을 때 시트가 남아 있을 수 있습니다. 이때 `UsageConsentSheet`가 `_crashAlreadyOn = ref.read(usageCrashProvider).enabled`를 갱신해 주지 않으면 재시도 시 화면 표시가 어긋날 수 있으므로 함께 갱신해야 합니다.
  - 반대로 `!_crash.available`일 때 사용 숫자 동의만 저장하고 시트를 닫는 방식은 사용자가 "둘 다 보낼게요"를 눌렀는데 오류 보고는 꺼져 있게 되므로, 토스트로 오류 보고는 지금 켤 수 없었음을 한 줄 덧붙이는 편이 정직합니다.
- **재현 테스트 코드** (`test/_review_tmp/review_scope5_repro_test.dart`, 현재 코드에서 실패):
  ```dart
  testWidgets('P1-1: UsageConsentSheet should not deadlock or leave usage enabled when Crashlytics is unavailable', (
    tester,
  ) async {
    final crash = CrashReporting(); // _sdk == null -> available == false
    final container = await bootScreen(
      tester,
      opener((ctx) => showUsageConsentSheet(ctx)),
      overrides: [
        usageSessionProvider.overrideWithValue(
          UsageSession(
            platform: UsagePlatform.android,
            major: 1,
            saved: null,
            now: () => DateTime(2027, 1, 1, 12),
            elapsed: () => Duration.zero,
            save: (_) async {},
            send: (_, _) async {},
          ),
        ),
        usageCrashProvider.overrideWithValue(crash),
      ],
    );

    await tester.tap(find.text('open'));
    await settle(tester, 4);

    final acceptBtn = find.byKey(const Key('consent_accept_button'));
    await tester.ensureVisible(acceptBtn);
    await tester.tap(acceptBtn);
    await settle(tester, 4);

    if (find.byType(UsageConsentSheet).evaluate().isNotEmpty) {
      final declineBtn = find.byKey(const Key('consent_decline_button'));
      await tester.ensureVisible(declineBtn);
      await tester.tap(declineBtn);
      await settle(tester, 4);
      expect(find.byType(UsageConsentSheet), findsNothing);
      expect(container.read(usageProvider).consent, UsageConsent.disabled);
    }

    await closeScreen(tester);
  });
  ```
  - 실측 결과: `consent_accept_button` 탭 후 시트가 닫히지 않고 `"설정을 저장하지 못했어요"`가 뜨며 `usageProvider.consent == UsageConsent.enabled` 및 `"consent":"enabled"` 저장됨. 이어서 `consent_decline_button`을 눌러도 시트가 그대로 남아 테스트 실패(`Found 1 widget with type "UsageConsentSheet"`).

---

### 2. 기록 탭 일기 카드: 소형 폰(360×640)·좁은 분할 화면(259×700)에서 사진/아바타 장면이 0px로 사라지고 하단 최대 127px 넘침

- **번호**: 2
- **등급**: P1
- **근거**: 재현함
- **파일:줄**:
  - `lib/features/history/history_screen.dart:351-355`
  - `lib/features/history/history_screen.dart:640-648`
  - `lib/features/history/diary_entry_card.dart:239-330`
- **어떤 조작에서 무슨 일이 생기는지**:
  - 기록 탭의 `_DiaryPage`가 카드를 스크롤할지 결정하는 조건이 `if (scale <= 1.2 || box.maxHeight >= 170 * scale) return card;`입니다(`history_screen.dart:644`).
  - 소형 Android 폰(`360×640`)이나 폴드 분할 화면(`259×700`)에서 백업 권유 카드(`BackupReminderCard`)가 함께 보이거나 `height < 680`이면 `bookHeight`가 `math.max(360.0, height * 0.64)`(약 360~404dp)로 정해집니다. 여기서 날짜·한 줄·공유/메뉴 머리줄과 하단 페이지 넘김 줄을 빼면 카드에 남는 높이(`box.maxHeight`)가 약 230~260dp입니다.
  - 글자 크기 `1.3x`(기기 큰 글씨 일반 설정)에서 기준값 `170 * 1.3 = 221dp`를 통과해 스크롤 없는 고정 칸에 카드를 그대로 우겨 넣고, `1.0x`(기본 글씨)에서는 아예 `scale <= 1.2`로 높이 검사를 건너뜁니다.
  - 그 결과 `DiaryEntryCard` 안의 `Column`(`diary_entry_card.dart:239`)에서 상단(시간·장소·날씨)과 하단(한 줄 메모 2줄·태그 4개·향수 줄)이 카드 전체 높이를 넘겨, 가운데 `Expanded(child: ruledScene)`(사용자의 사진 또는 아바타 일기 장면)가 **높이 0.0px**로 완전히 보이지 않게 되고 바닥으로 `RenderFlex` 넘침이 발생합니다.
  - 실측값(Windows 맑은 고딕 폰트 로드):
    - 메모 없는 일반 일본어 기록(`259×700`, `1.3x`, `ja`): **하단 17px 넘침**
    - 메모(40자)+태그 4개+레이어링 기록(`259×700`, `1.0x`, `ko`): 장면 높이 **0.0px**, **하단 7.1px 넘침** (`en`: **0.086px 넘침**)
    - 같은 기록(`259×700`, `1.3x`, `ko`): 장면 높이 **0.0px**, **하단 127px 넘침** (`ja`: **하단 87px 넘침**)
    - 같은 기록(`360×640`, `1.3x`, `ko`·`ja`): 장면 높이 **0.0px**, **하단 25px 넘침**
    - 같은 기록(`360×640`, `1.0x`, `ko`): 넘침은 없지만 장면 높이가 **21.9px** 띠로 찌그러짐
- **근거 코드**:
  ```dart
  // lib/features/history/history_screen.dart:351-355
  if (scrollTogether) {
    final bookHeight = math.max(
      360.0,
      veryLow ? math.min(height - 8, 440.0) : height * 0.64,
    );
  ```
  ```dart
  // lib/features/history/history_screen.dart:640-648
  Expanded(
    child: LayoutBuilder(
      builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(1);
        if (scale <= 1.2 || box.maxHeight >= 170 * scale) return card;
        return SingleChildScrollView(
          child: SizedBox(height: math.max(420, 240 * scale), child: card),
        );
      },
    ),
  ),
  ```
- **가장 작은 수정안**:
  - `history_screen.dart:644`에서 `scale <= 1.2` 면제를 없애고, 사진/아바타 장면(최소 ~120dp) + 메모·태그·향수 줄이 안전하게 들어가는 최소 카드 높이(예: `final minCard = (tight ? 360.0 : 320.0) * scale;`)보다 `box.maxHeight`가 작으면 `SingleChildScrollView(child: SizedBox(height: math.max(420, minCard), child: card))`로 감쌉니다.
  - `history_screen.dart:352`의 `bookHeight` 하한도 `360.0`에서 `420.0`(단 `veryLow` 제외)으로 넉넉히 잡아 `360×640@1.0`에서 장면이 22px로 눌리지 않게 합니다.
- **부작용**:
  - `scrollTogether`의 바깥 `SingleChildScrollView` 안에 카드 내부 `SingleChildScrollView`가 중첩되므로, 좁은 화면에서 카드를 세로로 스크롤할 때 끝에서 바깥 스크롤로 자연스럽게 이어지는지(및 `DiaryBook` 가로 스와이프와 제스처 충돌이 없는지) 확인이 필요합니다.
- **재현 테스트 코드** (`test/_review_tmp/review_scope5_repro_test.dart`, 현재 코드에서 실패):
  ```dart
  testWidgets('P1-2: HistoryScreen rich diary card should not overflow or crush scene to 0px at 360x640@1.3', (
    tester,
  ) async {
    final now = DateTime(2026, 12, 15, 14);
    final richLogs = [
      for (var i = 0; i < 6; i++)
        SprayLog(
          id: 'rich-$i',
          perfumeId: warmId,
          layeredPerfumeIds: const [freshId],
          sprayedAt: DateTime(2026, 12, 10 + i, 19, 30),
          occasion: Occasion.beforeDate,
          points: const {BodyPart.wristL: 3},
          tags: const ['설레임', '친구들 모임', '호텔·라운지', '기념일'],
          memo: '비 오는 저녁 카페 창가에서 따뜻하게 번지는 바닐라와 우디 향기가 오래 남았어요',
          weatherKind: 'rain',
          weatherTempC: 8,
          weatherPlace: '서울 강남구',
        ),
    ];

    final errors = <String>[];
    final prev = FlutterError.onError;
    FlutterError.onError = (d) => errors.add(d.exceptionAsString().split('\n').first);
    try {
      await bootScreen(
        tester,
        const Scaffold(body: HistoryScreen()),
        lang: AppLang.ko,
        size: const Size(360, 640),
        text: 1.3,
        overrides: [
          diaryClockProvider.overrideWithValue(() => now),
          logsProvider.overrideWith(() => _StaticLogs(richLogs)),
        ],
      );
      final sceneHeight = tester.getSize(find.byType(DiarySceneView).first).height;
      await closeScreen(tester);
      expect(errors, isEmpty);
      expect(sceneHeight, greaterThan(40));
    } finally {
      FlutterError.onError = prev;
    }
  });
  ```
  - 실측 결과: `Actual: ['A RenderFlex overflowed by 25 pixels on the bottom.']`, `sceneHeight = 0.0`.

---

### 3. 일본어 아바타 의상 3벌에 금지어 `ショーツ`(속옷) 재유입 — `i18n_wording_test.dart` 감시 누락

- **번호**: 3
- **등급**: P1
- **근거**: 재현함
- **파일:줄**:
  - `lib/data/avatar_looks.dart:540` (`w_run_set`)
  - `lib/data/avatar_looks.dart:646` (`w_sweat_shorts`)
  - `lib/data/avatar_looks.dart:856` (`m_tennis`)
  - 참고(감시 누락): `test/i18n_wording_test.dart:45-50`
- **어떤 조작에서 무슨 일이 생기는지**:
  - 일본어에서 `バイカーショーツ`가 아닌 단독 `ショーツ`는 반바지가 아니라 여성 팬티(속옷)를 뜻하므로, `test/i18n_wording_test.dart:47-48`에 `RegExp('(?<!バイカー)ショーツ')` 금지 규칙까지 마련해 두었습니다.
  - 그러나 12-28 구아슈 아바타 개편(`8b9f378..daa70b8`) 때 의상 일본어 이름을 `i18n_outfits_ja.dart` 사전에서 `AvatarLook.planned` 생성자로 옮기면서, 실제 앱에 포함된(`AvatarLook.all` 노출) 의상 3벌에 `ショーツ`가 다시 들어갔습니다.
  - 같은 러닝 의상인데 남성 `m_running`(`:843`)은 `'ランニングTシャツ×ショートパンツ'`인 반면, 여성 `w_run_set`(`:540`)은 `'ランニングTシャツ×ショーツ'`로 표기되어 있습니다.
  - `test/i18n_wording_test.dart`는 `kUiJa`, `kDataJa`, `kOutfitsJa`만 검사하고 `AvatarLook.planned`를 보지 않아 회귀를 놓쳤습니다.
- **근거 코드**:
  ```dart
  // lib/data/avatar_looks.dart:536-541
  AvatarLook._(
    'w_run_set',
    LookCategory.athletic,
    '러닝 티·쇼츠',
    'Running tee, shorts',
    'ランニングTシャツ×ショーツ',
  ),
  // lib/data/avatar_looks.dart:641-647
  AvatarLook._(
    'w_sweat_shorts',
    LookCategory.rest,
    '스웨트·쇼츠 홈웨어',
    'Sweatshirt, sweat shorts',
    'スウェット×ショーツ',
  ),
  // lib/data/avatar_looks.dart:851-857
  AvatarLook._(
    'm_tennis',
    LookCategory.maleAthletic,
    '테니스 폴로·쇼츠',
    'Tennis polo, shorts',
    'テニスポロ×ショーツ',
  ),
  ```
- **가장 작은 수정안**:
  - `avatar_looks.dart` 3곳의 `ショーツ`를 `ショートパンツ`로 변경 (`ランニングTシャツ×ショートパンツ`, `スウェット×ショートパンツ`, `テニスポロ×ショートパンツ`).
  - `test/i18n_wording_test.dart` 검사 대상에 `AvatarLook.planned`의 일본어 이름도 추가합니다.
- **부작용**:
  - `ショートパンツ`로 4글자 늘어나지만 이미 같은 길이의 `m_running` (`ランニングTシャツ×ショートパンツ`)이 쓰이고 있고 `LookName`이 2줄 줄바꿈을 지원하므로 레이아웃 문제 없음.
- **재현 테스트 코드** (`test/_review_tmp/review_scope5_repro_test.dart`, 현재 코드에서 실패):
  ```dart
  test('P1-3: AvatarLook.all Japanese labels must not use banned ショーツ', () {
    L.current = AppLang.ja;
    addTearDown(() => L.current = AppLang.ko);
    final bannedShorts = RegExp('(?<!バイカー)ショーツ');
    final bad = [
      for (final look in AvatarLook.all)
        if (bannedShorts.hasMatch(look.label)) '${look.id}: ${look.label}',
    ];
    expect(bad, isEmpty);
  });
  ```
  - 실측 결과: `Actual: ['w_run_set: ランニングTシャツ×ショーツ', 'w_sweat_shorts: スウェット×ショーツ', 'm_tennis: テニスポロ×ショーツ']`.

---

### 4. 통계 시트 "나의 향조 DNA": 좁은 분할 화면(259dp) + 큰 글씨(2.0x)에서 3개 언어 모두 오른쪽 21px 넘침 및 계열 이름 완전 잘림

- **번호**: 4
- **등급**: P1
- **근거**: 재현함
- **파일:줄**:
  - `lib/features/history/scent_stats_sheet.dart:192-274` (넘침 지점 `Row`: `scent_stats_sheet.dart:247`)
- **어떤 조작에서 무슨 일이 생기는지**:
  - 기록 탭 → `통계` 시트(`showScentStatsSheet`)의 "나의 향조 DNA" 카드가 `Row` 안에 고정 폭 `112dp` 도넛 차트 + `16dp` 간격 + `Expanded` 범례 목록을 가로로 배치합니다.
  - 폴드 좁은 분할 화면(`259×700`)에서는 시트·카드 좌우 여백을 빼면 본문 폭이 약 `199dp`뿐이며, 도넛(`112dp`) + 간격(`16dp`)을 제하면 범례 영역이 약 `55~71dp`밖에 남지 않습니다.
  - `textScale = 2.0`일 때 범례 한 줄(`10dp` 원 + `8dp` 간격 + `Expanded(계열 이름)` + `Text('100%')`)에서 `%` 텍스트만으로 남은 폭을 넘겨 **한국어·영어·일본어 3개 언어 모두 오른쪽으로 21px 넘침**(`1주일` 탭에서도 7.0px 넘침)이 발생하고, 계열 이름(`우디`, `시트러스` 등)은 폭 0px로 아예 보이지 않습니다.
  - `textScale = 1.0`에서도 259dp 폭에서는 범례 계열명이 1~2글자만 보이고 생략됩니다.
- **근거 코드**:
  ```dart
  // lib/features/history/scent_stats_sheet.dart:193-268
  Row(
    children: [
      SizedBox(width: 112, height: 112, child: CustomPaint(...)),
      const SizedBox(width: 16),
      Expanded(
        child: Column(
          children: [
            for (final item in displayReport.familyDna)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row( // <- line 247: 259x700@2.0에서 오른쪽 21px 넘침
                  children: [
                    Container(width: 10, height: 10, ...),
                    const SizedBox(width: 8),
                    Expanded(child: Text(item.label, maxLines: 1, overflow: TextOverflow.ellipsis, ...)),
                    Text('${(item.share * 100).round()}%', ...),
                  ],
                ),
              ),
          ],
        ),
      ),
    ],
  ),
  ```
- **가장 작은 수정안**:
  - `_SectionCard` 내부를 `LayoutBuilder`로 감싸 가용 폭이 `260dp` 미만이거나(`maxWidth < 260`), `textScale >= 1.5 && maxWidth < 300`일 때는 도넛 차트와 범례를 `Column`으로 세로 배치합니다(도넛은 `Center`, 범례는 가로 전체 폭 사용).
- **부작용**:
  - 좁은 화면·2배 글씨에서만 DNA 카드 세로 길이가 약 120dp 늘어나지만 시트 전체가 `ListView` 스크롤이므로 기능·레이아웃 부작용 없음.
- **재현 테스트 코드** (`test/_review_tmp/review_scope5_repro_test.dart`, 현재 코드에서 실패):
  ```dart
  testWidgets('P1-4: ScentStatsSheet DNA legend should not overflow at 259x700@2.0', (tester) async {
    final now = DateTime(2026, 12, 15, 14);
    final logs = everyDay(from: DateTime(2026, 11, 20), count: 20, temp: 12);
    final errors = <String>[];
    final prev = FlutterError.onError;
    FlutterError.onError = (d) => errors.add(d.exceptionAsString().split('\n').first);
    try {
      await bootScreen(
        tester,
        opener((ctx) => showScentStatsSheet(ctx)),
        size: const Size(259, 700),
        text: 2.0,
        pro: const ProState(active: true, source: ProSource.store),
        overrides: [
          diaryClockProvider.overrideWithValue(() => now),
          logsProvider.overrideWith(() => _StaticLogs(logs)),
        ],
      );
      await tester.tap(find.text('open'));
      await settle(tester, 5);
      await closeScreen(tester);
      expect(errors, isEmpty);
    } finally {
      FlutterError.onError = prev;
    }
  });
  ```
  - 실측 결과: `ko`/`en`/`ja` 3개 언어 모두 `A RenderFlex overflowed by 21 pixels on the right.` (`scent_stats_sheet.dart:247`).

---

### 5. 아바타 꾸미기: 추천 룩 화면에서 왼쪽 레일의 활성 카테고리(`데일리` 등)를 눌러도 카테고리 목록으로 안 넘어감

- **번호**: 5
- **등급**: P2
- **근거**: 재현함
- **파일:줄**: `lib/features/avatar/avatar_editor_screen.dart:139-151`
- **어떤 조작에서 무슨 일이 생기는지**:
  - 처음 아바타를 만들 때(`avatarProvider == null`) `_showStarters = true`이고 기본 의상(`w_cardigan_jeans`, `LookCategory.daily`)을 입고 있어 왼쪽 레일의 `데일리`가 선택된 상태입니다.
  - 이때 사용자가 `데일리` 옷 전체를 보려고 왼쪽 레일의 `데일리`를 누르거나, 추천 룩에서 `출근룩` 트렌치코트를 고른 뒤 왼쪽 레일의 `출근룩`을 누르면 `_selectCategory`의 `if (_category == cat)` 분기가 `_showStarters = false`로 바꾸지 않고 바로 반환해 아무 반응이 없습니다.
  - 사용자는 다른 카테고리를 눌렀다가 돌아오거나 작은 글씨 `카테고리별 보기`를 찾아 눌러야 합니다.
- **근거 코드**:
  ```dart
  // lib/features/avatar/avatar_editor_screen.dart:139-151
  void _selectCategory(LookCategory cat) {
    HapticFeedback.selectionClick();
    if (_category == cat) {
      if (_wcTab != _WcTab.outfits) setState(() => _wcTab = _WcTab.outfits);
      return;
    }
    setState(() {
      _wcTab = _WcTab.outfits;
      _showStarters = false;
    });
  ```
- **가장 작은 수정안**:
  - `if (_category == cat)` 안을 `if (_wcTab != _WcTab.outfits || _showStarters) setState(() { _wcTab = _WcTab.outfits; _showStarters = false; });`로 수정합니다.
- **부작용**: 없음(이미 해당 카테고리 옷을 입고 있으므로 착용 의상은 유지한 채 카테고리 목록만 자연스럽게 열림).
- **재현 테스트 코드**: `test/_review_tmp/review_scope5_repro_test.dart`의 `P2-5` (`데일리` 탭 후에도 `추천 룩`이 그대로 남아 실패).

---

### 6. 통계 시트 상단 KPI 숫자(`_StatKpiTile`): `RichText` 직접 사용으로 기기 큰 글씨 설정 무시

- **번호**: 6
- **등급**: P2
- **근거**: 재현함
- **파일:줄**: `lib/features/history/scent_stats_sheet.dart:977-995`
- **어떤 조작에서 무슨 일이 생기는지**:
  - 통계 시트 상단의 3칸 요약 카드(`총 기록`, `사용 향수`, `활동 일수`)가 숫자와 단위를 `RichText(...)`로 직접 그립니다.
  - Flutter의 `RichText`는 `textScaler` 기본값이 `TextScaler.noScaling`이라, 기기 글자 크기를 1.3배·2.0배로 키워도 KPI 숫자는 1.0배로 고정됩니다(위의 라벨은 2배로 커져 라벨이 숫자보다 커지는 역전 발생).
  - 실측값(`textScale = 2.0`): `RichText.textScaler.scale(16) == 16.0` (기댓값 `32.0`).
- **근거 코드**:
  ```dart
  // lib/features/history/scent_stats_sheet.dart:977-995
  RichText(
    text: TextSpan(
      style: theme.textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w900,
        color: theme.colorScheme.primary,
      ),
      children: [
        TextSpan(text: value),
        if (unit.isNotEmpty) TextSpan(text: unit, ...),
      ],
    ),
  ),
  ```
- **가장 작은 수정안**:
  - `RichText`에 `textScaler: MediaQuery.textScalerOf(context)`를 전달하고, 좁은 화면(259dp) 3열에서 숫자가 넘치지 않도록 `FittedBox(fit: BoxFit.scaleDown, child: RichText(...))`로 감쌉니다.
- **부작용**: `FittedBox(fit: BoxFit.scaleDown)`으로 감싸면 `textScale = 2.0` + 259dp 3열 폭에서도 넘침 없이 가용 폭 안에서 최대한 크게 표시됩니다.
- **재현 테스트 코드**: `test/_review_tmp/review_scope5_repro_test.dart`의 `P2-6` (`Expected: <32.0>, Actual: <16.0>`).

---

### 7. 향기 캐릭터 공유 시트: 가라앉은 기분이 4위 이하라 포스터에 나올 수 없는데도 스위치가 노출되고 켜도 변화 없음

- **번호**: 7
- **등급**: P2
- **근거**: 재현함
- **파일:줄**:
  - `lib/widgets/scent_share_sheet.dart:1271` (`_CharacterPoster9x16`)
  - `lib/widgets/scent_share_sheet.dart:1384-1385` (`_ShareSwitches`)
- **어떤 조작에서 무슨 일이 생기는지**:
  - 포스터(`_CharacterPoster9x16`)는 기분 칩을 `result.moods.where((m) => lowMood || !kLowMoods.contains(m)).take(3)`로 상위 3개만 표시합니다.
  - 그러나 `_ShareSwitches`는 바로 다음 줄의 `places`에는 `.take(2)`를 걸었으면서 `low`에는 `.take(3)`을 빠뜨려 `result?.moods.where(kLowMoods.contains)` 전체를 봅니다(`CharacterResult.moods`는 전체 순위 목록).
  - 예컨대 기분 순위가 `['차분함', '행복함', '설레임', '우울함']`이면 `"가라앉은 기분 넣기 (우울함)"` 스위치가 보이고, 사용자가 스위치를 켜고 꺼도 포스터에는 `#차분함 #행복함 #설레임`만 표시되어 아무 변화가 없습니다. 1위가 `우울함`, 4위가 `피곤함`일 때도 스위치 부제에 포스터에 절대 나오지 않는 `피곤함`이 함께 적힙니다.
- **근거 코드**:
  ```dart
  // lib/widgets/scent_share_sheet.dart:1271
  final moods = result.moods.where((m) => lowMood || !kLowMoods.contains(m)).take(3);

  // lib/widgets/scent_share_sheet.dart:1384-1385
  final low = [...?result?.moods.where(kLowMoods.contains).map(trData)];
  final places = [...?result?.places.take(2).map(characterPlaceLabel)];
  ```
- **가장 작은 수정안**:
  - `scent_share_sheet.dart:1384`를 `final low = [...?result?.moods.take(3).where(kLowMoods.contains).map(trData)];`로 수정합니다.
- **부작용**: 없음(`lowMood == true`일 때 포스터가 표시하는 기분은 정확히 `result.moods.take(3)`이므로 4위 이하의 가라앉은 기분은 어떤 상태에서도 포스터에 표시되지 않음).
- **재현 테스트 코드**: `test/_review_tmp/review_scope5_repro_test.dart`의 `P2-7` (4위 `우울함`일 때 `character_share_low_mood`가 표시되고 토글해도 포스터에 `#우울함`이 나타나지 않음을 확인).

---

### 8. 일본어 `展示会`(박람회/무역전시) 오용 — 장소 태그(`展覧会`)와 불일치

- **번호**: 8
- **등급**: P2
- **근거**: 재현함
- **파일:줄**:
  - `lib/data/scent_character_text.dart:488`
  - `lib/data/sticker_text.dart:320`
  - 참고: `lib/core/i18n_data_ja.dart:31` (`'전시회': '展覧会'`), `test/i18n_wording_test.dart:44`
- **어떤 조작에서 무슨 일이 생기는지**:
  - 앱에서 사용자가 고르는 장소 태그(`DiaryPlace.gallery`)는 일본어 `'展覧会'`(미술·문화 전시회)이고, `test/i18n_wording_test.dart:44`도 무역 박람회를 뜻하는 `'展示会'`를 금지어로 막아 두었습니다.
  - 그러나 향기 캐릭터와 스티커 문구 파일이 테스트 검사 대상에서 빠져 있어, 같은 장소를 가리키는데도 향기 캐릭터 소개(`'展示会によく行く'`)와 스티커 조건(`'展示会や劇場で3日記録'`)에 `'展示会'`가 노출됩니다.
- **근거 코드**:
  ```dart
  // lib/data/scent_character_text.dart:488
  DiaryPlace.gallery: ('전시회에 자주 간', 'love a good exhibition', '展示会によく行く'),
  // lib/data/sticker_text.dart:320
  how: ('전시회나 공연장에서 3일 기록', 'Log at an exhibition or a show on 3 days', '展示会や劇場で3日記録'),
  ```
- **가장 작은 수정안**: 두 곳의 `'展示会'`를 `'展覧会'`로 바꾸고 `test/i18n_wording_test.dart`에 `scent_character_text.dart`·`sticker_text.dart` 일본어 문자열도 포함합니다.
- **부작용**: 없음.
- **재현 테스트 코드**: `test/_review_tmp/review_scope5_repro_test.dart`의 `P2-8`.

---

### 9. 아바타 꾸미기 `_OriginalColorButton` 터치 영역 부족(39.4×16.0dp) 및 버튼 시맨틱 누락

- **번호**: 9
- **등급**: P2
- **근거**: 재현함
- **파일:줄**:
  - `lib/features/avatar/avatar_editor_screen.dart:691-702`
  - `lib/features/avatar/avatar_editor_screen.dart:1609-1627`
- **어떤 조작에서 무슨 일이 생기는지**:
  - 아바타 꾸미기 `얼굴·피부` 탭 아래쪽 `헤어 염색 컬러` / `히잡 컬러` 줄 오른쪽의 `원본 색` 단추가 패딩 없는 맨 `GestureDetector(child: Text(...))`로 구현되어 있습니다.
  - 실측값(`390×844`, `1.0x`, `ko`): 크기 **`Size(39.4, 16.0)`** (최소 터치 영역 44~48dp에 크게 미달), `SemanticsData.flagsCollection.isButton == false` (화면 낭독기가 버튼으로 읽지 않음).
  - 또한 `Row` 안의 왼쪽 `_SectionLabel`에 `Flexible`이 없어(`avatar_editor_screen.dart:692`), 번역 문구가 길어지거나 큰 글씨에서 두 텍스트가 붙을 여지가 있습니다.
- **근거 코드**:
  ```dart
  // lib/features/avatar/avatar_editor_screen.dart:1615-1626
  return GestureDetector(
    onTap: onTap,
    child: Text(
      tr('원본 색', 'Original'),
      style: theme.textTheme.labelSmall?.copyWith(
        color: theme.colorScheme.primary,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
  ```
- **가장 작은 수정안**:
  - `_OriginalColorButton`을 `TextButton`(예: `minimumSize: Size(48, 44)`, `padding: EdgeInsets.symmetric(horizontal: 8)`, `tapTargetSize: MaterialTapTargetSize.shrinkWrap`) 또는 `Semantics(button: true)` + `InkWell` + 충분한 패딩으로 바꾸고, 692줄 `_SectionLabel`을 `Expanded`로 감쌉니다.
- **부작용**: 줄 높이가 약간 커지지만 스크롤 가능한 `_hairColorTab` 내부라 넘침 없음.
- **재현 테스트 코드**: `test/_review_tmp/review_scope5_repro_test.dart`의 `P2-9` (`isButton = false`, `Size(39.4, 16.0)`).

---

### 10. 설정 하단 "모든 노트 일러스트 자체 제작" 고지와 오픈소스 라이선스 "Fluent Emoji · 노트 그림" 모순

- **번호**: 10
- **등급**: P2
- **근거**: 코드로 확인
- **파일:줄**:
  - `lib/main.dart:35-38`
  - `lib/features/settings/settings_sheet.dart:683-687`
  - `pubspec.yaml:85`
- **어떤 조작에서 무슨 일이 생기는지**:
  - 설정 화면 맨 아래에는 3개 언어 모두 `"모든 향수병·노트·아바타 일러스트는 자체 제작 스튜디오 에셋을 사용합니다."`라고 적혀 있습니다.
  - 실제 `assets/notes/` 폴더를 확인해 보니 104장 전부가 `nb_*.webp`(자체 제작 보태니컬 수채화)이며 `nb_`가 아닌 파일은 0장입니다.
  - 그런데 `lib/main.dart:35-38`이 여전히 `'Fluent Emoji (Microsoft) · 노트 그림'`(`assets/licenses/fluentui_emoji_LICENSE.txt`)을 오픈소스 라이선스 화면에 등록하고 있어, 설정 화면의 "모든 노트 일러스트 자체 제작" 안내와 정면으로 모순됩니다.
- **근거 코드**:
  ```dart
  // lib/main.dart:35-38
  (
    tr('Fluent Emoji (Microsoft) · 노트 그림', 'Fluent Emoji (Microsoft) · note pictures'),
    'fluentui_emoji_LICENSE.txt',
  ),
  ```
  ```dart
  // lib/features/settings/settings_sheet.dart:683-686
  'AROMEMO · 모든 향수병·노트·아바타 일러스트는 자체 제작 스튜디오 에셋을 사용합니다.',
  'AROMEMO · All bottle, note, and avatar illustrations are original in-house studio assets.',
  'AROMEMO · 香水ボトル・ノート・アバターのイラストはすべて自社制作のアセットを使用しています。',
  ```
- **가장 작은 수정안**: 번들 전체(`assets/`)에 Microsoft Fluent Emoji 에셋이 더 이상 남아 있지 않음을 최종 확인한 뒤, `lib/main.dart:35-38` 등록, `lib/core/i18n_ja.dart:292`, `pubspec.yaml:85` 주석, `assets/licenses/fluentui_emoji_LICENSE.txt`를 정리합니다.
- **부작용**: 혹시 다른 경로(예: 스토어·홍보물이 아니라 앱 번들 내부)에 Fluent Emoji 에셋이 한 장이라도 남아 있다면 MIT 고지를 지우면 안 되므로 삭제 전 전체 에셋 확인이 필요합니다.

---

### 11. 설정 화면 일본어 섹션 제목 `着せ替え`(옷 갈아입히기) 오역 및 `DiscardGuard` 닫기 버튼 `계속 쓰기` / `続けて書く` 문맥 불일치

- **번호**: 11
- **등급**: P2
- **근거**: 코드로 확인
- **파일:줄**:
  - `lib/features/settings/settings_sheet.dart:536`
  - `lib/widgets/discard_guard.dart:56` (사용처: `lib/features/avatar/avatar_editor_screen.dart:396-402`)
- **어떤 조작에서 무슨 일이 생기는지**:
  1. **설정 화면 일본어(`settings_sheet.dart:536`)**: 아바타·앱 컬러·**언어(`언어 · Language · 言語`)** 설정이 함께 들어 있는 그룹 제목을 `tr('꾸미기', 'Personalize', '着せ替え')`로 적어, 일본어에서 "언어 설정"이 "옷 갈아입히기(着せ替え)" 항목 아래에 놓입니다. 이미 `lib/core/i18n_ja.dart:25`에는 `'꾸미기': 'カスタマイズ'`가 정의되어 있는데 인라인 3번째 인자가 이를 덮어썼습니다.
  2. **편집 닫기 확인창(`discard_guard.dart:56`)**: 아바타 꾸미기 화면(`avatar_editor_screen.dart:396-402`)에서 저장하지 않고 뒤로 갈 때 뜨는 창 제목은 `"꾸미던 아바타를 버릴까요?"` / `"変更を破棄しますか？"`인데, 머물기 버튼이 `tr('계속 쓰기', 'Keep editing', '続けて書く')`로 고정돼 있습니다. 영어는 `'Keep editing'`으로 자연스럽지만 일본어 `'続けて書く'`("계속 글을 쓰다")와 한국어 `'계속 쓰기'`는 아바타 의상·헤어 편집 문맥과 맞지 않습니다.
- **근거 코드**:
  ```dart
  // lib/features/settings/settings_sheet.dart:535-536
  SettingsGroup(
    title: tr('꾸미기', 'Personalize', '着せ替え'),
  ```
  ```dart
  // lib/widgets/discard_guard.dart:53-57
  FilledButton(
    onPressed: () => Navigator.of(ctx).pop(false),
    child: Text(tr('계속 쓰기', 'Keep editing', '続けて書く')),
  ),
  ```
- **가장 작은 수정안**:
  - `settings_sheet.dart:536`: `'着せ替え'`를 `'カスタマイズ'`로 변경(또는 2인자 `tr('꾸미기', 'Personalize')`로 `kUiJa['꾸미기']` 사용).
  - `discard_guard.dart:56`: 공용 버튼 문구를 `tr('계속 편집', 'Keep editing', '編集を続ける')`로 바꾸거나 `DiscardGuard`에 선택적 `keepLabel` 매개변수를 추가해 기록 화면은 `'계속 쓰기'`, 아바타 화면은 `'계속 꾸미기'`/`'編集を続ける'`로 구분.
- **부작용**: `confirmDiscard` 문구를 바꾸면 이를 문자열로 찾는 기존 위젯 테스트가 있는지 확인 후 맞춰 주어야 합니다.

---

### 12. 영문 아바타 의상 `'Crop sweat'` 오기 및 `DayPhrase` 영문 형용사 중복(`"A calm day, calm like ..."`)

- **번호**: 12
- **등급**: P2
- **근거**: 재현함
- **파일:줄**:
  - `lib/data/avatar_looks.dart:77`
  - `lib/data/day_phrase.dart:55, 67, 156-166`
- **어떤 조작에서 무슨 일이 생기는지**:
  1. **아바타 의상 영문(`avatar_looks.dart:77`)**: `w_denim_maxi`의 영문 이름이 `'Crop sweat, denim maxi'`입니다. 영어에서 복수형 `sweats`는 트레이닝복을 뜻하지만 단수형 `sweat`은 "땀"으로 읽히며, 같은 파일의 다른 의상들은 `'Big sweatshirt, leggings'`(`:555`), `'Sweatshirt, sweat shorts'`(`:644`)로 `sweatshirt`를 쓰고 있습니다.
  2. **오늘의 한 줄 영문(`day_phrase.dart:55, 67, 156-166`)**: 한국어는 172~174줄에서 `'차분하게 차분한'` 같은 겹침을 제거하지만, 영문 분기(`156-164`)에는 중복 제거가 없습니다. 그래서 `NoteKind.woody`(`['calm', 'steady']`) 노트가 있는 향수를 뿌리고 `'차분함'`(`'A calm day, {adj} like {n}'`) 태그를 단 날 중 `(seed ~/ 2) % 2 == 0`인 날짜에는 `"A calm day, calm like sandalwood"`처럼 같은 단어(`calm`)가 바로 반복됩니다.
- **근거 코드**:
  ```dart
  // lib/data/avatar_looks.dart:74-79
  AvatarLook._(
    'w_denim_maxi',
    LookCategory.daily,
    '크롭 스웨트·데님 맥시',
    'Crop sweat, denim maxi',
    'クロップスウェット×デニムマキシ',
  ),
  ```
  ```dart
  // lib/data/day_phrase.dart:55, 67, 156-163
  NoteKind.woody: ['calm', 'steady'],
  ...
  '차분함': 'A calm day, {adj} like {n}',
  ...
  final text = (templates[mood] ?? plain)
      .replaceAll('{n}', trData(note))
      .replaceAll('{adj}', words[kind]![(seed ~/ 2) % 2]);
  ```
- **가장 작은 수정안**:
  - `avatar_looks.dart:77`: `'Crop sweat, denim maxi'` → `'Crop sweatshirt, denim maxi'`.
  - `day_phrase.dart:156-164`: 선택한 `adj`가 `template.toLowerCase()`에 이미 포함돼 있으면(예: `calm`) 같은 계열의 다른 후보(`words[kind]![1 - idx]`, 예: `steady`)를 고르도록 한 줄 분기 추가.
- **부작용**: 없음(`steady`는 어떤 영문 기분 템플릿과도 겹치지 않음).
- **재현 테스트 코드**: `test/_review_tmp/review_scope5_repro_test.dart`의 `P2-12` (`Actual: 'A calm day, calm like sandalwood'`).

---

### 13. `PerfumeImage` 스크린리더 라벨이 한국어 내 병 사진에 영문명(`perfume.name`)을 쓰고, 직접 등록 향수의 빈 영문명 fallback(`nameLocal`/`brandLocal`)을 누락

- **번호**: 13
- **등급**: P2
- **근거**: 코드로 확인
- **파일:줄**:
  - `lib/widgets/perfume_image.dart:1789-1793`
  - `lib/widgets/perfume_image.dart:1811-1815`
  - `lib/widgets/perfume_image.dart:1855-1859`
  - 참고: `lib/data/models.dart:409-413` (`nameLocal`, `brandLocal`)
- **어떤 조작에서 무슨 일이 생기는지**:
  - 사용자가 자기 병 사진을 등록한 향수(`perfume_image.dart:1789`)의 스크린리더 라벨이 한국어에서도 `perfume.nameKo`가 아니라 영문 `perfume.name`을 써서 `'Santal 33 내 병 사진'`처럼 영어가 섞여 읽힙니다(아래 1812·1856줄의 샘플·스튜디오 병은 한국어에 `brandKo`/`nameKo`를 사용).
  - 또한 `lib/data/models.dart:409-413` 주석대로 한국어 사용자가 직접 등록한 커스텀 향수는 `perfume.name`·`perfume.brand`가 비어 있을 수 있는데, 1789·1811·1855줄이 `nameLocal`/`brandLocal` 대신 원본 `name`/`brand`를 직접 써서 커스텀 향수일 때 한국어 `' 내 병 사진'` 또는 영어/일본어 `'Photo of my  bottle'`처럼 이름이 비어 읽힙니다.
- **근거 코드**:
  ```dart
  // lib/widgets/perfume_image.dart:1789-1793
  semanticLabel: tr(
    '${perfume.name} 내 병 사진',
    'Photo of my ${perfume.name} bottle',
    '${perfume.name} のマイボトル写真',
  ),
  // lib/widgets/perfume_image.dart:1811-1815
  semanticLabel: tr(
    '${perfume.brandKo} ${perfume.nameKo} 샘플',
    '${perfume.brand} ${perfume.name} sample',
    '${perfume.brand} ${perfume.name} のサンプル',
  ),
  ```
- **가장 작은 수정안**:
  - 1789~1793줄: `${perfume.nameLocal}` 사용.
  - 1811~1815줄·1855~1859줄: `final full = [perfume.brandLocal, perfume.nameLocal].where((s) => s.isNotEmpty).join(' ');`를 사용해 3개 언어 모두 빈 브랜드/영문명 없이 자연스럽게 읽히도록 통일.
- **부작용**: 없음.

---

## 실행한 검증과 결과 수

1. **정적 전수 스크립트 검사 (`dart run`, 앱 소스 무수정)**:
   - `lib/` 전체 `tr(...)` 호출 1,256건 추출 및 수동 전수 검토: 2인자 리터럴 중 `kUiJa` 누락 **0건**, 영어·일본어 한글 혼입 **0건**, 한국어·영어 가나 혼입 **0건**, `MBTI`·`무료 체험`·`79,000`·`광고 없음`(PRO 비게이트)·카탈로그 종수 하드코딩 화면 노출 **0건**.
   - `AvatarLook.planned` 140벌 3개 언어 전수 검사: 일본어 금지어 `ショーツ` **3건**(이슈 #3), 영문 `'Crop sweat'` **1건**(이슈 #12).
   - `scent_character_text.dart`, `sticker_text.dart`, `note_descriptions.dart`(83건), `i18n_data_en.dart`·`i18n_data_ja.dart`(1,098줄), `i18n_ja.dart`, `i18n_outfits_en/ja.dart` 전수 검사: `展示会` **2건**(이슈 #8), `i18n_data_*` 중복 키/언어 혼입 **0건**.
   - 범위 5 48개 파일의 `RichText` / `Text.rich` / `hide Text` 점검: `RichText` 직접 사용 **1건**(이슈 #6).
   - `assets/notes/` 확인: 총 104파일 중 비-`nb_*` **0파일**(이슈 #10 근거).
2. **화면 레이아웃·스크롤·오버플로 위젯 테스트 (`flutter test --no-pub`, Windows 맑은 고딕 폰트 로드)**:
   - 화면 배치 (`259×700`, `320×568`, `340×330`, `714×832` × `textScale 1.0/1.3/2.0` × `ko/en/ja`):
     - `HistoryScreen`(기본 + 40자 메모·4태그·레이어링 풍부 기록 + `320×600`, `360×640`, `360×740`, `390×844` 추가 실측): **오버플로 확인(이슈 #2)**.
     - `AvatarEditorScreen`(4개 탭 전부 전환 + 스크롤 + 시맨틱): 오버플로 **0건**, `_OriginalColorButton` 시맨틱/높이 미달 확인(이슈 #9).
     - `StickerBookScreen`, `StickerGroupScreen`(무료/PRO 잠금/숨김), `StickerTitleScreen`: 오버플로 **0건**.
     - `ScentCharacterScreen`(대기/무료/PRO) + `CharacterCollectionScreen`: 오버플로 **0건**.
     - `LoginScreen`(KO/EN/JA + 만 14세 확인 다이얼로그): 오버플로 **0건**.
   - 시트·모달 배치 (위 동일 크기·글자배율·3개 언어 + 끝까지 스크롤):
     - `SettingsSheet`(로그인·PRO + 계정 시트 + 글자 백업 창), `NotificationSettingsGroup` + `_ReminderTimeSheet`(가짜 `NotificationBridge`), `UsageConsentSheet`(한 번에/따로 고르기), `PaywallSheet`(로딩 완료/오프라인 오류/이미 PRO), `MonthCalendar`, `ScentShareSheet`(기록·통계·살까말까·캐릭터 4종), `showStickerSheet`, `showStickerEarnedSheet`, `confirmRestore`(`RestoreNotice`), `MyPhotoFrameScreen`: 오버플로 **0건**.
     - `ScentStatsSheet`(PRO 전체 + 1주일 `WeeklyDayDigest` + 무료 잠금): **오버플로 확인(이슈 #4)**.
3. **최종 실패 재현 테스트 (`C:\Users\youni\dev\flutter\bin\flutter.bat test --no-pub test/_review_tmp/review_scope5_repro_test.dart`)**:
   - 실행 10건 / **실패 10건**(이슈 #1, #2, #3, #4, #5, #6, #7, #8, #9, #12 — 기대하는 정상 동작을 검증해 현재 `daa70b8` 코드에서 10건 모두 의도대로 실패 확인).
4. **더블탭 가설 검증 (문제 아님 확인)**:
   - `AvatarEditorScreen._save()` 30ms 간격 연타: Flutter `PageRoute` pop 중 포인터 차단으로 상위 화면 이중 pop 안 됨 확인.
   - `LoginScreen` 소셜 버튼 연타 / `UsageSetting` 스위치 연타: 모달 배리어가 즉시 잡혀 다이얼로그 이중 중첩 안 됨 확인.
   - `PaywallSheet` 구매/복원 연타: `BillingController._transaction()`(`lib/state/billing_controller.dart:257-263`)이 첫 `await` 전에 동기적으로 `state = state.copyWith(busy: true)`를 세워 중복 요청 차단 확인.

---

## 보았지만 문제없던 곳

- **PRO 가격·환불·무료 한도·광고 규칙(3개 언어)**:
  - `lib/widgets/paywall_sheet.dart`·`lib/data/pro_membership.dart`·`lib/features/settings/settings_sheet.dart`: 월 ₩4,900/$3.99, 연 ₩39,000/$29.99, 평생 ₩119,000/$89.99/¥12,000, 무료 체험 없음, 결제 즉시 시작에 따른 청약철회 제한·법정 예외 환불 문구가 3개 언어 모두 확정 결정과 일치합니다.
  - "광고 없음" 혜택은 `adsEnabledProvider`(`adsOn`)가 켜질 때만 표시되며 기본값 꺼짐에서는 노출되지 않습니다.
  - 본품 5병·샘플 3개, 살까 말까 처음 향수 2개, 통계 1주일, 레이어링 잠금 문구가 3개 언어에서 일치합니다.
- **공유 카드 민감 정보 보호 (`lib/widgets/scent_share_sheet.dart`)**:
  - `VerdictPaperBody` / `_VerdictPoster9x16`: 구매 가격·1회당 금액을 절대 넣지 않습니다.
  - `_LogPoster9x16`: `weatherPlace`는 사용자가 기록에 남긴 지역명만 쓰며 위도·경도는 없고, 타이틀 스위치로 켜고 끌 수 있습니다.
  - `_CharacterPoster9x16`: 가라앉은 기분(`kLowMoods`)과 장소(`places`)는 기본 꺼짐이며 각각 따로 켤 수 있습니다(단 4위 이하 표시 조건만 이슈 #7).
- **알림 동의·법정 표기 (`lib/features/settings/notification_settings_group.dart`, `lib/data/avatar_news.dart`)**:
  - 새 옷 소식 동의 시 날짜·발신자명(Aromemo)·동의 결과 토스트와 한국어 `(광고)`·수신거부 경로 표기가 정보통신망법 제50조 요건과 일치합니다.
  - `NotificationSettingsGroup`은 `_busy` 가드로 연속 토글 경합을 막고 있습니다.
- **로그인 화면 (`lib/features/auth/login_screen.dart`)**:
  - 언어별 버튼 구성(한국어 Google·Apple·네이버·카카오, 일본어 Google·Apple·LINE, 영어 Google·Apple, Apple은 iOS 전용)과 만 14세 확인 흐름(바깥 탭 닫기는 미응답 처리, 미만 선택 시 `under14Provider` 설정)이 규칙과 일치합니다.
- **단수·복수 및 날짜·금액 포맷 (`lib/core/format.dart`, `lib/data/bottle_supply.dart`, `lib/widgets/collection_room.dart`, `lib/data/scent_character.dart`)**:
  - `enCount`, `formatPrice`, `formatDateLong`, `formatTime`, `bottle_supply.dart:377-393`(`N >= 2` 보장), `collection_room.dart:87-88` 모두 경계값 이상 없음.
- **금지 표현 전수 점검**:
  - `"MBTI"`, `"무료 체험"`, 옛 가격(`₩79,000`), 카탈로그 향수 개수 하드코딩(`750종`/`1,000종`), `"유일"`·`"최초"`(단 카탈로그 개별 향수 역사 설명 3건 제외 — `catalog_*.dart` 내 에르메스·겔랑 등 실제 향수사 서술로 앱 홍보 문구 아님)의 앱 화면 노출 없음.
- **스티커북 (`lib/features/stickers/`)**:
  - 무료 73 + PRO 27 = 100장, 타이틀 25개, 평생 구매자 전용 스티커 없음, 연속 기록 끊김 재촉 문구 없음, 3개 언어 누락 없음.

---

## 확인하지 못한 것

- **실기기(Android/iOS) 및 실제 OS 폰트 메트릭**: Windows 환경에서 맑은 고딕(`malgun.ttf`)을 대입해 위젯 테스트를 실행했습니다. 실제 Android(Pretendard/Noto Sans KR/JP)와 iOS(Apple SD Gothic Neo/Hiragino)의 미세한 자폭 차이, 실제 기기에서 `DiaryEntryCard` 중첩 스크롤과 `DiaryBook` 가로 페이지 넘김의 손가락 제스처 감각, 그리고 iOS 기기 전용 `PaywallSheet`의 App Store 구독 안내 문구 실화면은 실기기에서 확인하지 못했습니다.
- **실제 키보드 올라옴(soft keyboard inset) 동작**: `SettingsSheet` 글자 복원 붙여넣기 입력창, `AvatarEditorScreen` 닉네임 변경 다이얼로그, `MyPhotoFrameScreen` 핀치 줌·드래그는 테스트 환경의 가상 키보드 높이 변화를 넣지 않아 실제 기기 IME(한국어·일본어 조합 입력)가 입력창이나 확인 버튼을 가리는지 여부는 실기기 확인이 필요합니다.
- **실제 외부 링크·공유·사진 선택기·Crashlytics/RevenueCat 네이티브 응답**: 지시서에 따라 실서비스·네이티브 플러그인 호출은 하지 않았습니다(`LegalLinks` 브라우저 열기, `share_plus` 시트, 실제 사진 파일 EXIF 회전, 실제 Firebase Crashlytics 초기화 지연 시간 등).
- **이미 12-28·12-22·12-30 문서에서 수정 완료 또는 "하지 않음"으로 판정된 항목**: 중복 보고를 피하기 위해 제외했습니다(단 `ショーツ` 금지어처럼 12-28 이후 코드에서 재유입된 회귀만 보고).
