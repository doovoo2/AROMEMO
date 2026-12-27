import CoreLocation
import Flutter

/// 권한 창과 조회를 공유합니다. 이전 요청의 콜백은 새 요청에 전달하지 않습니다.
final class WeatherLocation: NSObject, CLLocationManagerDelegate {
  private var manager: CLLocationManager?
  private var timeout: DispatchWorkItem?
  private let batch = LocationBatch()

  /// 위치를 허용했는지만 봅니다(허용 창을 띄우지 않음).
  static var isAllowed: Bool {
    let status = CLLocationManager().authorizationStatus
    return status == .authorizedWhenInUse || status == .authorizedAlways
  }

  func get(_ result: @escaping FlutterResult) {
    batch.wait { result($0) }
    guard manager == nil else { return }
    let manager = CLLocationManager()
    self.manager = manager
    manager.desiredAccuracy = kCLLocationAccuracyReduced
    manager.delegate = self
    if manager.authorizationStatus == .notDetermined {
      manager.requestWhenInUseAuthorization()
    } else {
      locationManagerDidChangeAuthorization(manager)
    }
  }

  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    guard manager === self.manager else { return }
    switch manager.authorizationStatus {
    case .notDetermined:
      return
    case .authorizedWhenInUse, .authorizedAlways:
      guard timeout == nil else { return }
      if batch.accept(manager.location) {
        finish()
        return
      }
      // 권한을 기다린 시간은 12초에 넣지 않습니다.
      let timer = DispatchWorkItem { [weak self, weak manager] in
        guard let self, let manager, manager === self.manager else { return }
        self.finish()
      }
      timeout = timer
      DispatchQueue.main.asyncAfter(deadline: .now() + 12, execute: timer)
      manager.requestLocation()
    default:
      // 위치 서비스가 꺼져 있을 때도 denied입니다.
      finish(denied: true)
    }
  }

  func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
    guard manager === self.manager, timeout != nil else { return }
    for location in locations { _ = batch.accept(location) }
    finish()
  }

  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    guard manager === self.manager, timeout != nil else { return }
    finish(denied: (error as? CLError)?.code == .denied)
  }

  private func finish(denied: Bool = false) {
    let status = manager?.authorizationStatus
    timeout?.cancel()
    timeout = nil
    manager?.delegate = nil
    manager?.stopUpdatingLocation()
    manager = nil
    batch.finish(allowed: !denied && (status == .authorizedWhenInUse || status == .authorizedAlways))
  }

  @MainActor
  static func reverseGeocode(_ args: [String: Any], result: @escaping FlutterResult) {
    guard let lat = args["lat"] as? Double, let lon = args["lon"] as? Double,
      CLLocationCoordinate2DIsValid(CLLocationCoordinate2D(latitude: lat, longitude: lon))
    else {
      result(nil)
      return
    }
    let lang = args["lang"] as? String ?? "ko"
    let locale = Locale(identifier: ["en": "en_US", "ja": "ja_JP"][lang] ?? "ko_KR")
    // Dart에서 이미 반올림한 위치만 사용합니다.
    Task {
      let places = try? await CLGeocoder().reverseGeocodeLocation(
        CLLocation(latitude: lat, longitude: lon), preferredLocale: locale)
      let place = places?.first
      result(regionName(
        place?.locality, place?.subAdministrativeArea, place?.administrativeArea, lang: lang))
    }
  }

  static func regionName(
    _ locality: String?, _ district: String?, _ area: String?, lang: String = "ko"
  ) -> String? {
    for field in [locality, district, area] {
      guard let name = field?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty
      else { continue }
      // 서울은 ja_JP에서도 한글로 반환됩니다. 다른 미번역 지명은 다음 필드나 Dart 기본 문구로 넘깁니다.
      if lang != "ko", name.range(of: "[가-힣]", options: .regularExpression) != nil {
        if name == "서울특별시" || name == "서울" { return lang == "ja" ? "ソウル" : "Seoul" }
        continue
      }
      return name
    }
    return nil
  }
}

final class LocationBatch {
  private var waiting: [([String: Any]?) -> Void] = []
  private var latest: CLLocation?

  func wait(_ reply: @escaping ([String: Any]?) -> Void) {
    waiting.append(reply)
  }

  func accept(_ location: CLLocation?) -> Bool {
    guard let location, location.horizontalAccuracy >= 0,
      CLLocationCoordinate2DIsValid(location.coordinate)
    else { return false }
    if location.timestamp > (latest?.timestamp ?? .distantPast) { latest = location }
    return Self.isFresh(location)
  }

  private static func isFresh(_ location: CLLocation) -> Bool {
    abs(location.timestamp.timeIntervalSinceNow) <= 30 * 60
  }

  func finish(allowed: Bool) {
    let callbacks = waiting
    waiting.removeAll()
    let value: [String: Any]? = allowed ? latest.map {
      ["lat": $0.coordinate.latitude, "lon": $0.coordinate.longitude, "stale": !Self.isFresh($0)]
    } : nil
    latest = nil
    for reply in callbacks { reply(value) }
  }
}
