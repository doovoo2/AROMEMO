import Foundation

/// Verifies that the built app bundle has both a Google OAuth client ID and its matching
/// reversed URL scheme before invoking GoogleSignIn, preventing GIDSignIn NSException crashes.
enum GoogleSignInConfig {
  static func isConfigured(bundle: Bundle = .main) -> Bool {
    return isConfigured(
      infoDictionary: bundle.infoDictionary,
      googleServiceProperties: loadGoogleServiceInfo(bundle: bundle)
    )
  }

  static func isConfigured(
    infoDictionary: [String: Any]?,
    googleServiceProperties: [String: Any]?
  ) -> Bool {
    guard
      let clientID = resolvedClientID(
        infoDictionary: infoDictionary,
        googleServiceProperties: googleServiceProperties
      ),
      let expectedScheme = reversedClientIDScheme(for: clientID)
    else {
      return false
    }
    return registeredURLSchemes(in: infoDictionary).contains(expectedScheme)
  }

  static func resolvedClientID(
    infoDictionary: [String: Any]?,
    googleServiceProperties: [String: Any]?
  ) -> String? {
    // Matches google_sign_in_ios GoogleSignInPlugin.swift: GoogleService-Info.plist CLIENT_ID
    // takes precedence over Info.plist GIDClientID when present.
    let raw = (googleServiceProperties?["CLIENT_ID"] as? String)
      ?? (infoDictionary?["GIDClientID"] as? String)
    guard
      let raw,
      !raw.isEmpty,
      raw.trimmingCharacters(in: .whitespacesAndNewlines) == raw,
      !raw.contains("$(")
    else {
      return nil
    }
    return raw
  }

  static func reversedClientIDScheme(for clientID: String) -> String? {
    let parts = clientID.split(separator: ".", omittingEmptySubsequences: false)
    guard parts.count >= 4, parts.allSatisfy({ !$0.isEmpty }) else {
      return nil
    }
    return parts.reversed().joined(separator: ".").lowercased()
  }

  static func registeredURLSchemes(in infoDictionary: [String: Any]?) -> Set<String> {
    guard let urlTypes = infoDictionary?["CFBundleURLTypes"] as? [[String: Any]] else {
      return []
    }
    var schemes = Set<String>()
    for urlType in urlTypes {
      guard let urlSchemes = urlType["CFBundleURLSchemes"] as? [String] else { continue }
      for scheme in urlSchemes {
        let trimmed = scheme.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty, !trimmed.contains("$(") {
          schemes.insert(trimmed.lowercased())
        }
      }
    }
    return schemes
  }

  private static func loadGoogleServiceInfo(bundle: Bundle) -> [String: Any]? {
    guard let path = bundle.path(forResource: "GoogleService-Info", ofType: "plist") else {
      return nil
    }
    return NSDictionary(contentsOfFile: path) as? [String: Any]
  }
}
