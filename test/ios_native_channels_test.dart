import 'dart:io';

import 'package:flutter/foundation.dart' show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/card_share_stub.dart';
import 'package:fragrance_diary/data/diary_archive.dart';
import 'package:fragrance_diary/features/settings/diary_file_buttons.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('iOS Runner가 Dart의 네이티브 메서드와 백업 파일 규격을 연결한다', () {
    final project = File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync();
    final delegate = File('ios/Runner/AppDelegate.swift').readAsStringSync();
    expect(delegate, contains('"com.fragrancediary/native"'));
    for (final file in ['WeatherLocation', 'CardShare', 'DiaryDocuments', 'DiaryTransfer']) {
      expect(project, contains('/* $file.swift in Sources */,'));
    }
    for (final entry in {
      'lib/data/weather_fetcher_stub.dart': [
        'hasLocationAccess',
        'getCoarseLocation',
        'reverseGeocode',
      ],
      'lib/core/card_share_stub.dart': ['sharePng'],
      'lib/features/settings/diary_file_buttons.dart': ['saveDiaryFile', 'openDiaryFile'],
    }.entries) {
      final source = File(entry.key).readAsStringSync();
      expect(source, contains("'com.fragrancediary/native'"));
      for (final method in entry.value) {
        expect(source, contains("'$method'"));
        expect(delegate, contains('"$method"'));
      }
    }
    expect(delegate, contains('args["name"]'));
    final transfer = File('ios/Runner/DiaryTransfer.swift').readAsStringSync();
    expect(transfer, contains('.cachesDirectory'));
    expect(transfer, contains('AROMEMO1'));
    expect(DiaryArchive.maxBytes, 1000 * 1000 * 1000);
    expect(transfer, contains('limit = 1000 * 1000 * 1000'));
    expect(
      File('android/app/src/main/kotlin/com/aromemo/app/BackupDocuments.kt').readAsStringSync(),
      contains('maxBytes = 1000L * 1000 * 1000'),
    );
    final manifest = File('ios/Runner/PrivacyInfo.xcprivacy').readAsStringSync();
    expect(manifest, contains('<string>3B52.1</string>'));
  });

  test('파일 요청은 임시 이름만 전달하고, 취소와 파일 오류를 구분한다', () async {
    const channel = MethodChannel('com.fragrancediary/native');
    const name = 'aromemo-0123456789abcdef0123456789abcdef.tmp';
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      debugDefaultTargetPlatformOverride = null;
    });
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return call.method == 'saveDiaryFile';
    });
    expect(await pickDiaryFile(name, save: true), isTrue);
    expect(await pickDiaryFile(name, save: false), isFalse);
    expect(calls.map((c) => c.method), ['saveDiaryFile', 'openDiaryFile']);
    for (final call in calls) {
      expect(call.arguments, {'name': name});
    }
    for (final code in ['size', 'picker', 'io', 'invalid']) {
      messenger.setMockMethodCallHandler(channel, (_) async => throw PlatformException(code: code));
      final platformError = isA<PlatformException>().having((e) => e.code, 'code', code);
      await expectLater(
        pickDiaryFile(name, save: false),
        throwsA(code == 'invalid' ? isA<FormatException>() : platformError),
      );
      await expectLater(pickDiaryFile(name, save: true), throwsA(platformError));
    }
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await expectLater(pickDiaryFile(name, save: false), throwsA(isA<PlatformException>()));
  });

  test('공유 채널로 PNG 바이트·파일명·문구를 전달하고 공유 창 표시 결과를 돌려준다', () async {
    const channel = MethodChannel('com.fragrancediary/native');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final bytes = Uint8List.fromList([137, 80, 78, 71]);
    for (final shown in [true, false]) {
      MethodCall? received;
      messenger.setMockMethodCallHandler(channel, (call) async {
        received = call;
        return shown;
      });
      final ok = await shareOrDownloadCardPng(
        bytes: bytes,
        filename: 'card.png',
        shareText: 'Aromemo',
      );
      expect(ok, shown);
      expect(received?.method, 'sharePng');
      expect(received?.arguments, {'bytes': bytes, 'filename': 'card.png', 'text': 'Aromemo'});
    }
  });
}
