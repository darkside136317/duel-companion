import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    keepDownloadsOutOfBackup()
    NotificationCenter.default.addObserver(
      forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main
    ) { [weak self] _ in self?.keepDownloadsOutOfBackup() }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// Cards, images and rulings can be downloaded again and take hundreds of
  /// megabytes, so they do not belong in iCloud. Decks and settings do.
  /// The names are those in lib/main.dart. Clearing a folder in the app drops
  /// the mark, which is why this runs more than once.
  private func keepDownloadsOutOfBackup() {
    guard
      let root = FileManager.default.urls(
        for: .applicationSupportDirectory, in: .userDomainMask
      ).first
    else { return }
    for name in ["data", "images", "rulings"] {
      var folder = root.appendingPathComponent(name, isDirectory: true)
      do {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try folder.setResourceValues(values)
      } catch {
        NSLog("\(name) stays in the backup: \(error.localizedDescription)")
      }
    }
  }
}
