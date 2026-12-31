import DeclaredAgeRange
import Flutter
import UIKit

/// App Store가 알려 주는 나이대를 읽습니다(미국 텍사스·캘리포니아 법).
/// 법에 따라 나이대를 알려야 하는 사람에게만 요청하므로, 다른 나라에서는 아무 창도 뜨지 않습니다.
/// 'Declared Age Range' 권한이 없거나 iOS 26.4보다 낮으면 모름(nil)입니다.
@MainActor
enum StoreAge {
  static func read(_ result: @escaping FlutterResult) {
    guard #available(iOS 26.4, *) else {
      result(nil)
      return
    }
    Task { result(try? await range()) }
  }

  @available(iOS 26.4, *)
  private static func range() async throws -> [String: Int]? {
    let service = AgeRangeService.shared
    guard try await service.requiredRegulatoryFeatures.contains(.declaredAgeRangeRequired) else {
      return nil
    }
    // 앱을 막 연 때는 화면이 아직 준비되지 않았을 수 있습니다.
    for _ in 0..<10 where NativePresentation.presenter == nil {
      try await Task.sleep(nanoseconds: 500_000_000)
    }
    guard let root = NativePresentation.presenter,
      case .sharing(let age) = try await service.requestAgeRange(ageGates: 14, 18, in: root)
    else { return nil }
    var range: [String: Int] = [:]
    range["lower"] = age.lowerBound
    range["upper"] = age.upperBound
    return range
  }
}
