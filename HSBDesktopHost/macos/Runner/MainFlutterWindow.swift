import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow, NSWindowDelegate {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = NSRect(x: 0, y: 0, width: 1040, height: 740)
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)
    self.center()
    self.title = "糖葫芦遥控器"
    self.minSize = NSSize(width: 780, height: 600)
    self.appearance = NSAppearance(named: .darkAqua)
    self.backgroundColor = NSColor(red: 13.0 / 255.0, green: 14.0 / 255.0, blue: 18.0 / 255.0, alpha: 1.0)
    self.delegate = self

    RegisterGeneratedPlugins(registry: flutterViewController)
    let registrar = flutterViewController.registrar(forPlugin: "DesktopNativePlugin")
    DesktopNativePlugin.shared.register(with: registrar, window: self)

    super.awakeFromNib()
  }

  func windowShouldClose(_ sender: NSWindow) -> Bool {
    // 关闭主窗口时最小化隐藏至系统托盘继续提供无线遥控与监控守护
    self.orderOut(nil)
    return false
  }
}
