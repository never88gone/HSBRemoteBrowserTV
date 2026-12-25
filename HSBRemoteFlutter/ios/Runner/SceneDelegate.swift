import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  override func scene(
    _ scene: UIScene,
    openURLContexts URLContexts: Set<UIOpenURLContext>
  ) {
    if let url = URLContexts.first?.url,
       let appDelegate = UIApplication.shared.delegate as? AppDelegate {
      appDelegate.bridge.recordDeepLink(url.absoluteString)
    }
    super.scene(scene, openURLContexts: URLContexts)
  }

  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    if let url = connectionOptions.urlContexts.first?.url,
       let appDelegate = UIApplication.shared.delegate as? AppDelegate {
      appDelegate.bridge.recordDeepLink(url.absoluteString)
    }
    super.scene(scene, willConnectTo: session, options: connectionOptions)
  }
}
