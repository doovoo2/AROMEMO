import 'dart:ui' show PlatformDispatcher;

import 'i18n_data_en.dart';
import 'i18n_data_ja.dart';
import 'i18n_ja.dart';
import 'i18n_outfits_en.dart';
import 'i18n_outfits_ja.dart';

/// 앱 표시 언어(한국어 · English · 日本語). 설정 시트에서 고르고 기기에 저장합니다(`appLangProvider`).
enum AppLang {
  ko('한국어'),
  en('English'),
  ja('日本語');

  const AppLang(this.label);

  /// 언어 이름은 그 언어로 씁니다(어느 언어 화면에서든 자기 언어를 찾을 수 있게).
  final String label;

  static AppLang? fromName(String? name) {
    for (final lang in values) {
      if (lang.name == name) return lang;
    }
    return null;
  }

  /// 처음 실행할 때는 기기 언어를 따릅니다.
  /// 한국어 기기 → 한국어, 일본어 기기 → 일본어, 미국·유럽 등 그 밖의 언어 → 영어.
  static AppLang get deviceDefault {
    final code = PlatformDispatcher.instance.locale.languageCode;
    if (code == 'ko') return AppLang.ko;
    if (code == 'ja') return AppLang.ja;
    return AppLang.en;
  }
}

/// 지금 표시 언어. 앱 루트(`FragranceDiaryApp`)가 설정값으로 맞추고,
/// 바뀌면 화면 전체를 다시 그립니다. 테스트 기본값은 한국어입니다.
abstract final class L {
  static AppLang current = AppLang.ko;

  static bool get isEn => current == AppLang.en;
  static bool get isJa => current == AppLang.ja;
}

/// 화면 글자를 지금 언어로 고릅니다.
/// 일본어(`ja`)는 명시적 3번째 인자 → `kUiJa` 사전 → 영어 폴백 순으로 선택합니다.
String tr(String ko, String en, [String? ja]) {
  if (L.isJa) return ja ?? kUiJa[ko] ?? kUiJa[en] ?? en;
  return L.isEn ? en : ko;
}

/// 영어 개수 표현: 1이면 단수, 아니면 복수("1 log", "3 logs"). 한국어·일본어 문구에는 쓰지 않습니다.
String enCount(num n, String one, [String? many]) => '$n ${n == 1 ? one : (many ?? '${one}s')}';

/// 영어 소유격. 기본 별명('나')은 영어로 'Me'라서 "Me's" 대신 'My'를 씁니다.
String enOwner(String nickname) => nickname == '나' ? 'My' : "${trData(nickname)}'s";

/// 기록·카탈로그에 한국어로 저장된 값(태그, 노트, 장소, 계열 등)을 화면에 보일 때 씁니다.
/// 저장값은 그대로 두고 표시만 바꿉니다. 사전에 없으면 원문을 보여 줍니다.
String trData(String ko) {
  if (L.isJa) {
    return kDataJa[ko] ??
        kDataJa[ko.trim()] ??
        kOutfitsJa[ko] ??
        kDataEn[ko] ??
        kOutfitsEn[ko] ??
        ko;
  }
  if (!L.isEn) return ko;
  return kDataEn[ko] ?? kOutfitsEn[ko] ?? kDataEn[ko.trim()] ?? ko;
}

/// '우디 스모키 히노끼' 같은 향 계열 문구를 낱말마다 옮깁니다.
String trFamily(String ko) {
  if (L.isJa) {
    final wholeJa = kDataJa[ko];
    if (wholeJa != null) return wholeJa;
    return ko
        .split(' ')
        .map((w) {
          if (w.contains('·')) return w.split('·').map(trData).join('・');
          return trData(w);
        })
        .join(' ');
  }
  if (!L.isEn) return ko;
  final whole = kDataEn[ko];
  if (whole != null) return whole;
  return ko
      .split(' ')
      .map((w) {
        if (w.contains('·')) return w.split('·').map(trData).join('·');
        return trData(w);
      })
      .join(' ');
}
