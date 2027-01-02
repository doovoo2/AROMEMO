import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/taste_card.dart';
import 'providers.dart';

class TasteCardController extends Notifier<TasteCard> {
  static const storageKey = 'taste_card_v1';

  @override
  TasteCard build() =>
      TasteCard.tryDecode(
        ref.watch(sharedPreferencesProvider).get(storageKey),
        now: ref.watch(diaryClockProvider)(),
      ) ??
      const TasteCard();

  Future<bool> save(TasteCard card) async {
    final prefs = ref.read(sharedPreferencesProvider);
    final now = ref.read(diaryClockProvider)();
    final next = TasteCard.fromJson(card.toJson(), now: now);
    final keepDate = state.sameAnswers(next) && state.savedAt?.isAfter(now) == false;
    state = next.isEmpty
        ? const TasteCard()
        : next.copyWith(savedAt: keepDate ? state.savedAt : DateTime(now.year, now.month, now.day));
    try {
      return state.isEmpty
          ? await prefs.remove(storageKey)
          : await prefs.setString(storageKey, jsonEncode(state.toJson()));
    } catch (_) {
      return false;
    }
  }

  Future<bool> clear() => save(const TasteCard());
}

final tasteCardProvider = NotifierProvider<TasteCardController, TasteCard>(TasteCardController.new);

/// 기다리는 화면의 권유를 닫은 것은 이 기기에만 남깁니다.
class TasteCardHiddenController extends Notifier<bool> {
  static const _key = 'taste_card_hidden_v1';

  @override
  bool build() => ref.watch(sharedPreferencesProvider).get(_key) == true;

  Future<bool> hide() async {
    state = true;
    try {
      return await ref.read(sharedPreferencesProvider).setBool(_key, true);
    } catch (_) {
      return false;
    }
  }
}

final tasteCardHiddenProvider = NotifierProvider<TasteCardHiddenController, bool>(
  TasteCardHiddenController.new,
);
