import Foundation

/// Verifies that the built app bundle has all four Naver Login keys and that NidUrlScheme
/// is registered in CFBundleURLTypes before Dart invokes FlutterNaverLogin.
enum NaverLoginConfig {
  static func isConfigured(bundle: Bundle = .main) -> Bool {
    return isConfigured(infoDictionary: bundle.infoDictionary)
  }

  static func isConfigured(infoDictionary: [String: Any]?) -> Bool {
    guard
      validValue(forKey: "NidClientID", in: infoDictionary) != nil,
      validValue(forKey: "NidClientSecret", in: infoDictionary) != nil,
      validValue(forKey: "NidAppName", in: infoDictionary, allowSpaces: true) != nil,
      let urlScheme = validValue(forKey: "NidUrlScheme", in: infoDictionary)
    else {
      return false
    }
    return GoogleSignInConfig.registeredURLSchemes(in: infoDictionary)
      .contains(urlScheme.lowercased())
  }

  private static func validValue(
    forKey key: String,
    in infoDictionary: [String: Any]?,
    allowSpaces: Bool = false
  ) -> String? {
    guard
      let raw = infoDictionary?[key] as? String,
      !raw.isEmpty,
      raw.trimmingCharacters(in: .whitespacesAndNewlines) == raw,
      !raw.contains("$(")
    else {
      return nil
    }
    if !allowSpaces, raw.rangeOfCharacter(from: .whitespacesAndNewlines) != nil {
      return nil
    }
    return raw
  }
}
