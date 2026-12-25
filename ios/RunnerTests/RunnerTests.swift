import CoreLocation
import XCTest
@testable import Runner

final class RunnerTests: XCTestCase {
  private let cacheName = "aromemo-" + UUID().uuidString.lowercased().replacingOccurrences(
    of: "-", with: "") + ".tmp"
  private var cache: URL {
    FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
      .appendingPathComponent(cacheName)
  }
  private let sample = Data("AROMEMO1".utf8) + Data(repeating: 42, count: 65537)
  private let selected = FileManager.default.temporaryDirectory.appendingPathComponent(
    UUID().uuidString)

  override func tearDown() {
    try? FileManager.default.removeItem(at: cache)
    try? FileManager.default.removeItem(at: selected)
    super.tearDown()
  }

  func testNamesAndCardLimits() {
    XCTAssertTrue(DiaryTransfer.validName(cacheName))
    for bad in ["../" + cacheName, cacheName + "\n", cacheName.uppercased(), String(cacheName.dropLast()),
      "aromemo-" + String(repeating: "x", count: 32) + ".tmp"]
    {
      XCTAssertFalse(DiaryTransfer.validName(bad))
    }
    XCTAssertEqual(CardShare.filename("../a b-c__.png"), "a_b-c.png")
    XCTAssertEqual(CardShare.filename("향기.png"), "fragrance_diary_card.png")
    XCTAssertEqual(CardShare.filename(String(repeating: "a", count: 65)).count, 68)
    XCTAssertFalse(CardShare.validSize(0))
    XCTAssertTrue(CardShare.validSize(15 * 1024 * 1024))
    XCTAssertFalse(CardShare.validSize(15 * 1024 * 1024 + 1))
  }

  func testExportRequiresMatchingSavedBytes() throws {
    try sample.write(to: cache)
    let save = try DiaryTransfer(name: cacheName, save: true)
    defer { save.cleanup() }
    let export = try XCTUnwrap(save.export)
    XCTAssertNotNil(export.lastPathComponent.range(
      of: "^Aromemo-[0-9]{8}-[0-9]{6}[.]aromemo$", options: .regularExpression))
    XCTAssertThrowsError(try save.complete(at: export))
    try FileManager.default.moveItem(at: export, to: selected)
    try save.complete(at: selected)
    var changed = sample
    changed[changed.count - 1] ^= 1
    try changed.write(to: selected)
    XCTAssertThrowsError(try save.complete(at: selected)) {
      XCTAssertEqual($0 as? DiaryTransfer.Failure, .io)
    }
    XCTAssertEqual(try Data(contentsOf: cache), sample)
  }

  func testUnverifiableExportIsIOErrorEvenIfProviderChangedSize() throws {
    try sample.write(to: cache)
    let save = try DiaryTransfer(name: cacheName, save: true)
    defer { save.cleanup() }
    try FileManager.default.moveItem(at: XCTUnwrap(save.export), to: selected)
    let file = try FileHandle(forWritingTo: selected)
    try file.truncate(atOffset: UInt64(DiaryTransfer.limit + 1))
    try file.close()
    XCTAssertThrowsError(try save.complete(at: selected)) {
      XCTAssertEqual($0 as? DiaryTransfer.Failure, .io)
    }
  }

  func testCancelledExportCleanup() throws {
    try sample.write(to: cache)
    let save = try DiaryTransfer(name: cacheName, save: true)
    let file = try XCTUnwrap(save.export)
    save.cleanup()
    XCTAssertFalse(FileManager.default.fileExists(atPath: file.deletingLastPathComponent().path))
    XCTAssertEqual(try Data(contentsOf: cache), sample)
  }

  // 저장 위치를 고르는 동안 앱이 꺼지면 cleanup()이 불리지 않습니다.
  func testStaleExportIsRemovedOnNextLaunch() throws {
    try sample.write(to: cache)
    try sample.write(to: selected)
    let file = try XCTUnwrap(DiaryTransfer(name: cacheName, save: true).export)
    XCTAssertTrue(FileManager.default.fileExists(atPath: file.path))
    DiaryTransfer.removeStaleExports()
    XCTAssertFalse(FileManager.default.fileExists(atPath: file.deletingLastPathComponent().path))
    XCTAssertEqual(try Data(contentsOf: selected), sample)
    XCTAssertEqual(try Data(contentsOf: cache), sample)
  }

  func testCacheLinkAndRaceNeverOverwrite() throws {
    try sample.write(to: selected)
    let job = try DiaryTransfer(name: cacheName, save: false)
    try FileManager.default.createSymbolicLink(at: cache, withDestinationURL: selected)
    XCTAssertThrowsError(try DiaryTransfer(name: cacheName, save: true))
    XCTAssertThrowsError(try DiaryTransfer(name: cacheName, save: false))
    XCTAssertThrowsError(try job.complete(at: selected))
    XCTAssertEqual(try Data(contentsOf: selected), sample)
    try FileManager.default.removeItem(at: cache)
    try Data([1]).write(to: cache)
    XCTAssertThrowsError(try job.complete(at: selected))
    XCTAssertEqual(try Data(contentsOf: cache), Data([1]))
  }

  func testImportSizeAndFormat() throws {
    let job = try DiaryTransfer(name: cacheName, save: false)
    try Data("not a backup".utf8).write(to: selected)
    XCTAssertThrowsError(try job.complete(at: selected))
    XCTAssertFalse(FileManager.default.fileExists(atPath: cache.path))
    try sample.write(to: selected)
    let file = try FileHandle(forWritingTo: selected)
    defer { try? file.close() }
    XCTAssertEqual(DiaryTransfer.limit, 1_000_000_000)
    try file.truncate(atOffset: UInt64(DiaryTransfer.limit + 1))
    XCTAssertThrowsError(try job.complete(at: selected)) {
      XCTAssertEqual($0 as? DiaryTransfer.Failure, .size)
    }
    XCTAssertFalse(FileManager.default.fileExists(atPath: cache.path))
    // 예전 한도(64 MiB)를 넘는 파일도 받습니다.
    let size = 70 * 1024 * 1024
    try file.truncate(atOffset: UInt64(size))
    try job.complete(at: selected)
    XCTAssertEqual(try cache.resourceValues(forKeys: [.fileSizeKey]).fileSize, size)
  }

  // 새 앱이 만든 형식(AROMEMO2…)도 그대로 넘겨야 Dart가 앱을 업데이트하라고 안내할 수 있습니다.
  func testImportPassesNewerFormatToDart() throws {
    let job = try DiaryTransfer(name: cacheName, save: false)
    let newer = Data("AROMEMO2".utf8) + Data(repeating: 7, count: 70_000)
    try newer.write(to: selected)
    try job.complete(at: selected)
    XCTAssertEqual(try Data(contentsOf: cache), newer)
  }

  func testRegionPriority() {
    XCTAssertEqual(WeatherLocation.regionName(" 서울 ", "중구", "서울특별시"), "서울")
    XCTAssertEqual(WeatherLocation.regionName(" ", "千代田区", "東京都"), "千代田区")
    XCTAssertEqual(WeatherLocation.regionName(nil, "", "Tokyo"), "Tokyo")
    XCTAssertNil(WeatherLocation.regionName(nil, "\n", nil))
  }

  // iOS 27.3 시뮬레이터는 ja_JP로 조회해도 서울의 두 필드에 한글을 반환했습니다.
  func testUntranslatedPlacemark() {
    XCTAssertEqual(WeatherLocation.regionName("서울특별시", nil, "서울특별시", lang: "ja"), "ソウル")
    XCTAssertEqual(WeatherLocation.regionName("杉並区", nil, "東京都", lang: "ja"), "杉並区")
    XCTAssertEqual(WeatherLocation.regionName("중구", nil, "Seoul", lang: "en"), "Seoul")
    XCTAssertNil(WeatherLocation.regionName("중구", nil, nil, lang: "ja"))
  }

  private func location(age: TimeInterval) -> CLLocation {
    CLLocation(coordinate: .init(latitude: 0, longitude: 0), altitude: 0, horizontalAccuracy: 1000,
      verticalAccuracy: -1, timestamp: Date(timeIntervalSinceNow: -age))
  }

  func testSharedTimeoutRepliesOncePerCaller() {
    let batch = LocationBatch()
    var answers: [Bool?] = []
    for _ in 0..<3 { batch.wait { answers.append($0?["stale"] as? Bool) } }
    XCTAssertFalse(batch.accept(location(age: 1801)))
    batch.finish(allowed: true)
    batch.finish(allowed: false)
    XCTAssertEqual(answers, [true, true, true])
    batch.wait { answers.append($0?["stale"] as? Bool) }
    batch.finish(allowed: true)
    XCTAssertEqual(answers, [true, true, true, nil])
  }

  func testFreshReplacesOldAndDenialDiscardsCache() {
    let batch = LocationBatch()
    var answers: [Bool?] = []
    for allowed in [true, false] {
      batch.wait { answers.append($0?["stale"] as? Bool) }
      XCTAssertFalse(batch.accept(location(age: 3600)))
      XCTAssertTrue(batch.accept(location(age: 1790)))
      batch.finish(allowed: allowed)
    }
    XCTAssertEqual(answers, [false, nil])
  }

  func testGoogleSignInConfigValidation() {
    let clientID = "123456789012-sampleid.apps.googleusercontent.com"
    let reversed = "com.googleusercontent.apps.123456789012-sampleid"
    let urlTypes: [[String: Any]] = [
      ["CFBundleURLSchemes": ["kakao738a0dbccf19985a2752fd9868964992"]],
      ["CFBundleURLSchemes": [reversed.uppercased()]],
    ]

    XCTAssertEqual(GoogleSignInConfig.reversedClientIDScheme(for: clientID), reversed)
    XCTAssertNil(GoogleSignInConfig.reversedClientIDScheme(for: "invalid"))
    XCTAssertNil(GoogleSignInConfig.reversedClientIDScheme(for: "a..b.c"))

    // Valid via GoogleService-Info.plist CLIENT_ID + matching CFBundleURLSchemes
    XCTAssertTrue(GoogleSignInConfig.isConfigured(
      infoDictionary: ["CFBundleURLTypes": urlTypes],
      googleServiceProperties: ["CLIENT_ID": clientID]
    ))

    // Valid via Info.plist GIDClientID when GoogleService-Info.plist is absent
    XCTAssertTrue(GoogleSignInConfig.isConfigured(
      infoDictionary: ["GIDClientID": clientID, "CFBundleURLTypes": urlTypes],
      googleServiceProperties: nil
    ))

    // Missing URL scheme must return false to prevent GIDSignIn NSInvalidArgumentException
    XCTAssertFalse(GoogleSignInConfig.isConfigured(
      infoDictionary: ["GIDClientID": clientID, "CFBundleURLTypes": []],
      googleServiceProperties: ["CLIENT_ID": clientID]
    ))

    // Mismatched URL scheme must return false
    XCTAssertFalse(GoogleSignInConfig.isConfigured(
      infoDictionary: [
        "GIDClientID": clientID,
        "CFBundleURLTypes": [["CFBundleURLSchemes": ["com.googleusercontent.apps.other"]]],
      ],
      googleServiceProperties: ["CLIENT_ID": clientID]
    ))

    // Empty CLIENT_ID in GoogleService-Info.plist takes precedence over GIDClientID (matching plugin)
    XCTAssertFalse(GoogleSignInConfig.isConfigured(
      infoDictionary: ["GIDClientID": clientID, "CFBundleURLTypes": urlTypes],
      googleServiceProperties: ["CLIENT_ID": ""]
    ))

    // Unresolved Xcode variable must return false
    XCTAssertFalse(GoogleSignInConfig.isConfigured(
      infoDictionary: [
        "GIDClientID": "$(AROMEMO_CLIENT_ID)",
        "CFBundleURLTypes": [["CFBundleURLSchemes": ["$(AROMEMO_REVERSED_ID)"]]],
      ],
      googleServiceProperties: nil
    ))
  }

  func testNaverLoginConfigValidation() {
    let validURLTypes: [[String: Any]] = [
      ["CFBundleURLSchemes": ["AROMEMONAVER"]],
    ]
    let validInfo: [String: Any] = [
      "NidClientID": "Y7SdyT0Bv06LOIp3qCAq",
      "NidClientSecret": "sample-secret-value",
      "NidAppName": "Aromemo",
      "NidUrlScheme": "aromemonaver",
      "CFBundleURLTypes": validURLTypes,
    ]

    XCTAssertTrue(NaverLoginConfig.isConfigured(infoDictionary: validInfo))
    XCTAssertFalse(NaverLoginConfig.isConfigured(infoDictionary: nil))

    for key in ["NidClientID", "NidClientSecret", "NidAppName", "NidUrlScheme"] {
      var missing = validInfo
      missing.removeValue(forKey: key)
      XCTAssertFalse(NaverLoginConfig.isConfigured(infoDictionary: missing), "missing \(key)")

      var empty = validInfo
      empty[key] = ""
      XCTAssertFalse(NaverLoginConfig.isConfigured(infoDictionary: empty), "empty \(key)")

      var unresolved = validInfo
      unresolved[key] = "$(\(key))"
      XCTAssertFalse(NaverLoginConfig.isConfigured(infoDictionary: unresolved), "unresolved \(key)")
    }

    var spacedSecret = validInfo
    spacedSecret["NidClientSecret"] = "bad secret"
    XCTAssertFalse(NaverLoginConfig.isConfigured(infoDictionary: spacedSecret))

    var missingScheme = validInfo
    missingScheme["CFBundleURLTypes"] = []
    XCTAssertFalse(NaverLoginConfig.isConfigured(infoDictionary: missingScheme))

    var mismatchedScheme = validInfo
    mismatchedScheme["CFBundleURLTypes"] = [["CFBundleURLSchemes": ["other-scheme"]]]
    XCTAssertFalse(NaverLoginConfig.isConfigured(infoDictionary: mismatchedScheme))
  }
}
