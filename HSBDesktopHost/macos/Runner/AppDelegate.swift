import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  override func applicationWillFinishLaunching(_ notification: Notification) {
    // 单例互斥：若已有同名实例运行则直接激活已有窗口并退出新实例，避免端口占用冲突
    if let bundleId = Bundle.main.bundleIdentifier {
      let currentPid = ProcessInfo.processInfo.processIdentifier
      let others = NSRunningApplication.runningApplications(withBundleIdentifier: bundleId)
        .filter { $0.processIdentifier != currentPid }
      if let existing = others.first {
        existing.activate(options: [.activateAllWindows, .activateIgnoringOtherApps])
        NSApp.terminate(nil)
        return
      }
    }
    super.applicationWillFinishLaunching(notification)
  }

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    // 允许托盘后台常驻运行
    return false
  }

  override func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
    if !flag {
      DesktopNativePlugin.shared.showMainWindow()
    }
    return true
  }

  override func applicationWillTerminate(_ notification: Notification) {
    DesktopNativePlugin.shared.cleanupBeforeTerminate()
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }
}
