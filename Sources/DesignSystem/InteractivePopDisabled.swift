import SwiftUI
import UIKit

/// Bloqueo global del gesto de "volver" por arrastre.
///
/// iOS 18 añade un gesto de pop que ocupa TODA la pantalla
/// (`interactiveContentPopGestureRecognizer`) además del de borde, y SwiftUI
/// lo vuelve a habilitar al empujar/recrear una pantalla. Aquí se ataca por dos
/// vías, porque `isEnabled = false` solo no basta:
///
///  1. `isEnabled = false` sobre todos los recognizers implicados.
///  2. Un `delegate` propio que devuelve `false` en `gestureRecognizerShouldBegin`
///     y en `shouldReceive`; aunque SwiftUI reactive el gesto, el delegate sigue
///     impidiéndolo.
///
/// Se recorre la ventana COMPLETA (no solo `nav.view`) porque el recognizer del
/// gesto de contenido vive en subvistas internas de la transición.
///
/// Decisión de producto: en JARVIS no se navega deslizando; cada pantalla
/// empujada tiene su botón «Atrás» explícito.
enum PopGestureLock {
    private static var started = false
    private static var ticker: Timer?
    private static let blocker = PopGestureBlocker()
    private static var blockedGestures: [UIGestureRecognizer] = []

    static func start() {
        if !started {
            started = true
            let names: [Notification.Name] = [
                Notification.Name("UINavigationControllerWillShowViewControllerNotification"),
                Notification.Name("UINavigationControllerDidShowViewControllerNotification"),
                UIWindow.didBecomeVisibleNotification,
                UIApplication.didBecomeActiveNotification,
            ]
            for name in names {
                NotificationCenter.default.addObserver(
                    forName: name, object: nil, queue: .main
                ) { _ in
                    PopGestureLock.lockNow()
                }
            }
            NotificationCenter.default.addObserver(
                forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main
            ) { _ in
                ticker?.invalidate()
                ticker = nil
            }
        }
        // Vigilancia continua: SwiftUI puede reactivar el gesto al cambiar de
        // pestaña o al reconstruir una NavigationStack; 0.7 s es imperceptible
        // y solo recorre la jerarquía de vistas.
        if ticker == nil {
            let timer = Timer(timeInterval: 0.7, repeats: true) { _ in
                PopGestureLock.lockNow()
            }
            timer.tolerance = 0.25
            RunLoop.main.add(timer, forMode: .common)
            ticker = timer
        }
        lockNow()
    }

    static func lockNow() {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        for scene in scenes {
            for window in scene.windows {
                disablePopGestures(in: window)
                if let root = window.rootViewController { walk(root) }
            }
        }
    }

    // MARK: - View controllers

    private static func walk(_ viewController: UIViewController) {
        if let nav = viewController as? UINavigationController {
            block(nav.interactivePopGestureRecognizer)
            let selector = NSSelectorFromString("interactiveContentPopGestureRecognizer")
            if nav.responds(to: selector),
               let gesture = nav.value(forKey: "interactiveContentPopGestureRecognizer") as? UIGestureRecognizer {
                block(gesture)
            }
            disablePopGestures(in: nav.view)
        }
        for child in viewController.children { walk(child) }
        if let presented = viewController.presentedViewController { walk(presented) }
    }

    // MARK: - Vistas y recognizers

    private static func disablePopGestures(in view: UIView) {
        for recognizer in view.gestureRecognizers ?? [] {
            let name = String(describing: type(of: recognizer)).lowercased()
            if name.contains("pop") || name.contains("parallax")
                || name.contains("screenedge") || name.contains("interactive")
                || name.contains("contenttransition") {
                block(recognizer)
            }
        }
        for subview in view.subviews { disablePopGestures(in: subview) }
    }

    private static func block(_ gesture: UIGestureRecognizer?) {
        guard let gesture else { return }
        gesture.isEnabled = false
        gesture.delegate = blocker
        if !blockedGestures.contains(where: { $0 === gesture }) {
            blockedGestures.append(gesture)
            // No hace falta conservar más de un puñado; evita crecer sin fin.
            if blockedGestures.count > 40 { blockedGestures.removeFirst() }
        }
    }
}

private final class PopGestureBlocker: NSObject, UIGestureRecognizerDelegate {
    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool { false }
    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldReceive touch: UITouch
    ) -> Bool { false }
}

/// Se coloca en una pantalla (o en el shell) para bloquear el arrastre.
struct InteractivePopDisabled: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UIViewController {
        GestureLockController()
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {
        (uiViewController as? GestureLockController)?.lockSoon()
    }

    static func dismantleUIViewController(_ uiViewController: UIViewController, coordinator: ()) {
        // No se reactiva: la navegación siempre usa el botón «Atrás» explícito.
    }
}

private final class GestureLockController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        view.isUserInteractionEnabled = false
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        lockSoon()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        lockSoon()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        lockSoon()
    }

    func lockSoon() {
        PopGestureLock.lockNow()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { PopGestureLock.lockNow() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { PopGestureLock.lockNow() }
    }
}
