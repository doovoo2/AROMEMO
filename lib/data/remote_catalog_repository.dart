import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/secure_storage_codec.dart';

/// 핵심 향수 DB 및 추천 알고리즘의 백엔드 API 분리 설정.
///
/// 배포 시 `--dart-define=MFD_API_BASE_URL=https://api.example.com` 및
/// `--dart-define=MFD_API_SIGNING_KEY=...`로 주입하며,
/// 미설정 시에는 암호화된 로컬 캐시와 오프라인 카탈로그로 안전하게 폴백합니다.
class CatalogApiConfig {
  const CatalogApiConfig({
    this.baseUrl = const String.fromEnvironment('MFD_API_BASE_URL'),
    this.signingKey = const String.fromEnvironment('MFD_API_SIGNING_KEY'),
    this.cacheTtl = const Duration(hours: 24),
  });

  final String baseUrl;
  final String signingKey;
  final Duration cacheTtl;

  /// 원격 API는 반드시 HTTPS + 유효한 호스트(자격증명 없음)일 때만 활성화합니다.
  bool get isRemoteEnabled {
    final uri = Uri.tryParse(baseUrl.trim());
    return uri != null &&
        uri.scheme.toLowerCase() == 'https' &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty;
  }

  /// 백엔드 요청 서명 헤더를 생성합니다(리플레이 방지 타임스탬프 + HMAC-SHA256).
  Map<String, String> buildSignedHeaders({
    required String method,
    required String path,
    String body = '',
    DateTime? now,
    String? bearerToken,
  }) {
    final ts = ((now ?? DateTime.now().toUtc()).millisecondsSinceEpoch ~/ 1000).toString();
    final bodyHash = SecureStorageCodec.sha256Hex(body);
    final canonical = '${method.toUpperCase()}\n$path\n$ts\n$bodyHash';
    final sig = signingKey.isEmpty
        ? ''
        : SecureStorageCodec.hmacSha256Hex(utf8.encode(signingKey), utf8.encode(canonical));
    return {
      'Accept': 'application/json',
      'X-MFD-Timestamp': ts,
      if (sig.isNotEmpty) 'X-MFD-Signature': sig,
      if (bearerToken != null && bearerToken.isNotEmpty) 'Authorization': 'Bearer $bearerToken',
    };
  }
}

/// 서버에서 내려받은 카탈로그·추천 결과를 평문이 아닌 암호화 상태로 로컬에 보관합니다.
class EncryptedCatalogCache {
  const EncryptedCatalogCache(this._prefs);

  static const _catalogCacheKey = 'mfd_remote_catalog_cache_v1';
  static const _recommendCacheKey = 'mfd_remote_rec_cache_v1';

  final SharedPreferences _prefs;

  void saveCatalogPayload(Map<String, dynamic> payload, {DateTime? now}) {
    if (SecureStorageCodec.locked(_prefs)) return;
    final envelope = {
      'saved_at': (now ?? DateTime.now().toUtc()).toIso8601String(),
      'payload': payload,
    };
    final encrypted = SecureStorageCodec.encryptString(_prefs, jsonEncode(envelope));
    _prefs.setString(_catalogCacheKey, encrypted);
  }

  Map<String, dynamic>? loadCatalogPayload({Duration maxAge = const Duration(hours: 24)}) {
    return _loadEnvelope(_catalogCacheKey, maxAge: maxAge);
  }

  void saveRecommendationPayload(Map<String, dynamic> payload, {DateTime? now}) {
    if (SecureStorageCodec.locked(_prefs)) return;
    final envelope = {
      'saved_at': (now ?? DateTime.now().toUtc()).toIso8601String(),
      'payload': payload,
    };
    final encrypted = SecureStorageCodec.encryptString(_prefs, jsonEncode(envelope));
    _prefs.setString(_recommendCacheKey, encrypted);
  }

  Map<String, dynamic>? loadRecommendationPayload({Duration maxAge = const Duration(hours: 6)}) {
    return _loadEnvelope(_recommendCacheKey, maxAge: maxAge);
  }

  void clear() {
    _prefs.remove(_catalogCacheKey);
    _prefs.remove(_recommendCacheKey);
  }

  Map<String, dynamic>? _loadEnvelope(String key, {required Duration maxAge}) {
    final raw = _prefs.getString(key);
    final decrypted = SecureStorageCodec.decryptString(_prefs, raw);
    if (decrypted == null || decrypted.isEmpty) return null;
    try {
      final map = jsonDecode(decrypted);
      if (map is! Map) return null;
      final savedAt = DateTime.tryParse(map['saved_at'] as String? ?? '');
      if (savedAt != null && DateTime.now().toUtc().difference(savedAt) > maxAge) {
        return null;
      }
      final payload = map['payload'];
      return payload is Map ? Map<String, dynamic>.from(payload) : null;
    } catch (_) {
      return null;
    }
  }
}

/// 원격 카탈로그·추천 API와 암호화 로컬 캐시를 연결하는 리포지토리.
///
/// 서버 API(`MFD_API_BASE_URL`)가 연결되면:
/// - `GET /v1/catalog` → 최신 향수 DB & 에셋 버전 동기화 (암호화 캐시 저장)
/// - `POST /v1/recommendations/weather` → 날씨·계절·선호 노트 기반 서버 추천 호출
///
/// **지금은 서버로 보내는 코드가 없습니다**(캐시와 서명 헤더만 있음). 나중에 서버 추천을 붙이더라도
/// **위도·경도는 절대 보내지 않습니다.** 보낼 수 있는 것은 기온·습도·날씨 종류·계절 같은 날씨 값뿐입니다.
/// 좌표가 운영자 서버로 가는 순간 위치기반서비스사업 신고 대상이 됩니다
/// (`docs/PHASE1_FOLLOWUP_2026-12-08.md` 11장, `test/location_privacy_test.dart`).
class RemoteCatalogRepository {
  const RemoteCatalogRepository({required this.config, required this.cache});

  final CatalogApiConfig config;
  final EncryptedCatalogCache cache;

  bool get isRemoteConfigured => config.isRemoteEnabled;

  /// 유효한 암호화 로컬 캐시에서 카탈로그 페이로드를 읽습니다.
  Map<String, dynamic>? readCachedCatalog() => cache.loadCatalogPayload(maxAge: config.cacheTtl);

  /// 서버에서 받은 카탈로그 페이로드를 암호화해 저장합니다.
  void writeCachedCatalog(Map<String, dynamic> payload, {DateTime? now}) =>
      cache.saveCatalogPayload(payload, now: now);

  /// 유효한 암호화 로컬 캐시에서 추천 페이로드를 읽습니다.
  Map<String, dynamic>? readCachedRecommendation() => cache.loadRecommendationPayload();

  /// 서버 추천 응답을 암호화해 저장합니다.
  void writeCachedRecommendation(Map<String, dynamic> payload, {DateTime? now}) =>
      cache.saveRecommendationPayload(payload, now: now);
}
