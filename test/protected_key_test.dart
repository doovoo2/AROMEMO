import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/billing/billing_cache.dart';
import 'package:fragrance_diary/core/secure_storage_codec.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const legacy = '_mfd_sec_k1';
  const membership = BillingCache.proKey;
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
    await BillingCache(prefs, testStore: false).savePro(null, const ProState());
    expect(prefs.getString(membership), encrypted);
    expect(await protect(), isTrue);
    expect(SecureStorageCodec.decryptString(prefs, encrypted), 'user');
  });

  test('키가 충돌하면 새 키를 만들지 않고 잠근다', () async {
    final encrypted = SecureStorageCodec.encryptString(prefs, 'user');
    await prefs.setString(membership, encrypted);
    vault = base64UrlEncode(List.filled(32, 0));
    expect(await protect(), isFalse);
    expect(prefs.containsKey(legacy), isTrue);
    expect(prefs.getString(membership), encrypted);
  });

  test('키체인을 읽지 못하면(기기 잠김 등) 캐시와 키를 건드리지 않고 잠근다', () async {
    SharedPreferences.setMockInitialValues({
      membership: 'mfd_enc_v1:AAAA',
      '_mfd_sec_protected_v1': true,
    });
    prefs = await SharedPreferences.getInstance();
    var writes = 0;
    final ok = await SecureStorageCodec.protectDeviceKey(
      prefs,
      read: () async => throw StateError('interaction not allowed'),
      write: (_) async => writes++,
    );
    expect(ok, isFalse);
    expect(SecureStorageCodec.locked(prefs), isTrue);
    expect(writes, 0);
    expect(prefs.getString(membership), 'mfd_enc_v1:AAAA');
  });

  test('키가 없어졌으면 풀 수 없는 캐시만 지우고 새 키로 연다', () async {
    SharedPreferences.setMockInitialValues({
      membership: 'mfd_enc_v1:AAAA',
      'remote_catalog_cache_test': 'mfd_enc_v1:BBBB',
      'app_lang_v1': 'ko',
      '_mfd_sec_protected_v1': true,
    });
    prefs = await SharedPreferences.getInstance();
    expect(await protect(), isTrue);
    expect(SecureStorageCodec.locked(prefs), isFalse);
    expect(base64Url.decode(vault!), hasLength(32));
    expect(prefs.containsKey(membership), isFalse);
    expect(prefs.containsKey('remote_catalog_cache_test'), isFalse);
    expect(prefs.getString('app_lang_v1'), 'ko');
    expect(BillingCache(prefs, testStore: false).readPro(null).isPro, isFalse);
  });

  test('기기 키로는 다시 받을 수 있는 캐시만 암호화한다', () {
    // 키가 없어지면 암호문을 지우므로, 기록처럼 잃으면 안 되는 값을 이 키로 암호화하면 안 된다.
    final users = <String>[
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>())
        if (f.path.endsWith('.dart') &&
            !f.path.endsWith('secure_storage_codec.dart') &&
            f.readAsStringSync().contains('SecureStorageCodec.encrypt'))
          f.path.replaceAll(r'\', '/'),
    ]..sort();
    expect(users, [
      'lib/core/billing/billing_cache.dart',
      'lib/data/remote_catalog_repository.dart',
    ]);
  });
}
