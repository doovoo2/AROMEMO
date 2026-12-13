import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/secure_storage_codec.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const legacy = '_mfd_sec_k1';
  const membership = ProMembershipController.storageKey;
  late SharedPreferences prefs;
  String? vault;
  Future<bool> protect() => SecureStorageCodec.protectDeviceKey(
    prefs,
    read: () async => vault,
    write: (value) async {
      vault = value;
    },
  );
  setUp(() async {
    vault = null;
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  test('기존 키를 검증한 후에만 prefs 키를 지우고 재시작해도 암호문을 유지한다', () async {
    final encrypted = SecureStorageCodec.encryptString(prefs, 'user');
    await prefs.setString(membership, encrypted);
    final old = prefs.getString(legacy);
    expect(await protect(), isTrue);
    expect(vault, old);
    expect(prefs.containsKey(legacy), isFalse);
    expect(SecureStorageCodec.decryptString(prefs, encrypted), 'user');
    SharedPreferences.setMockInitialValues({membership: encrypted, '_mfd_sec_protected_v1': true});
    prefs = await SharedPreferences.getInstance();
    expect(await protect(), isTrue);
    expect(SecureStorageCodec.decryptString(prefs, encrypted), 'user');
    final next = SecureStorageCodec.encryptString(prefs, 'new');
    expect(SecureStorageCodec.decryptString(prefs, next), 'new');
    expect(prefs.containsKey(legacy), isFalse);
  });

  test('새 설치는 기기 키를 prefs에 기록하지 않는다', () async {
    expect(await protect(), isTrue);
    expect(base64Url.decode(vault!), hasLength(32));
    expect(prefs.containsKey(legacy), isFalse);
    expect(prefs.getKeys().any((k) => prefs.get(k) == vault), isFalse);
  });

  test('저장 확인 실패 시 원래 키와 PRO 암호문을 덮어쓰지 않는다', () async {
    final encrypted = SecureStorageCodec.encryptString(prefs, 'user');
    await prefs.setString(membership, encrypted);
    final old = prefs.getString(legacy);
    expect(
      await SecureStorageCodec.protectDeviceKey(
        prefs,
        read: () async => null,
        write: (value) async {},
      ),
      isFalse,
    );
    expect(prefs.getString(legacy), old);
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    container.read(proProvider.notifier).resetToFree();
    expect(prefs.getString(membership), encrypted);
    expect(await protect(), isTrue);
    expect(SecureStorageCodec.decryptString(prefs, encrypted), 'user');
  });

  test('키가 사라지거나 충돌했을 때 암호문을 복구할 수 있도록 새 키 생성을 막는다', () async {
    final encrypted = SecureStorageCodec.encryptString(prefs, 'user');
    await prefs.setString(membership, encrypted);
    vault = base64UrlEncode(List.filled(32, 0));
    expect(await protect(), isFalse);
    expect(prefs.containsKey(legacy), isTrue);
    await prefs.remove(legacy);
    vault = null;
    expect(await protect(), isFalse);
    expect(vault, isNull);
    expect(prefs.getString(membership), encrypted);
  });
}
