import '../../core/i18n.dart';
import '../../data/models.dart';

/// 몸 그림을 하나씩 누르지 않고 한 번에 남기는, 많이 뿌리는 곳.
enum SprayPreset {
  wrists,
  neck,
  clothes;

  Map<BodyPart, int> get points => switch (this) {
    wrists => const {BodyPart.wristL: 1, BodyPart.wristR: 1},
    neck => const {BodyPart.neckL: 1, BodyPart.neckR: 1},
    clothes => const {BodyPart.clothes: 1},
  };

  int get total => points.values.fold(0, (sum, n) => sum + n);

  String get label => switch (this) {
    wrists => tr('손목 2번', 'Wrists ×2', '手首 2回'),
    neck => tr('목 2번', 'Neck ×2', '首 2回'),
    clothes => tr('옷 1번', 'Clothes ×1', '服 1回'),
  };
}
