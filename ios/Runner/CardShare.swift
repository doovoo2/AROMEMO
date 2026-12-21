import Flutter
import UIKit

/// 시스템 창을 이미 띄웠거나 Flutter 화면이 보이지 않으면 새 창을 열지 않습니다.
@MainActor
enum NativePresentation {
  private static var presenting: UIViewController?

  static var presenter: UIViewController? {
    guard presenting == nil,
      let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
        .first(where: { $0.activationState == .foregroundActive }),
      let root = scene.keyWindow?.rootViewController as? FlutterViewController,
      root.viewIfLoaded?.window != nil, root.presentedViewController == nil,
      !root.isBeingDismissed, !root.isBeingPresented
    else { return nil }
    return root
  }

  static func show(_ sheet: UIViewController, from root: UIViewController,
    completion: @escaping (Bool) -> Void)
  {
    // 파일 앱은 present가 돌아온 뒤에야 창을 연결하기도 합니다. 완료 콜백을 먼저 기다립니다.
    presenting = sheet
    func finish(_ shown: Bool) {
      guard presenting === sheet else { return }
      presenting = nil
      completion(shown)
    }
    root.present(sheet, animated: true) { finish(true) }
    // UIKit이 전환 중 요청을 무시하면 완료 콜백도 오지 않습니다.
    DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
      finish(sheet.presentingViewController != nil || sheet.viewIfLoaded?.window != nil)
    }
  }
}

enum CardShare {
  static func filename(_ name: String) -> String {
    let stem = name.hasSuffix(".png") ? String(name.dropLast(4)) : name
    let safe = stem.replacingOccurrences(
      of: "[^a-zA-Z0-9_-]", with: "_", options: .regularExpression
    ).trimmingCharacters(in: CharacterSet(charactersIn: "_")).prefix(64)
    return (safe.isEmpty ? "fragrance_diary_card" : String(safe)) + ".png"
  }

  static func validSize(_ count: Int) -> Bool {
    (1...15 * 1024 * 1024).contains(count)
  }

  @MainActor
  static func share(_ args: [String: Any], result: @escaping FlutterResult) {
    guard let bytes = (args["bytes"] as? FlutterStandardTypedData)?.data,
      validSize(bytes.count), NativePresentation.presenter != nil
    else {
      result(false)
      return
    }
    let name = filename(args["filename"] as? String ?? "")
    let text = args["text"] as? String ?? ""
    DispatchQueue.global(qos: .userInitiated).async {
      let url = try? write(bytes, name: name)
      DispatchQueue.main.async {
        guard let url, let root = NativePresentation.presenter else {
          result(false)
          return
        }
        var items: [Any] = [url]
        if !text.isEmpty { items.append(text) }
        let sheet = UIActivityViewController(activityItems: items, applicationActivities: nil)
        if let popover = sheet.popoverPresentationController {
          popover.sourceView = root.view
          let bounds = root.view.bounds
          popover.sourceRect = CGRect(x: bounds.midX, y: bounds.midY, width: 1, height: 1)
          popover.permittedArrowDirections = []
        }
        NativePresentation.show(sheet, from: root) { result($0) }
      }
    }
  }

  private static func write(_ bytes: Data, name: String) throws -> URL {
    let fm = FileManager.default
    let dir = fm.temporaryDirectory.appendingPathComponent("shared_cards", isDirectory: true)
    try fm.createDirectory(at: dir, withIntermediateDirectories: true)
    let keys: Set<URLResourceKey> = [.isRegularFileKey, .contentModificationDateKey]
    let expired = Date().addingTimeInterval(-86400)
    for card in try fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: Array(keys)) {
      if card.pathExtension == "png", let info = try? card.resourceValues(forKeys: keys),
        info.isRegularFile == true, let date = info.contentModificationDate, date < expired
      {
        try? fm.removeItem(at: card)
      }
    }
    let url = dir.appendingPathComponent(name)
    try bytes.write(to: url, options: .atomic)
    return url
  }
}
