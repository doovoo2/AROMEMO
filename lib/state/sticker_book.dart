part of 'providers.dart';

/// 스티커마다 지금까지 모은 수. 기록·컬렉션·PRO가 바뀌거나 앱으로 돌아오면 다시 셉니다.
final stickerProgressProvider = Provider<Map<Sticker, StickerProgress>>((ref) {
  _refreshOnResume(ref);
  return stickerProgress(
    logs: ref.watch(_logsForProgressProvider),
    byId: ref.watch(catalogByIdProvider),
    collection: ref.watch(collectionProvider),
    bottles: ref.watch(bottleSettingsProvider),
    combos: ref.watch(layeringCombosProvider),
    verdicts: ref.watch(openedVerdictsProvider).length,
    characters: ref.watch(characterTimelineProvider),
    pro: ref.watch(proProvider),
    male: ref.watch(avatarProvider.select((a) => a != null && isMaleAvatar(a))),
    now: ref.watch(diaryClockProvider)(),
  );
});

/// 새로 붙었지만 아직 알리지 않은 스티커. 복원한 백업에 이미 들어 있던 것은 담지 않습니다.
class StickerNewsQueue {
  final Set<Sticker> _added = {};
  bool _started = false;

  Set<Sticker> take() {
    final added = {..._added};
    _added.clear();
    return added;
  }
}

final stickerNewsQueueProvider = Provider<StickerNewsQueue>((_) => StickerNewsQueue());

int _dayInt(DateTime t) => t.year * 10000 + t.month * 100 + t.day;

/// 받은 스티커와 받은 날(20261227). 한 번 받으면 기록을 지우거나 PRO가 끝나도 남습니다.
class StickerBookController extends Notifier<Map<Sticker, int>> {
  static const storageKey = 'stickers_v1';

  @override
  Map<Sticker, int> build() {
    final saved = _read();
    final progress = ref.watch(stickerProgressProvider);
    final today = _dayInt(ref.read(diaryClockProvider)());
    final added = {
      for (final e in progress.entries)
        if (!saved.containsKey(e.key) && e.value.have >= e.value.goal) e.key: today,
    };
    // 스티커북이 처음 생긴 날 지난 기록으로 붙은 것은 알리지 않고, 홈의 점으로만 보여 줍니다.
    final queue = ref.read(stickerNewsQueueProvider);
    if (queue._started || ref.read(sharedPreferencesProvider).containsKey(storageKey)) {
      queue._added.addAll(added.keys);
    }
    queue._started = true;
    if (added.isEmpty) return saved;
    final next = {...saved, ...added};
    unawaited(_save(next));
    return next;
  }

  Map<Sticker, int> _read() {
    final names = Sticker.values.asNameMap();
    try {
      final raw = jsonDecode(ref.read(sharedPreferencesProvider).getString(storageKey) ?? '{}');
      return {
        for (final e in (raw as Map).entries)
          if (names[e.key] case final sticker?)
            if (e.value case final int day) sticker: day,
      };
    } catch (_) {
      return {}; // 읽지 못해도 기록에서 다시 셉니다.
    }
  }

  Future<bool> _save(Map<Sticker, int> earned) => _savePreference(
    ref
        .read(sharedPreferencesProvider)
        .setString(storageKey, jsonEncode({for (final e in earned.entries) e.key.name: e.value})),
  );

  /// 기록으로 셀 수 없는 스티커를 그 자리에서 붙입니다(3개월 통계 보기).
  void award(Sticker sticker) {
    if (state.containsKey(sticker)) return;
    ref.read(stickerNewsQueueProvider)._added.add(sticker);
    state = {...state, sticker: _dayInt(ref.read(diaryClockProvider)())};
    unawaited(_save(state));
  }
}

final stickerBookProvider = NotifierProvider<StickerBookController, Map<Sticker, int>>(
  StickerBookController.new,
);

/// 스티커북에서 이미 본 스티커. 아직 보지 않은 것에는 '새로 받음' 점을 붙입니다.
class SeenStickersController extends Notifier<Set<Sticker>> {
  static const storageKey = 'stickers_seen_v1';

  @override
  Set<Sticker> build() {
    final names = Sticker.values.asNameMap();
    final raw = ref.watch(sharedPreferencesProvider).getString(storageKey) ?? '';
    return {for (final name in raw.split(',')) ?names[name]};
  }

  Future<bool> mark(Iterable<Sticker> stickers) async {
    final next = {...state, ...stickers};
    if (next.length == state.length) return true;
    state = next;
    return _savePreference(
      ref.read(sharedPreferencesProvider).setString(storageKey, next.map((s) => s.name).join(',')),
    );
  }
}

final seenStickersProvider = NotifierProvider<SeenStickersController, Set<Sticker>>(
  SeenStickersController.new,
);

/// 받았지만 아직 스티커북에서 보지 않은 스티커.
final freshStickersProvider = Provider<Set<Sticker>>(
  (ref) => ref.watch(stickerBookProvider).keys.toSet().difference(ref.watch(seenStickersProvider)),
);

/// 고른 타이틀의 이름. 고른 적이 없으면 null, 쓰지 않기로 했으면 빈 문자열.
class StickerTitleController extends Notifier<String?> {
  static const storageKey = 'sticker_title_v1';

  @override
  String? build() => ref.watch(sharedPreferencesProvider).getString(storageKey);

  Future<bool> choose(StickerTitle? title) {
    state = title?.name ?? '';
    return _savePreference(ref.read(sharedPreferencesProvider).setString(storageKey, state!));
  }
}

final chosenStickerTitleProvider = NotifierProvider<StickerTitleController, String?>(
  StickerTitleController.new,
);

/// 지금 쓰는 타이틀. 따로 고르지 않았으면 가장 최근에 받은 것.
final stickerTitleProvider = Provider<StickerTitle?>((ref) {
  final earned = ref.watch(stickerBookProvider);
  final chosen = ref.watch(chosenStickerTitleProvider);
  if (chosen == null) return StickerTitle.latest(earned);
  final title = StickerTitle.values.asNameMap()[chosen];
  return title?.reachedOn(earned) == null ? null : title;
});

/// 공유 카드에 지금 타이틀을 넣을지.
final shareTitleProvider = NotifierProvider<RememberedSwitch, bool>(
  () => RememberedSwitch('share_title_v1'),
);

/// 향기 캐릭터 카드를 공유할 때도 내 사진을 넣을지(앱 안에서 보는 사진과 따로 고릅니다).
final shareMyPhotoProvider = NotifierProvider<RememberedSwitch, bool>(
  () => RememberedSwitch('share_my_photo_v1'),
);

/// 향기 캐릭터와 스티커북에서 아바타 대신 보여 줄 내 사진.
///
/// 일기 사진·내 병 사진과 같은 저장소에 두어, 기기 밖으로 나가지 않고 백업 파일에는 함께 들어갑니다.
const String kMyPhotoId = 'my_photo';

/// 사진에서 보여 줄 부분(사진 크기에 대한 비율). 가로세로 비는 [MyPhotoFrame.aspect]로 고정합니다.
class MyPhotoFrame {
  const MyPhotoFrame({
    required this.centerX,
    required this.centerY,
    required this.width,
    required this.imageAspect,
  });

  /// 보여 줄 부분의 가로 ÷ 세로(향기 캐릭터 카드의 그림 칸과 같음).
  static const double aspect = 1.2;

  /// 가운데 점(0~1)과 폭(사진 폭에 대한 비율).
  final double centerX;
  final double centerY;
  final double width;

  /// 사진의 가로 ÷ 세로.
  final double imageAspect;

  /// 사진 안에 들어가는 가장 큰 폭.
  static double maxWidth(double imageAspect) => imageAspect < aspect ? 1 : aspect / imageAspect;
  static const double maxZoom = 5;

  /// 높이(사진 높이에 대한 비율).
  double get height => width / aspect * imageAspect;

  /// 처음 보여 줄 부분: 폭은 가득, 얼굴이 있을 만한 위쪽.
  factory MyPhotoFrame.initial(double imageAspect) => MyPhotoFrame(
    centerX: 0.5,
    centerY: imageAspect < aspect ? 0.38 : 0.5,
    width: maxWidth(imageAspect),
    imageAspect: imageAspect,
  ).fitted();

  /// 사진 밖으로 나가지 않게 고친 값.
  MyPhotoFrame fitted() {
    final most = maxWidth(imageAspect);
    final w = width.clamp(most / maxZoom, most);
    final halfH = w / aspect * imageAspect / 2;
    return MyPhotoFrame(
      centerX: centerX.clamp(w / 2, 1 - w / 2),
      // 반올림 오차로 아래위가 뒤집히지 않게 합니다.
      centerY: halfH >= 0.5 ? 0.5 : centerY.clamp(halfH, 1 - halfH),
      width: w,
      imageAspect: imageAspect,
    );
  }

  String encode() =>
      [centerX, centerY, width, imageAspect].map((v) => v.toStringAsFixed(4)).join(',');

  static MyPhotoFrame? decode(String? raw) {
    final values = [for (final part in (raw ?? '').split(',')) ?double.tryParse(part)];
    final valid = values.length == 4 && values.every((v) => v.isFinite && v > 0) && values[3] <= 20;
    if (!valid) return null;
    return MyPhotoFrame(
      centerX: values[0],
      centerY: values[1],
      width: values[2],
      imageAspect: values[3],
    ).fitted();
  }
}

class MyPhotoFrameController extends Notifier<MyPhotoFrame?> {
  static const storageKey = 'my_photo_frame_v1';

  @override
  MyPhotoFrame? build() =>
      MyPhotoFrame.decode(ref.watch(sharedPreferencesProvider).getString(storageKey));

  /// null이면 지웁니다(사진을 지울 때).
  Future<bool> set(MyPhotoFrame? frame) {
    state = frame;
    final prefs = ref.read(sharedPreferencesProvider);
    return _savePreference(
      frame == null ? prefs.remove(storageKey) : prefs.setString(storageKey, frame.encode()),
    );
  }
}

final myPhotoFrameProvider = NotifierProvider<MyPhotoFrameController, MyPhotoFrame?>(
  MyPhotoFrameController.new,
);

/// 사진을 넣어 둔 채로 아바타를 보여 줄 수도 있습니다(처음에는 사진).
const String kShowMyPhotoKey = 'my_photo_on_v1';
final showMyPhotoProvider = NotifierProvider<RememberedSwitch, bool>(
  () => RememberedSwitch(kShowMyPhotoKey),
);

/// 아바타 대신 보여 줄 사진. 넣지 않았거나 아바타로 보기로 했으면 null.
final myPhotoProvider = Provider<({Uint8List bytes, MyPhotoFrame? frame})?>((ref) {
  if (!ref.watch(showMyPhotoProvider)) return null;
  final bytes = ref.watch(perfumePhotoBytesProvider(kMyPhotoId));
  return bytes == null ? null : (bytes: bytes, frame: ref.watch(myPhotoFrameProvider));
});
