import CryptoKit
import Foundation

/// 파일 앱에 전달하는 것은 Dart가 암호화한 AROMEMO1 파일뿐입니다.
struct DiaryTransfer {
  enum Failure: String, Error {
    case invalid, picker, io, size
  }

  /// `DiaryArchive.maxBytes`와 같아야 합니다.
  static let limit = 1000 * 1000 * 1000
  private static let stagePrefix = "aromemo-export-"
  let cache: URL
  let export: URL?
  private let expected: SHA256.Digest?

  static func validName(_ name: String) -> Bool {
    name.utf8.count == 44 && name.range(
      of: "^aromemo-[0-9a-f]{32}[.]tmp$", options: .regularExpression
    ) != nil
  }

  init(name: String, save: Bool) throws {
    guard Self.validName(name) else { throw Failure.invalid }
    let fm = FileManager.default
    // path_provider_foundation.getTemporaryPath()는 NSCachesDirectory를 사용합니다.
    let directory = try fm.url(
      for: .cachesDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
    cache = directory.appendingPathComponent(name, isDirectory: false)
    guard save else {
      var info = stat()
      guard lstat(cache.path, &info) != 0, errno == ENOENT else { throw Failure.invalid }
      export = nil
      expected = nil
      return
    }

    // 파일 앱은 이 사본을 이동합니다. Dart가 관리하는 원본은 건드리지 않습니다.
    let stage = fm.temporaryDirectory.appendingPathComponent(
      Self.stagePrefix + UUID().uuidString, isDirectory: true)
    try fm.createDirectory(at: stage, withIntermediateDirectories: false)
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "yyyyMMdd-HHmmss"
    let file = stage.appendingPathComponent("Aromemo-\(formatter.string(from: Date())).aromemo")
    do {
      expected = try Self.stream(cache, to: file, sourceIsCache: true)
      export = file
    } catch {
      try? fm.removeItem(at: stage)
      throw error
    }
  }

  /// 저장 위치를 고르는 동안 앱이 꺼져 남은 사본을 지웁니다. 앱을 열 때 첫 요청보다 먼저 부릅니다.
  static func removeStaleExports() {
    let fm = FileManager.default
    let names = (try? fm.contentsOfDirectory(atPath: fm.temporaryDirectory.path)) ?? []
    for name in names where name.hasPrefix(stagePrefix) {
      try? fm.removeItem(at: fm.temporaryDirectory.appendingPathComponent(name))
    }
  }

  func cleanup() {
    if let export { try? FileManager.default.removeItem(at: export.deletingLastPathComponent()) }
  }

  func complete(at selected: URL) throws {
    guard selected.isFileURL else { throw Failure.picker }
    let scoped = selected.startAccessingSecurityScopedResource()
    defer { if scoped { selected.stopAccessingSecurityScopedResource() } }
    if try selected.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey])
      .ubiquitousItemDownloadingStatus == .notDownloaded
    {
      try FileManager.default.startDownloadingUbiquitousItem(at: selected)
    }

    // 공급자가 실제 파일을 내려받을 때까지 백그라운드에서 조율합니다.
    var coordinationError: NSError?
    var outcome: Result<Void, Error>?
    NSFileCoordinator().coordinate(readingItemAt: selected, error: &coordinationError) { url in
      outcome = Result {
        if let expected {
          // 저장 결과를 확인할 수 없으면 원인과 관계없이 io입니다. size는 가져오기 한도입니다.
          guard url.standardizedFileURL != export?.standardizedFileURL,
            (try? Self.stream(url)) == expected
          else { throw Failure.io }
        } else {
          _ = try Self.stream(url, to: cache)
        }
      }
    }
    guard coordinationError == nil, let outcome else { throw Failure.io }
    try outcome.get()
  }

  /// 심볼릭 링크를 따라가지 않고, 대상 경로가 중간에 생겨도 덮어쓰지 않습니다.
  private static func stream(_ source: URL, to target: URL? = nil, sourceIsCache: Bool = false)
    throws -> SHA256.Digest
  {
    let badSource: Failure = sourceIsCache ? .invalid : .io
    let fd = open(source.path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK)
    guard fd >= 0 else { throw badSource }
    let input = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
    defer { try? input.close() }
    var info = stat()
    guard fstat(fd, &info) == 0, (info.st_mode & S_IFMT) == S_IFREG,
      !sourceIsCache || info.st_nlink == 1, info.st_size > 0
    else { throw badSource }
    guard info.st_size <= limit else { throw sourceIsCache ? Failure.invalid : Failure.size }
    // 뒤의 한 자리는 형식 버전입니다. 새 앱이 만든 파일이면 Dart가 업데이트하라고 안내합니다.
    let magic = Data("AROMEMO".utf8)
    guard try input.read(upToCount: magic.count) == magic else {
      throw target == nil ? Failure.io : Failure.invalid
    }
    var output: FileHandle?
    if let target {
      let fd = open(target.path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW, 0o600)
      guard fd >= 0 else { throw errno == EEXIST ? Failure.invalid : Failure.io }
      output = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
    }
    do {
      var hash = SHA256()
      var count = 0
      var block = magic
      while !block.isEmpty {
        count += block.count
        guard count <= limit else { throw Failure.size }
        hash.update(data: block)
        try output?.write(contentsOf: block)
        block = try input.read(upToCount: 64 * 1024) ?? Data()
      }
      try output?.close()
      guard count == info.st_size else { throw Failure.io }
      return hash.finalize()
    } catch {
      try? output?.close()
      if let target { try? FileManager.default.removeItem(at: target) }
      throw error
    }
  }
}
