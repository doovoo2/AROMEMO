import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/photo_picker.dart';
import '../../data/models.dart';

/// 사진을 고르러 나가기 직전까지 쓰던 기록.
///
/// 카메라나 앨범이 열린 동안 휴대폰이 메모리를 비우려고 앱을 끄면(Android) 쓰던 기록이 사라집니다.
/// 그래서 나가기 전에 기기에 적어 두고([save]) 돌아오면 바로 지웁니다([clear]).
/// 앱을 켤 때 남아 있으면 돌아오지 못한 것이라, [LostRecord]로 그 기록을 이어서 엽니다.
///
/// iPhone에서는 적어 두지 않습니다. 카메라와 앨범이 앱 안에서 열려 앱이 꺼지는 일이 없고, 앱 설정은
/// 일기와 달리 iCloud 기기 백업에 들어가기 때문입니다(12-30).
class RecordDraft {
  const RecordDraft({
    required this.log,
    this.timePicked = false,
    this.photoRemoved = false,
    this.tagText = '',
  });

  static const storageKey = 'record_draft_v1';

  /// 쓰던 내용. 새 기록이면 [SprayLog.id]가 비어 있고, 향수를 아직 고르지 않았으면 [SprayLog.perfumeId]가 비어 있습니다.
  final SprayLog log;

  /// 새 기록에서 뿌린 때를 직접 골랐는지.
  final bool timePicked;

  /// 고치는 기록에서 붙어 있던 사진을 떼었는지.
  final bool photoRemoved;

  /// 태그 칸에 적다 만 글자.
  final String tagText;

  /// 저장하지 못해도 사진 고르기는 그대로 이어 갑니다.
  Future<void> save(SharedPreferences prefs) async {
    if (defaultTargetPlatform == TargetPlatform.iOS) return;
    try {
      await prefs.setString(
        storageKey,
        jsonEncode({
          'log': log.toJson(),
          'time_picked': timePicked,
          'photo_removed': photoRemoved,
          'tag_text': tagText,
        }),
      );
    } catch (_) {}
  }

  static Future<void> clear(SharedPreferences prefs) async {
    try {
      await prefs.remove(storageKey);
    } catch (_) {}
  }

  /// 남아 있는 기록을 꺼내고 지웁니다. 다시 켤 때마다 열리지 않게 한 번만 씁니다.
  static RecordDraft? take(SharedPreferences prefs) {
    try {
      final raw = prefs.getString(storageKey);
      if (raw == null) return null;
      unawaited(clear(prefs));
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return RecordDraft(
        log: SprayLog.fromJson(json['log'] as Map<String, dynamic>),
        timePicked: json['time_picked'] == true,
        photoRemoved: json['photo_removed'] == true,
        tagText: json['tag_text'] as String? ?? '',
      );
    } catch (_) {
      return null;
    }
  }
}

/// 사진을 고르다 앱이 꺼져 저장하지 못한 기록과, 그때 고른 사진.
class LostRecord {
  LostRecord(this.draft, this.photo);

  final RecordDraft draft;
  final Future<PhotoPickResult> photo;
  bool _taken = false;

  /// 앱을 켤 때 한 번 부릅니다. 사진의 임시 파일을 지우기 전이어야 합니다.
  static LostRecord? find(SharedPreferences prefs) {
    final draft = RecordDraft.take(prefs);
    return draft == null ? null : LostRecord(draft, recoverLostPhoto());
  }

  /// 처음 한 번만 자신을 돌려줍니다(닫은 뒤 다시 열리지 않게).
  LostRecord? take() {
    if (_taken) return null;
    _taken = true;
    return this;
  }
}

/// 앱을 켤 때 찾은 기록. `main`이 넣습니다.
final lostRecordProvider = Provider<LostRecord?>((_) => null);
