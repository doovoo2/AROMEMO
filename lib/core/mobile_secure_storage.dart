import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// 모바일 기기 키를 보관하는 보안 저장소 설정.
///
/// - Android: 오류 시 기존 키를 임의로 초기화하지 않습니다(`resetOnError: false`).
/// - iOS: 첫 잠금 해제 후 이 기기에서만 읽을 수 있고(`first_unlock_this_device`),
///   iCloud 키체인 동기화(`synchronizable: false`)와 타 기기 마이그레이션에서 제외합니다.
const mobileDeviceKeyAndroidOptions = AndroidOptions(resetOnError: false);

const mobileDeviceKeyIosOptions = IOSOptions(
  accessibility: KeychainAccessibility.first_unlock_this_device,
  synchronizable: false,
);

const mobileDeviceKeyVault = FlutterSecureStorage(
  aOptions: mobileDeviceKeyAndroidOptions,
  iOptions: mobileDeviceKeyIosOptions,
);
