import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

/// 로컬 저장소(SharedPreferences)의 민감 데이터(PRO 멤버십·캐시 등)를
/// 기기별 무작위 256비트 키 + SHA-256 CTR 스트림 암호화 + HMAC-SHA256 무결성 검증으로
/// 보호하는 순수 Dart 암호화 코덱입니다.
///
/// - 저장 포맷: `mfd_enc_v1:<base64url(nonce16 || ciphertext || mac32)>`
/// - 하위 호환: 예전 평문 JSON(`mfd_enc_v1:` 접두사 없음)은 그대로 읽고,
///   다음 저장 시 자동으로 암호화 포맷으로 전환됩니다.
/// - 변조 감지: MAC이 일치하지 않으면 `null`을 반환해 변조된 데이터를 거부합니다.
/// - 이 키로는 서버에서 다시 받을 수 있는 캐시만 암호화합니다. 키가 없어지면 캐시를 지우고
///   새 키를 만들기 때문입니다(`test/protected_key_test.dart`가 사용처를 지킵니다).
class SecureStorageCodec {
  SecureStorageCodec._();

  static const prefix = 'mfd_enc_v1:';
  static const _deviceKeyPref = '_mfd_sec_k1';
  static const _migrated = '_mfd_sec_protected_v1';
  static final _keys = Expando<Uint8List>();
  static final _locked = Expando<bool>();

  static bool locked(SharedPreferences prefs) => _locked[prefs] == true;

  static Uint8List _decodeKey(String value) {
    final bytes = base64Url.decode(value);
    if (bytes.length != 32) throw const FormatException('Invalid key size');
    return bytes;
  }

  static Uint8List _newKey() => Uint8List.fromList(List.generate(32, (_) => _rng.nextInt(256)));

  /// 모바일에서 ProviderScope를 열기 전에 실행합니다. 암호문 형식과 기존 키를 유지합니다.
  static Future<bool> protectDeviceKey(
    SharedPreferences prefs, {
    required Future<String?> Function() read,
    required Future<void> Function(String) write,
  }) async {
    _locked[prefs] = true;
    try {
      final old = prefs.getString(_deviceKeyPref);
      final stored = await read();
      if (stored != null && old != null && old != stored) return false;
      if (stored == null && old == null) {
        // 읽기 오류가 아니라 키가 '없음'으로 확인된 경우입니다. 새 iPhone으로 옮기면
        // 이 기기 전용 키는 넘어오지 않고 설정만 넘어옵니다. 이 키로는 다시 받을 수 있는
        // 캐시(PRO 상태·향수 목록)만 암호화하므로, 풀 수 없게 된 캐시를 지우고 새 키로 시작합니다.
        for (final k in prefs.getKeys().toList()) {
          final v = prefs.get(k);
          if (v is String && v.startsWith(prefix) && !await prefs.remove(k)) return false;
        }
      }
      final encoded = stored ?? old ?? base64UrlEncode(_newKey());
      final bytes = _decodeKey(encoded);
      if (stored == null) {
        await write(encoded);
        if (await read() != encoded) return false;
      }
      if (prefs.getBool(_migrated) != true && !await prefs.setBool(_migrated, true)) return false;
      if (old != null && !await prefs.remove(_deviceKeyPref)) return false;
      _keys[prefs] = bytes;
      _locked[prefs] = false;
      return true;
    } catch (_) {
      return false;
    }
  }

  static const _nonceLen = 16;
  static const _macLen = 32;

  /// 앱 도메인 솔트(기기 키와 결합해 암호화 키와 MAC 키를 분리 파생합니다).
  static final _encDomain = utf8.encode('mfd.local.enc.v1');
  static final _macDomain = utf8.encode('mfd.local.mac.v1');

  // 보안 난수를 제공할 수 없는 기기에서는 예측 가능한 키로 대체하지 않습니다.
  static final Random _rng = Random.secure();

  /// 모바일은 검증한 키만 사용합니다. 웹과 단위 테스트는 종전 저장 방식을 유지합니다.
  static Uint8List _deviceKey(SharedPreferences prefs) {
    final protected = _keys[prefs];
    if (locked(prefs) || (protected == null && prefs.getBool(_migrated) == true)) {
      throw StateError('Device key unavailable');
    }
    if (protected != null) return protected;
    final existing = prefs.getString(_deviceKeyPref);
    if (existing != null) return _decodeKey(existing);
    final fresh = _newKey();
    prefs.setString(_deviceKeyPref, base64UrlEncode(fresh));
    return fresh;
  }

  /// 평문을 암호화해 `mfd_enc_v1:...` 문자열로 반환합니다.
  static String encryptString(SharedPreferences prefs, String plaintext) {
    return encryptWithKey(_deviceKey(prefs), plaintext);
  }

  /// 저장된 문자열을 복호화합니다.
  /// - `mfd_enc_v1:`으로 시작하면 복호화 + HMAC 검증(변조 시 `null`).
  /// - 평문(이전 버전 저장본)이면 그대로 반환합니다.
  static String? decryptString(SharedPreferences prefs, String? stored) {
    if (stored == null || locked(prefs)) return null;
    if (!stored.startsWith(prefix)) return stored;
    try {
      return decryptWithKey(_deviceKey(prefs), stored);
    } catch (_) {
      return null;
    }
  }

  /// 지정된 32바이트 키로 암호화합니다(단위 테스트·외부 키스토어 연동용).
  static String encryptWithKey(Uint8List masterKey, String plaintext, {Uint8List? nonceOverride}) {
    final encKey = hmacSha256(masterKey, _encDomain);
    final macKey = hmacSha256(masterKey, _macDomain);

    final nonce = nonceOverride ?? Uint8List(_nonceLen);
    if (nonceOverride == null) {
      for (var i = 0; i < _nonceLen; i++) {
        nonce[i] = _rng.nextInt(256);
      }
    }

    final plainBytes = Uint8List.fromList(utf8.encode(plaintext));
    final cipherBytes = _xorKeystream(encKey, nonce, plainBytes);

    final macInput = Uint8List(_nonceLen + cipherBytes.length)
      ..setRange(0, _nonceLen, nonce)
      ..setRange(_nonceLen, _nonceLen + cipherBytes.length, cipherBytes);
    final mac = hmacSha256(macKey, macInput);

    final out = Uint8List(_nonceLen + cipherBytes.length + _macLen)
      ..setRange(0, _nonceLen, nonce)
      ..setRange(_nonceLen, _nonceLen + cipherBytes.length, cipherBytes)
      ..setRange(_nonceLen + cipherBytes.length, _nonceLen + cipherBytes.length + _macLen, mac);
    return '$prefix${base64UrlEncode(out)}';
  }

  /// 지정된 32바이트 키로 복호화하고 HMAC 무결성을 검증합니다.
  static String? decryptWithKey(Uint8List masterKey, String stored) {
    if (!stored.startsWith(prefix)) return stored;
    try {
      final raw = base64Url.decode(stored.substring(prefix.length));
      if (raw.length < _nonceLen + _macLen) return null;

      final nonce = raw.sublist(0, _nonceLen);
      final cipherEnd = raw.length - _macLen;
      final cipherBytes = raw.sublist(_nonceLen, cipherEnd);
      final providedMac = raw.sublist(cipherEnd);

      final macKey = hmacSha256(masterKey, _macDomain);
      final expectedMac = hmacSha256(macKey, raw.sublist(0, cipherEnd));
      if (!_constantTimeEquals(providedMac, expectedMac)) return null;

      final encKey = hmacSha256(masterKey, _encDomain);
      final plainBytes = _xorKeystream(encKey, nonce, cipherBytes);
      return utf8.decode(plainBytes);
    } catch (_) {
      return null;
    }
  }

  static Uint8List _xorKeystream(Uint8List encKey, Uint8List nonce, Uint8List input) {
    final out = Uint8List(input.length);
    var offset = 0;
    var counter = 0;
    final blockInput = Uint8List(_nonceLen + 4)..setRange(0, _nonceLen, nonce);
    while (offset < input.length) {
      blockInput[_nonceLen] = (counter >> 24) & 0xff;
      blockInput[_nonceLen + 1] = (counter >> 16) & 0xff;
      blockInput[_nonceLen + 2] = (counter >> 8) & 0xff;
      blockInput[_nonceLen + 3] = counter & 0xff;
      final stream = hmacSha256(encKey, blockInput);
      final take = min(stream.length, input.length - offset);
      for (var i = 0; i < take; i++) {
        out[offset + i] = input[offset + i] ^ stream[i];
      }
      offset += take;
      counter++;
    }
    return out;
  }

  static bool _constantTimeEquals(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  /// HMAC-SHA256 (RFC 2104)
  static Uint8List hmacSha256(List<int> key, List<int> message) {
    const blockSize = 64;
    final keyBytes = key.length > blockSize ? sha256(key) : Uint8List.fromList(key);
    final oKeyPad = Uint8List(blockSize);
    final iKeyPad = Uint8List(blockSize);
    for (var i = 0; i < blockSize; i++) {
      final kb = i < keyBytes.length ? keyBytes[i] : 0;
      oKeyPad[i] = kb ^ 0x5c;
      iKeyPad[i] = kb ^ 0x36;
    }
    final inner = Uint8List(blockSize + message.length)
      ..setRange(0, blockSize, iKeyPad)
      ..setRange(blockSize, blockSize + message.length, message);
    final innerHash = sha256(inner);
    final outer = Uint8List(blockSize + innerHash.length)
      ..setRange(0, blockSize, oKeyPad)
      ..setRange(blockSize, blockSize + innerHash.length, innerHash);
    return sha256(outer);
  }

  /// HMAC-SHA256 결과를 소문자 16진수 문자열로 반환합니다(API 요청 서명용).
  static String hmacSha256Hex(List<int> key, List<int> message) => _toHex(hmacSha256(key, message));

  /// SHA-256 해시를 소문자 16진수 문자열로 반환합니다.
  static String sha256Hex(String input) => _toHex(sha256(utf8.encode(input)));

  static String _toHex(Uint8List bytes) {
    final sb = StringBuffer();
    for (final b in bytes) {
      sb.write(b.toRadixString(16).padLeft(2, '0'));
    }
    return sb.toString();
  }

  /// 순수 Dart SHA-256 (FIPS 180-4).
  static Uint8List sha256(List<int> data) {
    const k = <int>[
      0x428a2f98,
      0x71374491,
      0xb5c0fbcf,
      0xe9b5dba5,
      0x3956c25b,
      0x59f111f1,
      0x923f82a4,
      0xab1c5ed5,
      0xd807aa98,
      0x12835b01,
      0x243185be,
      0x550c7dc3,
      0x72be5d74,
      0x80deb1fe,
      0x9bdc06a7,
      0xc19bf174,
      0xe49b69c1,
      0xefbe4786,
      0x0fc19dc6,
      0x240ca1cc,
      0x2de92c6f,
      0x4a7484aa,
      0x5cb0a9dc,
      0x76f988da,
      0x983e5152,
      0xa831c66d,
      0xb00327c8,
      0xbf597fc7,
      0xc6e00bf3,
      0xd5a79147,
      0x06ca6351,
      0x14292967,
      0x27b70a85,
      0x2e1b2138,
      0x4d2c6dfc,
      0x53380d13,
      0x650a7354,
      0x766a0abb,
      0x81c2c92e,
      0x92722c85,
      0xa2bfe8a1,
      0xa81a664b,
      0xc24b8b70,
      0xc76c51a3,
      0xd192e819,
      0xd6990624,
      0xf40e3585,
      0x106aa070,
      0x19a4c116,
      0x1e376c08,
      0x2748774c,
      0x34b0bcb5,
      0x391c0cb3,
      0x4ed8aa4a,
      0x5b9cca4f,
      0x682e6ff3,
      0x748f82ee,
      0x78a5636f,
      0x84c87814,
      0x8cc70208,
      0x90befffa,
      0xa4506ceb,
      0xbef9a3f7,
      0xc67178f2,
    ];

    var h0 = 0x6a09e667;
    var h1 = 0xbb67ae85;
    var h2 = 0x3c6ef372;
    var h3 = 0xa54ff53a;
    var h4 = 0x510e527f;
    var h5 = 0x9b05688c;
    var h6 = 0x1f83d9ab;
    var h7 = 0x5be0cd19;

    final bitLen = data.length * 8;
    final padLen = ((data.length + 9 + 63) ~/ 64) * 64;
    final padded = Uint8List(padLen)..setRange(0, data.length, data);
    padded[data.length] = 0x80;
    final bd = ByteData.sublistView(padded);
    // 64-bit big-endian bit length (high 32 + low 32 for JS/Web compatibility).
    bd.setUint32(padLen - 8, (bitLen ~/ 0x100000000) & 0xffffffff, Endian.big);
    bd.setUint32(padLen - 4, bitLen & 0xffffffff, Endian.big);

    final w = Uint32List(64);
    int rotr(int x, int n) => ((x >>> n) | (x << (32 - n))) & 0xffffffff;

    for (var offset = 0; offset < padLen; offset += 64) {
      for (var i = 0; i < 16; i++) {
        w[i] = bd.getUint32(offset + i * 4, Endian.big);
      }
      for (var i = 16; i < 64; i++) {
        final s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >>> 3);
        final s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >>> 10);
        w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xffffffff;
      }

      var a = h0, b = h1, c = h2, d = h3, e = h4, f = h5, g = h6, h = h7;
      for (var i = 0; i < 64; i++) {
        final s1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25);
        final ch = (e & f) ^ ((~e & 0xffffffff) & g);
        final temp1 = (h + s1 + ch + k[i] + w[i]) & 0xffffffff;
        final s0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22);
        final maj = (a & b) ^ (a & c) ^ (b & c);
        final temp2 = (s0 + maj) & 0xffffffff;

        h = g;
        g = f;
        f = e;
        e = (d + temp1) & 0xffffffff;
        d = c;
        c = b;
        b = a;
        a = (temp1 + temp2) & 0xffffffff;
      }

      h0 = (h0 + a) & 0xffffffff;
      h1 = (h1 + b) & 0xffffffff;
      h2 = (h2 + c) & 0xffffffff;
      h3 = (h3 + d) & 0xffffffff;
      h4 = (h4 + e) & 0xffffffff;
      h5 = (h5 + f) & 0xffffffff;
      h6 = (h6 + g) & 0xffffffff;
      h7 = (h7 + h) & 0xffffffff;
    }

    final digest = Uint8List(32);
    final outBd = ByteData.sublistView(digest);
    outBd.setUint32(0, h0, Endian.big);
    outBd.setUint32(4, h1, Endian.big);
    outBd.setUint32(8, h2, Endian.big);
    outBd.setUint32(12, h3, Endian.big);
    outBd.setUint32(16, h4, Endian.big);
    outBd.setUint32(20, h5, Endian.big);
    outBd.setUint32(24, h6, Endian.big);
    outBd.setUint32(28, h7, Endian.big);
    return digest;
  }
}
