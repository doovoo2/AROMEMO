import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/character_letters.dart';
import '../data/taste_card.dart';
import 'providers.dart';

/// 캐릭터를 만난 뒤 '다음 달에 만나고 싶은 나'로 병에 넣어 둔 쪽지. 캐릭터의 차례(1부터) → 쪽지 열쇠.
///
/// 답은 이 휴대폰과 사용자가 만든 백업 파일에만 있고, 캐릭터 결과를 바꾸지 않습니다.
class NextWishController extends Notifier<Map<int, String>> {
  static const storageKey = 'character_next_wish_v1';

  @override
  Map<int, String> build() =>
      tryDecode(ref.watch(sharedPreferencesProvider).get(storageKey)) ?? const {};

  /// 아는 쪽지만 읽습니다. 비어 있거나 망가졌으면 null.
  static Map<int, String>? tryDecode(Object? raw) {
    if (raw is! String || raw.length > 8000) return null;
    try {
      final json = jsonDecode(raw);
      if (json is! Map<String, dynamic>) return null;
      final read = <int, String>{
        for (final MapEntry(:key, :value) in json.entries)
          if ((int.tryParse(key), value) case (final int number, final String wish)
              when number > 0 && (wish == kWishNew || kTasteWishes.contains(wish)))
            number: wish,
      };
      return read.isEmpty ? null : Map.unmodifiable(read);
    } on FormatException {
      return null;
    }
  }

  /// [number]번째 캐릭터의 병에 [wish]를 넣습니다. null이면 도로 꺼냅니다.
  Future<bool> put(int number, String? wish) async {
    if (number < 1 || (wish != null && wish != kWishNew && !kTasteWishes.contains(wish))) {
      return false;
    }
    final next = {...state};
    wish == null ? next.remove(number) : next[number] = wish;
    state = Map.unmodifiable(next);
    final prefs = ref.read(sharedPreferencesProvider);
    try {
      return next.isEmpty
          ? await prefs.remove(storageKey)
          : await prefs.setString(storageKey, encode(next));
    } catch (_) {
      return false;
    }
  }

  static String encode(Map<int, String> wishes) =>
      jsonEncode({for (final MapEntry(:key, :value) in wishes.entries) '$key': value});
}

final nextWishProvider = NotifierProvider<NextWishController, Map<int, String>>(
  NextWishController.new,
);
