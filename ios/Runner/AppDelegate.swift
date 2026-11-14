import UIKit
import Flutter
import GoogleMaps

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // API キーはソースに書かず、ios/Flutter/Secrets.xcconfig → Info.plist (GMSApiKey) 経由で渡す
    let apiKey = Bundle.main.object(forInfoDictionaryKey: "GMSApiKey") as? String ?? ""
    if apiKey.isEmpty || apiKey.hasPrefix("$(") {
      assertionFailure("GMSApiKey が未設定です。ios/Flutter/Secrets.xcconfig を作成してください。")
    } else {
      GMSServices.provideAPIKey(apiKey)
    }
    // アプリを開いている間も、お昼のリマインダー通知を表示できるようにする
    UNUserNotificationCenter.current().delegate = self
    GeneratedPluginRegistrant.register(with: self)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
