import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private static let nativeChannelName = "com.fragrancediary/native"
  private static let diaryDatabaseFiles = [
    "aromemo_diary.sqlite",
    "aromemo_diary.sqlite-wal",
    "aromemo_diary.sqlite-shm",
    "aromemo_diary.sqlite-journal",
  ]

  private let weatherLocation = WeatherLocation()
  private let documents = DiaryDocuments()
  let notifications = DiaryNotifications()
  private var nativeChannel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    _ = excludeDiaryStorageFromBackup()
    let launched = super.application(application, didFinishLaunchingWithOptions: launchOptions)
    notifications.onTap = { [weak self] in
      self?.nativeChannel?.invokeMethod("notificationTapped", arguments: nil)
    }
    notifications.install(fallback: self)
    return launched
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let channel = FlutterMethodChannel(
      name: Self.nativeChannelName,
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else {
        result(FlutterMethodNotImplemented)
        return
      }
      let args = call.arguments as? [String: Any] ?? [:]
      switch call.method {
      case "notificationStatus":
        self.notifications.status(request: false, result: result)
      case "requestNotifications":
        self.notifications.status(request: true, result: result)
      case "openNotificationSettings":
        self.notifications.openSettings(result)
      case "scheduleNotifications":
        self.notifications.schedule(args, result: result)
      case "takeNotificationTap":
        result(self.notifications.takeTap())
      case "hasLocationAccess":
        result(WeatherLocation.isAllowed)
      case "getCoarseLocation":
        self.weatherLocation.get(result)
      case "reverseGeocode":
        WeatherLocation.reverseGeocode(args, result: result)
      case "sharePng":
        CardShare.share(args, result: result)
      case "saveDiaryFile", "openDiaryFile":
        self.documents.pick(
          name: args["name"] as? String, save: call.method == "saveDiaryFile", result: result)
      case "storeAgeRange":
        StoreAge.read(result)
      case "excludeDiaryFromBackup":
        result(self.excludeDiaryStorageFromBackup())
      case "isGoogleSignInConfigured":
        result(GoogleSignInConfig.isConfigured())
      case "isNaverLoginConfigured":
        result(NaverLoginConfig.isConfigured())
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    nativeChannel = channel
  }

  /// 일기 SQLite(WAL·SHM 포함)와 사진 폴더가 iCloud·Finder 자동 백업에 포함되지 않게 표시합니다.
  /// 상위 Application Support 디렉터리 자체를 제외하면 앞으로 생성되는 WAL·SHM·사진 파일도 함께 제외됩니다.
  private func excludeDiaryStorageFromBackup() -> Bool {
    let fileManager = FileManager.default
    do {
      let appSupportURL = try fileManager.url(
        for: .applicationSupportDirectory,
        in: .userDomainMask,
        appropriateFor: nil,
        create: true
      )
      try markExcludedFromBackup(appSupportURL)

      let photosURL = appSupportURL.appendingPathComponent("photos", isDirectory: true)
      if !fileManager.fileExists(atPath: photosURL.path) {
        try fileManager.createDirectory(at: photosURL, withIntermediateDirectories: true)
      }
      try markExcludedFromBackup(photosURL)

      for fileName in Self.diaryDatabaseFiles {
        let dbURL = appSupportURL.appendingPathComponent(fileName, isDirectory: false)
        if fileManager.fileExists(atPath: dbURL.path) {
          try markExcludedFromBackup(dbURL)
        }
      }
      return true
    } catch {
      return false
    }
  }

  private func markExcludedFromBackup(_ url: URL) throws {
    var targetURL = url
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try targetURL.setResourceValues(values)
  }
}
