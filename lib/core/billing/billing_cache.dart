import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../data/pro_membership.dart';
import '../secure_storage_codec.dart';

class BillingCache {
  BillingCache(this._prefs, {required this.testStore});

  static const legacyKey = 'pro_membership_v1';
  static const idKey = 'billing_id_v1';
  static const proKey = 'pro_entitlement_v2';
  static const linkKey = 'billing_link_v1';

  final SharedPreferences _prefs;
  final bool testStore;

  static bool validId(String? value) =>
      value != null && RegExp(r'^am_[0-9a-f]{32}$').hasMatch(value);

  Map<String, dynamic>? _read(String key) {
    try {
      final value = _prefs.getString(key);
      // 새 키에는 구버전 평문 호환이 필요 없다.
      if (value == null || !value.startsWith(SecureStorageCodec.prefix)) return null;
      final raw = SecureStorageCodec.decryptString(_prefs, value);
      return raw == null ? null : jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  Future<void> _write(String key, Map<String, Object?> data) async {
    if (SecureStorageCodec.locked(_prefs)) return;
    try {
      await _prefs.setString(key, SecureStorageCodec.encryptString(_prefs, jsonEncode(data)));
    } catch (_) {
      // 캐시 쓰기 실패가 결제 결과를 바꾸지 않는다.
    }
  }

  Future<void> _remove(String key) async {
    try {
      if (_prefs.containsKey(key)) await _prefs.remove(key);
    } catch (_) {}
  }

  Future<void> removeLegacy() => _remove(legacyKey);

  Future<void> clearAccount() async {
    await Future.wait([_remove(idKey), _remove(proKey), clearLink()]);
  }

  /// 게스트로 산 PRO를 [uid] 계정에 잇는 일이 남았는지. 잇다가 앱을 꺼도 다음에 켤 때 이어 갑니다.
  /// PRO인지는 이 값으로 정하지 않습니다(스토어 응답을 기다립니다).
  bool linkPending(String? uid) => uid != null && _read(linkKey)?['uid'] == uid;

  Future<void> saveLink(String uid) => _write(linkKey, {'uid': uid});

  Future<void> clearLink() => _remove(linkKey);

  String? idFor(String uid) {
    final data = _read(idKey);
    final id = data?['billingId'];
    return data?['uid'] == uid && id is String && validId(id) ? id : null;
  }

  Future<void> saveId(String uid, String id) => _write(idKey, {'uid': uid, 'billingId': id});

  // 동일 기기의 다른 계정과 Test Store에서 얻은 권한을 구분한다.
  ProState readPro(String? uid) {
    final data = _read(proKey);
    if (data == null ||
        !data.containsKey('uid') ||
        data['uid'] != uid ||
        data['testStore'] != testStore) {
      return const ProState();
    }
    final product = data['productId'];
    final since = data['since'];
    final raw = data['expiresAt'];
    final expiry = raw is String ? DateTime.tryParse(raw) : null;
    final renewing =
        data['willRenew'] == true &&
        ProState(active: true, expiresAt: expiry, willRenew: true).awaitingRenewal;
    final active =
        data['active'] == true &&
        product is String &&
        product.isNotEmpty &&
        (raw == null
            ? ProPlan.fromProduct(product) == ProPlan.lifetime
            : renewing || expiry != null && expiry.isAfter(DateTime.now()));
    return ProState(
      active: active,
      willRenew: renewing ? true : null,
      productId: product is String ? product : null,
      expiresAt: expiry,
      since: since is String ? DateTime.tryParse(since) : null,
      store: BillingStore.fromName(data['store'] as String?),
      source: ProSource.cache,
    );
  }

  Future<void> savePro(String? uid, ProState pro) => _write(proKey, {
    'uid': uid,
    'testStore': testStore,
    'active': pro.isPro,
    'productId': pro.productId,
    'expiresAt': pro.expiresAt?.toUtc().toIso8601String(),
    'willRenew': pro.willRenew,
    'since': pro.since?.toUtc().toIso8601String(),
    'store': pro.store.name,
  });
}
