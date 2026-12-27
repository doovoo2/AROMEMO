import Flutter
import UIKit
import UserNotifications

final class DiaryNotifications: NSObject, UNUserNotificationCenterDelegate {
  private let center = UNUserNotificationCenter.current()
  private weak var fallback: UNUserNotificationCenterDelegate?
  private var pendingTap: String?
  private var lastTap: (key: String, date: Date)?
  private var scheduling: Task<Void, Never>?
  var onTap: (() -> Void)?

  func install(fallback: UNUserNotificationCenterDelegate) {
    self.fallback = center.delegate ?? fallback
    center.delegate = self
  }

  private static func kind(_ key: String) -> String? {
    ["reminder", "reask", "news"].first { key.hasPrefix($0 + "-") }
  }

  func recordTap(_ response: UNNotificationResponse) {
    let notification = response.notification
    let key = notification.request.identifier
    guard response.actionIdentifier == UNNotificationDefaultActionIdentifier,
      let kind = Self.kind(key)
    else { return }
    // 콜드 스타트 때 장면과 알림 센터가 같은 탭을 전달할 수 있습니다.
    if lastTap?.key == key && lastTap?.date == notification.date { return }
    lastTap = (key, notification.date)
    pendingTap = kind
    onTap?()
  }

  func takeTap() -> String? {
    defer { pendingTap = nil }
    return pendingTap
  }

  func userNotificationCenter(
    _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    guard Self.kind(response.notification.request.identifier) != nil else {
      fallback?.userNotificationCenter?(
        center, didReceive: response, withCompletionHandler: completionHandler
      ) ?? completionHandler()
      return
    }
    DispatchQueue.main.async {
      self.recordTap(response)
      completionHandler()
    }
  }

  func userNotificationCenter(
    _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    guard Self.kind(notification.request.identifier) != nil else {
      fallback?.userNotificationCenter?(
        center, willPresent: notification, withCompletionHandler: completionHandler
      ) ?? completionHandler([])
      return
    }
    completionHandler([])
  }

  @MainActor
  func status(request: Bool, result: @escaping FlutterResult) {
    Task {
      var settings = await center.notificationSettings()
      if request && settings.authorizationStatus == .notDetermined {
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
        settings = await center.notificationSettings()
      }
      switch settings.authorizationStatus {
      case .authorized, .provisional, .ephemeral: result("granted")
      case .notDetermined: result("ask")
      default: result("denied")
      }
    }
  }

  @MainActor
  func openSettings(_ result: @escaping FlutterResult) {
    let path: String
    if #available(iOS 16.0, *) {
      path = UIApplication.openNotificationSettingsURLString
    } else if #available(iOS 15.4, *) {
      path = UIApplicationOpenNotificationSettingsURLString
    } else {
      path = UIApplication.openSettingsURLString
    }
    guard let url = URL(string: path) else {
      result(false)
      return
    }
    UIApplication.shared.open(url, options: [:]) { opened in result(opened) }
  }

  @MainActor
  func schedule(_ args: [String: Any], result: @escaping FlutterResult) {
    guard let items = args["items"] as? [[String: String]] else {
      result(false)
      return
    }
    // 연달아 바꿔도 이전 예약이 나중에 더해지지 않게 합니다.
    let previous = scheduling
    scheduling = Task {
      await previous?.value
      result(await replace(items))
    }
  }

  @MainActor
  private func replace(_ items: [[String: String]]) async -> Bool {
    let pending = await center.pendingNotificationRequests()
    let ours = pending.map { $0.identifier }.filter { Self.kind($0) != nil }
    let delivered = await center.deliveredNotifications()
    let shown = delivered.map { $0.request.identifier }
      .filter { ["reminder", "reask"].contains(Self.kind($0)) }
    center.removePendingNotificationRequests(withIdentifiers: ours)
    center.removeDeliveredNotifications(withIdentifiers: shown)

    let capacity = max(0, 64 - (pending.count - ours.count))
    var success = items.count <= capacity
    var keys = Set<String>()
    for item in items.prefix(capacity) {
      guard let key = item["key"], let kind = Self.kind(key), kind == item["kind"],
        keys.insert(key).inserted, let title = item["title"], let body = item["body"],
        let at = item["at"], let date = Self.wallClock(at),
        kind != "news" || (10..<20).contains(date.hour ?? -1)
      else {
        success = false
        continue
      }
      let trigger = UNCalendarNotificationTrigger(dateMatching: date, repeats: false)
      guard let next = trigger.nextTriggerDate(), next > Date() else { continue }
      let content = UNMutableNotificationContent()
      content.title = title
      content.body = body
      content.sound = .default
      do {
        try await center.add(UNNotificationRequest(identifier: key, content: content, trigger: trigger))
      } catch {
        success = false
      }
    }
    return success
  }

  // 시간대는 고정하지 않고 기기의 시각을 따릅니다.
  private static func wallClock(_ at: String) -> DateComponents? {
    guard at.range(of: #"^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}$"#,
      options: .regularExpression) != nil else { return nil }
    let parts = at.split { "-T:".contains($0) }.compactMap { Int($0) }
    guard parts.count == 5 else { return nil }
    let date = DateComponents(
      year: parts[0], month: parts[1], day: parts[2], hour: parts[3], minute: parts[4])
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    guard date.isValidDate(in: calendar) else { return nil }
    // 알림 센터는 기기 달력으로 읽으므로, 일본력·불기 달력이면 같은 날을 그 달력으로 바꿔 줍니다.
    let device = Calendar.current
    calendar.timeZone = device.timeZone
    guard device.identifier != .gregorian, let moment = calendar.date(from: date) else {
      return date
    }
    return device.dateComponents([.era, .year, .month, .day, .hour, .minute], from: moment)
  }
}
