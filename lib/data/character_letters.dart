import 'avatar.dart';
import 'avatar_looks.dart';
import 'character_report.dart';
import 'diary_place.dart';
import 'models.dart';
import 'taste_card.dart';
import 'weather_recommender.dart';

/// 취향 카드의 내가 묻고 그달의 일기가 답하는 장면들. 계산만 하고 글은 `character_letters_text.dart`에 있습니다.
///
/// 캐릭터를 정하는 데에는 쓰지 않습니다. 모두 [CharacterReport]의 기간 안 기록에서 셉니다.
class CharacterLetters {
  CharacterLetters(this.report, this.card, {this.lastWish});

  final CharacterReport report;
  final TasteCard card;

  /// 지난 캐릭터에서 병에 넣어 둔 쪽지([nextWishes]의 열쇠). 없으면 null.
  final String? lastWish;

  /// 보여 줄 장면. 늘 wish → day → looks → two → night → tired 순이고, 기록이 모자란 장면은 없습니다.
  late final List<LetterScene> scenes = const [];

  /// 무료에서 끝까지 보여 주는 장면 하나. 되고 싶은 나가 있으면 그것, 없으면 첫 장면. 지친 날은 고르지 않습니다.
  LetterScene? get free => scenes.where((s) => s is! TiredScene).firstOrNull;

  /// 취향 카드를 쓰고 이 캐릭터를 만나기까지 몇 달인지. 세 주가 안 되거나 모르면 null.
  int? get cardMonths => null;

  /// 기간에 일기가 없는 날 수.
  int get blankDays => 0;

  /// 다음 달에 만나고 싶은 나 세 가지. 기분 태그이거나 [kWishNew].
  List<String> get nextWishes => const [];

  /// [lastWish]에 대한 이번 달의 답. 쪽지가 없었으면 null.
  LastWishReply? get reply => null;
}

/// 쪽지 가운데 '처음 만나는 나'.
const kWishNew = 'new';

/// 그림 한 장: 어디에서, 어느 시간에, 무엇을 입고.
class LetterStage {
  const LetterStage({required this.place, required this.phase, this.avatar});

  final DiaryPlace place;
  final DayPhase phase;

  /// 그날 일기의 아바타. 없으면 화면이 지금 내 아바타를 씁니다.
  final Avatar? avatar;
}

sealed class LetterScene {
  const LetterScene({this.said = const []});

  /// 취향 카드에서 이 장면과 이어진 답(지금 언어). 답하지 않았으면 비어 있고, 쪽지를 붙이지 않습니다.
  final List<String> said;
}

/// 1. 되고 싶은 나(김 서린 창).
class WishScene extends LetterScene {
  const WishScene({
    required this.wish,
    required this.wishes,
    required this.stage,
    required this.logs,
    required this.total,
    this.other,
    this.instead,
  });

  /// 창에 적히는 바람(기분 태그)과, 카드에 적은 바람 모두(1~2개).
  final String wish;
  final List<String> wishes;
  final LetterStage stage;

  /// 그 기분을 적은 기록. 아직 만나지 못했으면 비어 있습니다.
  final List<SprayLog> logs;
  final int total;

  /// 함께 적은 다른 바람도 만났으면.
  final (String mood, List<SprayLog> logs)? other;

  /// 만나지 못했을 때, 대신 가장 자주 적은 가라앉지 않은 기분.
  final (String mood, List<SprayLog> logs)? instead;
}

/// 하루를 넷으로 나눈 때.
enum DayTime { morning, day, evening, night }

/// 그때의 이야기를 무엇으로 말할지. 앞에 있는 것부터 고릅니다.
enum DayTale {
  /// 카드에 적은 때가 이 시간에 있었다.
  promised,

  /// 적은 마음이 모두 가라앉지 않은 기분이고 두 가지 이하였다.
  bright,

  /// 거의 늘 같은 향이었다.
  oneScent,

  /// 가장 자주 적은 기분이 있다.
  mood,
  plain,
}

class DayPart {
  const DayPart({
    required this.time,
    required this.stage,
    required this.logs,
    required this.tale,
    this.moods = const [],
    this.occasion,
    this.perfume,
    this.always = false,
    this.evenSnow = false,
    this.evenLow = false,
    this.withPeople = false,
  });

  final DayTime time;
  final LetterStage stage;

  /// 눌러서 펼칠 기록. 말하는 내용에 맞춰 줄어듭니다.
  /// promised는 [occasion]의 기록, bright는 마음을 적은 기록, oneScent는 [perfume]의 기록,
  /// mood는 가라앉은 기분이면 그 기분을 적은 기록이고 아니면 이 시간의 기록 전부, plain은 전부.
  final List<SprayLog> logs;
  final DayTale tale;

  /// [DayTale.bright]는 적은 기분 전부(1~2개), [DayTale.mood]는 가장 잦은 기분 하나.
  final List<String> moods;
  final Occasion? occasion;
  final Perfume? perfume;

  /// 한 번도 빠짐없이 그 향이었는지.
  final bool always;
  final bool evenSnow;
  final bool evenLow;

  /// 이 시간의 기록이 거의 사람들을 만나는 길이었는지.
  final bool withPeople;
}

/// 2. 하루의 하늘. 아침부터 밤까지, 기록이 있는 때만(2~4개).
class DayScene extends LetterScene {
  const DayScene({required this.parts, super.said});
  final List<DayPart> parts;
}

class LookPhoto {
  const LookPhoto({
    required this.look,
    required this.stage,
    required this.logs,
    this.mood,
    this.occasion,
    this.line,
    this.said = false,
  });

  final AvatarLook look;

  /// [LetterStage.avatar]가 늘 있습니다.
  final LetterStage stage;
  final List<SprayLog> logs;

  /// 그 옷을 입은 날들에 두드러진 기분(가라앉은 기분은 쓰지 않음).
  final String? mood;
  final Occasion? occasion;

  /// 그날 적은 한 줄.
  final String? line;

  /// 카드에 적은 옷차림인지.
  final bool said;
}

/// 3. 빨랫줄에 건 사진(2~4장).
class LooksScene extends LetterScene {
  const LooksScene({required this.photos, super.said});
  final List<LookPhoto> photos;
}

/// 두 모습이 무엇에서 갈렸는지.
enum TwoBasis { group, warmth, mood, plain }

class TwoSide {
  const TwoSide({
    required this.stage,
    required this.logs,
    this.group,
    this.warm = false,
    this.mood,
    this.notes = const [],
  });

  final LetterStage stage;
  final List<SprayLog> logs;
  final String? group;
  final bool warm;
  final String? mood;

  /// 그림으로 띄울 노트(카탈로그 열쇠) 세 개까지.
  final List<String> notes;
}

/// 4. 사람들 곁의 나와 혼자인 날의 나.
class TwoScene extends LetterScene {
  const TwoScene({
    required this.people,
    required this.me,
    required this.basis,
    this.savedForMe,
    this.grown,
    super.said,
  });

  final TwoSide people;
  final TwoSide me;
  final TwoBasis basis;

  /// 좋아한다고 적은 계열이 혼자인 날에 몰려 있으면 true, 사람들 곁이면 false, 말할 만큼이 아니면 null.
  final bool? savedForMe;

  /// 카드에 없던 계열이 새로 잦아졌으면.
  final (String group, List<SprayLog> logs)? grown;
}

/// 이름 하나가 늘 같은 순간에 있었을 때.
class BrandMoment {
  const BrandMoment({required this.brand, required this.logs, this.occasion, this.weather});

  /// 지금 언어의 브랜드 이름.
  final String brand;
  final List<SprayLog> logs;
  final Occasion? occasion;
  final ReportWeather? weather;
}

/// 5. 하루를 닫아 준 향(스탠드 불빛).
class NightScene extends LetterScene {
  const NightScene({
    required this.perfume,
    required this.logs,
    required this.stage,
    required this.atNight,
    this.newName = false,
    this.line,
    this.brands = const [],
    super.said,
  });

  final Perfume perfume;
  final List<SprayLog> logs;
  final LetterStage stage;

  /// 밤에 나를 위해 고른 향인지. false면 가장 자주 곁에 있던 향입니다.
  final bool atNight;

  /// 카드에 브랜드를 적었는데 그 가운데 없는 이름인지.
  final bool newName;

  /// 벽에 비치는 그날의 한 줄이 있는 기록.
  final SprayLog? line;

  /// 카드에 적은 이름들이 함께한 순간(2개까지). [NightScene.perfume]과 같은 브랜드는 넣지 않습니다.
  final List<BrandMoment> brands;
}

/// 6. 조금 지쳤던 날.
class TiredScene extends LetterScene {
  const TiredScene({
    required this.log,
    required this.mood,
    required this.stage,
    this.sky,
    this.after,
    this.afterMood,
    this.days = 0,
  });

  final SprayLog log;
  final String mood;
  final LetterStage stage;
  final WeatherKind? sky;

  /// 그 뒤에 처음으로 마음이 갠 기록과 그 기분, 며칠 뒤였는지.
  final SprayLog? after;
  final String? afterMood;
  final int days;
}

/// 지난달 병에 넣어 둔 쪽지의 답. [logs]가 비어 있으면 아직 만나지 못했습니다.
class LastWishReply {
  const LastWishReply(this.wish, this.logs, {this.perfume, this.look});

  final String wish;
  final List<SprayLog> logs;

  /// [kWishNew]: 이번에 처음 꺼낸 향수. 없으면 처음 입은 옷.
  final Perfume? perfume;
  final AvatarLook? look;
}
