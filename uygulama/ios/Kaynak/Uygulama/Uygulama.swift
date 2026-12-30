import SwiftUI
import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {}

/// Ekranda parmak olup olmadığını bildiren pencere.
final class ParmakPencere: UIWindow {
    var parmak: (Bool) -> Void = { _ in }

    override func sendEvent(_ event: UIEvent) {
        super.sendEvent(event)
        guard event.type == .touches else { return }
        parmak((event.allTouches ?? []).contains { $0.phase == .began || $0.phase == .moved || $0.phase == .stationary })
    }
}

final class Sahne: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    private var model: Model?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let s = scene as? UIWindowScene else { return }
        #if DEBUG
        // Birim testleri uygulamanın içinde çalışır; ekran kurulmaz, ağa ve konuma dokunulmaz.
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil { return }
        let m = Ornek.model() ?? Model.gercek()
        #else
        let m = Model.gercek()
        #endif
        model = m
        let p = ParmakPencere(windowScene: s)
        p.parmak = { [weak m] v in m?.parmakDegisti(v) }
        p.rootViewController = UIHostingController(rootView: KokEkran().environmentObject(m))
        p.makeKeyAndVisible()
        window = p
    }

    func sceneWillEnterForeground(_ scene: UIScene) { model?.oneGeliyor() }
    func sceneDidBecomeActive(_ scene: UIScene) { model?.oneGeldi() }
    func sceneWillResignActive(_ scene: UIScene) { model?.arkayaGidiyor() }
    func sceneDidEnterBackground(_ scene: UIScene) { model?.arkadaKaldi() }
}
