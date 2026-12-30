# 범위 4 — `4-daily-screens` 코드 리뷰 보고서

- **기준 커밋**: `daa70b8` (`main`)
- **검토 범위**: `lib/features/start/`, `lib/features/home/`, `lib/features/record/`, `lib/features/catalog/`, `lib/features/verdict/`, `lib/features/shell/`, `lib/app.dart` 및 이 화면들이 쓰는 `lib/widgets/`
- **요약**: **P0 0건 · P1 4건 · P2 9건** (총 13건, 전 건 위젯 테스트로 재현함)
- **통합 재현 테스트 위치**: 워크트리 `test/_review_tmp/daily_screens_review_test.dart` (커밋하지 않음, 13건 모두 통과)

---

## 문제 목록

### 1. 과거 시각 기록 시 "날씨 없이 저장돼요"와 "함께 저장돼요"가 나란히 뜸

- **번호**: #1
- **등급**: P1
- **근거**: 재현함
- **파일:줄**: `lib/features/record/record_weather_row.dart:74-101`
- **어떤 조작에서 무슨 일이 생기는지**:
  날씨가 이미 불러와진 상태에서 기록 시트를 열고, 뿌린 시각을 1시간 넘게 이전으로 바꾸면(`tooOld: true`), 날씨 줄에 정반대 안내 두 개가 한 줄에 붙어 나옵니다(3개 언어 모두 발생).
  - 한국어: `지난 시각이라 날씨 없이 저장돼요` + `함께 저장돼요`
  - 영어: `Past time, so no weather is saved` + `saved with this log`
  - 일본어: `過去の時刻なので、天気なしで保存されます` + `一緒に保存されます`
  또한 `weather == null`만 보고 글자 색·굵기를 정해, 실제로는 날씨가 저장되지 않는데도 일반 본문 굵은 글씨(`FontWeight.w700`)로 강조됩니다.
- **근거 코드**:
```dart
// lib/features/record/record_weather_row.dart:42-46
    if (widget.tooOld) {
      text = tr('지난 시각이라 날씨 없이 저장돼요', 'Past time, so no weather is saved', '過去の時刻なので、天気なしで保存されます');
    } else if (weather != null) {
...
// lib/features/record/record_weather_row.dart:75-101
            if (weather == null || widget.tooOld) ...[
              Icon(Icons.thermostat_rounded, size: 18, color: accent),
              const SizedBox(width: 6),
            ],
            Expanded(
              child: Wrap(
                spacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    text,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: weather == null ? muted : null,
                      fontWeight: weather == null ? FontWeight.w500 : FontWeight.w700,
                    ),
                  ),
                  if (weather != null)
                    Text(
                      tr('함께 저장돼요', 'saved with this log', '一緒に保存されます'),
                      style: theme.textTheme.labelMedium?.copyWith(color: muted),
                    ),
                ],
              ),
            ),
```
- **가장 작은 수정안**:
  `final willSave = weather != null && !widget.tooOld;`를 두고 75·89·90·94줄의 `weather == null` / `weather != null` 조건을 `!willSave` / `willSave`로 바꿉니다.
- **부작용**:
  없음. `tooOld`가 `false`일 때는 기존과 완전히 동일하고, `tooOld`가 `true`일 때만 "함께 저장돼요" 보조 문구와 굵은 강조가 빠집니다.
- **재현 테스트 코드** (`test/_review_tmp/daily_screens_review_test.dart`, `R01`):
```dart
testWidgets('R01: RecordWeatherRow(tooOld: true)가 날씨가 있을 때 "날씨 없이 저장돼요"와 "함께 저장돼요"를 동시에 표시한다', (
  tester,
) async {
  for (final (lang, withoutMsg, withMsg) in [
    (AppLang.ko, '지난 시각이라 날씨 없이 저장돼요', '함께 저장돼요'),
    (AppLang.en, 'Past time, so no weather is saved', 'saved with this log'),
    (AppLang.ja, '過去の時刻なので、天気なしで保存されます', '一緒に保存されます'),
  ]) {
    await bootScreen(
      tester,
      const Scaffold(body: Center(child: RecordWeatherRow(tooOld: true))),
      lang: lang,
      weather: _ReadyWeather.new,
    );
    expect(shownContaining(withoutMsg), findsOneWidget);
    expect(shownContaining(withMsg), findsOneWidget);
    await closeScreen(tester);
  }
});
```

---

### 2. 홈 화면 스티커북 줄을 화면 읽어 주기(TalkBack·VoiceOver)로 누를 수 없음

- **번호**: #2
- **등급**: P1
- **근거**: 재현함
- **파일:줄**: `lib/features/home/home_screen.dart:643-657`
- **어떤 조작에서 무슨 일이 생기는지**:
  TalkBack이나 VoiceOver를 켠 사용자가 홈 상단 카드의 스티커북 줄(`_StickerLine`, `Key('home_stickers')`)에 초점을 맞추면 "스티커북, …, 버튼"이라고 읽히지만, 두 번 탭해도 스티커북 화면이 열리지 않습니다.
  `Semantics`에 `excludeSemantics: true`를 켜서 안쪽 `GestureDetector`의 탭 동작이 모두 제거되었는데, 바깥 `Semantics`에는 `onTap`을 넘기지 않아 시맨틱 트리에서 `SemanticsAction.tap`이 비어 있습니다.
- **근거 코드**:
```dart
// lib/features/home/home_screen.dart:643-657
    return Semantics(
      key: const Key('home_stickers'),
      button: true,
      label: [
        StickerBookScreen.title,
        ?title?.label,
        label,
        if (fresh) tr('새 스티커', 'New sticker', '新しいステッカー'),
      ].join(', '),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => openStickerBook(context),
```
- **가장 작은 수정안**:
  `Semantics` 생성자에 `onTap: () => openStickerBook(context),`를 추가합니다(같은 파일의 `start_screen.dart:833` `_KindSegmentBar` 방식과 동일).
- **부작용**:
  없음. 화면 표시와 일반 터치 동작은 그대로이고, 스크린 리더의 두 번 탭 동작만 정상 연결됩니다.
- **재현 테스트 코드** (`test/_review_tmp/daily_screens_review_test.dart`, `R02`):
```dart
testWidgets('R02: 홈 _StickerLine은 excludeSemantics: true + onTap 누락으로 스크린리더가 탭할 수 없다', (
  tester,
) async {
  final semantics = tester.ensureSemantics();
  await bootScreen(tester, const HomeScreen());
  final nodes = semanticsNamed(tester, RegExp('스티커북')).toList();
  expect(nodes, isNotEmpty);
  final data = nodes.first.getSemanticsData();
  expect(data.flagsCollection.isButton, isTrue);
  expect(data.hasAction(SemanticsAction.tap), isFalse);
  await closeScreen(tester);
  semantics.dispose();
});
```

---

### 3. 향수 추가 검색 결과 행이 좁은 분할 화면(1.0배 기본 글자 포함)과 작은 폰 2.0배 영어에서 가로로 넘침

- **번호**: #3
- **등급**: P1
- **근거**: 재현함
- **파일:줄**: `lib/features/catalog/add_perfume_screen.dart:288-303`
- **어떤 조작에서 무슨 일이 생기는지**:
  `AddPerfumeScreen`을 열면 나타나는 향수 결과 행(`_ResultRow`)에서 노트 아이콘 5개와 부향률 짧은 이름(`EDP`, `EDT` 등)을 담은 `Row`가 가로 공간을 넘겨 `RenderFlex overflowed` 오류가 발생합니다.
  실측 넘침량:
  - 259×800 분할 화면 **1.0배 기본 글자**: 한국어 24px, 영어 34px, 일본어 20px 넘침 (1.3배: 31 / 44 / 25px, 2.0배: 47 / 67 / 38px)
  - 320×568 작은 폰 **2.0배 큰 글자** 영어: 5.6px 넘침 (`선택` 버튼이 `Select`보다 긴 언어에서 폭이 더 줄어듦)
  글자를 키우지 않은 보통 사용자도 분할 화면이나 좁은 폴드 화면에서 향수 추가 화면을 열자마자 넘침을 겪습니다.
- **근거 코드**:
```dart
// lib/features/catalog/add_perfume_screen.dart:288-303
                Row(
                  children: [
                    for (final n in notes)
                      Padding(
                        padding: const EdgeInsets.only(right: 2),
                        child: NoteImage(n, size: 17),
                      ),
                    const SizedBox(width: 4),
                    Text(
                      perfume.concentration.short,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: muted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
```
- **가장 작은 수정안**:
  `Row`를 `Wrap(spacing: 2, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, ...)`로 바꾸거나, 부향률 `Text`를 `Flexible(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: ...))`로 감싸고 노트 아이콘 수도 좁은 폭에서는 줄바꿈되게 합니다(`Wrap`이 아이콘 5개 + 부향률 모두 안전하게 처리함).
- **부작용**:
  아주 좁은 화면(259dp)이나 2.0배 큰 글자에서만 부향률 글자가 다음 줄로 내려가 행 높이가 약 14~20dp 늘어납니다. 일반 폰(360dp 이상, 1.0배)에서는 한 줄로 그대로 보입니다.
- **재현 테스트 코드** (`test/_review_tmp/daily_screens_review_test.dart`, `R03`):
```dart
testWidgets('R03: AddPerfumeScreen _ResultRow가 259dp 1.0x(3개 언어)와 320dp 2.0x 영어에서 넘친다', (
  tester,
) async {
  for (final (lang, size, scale) in [
    (AppLang.ko, const Size(259, 800), 1.0),
    (AppLang.en, const Size(259, 800), 1.0),
    (AppLang.ja, const Size(259, 800), 1.0),
    (AppLang.en, const Size(320, 568), 2.0),
  ]) {
    final errs = await _collectErrors(() async {
      await bootScreen(
        tester,
        const AddPerfumeScreen(pickMode: true),
        size: size,
        text: scale,
        lang: lang,
      );
      await settle(tester, 3);
      await closeScreen(tester);
    });
    expect(errs, isNotEmpty, reason: '$lang $size@$scale');
    expect(errs.first, contains('RenderFlex overflowed'));
  }
});
```

---

### 4. 낮은 화면에서 물리 키보드 연결 시(또는 하단 인셋이 내비게이션 바 높이만큼 남을 때) 기록 시트 저장 단추가 영구히 사라짐

- **번호**: #4
- **등급**: P1
- **근거**: 재현함
- **파일:줄**: `lib/features/record/record_sheet_keyboard.dart:238-246`
- **어떤 조작에서 무슨 일이 생기는지**:
  플립 커버 화면(340×330)이나 상하 분할 화면처럼 높이가 낮은 창에서 안드로이드 기기에 블루투스/USB 키보드가 붙어 있거나 시스템 하단 바 때문에 화면 키보드 없이 `viewInsets.bottom == viewPadding.bottom`(예: 56dp)이 보고되면, 기록 시트가 `_keyboardHeight(context) > 0`을 "화면 키보드가 열려 있음"으로 잘못 판단합니다.
  그 결과 저장 줄 표시 기준이 `available >= 160`에서 `available >= 300`으로 바뀌어, 실제 화면 키보드는 내려가 있는데도 아래 `_SaveBar`/`_SaveButton`이 아예 사라집니다. 내릴 화면 키보드가 없으므로 사용자가 기록을 저장할 방법이 없어집니다.
- **근거 코드**:
```dart
// lib/features/record/record_sheet_keyboard.dart:180-184
    final staticBlocked = math.max(
      _onUpperHalf(context) ? 0.0 : view.viewPadding.bottom / view.devicePixelRatio,
      MediaQuery.viewPaddingOf(context).bottom,
    );
...
// lib/features/record/record_sheet_keyboard.dart:238-246
    final keyboardOpen = _keyboardHeight(context) > 0;
    final bottomInset = math.min(_bottomInset(context), height);
    final available = height - bottomInset;
    // 낮은 화면(접은 플립·화면 나누기)이나 키보드가 올라온 작은 폰에서는 제목도 함께 스크롤하고,
    // 그래도 좁으면 저장 줄을 잠시 숨겨 입력칸 자리를 남깁니다.
    final pinHeader = available >= 420;
    final showBar = keyboardOpen ? available >= 300 : available >= 160;
```
- **가장 작은 수정안**:
  `_measureBottomOverhang()`(180~183줄)과 같은 방식으로 `staticBlocked`를 구하는 헬퍼를 두고, 238줄을 `final keyboardOpen = _keyboardHeight(context) > staticBlocked + 1;`로 바꿉니다. (참고로 `didChangeMetrics()`의 66~70줄 `nextKeyboard <= 0.5`도 같은 전제를 쓰고 있어, 물리 키보드에서 포커스 해제 오동작이 생기지 않게 `staticBlocked + 1` 기준으로 맞추는 편이 깔끔합니다.)
- **부작용**:
  없음. 화면 키보드가 실제로 올라올 때는 항상 `viewInsets.bottom > viewPadding.bottom`이므로 기존 작은 폰 키보드 숨김 동작은 그대로 유지됩니다.
- **재현 테스트 코드** (`test/_review_tmp/daily_screens_review_test.dart`, `R04`):
```dart
testWidgets('R04: 낮은 화면에서 실제 키보드(viewInsets=viewPadding=56)가 붙으면 기록 시트 저장 단추가 사라진다', (
  tester,
) async {
  await bootScreen(
    tester,
    recordOpener(),
    size: const Size(340, 330),
    collection: {ownedPerfume},
  );
  await openRecordSheet(tester);
  expect(find.byWidgetPredicate((w) => w.runtimeType.toString() == '_SaveButton'), findsOneWidget);

  tester.view
    ..viewPadding = const FakeViewPadding(bottom: 56)
    ..viewInsets = const FakeViewPadding(bottom: 56)
    ..padding = FakeViewPadding.zero;
  await settle(tester, 4);
  expect(find.byWidgetPredicate((w) => w.runtimeType.toString() == '_SaveButton'), findsNothing);
  await closeScreen(tester);
});
```

---

### 5. 사진 선택 도중 앱이 꺼졌다 복구된 기록 시트에서, 열리자마자 뒤로 가면 확인 창 없이 초안이 사라짐

- **번호**: #5
- **등급**: P2
- **근거**: 재현함
- **파일:줄**: `lib/features/record/record_sheet.dart:104-119, 173-183, 199-225`, `lib/features/record/record_sheet_route.dart:23-51`
- **어떤 조작에서 무슨 일이 생기는지**:
  사진을 고르다 OS가 앱을 종료해 다시 켜진 뒤 `resumeLostRecord`로 기록 시트가 복구될 때, `_RecordSheetHostState._hasDraft`는 `ValueNotifier(false)`로 시작하고 `_RecordSheetState.initState()`는 `_resume(lost)`만 호출한 채 `_syncDraft()`를 부르지 않습니다.
  사진 복구(`recoverLostPhoto`, 최대 2초 대기)가 끝나기 전이면서 시트가 올라오는 중(약 200~350ms, 또는 하단 오버행 변화가 없어 `_measureBottomOverhang()`이 `setState`를 부르지 않는 환경)에 사용자가 뒤로 가기를 누르면, `DiscardGuard(dirty: false)`가 그대로 닫아 버립니다. 이때 `LostRecord.take()`가 이미 임시 저장을 지운 뒤라 복구했던 메모·부위·태그가 영구히 날아갑니다.
- **근거 코드**:
```dart
// lib/features/record/record_sheet_route.dart:50-51
class _RecordSheetHostState extends State<_RecordSheetHost> {
  final _controller = GlassModalSheetController();
  final _hasDraft = ValueNotifier(false);
```
```dart
// lib/features/record/record_sheet.dart:173-183
  @override
  void initState() {
    super.initState();
    // 여는 중에 알림이 가지 않도록 입력칸을 듣기 전에 채웁니다.
    if (widget.log case final log?) _fill(log);
    if (widget.lost case final lost?) _resume(lost);
    _customTagController.addListener(_syncDraft);
    _memoController.addListener(_syncDraft);
  }
```
- **가장 작은 수정안**:
  `pushRecordSheet`와 `_RecordSheetHost`에 `bool initialDirty = false` 매개변수를 추가해 `late final _hasDraft = ValueNotifier(widget.initialDirty);`로 초기화하고, `resumeLostRecord` 및 `showEditLogSheet(..., lost: lost)`에서 `initialDirty: lost != null`을 넘깁니다.
  (주의: `RecordSheet.initState()` 안에서 `_syncDraft()`를 동기 호출하면 부모 `ValueListenableBuilder`가 이미 구독 중이라 `setState during build` 예외가 나므로 반드시 호스트 초기값으로 넘겨야 합니다.)
- **부작용**:
  없음. `lost != null`일 때는 `_resume`이 `_pickingPhoto = true`를 켜므로 열자마자 `_hasDraft`가 참인 것이 실제 상태와 일치하며, 사진 복구가 끝나 `_attachPhoto`가 `setState`를 부르면 실제 작성 여부에 맞춰 `_hasDraft`가 자동으로 다시 동기화됩니다.
- **재현 테스트 코드** (`test/_review_tmp/daily_screens_review_test.dart`, `R05`):
```dart
testWidgets('R05: resumeLostRecord 직후 사진 복구 중 뒤로 가기 시 DiscardGuard 없이 초안이 사라진다', (
  tester,
) async {
  final photoGate = Completer<PhotoPickResult>();
  final draft = RecordDraft(
    log: SprayLog(
      id: '',
      perfumeId: ownedPerfume,
      sprayedAt: DateTime.now(),
      occasion: Occasion.goingOut,
      points: const {BodyPart.wristL: 2},
      memo: '소중한 일기',
    ),
  );
  final lost = LostRecord(draft, photoGate.future);
  await bootScreen(
    tester,
    opener((ctx) => resumeLostRecord(ctx, lost)),
    collection: {ownedPerfume},
  );
  await tester.tap(find.text('open'));
  await tester.pump(const Duration(milliseconds: 200));
  expect(find.byType(RecordSheet), findsOneWidget);

  await tester.binding.handlePopRoute();
  await settle(tester, 6);
  expect(find.byType(AlertDialog), findsNothing);
  expect(find.byType(RecordSheet), findsNothing);
  photoGate.complete(const PhotoPickResult(PhotoPickStatus.cancelled));
  await closeScreen(tester);
});
```

---

### 6. 비동기 확인 뒤 `Navigator.pop`을 부르는 버튼 3곳에 중복 실행 막기가 없어, 같은 프레임에 두 번 실행되면 아래 화면까지 닫힘

- **번호**: #6
- **등급**: P2
- **근거**: 재현함
- **파일:줄**:
  - `lib/features/catalog/custom_perfume_screen.dart:164-187` (`_save`)
  - `lib/features/catalog/add_perfume_screen.dart:56-65` (`_add`)
  - `lib/features/record/record_sheet.dart:1051-1067` (`_confirmSpots`)
- **어떤 조작에서 무슨 일이 생기는지**:
  `RecordSheet._save`·`_saveEdit`, `FirstRecordSheet._save`에는 `_saving` 잠금이 있지만, 위 세 함수에는 중복 호출 잠금이 없습니다. 물리 키보드 Enter 연타·느린 프레임·행과 버튼 동시 터치 등으로 `await`가 끝나기 전(또는 같은 프레임)에 두 번 호출되면, `await`가 풀린 뒤 두 호출 모두 `Navigator.of(context).pop(...)`을 실행합니다.
  - `CustomPerfumeScreen._save`: 같은 향수가 2번 등록되고, `CustomPerfumeScreen`뿐 아니라 아래 화면까지 닫힙니다. 게다가 174줄에서 `customPerfumesProvider.notifier.add(perfume)`를 먼저 실행한 뒤 175줄에서 `collectionProvider.notifier.addAs(...)`가 실패하면 고아 맞춤 향수가 남고 안내 토스트도 뜨지 않습니다.
  - `AddPerfumeScreen._add(pickMode: true)`: 기록 시트에서 연 경우 `AddPerfumeScreen`과 함께 아래의 `RecordSheet`까지 `DiscardGuard`를 건너뛰고 닫힙니다.
  - `RecordSheet._confirmSpots`: 고치기 시트에서 연 경우 부위 선택 시트와 함께 아래의 고치기 시트까지 닫혀, 수정 중이던 메모·무드·시각이 사라집니다.
  (보통 손가락 탭은 마이크로태스크 안에 첫 팝업이 떠서 재현 빈도가 낮으므로 P2로 둡니다.)
- **근거 코드**:
```dart
// lib/features/catalog/custom_perfume_screen.dart:164-187
  Future<void> _save() async {
    final problem = _inputProblem();
    if (problem != null) { ... return; }
    _commitNotes();
    final perfume = _buildPerfume('custom-${DateTime.now().microsecondsSinceEpoch}');
    final kind = widget.addToCollection ? await chooseCollectionKind(context, perfume) : null;
    if (!mounted || (widget.addToCollection && kind == null)) return;
    ref.read(customPerfumesProvider.notifier).add(perfume);
    if (kind != null && !ref.read(collectionProvider.notifier).addAs(perfume.id, kind)) return;
    ...
    Navigator.of(context).pop(perfume.id);
  }
```
```dart
// lib/features/catalog/add_perfume_screen.dart:56-65
  Future<void> _add(Perfume p) async {
    HapticFeedback.lightImpact();
    final kind = await chooseCollectionKind(context, p);
    if (kind == null || !mounted) return;
    if (!ref.read(collectionProvider.notifier).addAs(p.id, kind)) return;
    if (widget.pickMode) {
      Navigator.of(context).pop(p.id);
    } else {
      showAddedToast(context, p, kind);
    }
  }
```
```dart
// lib/features/record/record_sheet.dart:1051-1067
  Future<void> _confirmSpots() async {
    final log = widget.log!;
    if (_perfumeId == null || _total == 0) return;
    if (_sameSpraysAs(log)) return Navigator.of(context).pop();
    ...
    if (!await _canRecordAll(ids.where((id) => !widget.keepIds.contains(id))) || !mounted) return;
    Navigator.of(context).pop<_Sprays>((ids: ids, points: _sprayedPoints));
  }
```
- **가장 작은 수정안**:
  세 상태 클래스에 `bool _busy = false;`를 두고, 진입 시 `if (_busy) return; _busy = true;`로 막고 `try { ... } finally { _busy = false; }`로 풉니다. `CustomPerfumeScreen._save`에서는 `addAs` 실패 시 `customPerfumesProvider`에 먼저 추가하지 않도록 순서를 바꾸거나 실패 시 되돌립니다(또는 추가 전 한도 체크 결과 확인).
- **부작용**:
  없음. `finally`에서 반드시 해제하므로 사용자가 시트를 취소했을 때도 다시 버튼을 누를 수 있습니다.
- **재현 테스트 코드** (`test/_review_tmp/daily_screens_review_test.dart`, `R06`):
```dart
testWidgets('R06: CustomPerfumeScreen/AddPerfumeScreen/RecordSheet._spots 비동기 pop 중복 호출 시 아래 화면까지 닫힌다', (
  tester,
) async {
  // 6a. CustomPerfumeScreen._save
  final c = await bootScreen(
    tester,
    opener((ctx) => Navigator.of(ctx).push(CustomPerfumeScreen.route())),
    collection: const {},
  );
  await tester.tap(find.text('open'));
  await settle(tester);
  await tester.enterText(find.byType(TextField).first, 'Dup Oud');
  await settle(tester, 2);
  final saveBtn = tester.widget<FilledButton>(find.byType(FilledButton).last);
  saveBtn.onPressed!();
  saveBtn.onPressed!();
  await settle(tester, 6);
  expect(c.read(customPerfumesProvider), hasLength(2));
  expect(find.text('open'), findsNothing);
  await closeScreen(tester);

  // 6b. AddPerfumeScreen._add (pickMode: true)
  await bootScreen(tester, recordOpener(), collection: {ownedPerfume});
  await openRecordSheet(tester);
  await tester.tap(find.byKey(const Key('spray_preset_wrists')));
  await settle(tester, 3);
  await tester.tap(find.text('추가'));
  await settle(tester);
  final selectBtn = tester.widget<FilledButton>(find.byType(FilledButton).first);
  selectBtn.onPressed!();
  selectBtn.onPressed!();
  await settle(tester, 6);
  expect(find.byType(AddPerfumeScreen), findsNothing);
  expect(find.byType(RecordSheet), findsNothing);
  await closeScreen(tester);

  // 6c. RecordSheet._confirmSpots
  final log = SprayLog(
    id: 'log-spots-r06',
    perfumeId: ownedPerfume,
    sprayedAt: DateTime.now().subtract(const Duration(hours: 2)),
    occasion: Occasion.goingOut,
    points: const {BodyPart.wristL: 1},
  );
  final c2 = await bootScreen(
    tester,
    opener((ctx) => showEditLogSheet(ctx, log)),
    collection: {ownedPerfume},
  );
  c2.read(logsProvider.notifier).add(log);
  await tester.tap(find.text('open'));
  await settle(tester);
  await tester.tap(find.text('향수와 뿌린 곳'));
  await settle(tester);
  await tester.tap(find.byKey(const Key('spray_preset_neck')));
  await settle(tester, 3);
  final confirmBtn = tester.widget<FilledButton>(
    find.ancestor(of: find.text('확인'), matching: find.byType(FilledButton)),
  );
  confirmBtn.onPressed!();
  confirmBtn.onPressed!();
  await settle(tester, 6);
  expect(find.byType(RecordSheet), findsNothing);
  await closeScreen(tester);
});
```

---

### 7. 살까 말까 화면의 착용 기록 줄이 좁은 분할 화면 + 2.0배 큰 글자에서 3개 언어 모두 넘침

- **번호**: #7
- **등급**: P2
- **근거**: 재현함
- **파일:줄**: `lib/features/verdict/sample_verdict_screen.dart:571-606`
- **어떤 조작에서 무슨 일이 생기는지**:
  `SampleVerdictScreen`의 지난 착용 기록 행(`_WearHistoryRow`)을 259×800 분할 화면 + 2.0배 큰 글자로 열면, `Row`가 오른쪽으로 넘칩니다(실측: 한국어 19px, 영어 38px, 일본어 10px).
  오른쪽 태그가 `Flexible(flex: 0, child: FittedBox(fit: BoxFit.scaleDown, child: tag))`로 되어 있는데, `Row`에서 `flex: 0` 자식은 무제한 폭으로 먼저 배치된 뒤 남은 폭을 `Expanded`에 넘기므로 `FittedBox`가 한 번도 줄어들지 못합니다. 날짜 + 태그만으로 행 전체 폭을 넘어 버립니다.
- **근거 코드**:
```dart
// lib/features/verdict/sample_verdict_screen.dart:571-606
      child: Row(
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(minWidth: compact ? 34 : 44),
            child: Text(date, maxLines: 1, ...),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(detail, maxLines: 2, overflow: TextOverflow.ellipsis, ...),
          ),
          if (tag != null) ...[
            const SizedBox(width: 6),
            Flexible(
              flex: 0,
              child: FittedBox(fit: BoxFit.scaleDown, child: tag),
            ),
          ],
        ],
      ),
```
- **가장 작은 수정안**:
  `compact`이거나 글자 배율이 큰 경우(또는 `LayoutBuilder` 폭이 좁을 때) 날짜·상세·태그를 두 줄(`Column` 또는 `Wrap`)로 배치하거나, `Flexible(flex: 0, ...)` 대신 `ConstrainedBox(constraints: BoxConstraints(maxWidth: ...))`로 태그 최대 폭을 제한합니다.
- **부작용**:
  259dp + 큰 글자에서만 행 높이가 한 줄 늘어납니다. 일반 화면에서는 기존과 동일합니다.
- **재현 테스트 코드** (`test/_review_tmp/daily_screens_review_test.dart`, `R07`):
```dart
testWidgets('R07: SampleVerdictScreen _WearHistoryRow가 259dp 2.0x에서 3개 언어 모두 넘친다', (
  tester,
) async {
  final perfume = perfumeById('diptyque_philosykos')!;
  final now = DateTime.now();
  for (final lang in AppLang.values) {
    final errs = await _collectErrors(() async {
      final c = await bootScreen(
        tester,
        SampleVerdictScreen(perfume: perfume),
        size: const Size(259, 800),
        text: 2.0,
        lang: lang,
        collection: {perfume.id},
      );
      c.read(bottleSettingsProvider.notifier).set(
            perfume.id,
            const BottleSetting(kind: BottleKind.sample, ml: 2),
          );
      for (var i = 0; i < 3; i++) {
        final at = now.subtract(Duration(days: 5 - i, hours: 4));
        c.read(logsProvider.notifier).add(
              SprayLog(
                id: 'r07-$i',
                perfumeId: perfume.id,
                sprayedAt: at,
                occasion: Occasion.beforeWork,
                points: const {BodyPart.wristL: 1},
                weatherTempC: 19,
                check: WearCheck(
                  stay: ScentStay.soft,
                  again: WearAgain.no,
                  answeredAt: at.add(const Duration(hours: 3)),
                ),
              ),
            );
      }
      await settle(tester, 4);
      await closeScreen(tester);
    });
    expect(errs, isNotEmpty, reason: 'SampleVerdict ${lang.name}');
    expect(errs.first, contains('RenderFlex overflowed'));
  }
});
```

---

### 8. 홈 화면 날씨 추천 카드 순위 배지가 좁은 분할 화면 + 2.0배 큰 글자(한국어·일본어)에서 넘침

- **번호**: #8
- **등급**: P2
- **근거**: 재현함
- **파일:줄**: `lib/features/home/home_screen.dart:1138-1174`
- **어떤 조작에서 무슨 일이 생기는지**:
  홈 화면의 날씨 추천 3칸 카드(`_WeatherPickTile`)를 259×800 분할 화면 + 2.0배 큰 글자로 볼 때, 한국어(`1위`)에서 4.6px, 일본어(`1位`)에서 4.1px 가로 넘침이 납니다.
  오른쪽 부향률 라벨은 `Flexible(child: FittedBox(...))`로 보호했지만, 왼쪽 순위 배지 `Container`는 고정 크기라 카드 한 칸의 안쪽 폭보다 배지가 커지면 `Row`가 넘칩니다.
- **근거 코드**:
```dart
// lib/features/home/home_screen.dart:1138-1161
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: rankColor,
                    borderRadius: BorderRadius.circular(AppRadii.chip),
                  ),
                  child: Text(
                    tr('${pick.rank}위', '#${pick.rank}', '${pick.rank}位'),
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      color: theme.brightness == Brightness.dark ? palette.paper : Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(pick.perfume.concentration.short, ...),
                  ),
                ),
              ],
            ),
```
- **가장 작은 수정안**:
  순위 배지 `Container`도 `Flexible(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Container(...)))`로 감쌉니다.
- **부작용**:
  259dp + 2.0배처럼 극도로 좁은 경우에만 순위 배지 글자가 약간 축소됩니다. 보통 화면에서는 변화 없습니다.
- **재현 테스트 코드** (`test/_review_tmp/daily_screens_review_test.dart`, `R08`):
```dart
testWidgets('R08: HomeScreen _WeatherPickTile 순위 배지가 259dp 2.0x 한국어·일본어에서 넘친다', (
  tester,
) async {
  for (final lang in [AppLang.ko, AppLang.ja]) {
    final errs = await _collectErrors(() async {
      await bootScreen(
        tester,
        const HomeScreen(),
        size: const Size(259, 800),
        text: 2.0,
        lang: lang,
        weather: _ReadyWeather.new,
        collection: const {'creed_aventus', 'diptyque_philosykos', 'lelabo_santal33'},
      );
      await settle(tester, 4);
      await closeScreen(tester);
    });
    expect(errs, isNotEmpty, reason: 'WeatherPickTile ${lang.name}');
    expect(errs.first, contains('RenderFlex overflowed'));
  }
});
```

---

### 9. 첫 화면 향수 고르기에서 좁은 분할 화면 일본어 `サンプル` 글자가 잘림

- **번호**: #9
- **등급**: P2
- **근거**: 재현함
- **파일:줄**: `lib/features/start/start_screen.dart:212, 818-820, 855-867`
- **어떤 조작에서 무슨 일이 생기는지**:
  259×800 분할 화면에서 일본어로 `StartScreen`을 열고 향수 타일을 선택하면, 타일 아래 본품/샘플 선택 줄(`_KindSegmentBar`)의 `サンプル` 글자가 가로로 잘립니다(1.0배 기본 글자에서도 필요 폭 32.8px > 실제 칸 폭 25.6px).
  열 수 계산(`cols = textScale >= 1.6 ? 2 : 3`)이 화면 폭을 보지 않아 259dp에서도 3열로 배치되고, `_KindSegmentBar`는 `sharedScaler` 하한을 `0.85`로 막고 `TextOverflow.clip`으로 자르기 때문입니다.
- **근거 코드**:
```dart
// lib/features/start/start_screen.dart:212
    final cols = textScale >= 1.6 ? 2 : 3;
```
```dart
// lib/features/start/start_screen.dart:818-820
        final sharedScaler = widest > slotWidth && widest > 0
            ? TextScaler.linear((contextScaler.scale(1) * slotWidth / widest).clamp(0.85, 2.0))
            : contextScaler;
```
- **가장 작은 수정안**:
  212줄을 `final cols = MediaQuery.sizeOf(context).width < 300 || textScale >= 1.6 ? 2 : 3;`로 바꿉니다.
- **부작용**:
  가로 300dp 미만의 분할 화면에서만 3열 대신 2열로 보여 세로 스크롤 길이가 약간 늘어나지만, 타일 글자와 본품/샘플 버튼이 훨씬 읽기 쉬워집니다. 320dp 이상 폰에는 영향 없습니다.
- **재현 테스트 코드** (`test/_review_tmp/daily_screens_review_test.dart`, `R09`):
```dart
testWidgets('R09: StartScreen _KindSegmentBar가 259dp 1.0x 일본어에서 "サンプル"을 잘라낸다', (
  tester,
) async {
  await bootScreen(
    tester,
    const StartScreen(),
    size: const Size(259, 800),
    text: 1.0,
    lang: AppLang.ja,
  );
  await tester.tap(find.byWidgetPredicate((w) => w.runtimeType.toString() == '_StarterTile').first);
  await settle(tester, 3);
  final bar = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_KindSegmentBar').first;
  final sampleText = find.descendant(of: bar, matching: find.text('サンプル'));
  final rp = tester.renderObject<RenderParagraph>(sampleText);
  expect(rp.getMaxIntrinsicWidth(double.infinity), greaterThan(rp.size.width + 5));
  await closeScreen(tester);
});
```

---

### 10. 첫 화면에서 작은 폰 + 큰 글자로 검색 키보드를 열면 하단 바가 화면 절반 넘게 차지해 검색 결과를 거의 볼 수 없음

- **번호**: #10
- **등급**: P2
- **근거**: 재현함
- **파일:줄**: `lib/features/start/start_screen.dart:218-225, 445-454, 484`
- **어떤 조작에서 무슨 일이 생기는지**:
  320×568 작은 폰(2.0배 큰 글자)에서 `StartScreen` 검색창을 눌러 키보드(260dp)가 올라오면, `Scaffold`가 본문을 308dp로 줄이는 동안 `_StartBottomBar`가 키보드 위에 그대로 붙어 182dp를 차지합니다(`compact` 판정도 `MediaQuery.sizeOf(context).height < 460`만 봐서 `false` 유지).
  그 결과 위쪽 스크롤 영역이 126dp만 남아(검색창 높이 72dp), 스크롤하기 전에는 하단 바가 검색창 아래 절반을 가리고 검색 결과가 거의 보이지 않습니다(1.0배 글자에서도 스크롤 영역이 188dp로 좁아짐).
- **근거 코드**:
```dart
// lib/features/start/start_screen.dart:445-454
              _StartBottomBar(
                count: count,
                limitMessage: _limitMessage,
                bottomInset: pad.bottom,
                onSubmit: count > 0 ? _submit : null,
                onSkip: _skip,
                onRestore: _restoreBackup,
              ),
```
```dart
// lib/features/start/start_screen.dart:484
    final compact = MediaQuery.sizeOf(context).height < 460;
```
- **가장 작은 수정안**:
  `SubPage`(`lib/widgets/sub_page.dart:38-39`)와 같은 기준으로, 키보드가 열렸고 남은 높이(`MediaQuery.sizeOf(context).height - pad.top - viewInsets.bottom`)가 360dp 미만이거나 검색창에 포커스가 있을 때 `_StartBottomBar`를 숨기거나 `Scaffold(resizeToAvoidBottomInset: ...)`를 조정해 키보드 뒤에 둡니다.
- **부작용**:
  작은 폰에서 키보드가 올라와 있는 동안만 "시작하기 / 건너뛰기" 하단 바가 가려지고, 키보드를 내리거나 목록을 드래그(`onDrag`)해 키보드가 닫히면 즉시 다시 나타납니다.
- **재현 테스트 코드** (`test/_review_tmp/daily_screens_review_test.dart`, `R10`):
```dart
testWidgets('R10: StartScreen 320x568 2.0x에서 키보드가 열리면 하단 바가 182dp를 차지해 검색칸이 126dp 안에 갇힌다', (
  tester,
) async {
  await bootScreen(
    tester,
    const StartScreen(),
    size: const Size(320, 568),
    text: 2.0,
    lang: AppLang.ko,
  );
  tester.view.viewInsets = const FakeViewPadding(bottom: 260);
  await settle(tester, 4);
  final scrollH = tester.getSize(find.byType(CustomScrollView).first).height;
  final barH = tester
      .getSize(find.byWidgetPredicate((w) => w.runtimeType.toString() == '_StartBottomBar'))
      .height;
  expect(barH, greaterThan(170));
  expect(scrollH, lessThan(140));
  await closeScreen(tester);
});
```

---

### 11. 향수 목록 탭의 보이지 않는 '맨 위로' 버튼에 키보드 `Tab` 포커스가 들어감

- **번호**: #11
- **등급**: P2
- **근거**: 재현함
- **파일:줄**: `lib/features/catalog/catalog_screen.dart:632-655`
- **어떤 조작에서 무슨 일이 생기는지**:
  물리 키보드나 스위치 제어로 향수 탭(`CatalogScreen`) 맨 위에 있는 상태에서 `Tab` 키를 누르면, 화면에 보이지 않는(`opacity: 0`) `_ToTopButton`에 포커스가 잡힙니다.
  터치(`IgnorePointer`)와 스크린 리더(`ExcludeSemantics`)는 막아 두었지만 `ExcludeFocus`가 빠져 있어, 포커스 링도 안 보이는 상태로 숨은 버튼에 Tab 한 번이 소모됩니다.
- **근거 코드**:
```dart
// lib/features/catalog/catalog_screen.dart:632-645
    return IgnorePointer(
      ignoring: !show,
      child: ExcludeSemantics(
        excluding: !show,
        child: AnimatedOpacity(
          opacity: show ? 1 : 0,
          duration: const Duration(milliseconds: 180),
          child: Material(
            key: const ValueKey('catalog_to_top'),
```
- **가장 작은 수정안**:
  `ExcludeSemantics` 안쪽(또는 바깥쪽)에 `ExcludeFocus(excluding: !show, child: ...)`를 한 겹 추가합니다.
- **부작용**:
  없음. 스크롤을 내려 `show == true`가 되면 키보드 포커스가 정상적으로 들어옵니다.
- **재현 테스트 코드** (`test/_review_tmp/daily_screens_review_test.dart`, `R11`):
```dart
testWidgets('R11: CatalogScreen의 보이지 않는 _ToTopButton에 키보드 Tab 포커스가 들어간다', (tester) async {
  await bootApp(tester, fold8Cover, seeded: false);
  await tester.tap(find.byIcon(Icons.local_florist_outlined).last);
  await settle(tester);
  await tester.tap(find.text('내 컬렉션').last);
  await settle(tester);

  final toTop = find.byKey(const ValueKey('catalog_to_top'));
  var focusedHidden = false;
  for (var i = 0; i < 30; i++) {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await settle(tester, 2);
    final focusCtx = FocusManager.instance.primaryFocus?.context;
    if (focusCtx != null &&
        find
            .ancestor(of: find.byElementPredicate((e) => e == focusCtx), matching: toTop)
            .evaluate()
            .isNotEmpty) {
      focusedHidden = true;
      break;
    }
  }
  expect(focusedHidden, isTrue);
  await closeScreen(tester);
});
```

---

### 12. 매일 쓰는 화면의 조작 요소 4곳에 화면 읽어 주기 라벨·버튼 역할·선택 상태 누락

- **번호**: #12
- **등급**: P2
- **근거**: 재현함
- **파일:줄**:
  - `lib/features/catalog/custom_perfume_screen.dart:317-343` (직접 등록 병 모양 4개)
  - `lib/features/catalog/perfume_detail_screen.dart:1252-1287` (뿌리기 가이드 부위 칩 `_GuideSpotChip`)
  - `lib/widgets/log_tile.dart:221-246` (일기 줄의 첨부 사진 썸네일)
  - `lib/features/home/home_screen.dart:420-515` (홈 상단 아바타 `꾸미기` 영역)
- **어떤 조작에서 무슨 일이 생기는지**:
  스크린 리더로 탐색할 때 아래 4곳의 역할이나 이름이 제대로 읽히지 않습니다.
  1. `CustomPerfumeScreen` 병 모양 4개: `Pressable` + `BottleArt`만 있어 라벨이 빈 문자열(`""`), `isButton=false`, `isSelected=none`입니다. 어떤 병 모양이고 어느 것이 선택됐는지 전혀 알 수 없습니다.
  2. `PerfumeDetailScreen` `_GuideSpotChip`: `PressableButton(selected: selected)` 대신 `Pressable`을 써서 `isButton=false`, `isSelected=none`으로 읽힙니다.
  3. `LogTile` 사진 썸네일: `GestureDetector` + `Image`만 있어 라벨이 빈 문자열(`""`), `isButton=false`입니다. 눌러서 크게 볼 수 있는 사진인지 알 수 없습니다.
  4. `HomeScreen` 아바타 영역: `GestureDetector`만 있어 `꾸미기` 글자는 읽히지만 `isButton=false`로 버튼 역할이 빠졌습니다.
- **근거 코드**:
```dart
// lib/features/catalog/custom_perfume_screen.dart:317-342
                for (final s in BottleShape.values)
                  Expanded(
                    child: Pressable(
                      onTap: () => setState(() => _shape = s),
                      child: AnimatedContainer(
                        ...
                        child: Center(
                          child: BottleArt(
                            perfume: _buildPerfume('shape-${s.name}', shape: s),
                            size: 52,
                          ),
                        ),
                      ),
                    ),
                  ),
```
```dart
// lib/features/catalog/perfume_detail_screen.dart:1252-1254
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
```
```dart
// lib/widgets/log_tile.dart:221-225
                  GestureDetector(
                    onTap: () =>
                        showSprayPhotoDialog(context, photo, title: p?.displayName, memo: log.memo),
                    child: ClipRRect(
```
```dart
// lib/features/home/home_screen.dart:420-422
                  GestureDetector(
                    onTap: widget.onEditAvatar,
                    behavior: HitTestBehavior.opaque,
```
- **가장 작은 수정안**:
  - `CustomPerfumeScreen`: 각 병 모양에 `Semantics(button: true, selected: _shape == s, label: ...)`(3개 언어 모양 이름)을 감쌉니다.
  - `PerfumeDetailScreen`: `_GuideSpotChip`의 `Pressable`을 `PressableButton(selected: selected, ...)`(또는 `Semantics(button: true, selected: selected)`)로 바꿉니다.
  - `LogTile`: 사진 썸네일을 `Semantics(button: true, label: tr('사진 크게 보기', 'View photo', '写真を拡大表示'))`로 감쌉니다.
  - `HomeScreen`: 아바타 `GestureDetector`를 `Semantics(button: true, label: tr('아바타 꾸미기', 'Customize avatar', 'アバターを着せ替える'))`로 감쌉니다(`home_avatar_news_dot` 안내가 필요하면 합치거나 유지).
- **부작용**:
  없음. 화면 모양은 바뀌지 않습니다. (참고: `HomeScreen` 아바타에 `excludeSemantics: true`를 붙이면 `home_avatar_news_dot` 시맨틱 키 테스트가 깨질 수 있으니 `excludeSemantics` 없이 `container: true, button: true`만 쓰거나 `home_avatar_news_dot`을 바깥에 두는 편이 안전합니다.)
- **재현 테스트 코드** (`test/_review_tmp/daily_screens_review_test.dart`, `R12`):
```dart
testWidgets('R12: CustomPerfumeScreen 병 모양 4개 · PerfumeDetailScreen 부위 칩 · LogTile 사진 썸네일 · 홈 아바타 탭 라벨/역할 누락', (
  tester,
) async {
  final semantics = tester.ensureSemantics();

  // 12a. CustomPerfumeScreen bottle shapes
  await bootScreen(tester, const CustomPerfumeScreen());
  final list = find.byType(ListView).first;
  for (var i = 0; i < 6 && find.text('병 모양').evaluate().isEmpty; i++) {
    await tester.drag(list, const Offset(0, -300));
    await settle(tester, 2);
  }
  final arts = find.byWidgetPredicate((w) => w.runtimeType.toString() == 'BottleArt');
  expect(arts, findsNWidgets(4));
  for (var i = 0; i < 4; i++) {
    final d = tester.getSemantics(arts.at(i)).getSemanticsData();
    expect(d.label, isEmpty);
    expect(d.flagsCollection.isButton, isFalse);
    expect(d.flagsCollection.isSelected, Tristate.none);
  }
  await closeScreen(tester);

  // 12b. PerfumeDetailScreen _GuideSpotChip
  await bootScreen(tester, PerfumeDetailScreen(perfume: perfumeById(ownedPerfume)!));
  final chip = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_GuideSpotChip').first;
  final chipData = tester.getSemantics(chip).getSemanticsData();
  expect(chipData.flagsCollection.isButton, isFalse);
  expect(chipData.flagsCollection.isSelected, Tristate.none);
  await closeScreen(tester);

  // 12c. HomeScreen avatar customize tap & LogTile photo thumbnail
  final c = await bootScreen(tester, const HomeScreen(), collection: {ownedPerfume});
  c.read(logsProvider.notifier).add(
        SprayLog(
          id: 'a11y-log',
          perfumeId: ownedPerfume,
          sprayedAt: DateTime.now(),
          occasion: Occasion.goingOut,
          points: const {BodyPart.wristL: 1},
          photoAsset: 'assets/app_icon.webp',
        ),
      );
  await settle(tester, 4);
  final customize = semanticsNamed(tester, RegExp('꾸미기')).first;
  expect(customize.getSemanticsData().flagsCollection.isButton, isFalse);
  for (var i = 0; i < 4 && find.byType(LogTile).evaluate().isEmpty; i++) {
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -350));
    await settle(tester, 2);
  }
  final photoImg = find.descendant(of: find.byType(LogTile), matching: find.byType(Image)).last;
  final photoData = tester.getSemantics(photoImg).getSemanticsData();
  expect(photoData.label, isEmpty);
  expect(photoData.flagsCollection.isButton, isFalse);
  await closeScreen(tester);
  semantics.dispose();
});
```

---

### 13. PRO 레이어링 향수 고르기 시트에서 검색 결과가 0건이면 빈 화면만 보임

- **번호**: #13
- **등급**: P2
- **근거**: 재현함
- **파일:줄**: `lib/features/record/record_sheet_perfume.dart:671-714`
- **어떤 조작에서 무슨 일이 생기는지**:
  PRO 사용자가 기록 시트에서 `레이어링`을 눌러 함께 뿌릴 향수를 고르는 시트(`_LayeringPickerSheet`)에서 일치하는 향수가 없는 검색어를 입력하면, 안내 문구 없이 하얗게 비어 있는 목록만 보입니다. (`StartScreen`, `CatalogScreen`, `AddPerfumeScreen`에는 모두 "찾는 향수가 없어요" 빈 상태 안내가 있습니다.)
- **근거 코드**:
```dart
// lib/features/record/record_sheet_perfume.dart:671-676
              Expanded(
                child: ListView.builder(
                  itemCount: filtered.length,
                  itemBuilder: (_, i) {
                    final p = filtered[i];
```
- **가장 작은 수정안**:
  `filtered.isEmpty`일 때 `Center(child: Text(tr('찾는 향수가 없어요', 'No perfumes found', '見つかりませんでした'), ...))`를 보여 줍니다.
- **부작용**:
  없음.
- **재현 테스트 코드** (`test/_review_tmp/daily_screens_review_test.dart`, `R13`):
```dart
testWidgets('R13: _LayeringPickerSheet 검색 결과 0건일 때 빈 화면만 표시한다', (tester) async {
  await bootScreen(
    tester,
    recordOpener(perfume: ownedPerfume),
    pro: const ProState(active: true, source: ProSource.store),
    collection: const {ownedPerfume, 'diptyque_philosykos'},
  );
  await openRecordSheet(tester);
  await tester.tap(find.text('레이어링'));
  await settle(tester, 5);
  final field = find.descendant(of: find.byType(BottomSheet), matching: find.byType(TextField));
  await tester.enterText(field, 'zzzzzz_no_match');
  await settle(tester, 4);
  expect(find.descendant(of: find.byType(BottomSheet), matching: find.byType(ListTile)), findsNothing);
  expect(shownContaining('없어요'), findsNothing);
  await closeScreen(tester);
});
```

---

## 실행한 검증과 결과 수

1. **통합 재현 테스트** (`flutter test --no-pub test/_review_tmp/daily_screens_review_test.dart`): **13/13 통과** (위 #1~#13 전 건 재현 확인, 실행 시간 6초)
2. **화면 크기·글자 크기·3개 언어 탐색 테스트** (임시 탐색 파일로 실행 후 통합 파일로 정리):
   - `layout_stress_test.dart`: **5/5 통과** (`StartScreen`, `FirstRecordSheet`, `HomeScreen`, `CatalogScreen`, `AddPerfumeScreen`, `CustomPerfumeScreen`, `PerfumeDetailScreen`, `SampleVerdictScreen`, `RecordSheet`, `WhenSheet`, `AskTimeSheet`를 320×568 1.0/1.3/2.0배 · 259×800 1.0/2.0배 · 360×640 2.0배 · 340×330 1.0배 × 한·영·일 조합으로 점검)
   - `deep_probe_test.dart`: **7/7 통과** (넘침 좌표 특정, `BodyMap` 부위 가림 점검, `_ToTopButton` 키보드 포커스, 물리 키보드 저장 버튼 사라짐 등)
   - `extra_probes_test.dart`: **5통과 / 1실패**(실패 1건은 `WearCheckCard` 닫기 중복 가설 검증 중 `saveWearCheck`가 `update`를 동기 호출해 카드가 즉시 제거되므로 버그가 아님을 확인)
   - `final_probes_test.dart`: **10/10 통과** (`resumeLostRecord`, `_KindSegmentBar`, 중복 `pop`, `_LayeringPickerSheet`, `KeyboardFocusRing` 등)
   - `verify_exact_bounds_test.dart`: **5/5 통과** (오버플로우 실측 px, 키보드 올라왔을 때 `RecordSheet` 메모칸 가시성 및 `StartScreen` 검색칸 가림 실측)
   - `AppSplashOverlay(enabled: true)` 점검 (340×330 1.0배 · 320×568 2.0배): 오류 **0건**
3. **`git status --short`**: 앱 소스 변경 0건 (`?? test/_review_tmp/`만 존재)

---

## 보았지만 문제없던 곳

- **첫 실행 흐름 (`lib/app.dart`, `lib/features/start/start_flow.dart`, `first_record_sheet.dart`)**:
  빈 컬렉션 시작 → 향수 고르기/건너뛰기 → 첫 기록 시트 → 홈 전환 경로가 깔끔하고 `await` 뒤 `mounted` 확인이 잘 되어 있습니다. `FirstRecordSheet`의 `PerfumeImage`도 내부에서 `bottleSettingsProvider`를 구독하므로 샘플은 정해진 샘플병 그림(`SampleVial`)으로 표시됩니다. `FirstRecordSheet`의 320×568 2.0배 · 259×800 2.0배 · 340×330 3개 언어 레이아웃도 넘침 없음.
- **검색 캐시와 다시 그리기 (`lib/data/models.dart:633-642`, `start_screen.dart`, `add_perfume_screen.dart`, `catalog_screen.dart`, `home_screen.dart`)**:
  `Perfume.search`가 직전 목록·검색어 결과를 정적 캐시로 재사용해 리빌드마다 카탈로그 전체를 다시 훑지 않습니다. 홈 상단 아바타 숨쉬기 애니메이션은 `RepaintBoundary`로 격리되어 있고 `VisibleTicker`로 화면이 가려지면 멈춥니다. `KeyboardFocusRing`은 `TextField`에서 숨겨지고 유휴 프레임을 만들지 않습니다.
- **탭 껍데기·생명주기·안내 카드 (`lib/features/shell/app_shell.dart`, `wear_check_card.dart`, `login_nudge_card.dart`, `character_arrival_card.dart`, `sample_end_card.dart`, `sample_end_sheet.dart`)**:
  `openWearChecks`가 `askUntil > now`와 최대 3회(`kVerdictWears`)를 보장해 `AppShell` 타이머가 무한 루프에 빠지지 않습니다. 백그라운드 복귀, 일기 복구, 하단 알림 줄(`_ShellNotice`), 홈의 위치 미설정·오프라인·답변 완료 카드, 샘플 다 씀 시트 모두 넘침·예외 없이 동작했습니다.
- **기록 시트 본체·부위 선택·시각/묻는 시각 시트 (`body_map.dart`, `record_sheet_body.dart`, `record_sheet_diary.dart`, `when_sheet.dart`, `ask_time_sheet.dart`, `discard_guard.dart`)**:
  `BodyMap`의 앞·뒤 부위 터치 영역이 259×800, 320×568, 360×740에서 하단 컨트롤과 겹치지 않습니다. 320×568에서 키보드(260dp)가 열려도 메모 입력칸은 1.0배·2.0배 모두 키보드 위에 온전히 보입니다. `RecordSheet._save` / `_saveEdit`와 `DiscardGuard`는 중복 실행을 막고 있습니다. `WhenSheet`·`AskTimeSheet`·`WeatherLocationSheet`·`LogMenu`도 작은 화면·큰 글자·3개 언어에서 넘침이 없었습니다.
- **컬렉션·향수 상세 화면 레이아웃 (`catalog_screen.dart`, `my_bottle_card.dart`, `perfume_detail_screen.dart`, `collection_toggle.dart`, `record_gate.dart`)**:
  `CatalogScreen`, `MyBottleCard`(펼침 포함), `PerfumeDetailScreen`은 259×800 2.0배 · 320×568 2.0배 · 340×330 3개 언어 모두 레이아웃 넘침이 없었고, 컬렉션 한도(본품 5 + 샘플 3) 교체·무료 잠금 안내·`await` 뒤 `mounted` 처리도 안전했습니다.
- **스플래시 오버레이 (`app_splash_overlay.dart`)**:
  340×330 1.0배와 320×568 2.0배에서 넘침·오류 없었습니다.

---

## 확인하지 못한 것

- **실제 안드로이드·iOS 기기 동작**: 지시서 규칙상 `adb`·실기기·에뮬레이터를 쓰지 않아 위젯 테스트 환경에서만 확인했습니다.
- **실제 IME(한글·일본어 조합 입력)와 기기별 키보드 높이 변화**: 가상 `FakeViewPadding`으로만 키보드 높이를 모사해, 실제 안드로이드 16/17 및 iOS에서의 키보드 애니메이션·물리 키보드 인셋·제스처 내비게이션 상호작용은 실기기 확인이 필요합니다.
- **실제 TalkBack / VoiceOver 탐색 순서와 제스처**: Flutter `Semantics` 트리 노드와 액션 플래그만 검증했고, 실제 스크린 리더 음성 출력과 스와이프 이동 체감은 확인하지 못했습니다.
- **실제 폴더블 힌지 전환·플립 커버·iPhone Duo 하드웨어**: 화면 크기와 `DisplayFeature` 모사로만 점검했고, 실제 기기에서 접고 펼 때 OS 리사이즈 이벤트 순서는 확인하지 못했습니다.
- **실제 OS 프로세스 강제 종료 후 `image_picker` 사진 복구**: `LostRecord`에 `Completer`를 넣어 위젯 레벨에서만 재현했고, 실제 갤러리/카메라 전환 중 OS가 앱을 회수하는 과정은 확인하지 못했습니다.
- **실기기 GPU 프레임 속도·리퀴드 글래스 셰이더 끊김**: 중급기 실제 60/120Hz 렌더링 성능과 셰이더 컴파일 버벅임은 위젯 테스트에서 측정할 수 없었습니다.
