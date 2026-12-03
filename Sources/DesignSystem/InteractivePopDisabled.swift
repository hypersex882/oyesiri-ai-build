import SwiftUI
import UIKit

/// Bloqueo global del gesto de "volver" por arrastre.
///
/// iOS 18 añade un gesto de pop que ocupa TODA la pantalla
/// (`interactiveContentPopGestureRecognizer`) además del de borde. SwiftUI lo
/// vuelve a habilitar al empujar una pantalla nueva, así que no basta con
/// desactivarlo una vez en la vista destino: hay que vigilar las navegaciones
/// y recorrer la jerarquía (los recognizers viven en subvistas internas).
///
/// Decisión de producto: en JARVIS no se navega deslizando; cada pantalla
/// empujada tiene su botón «Atrás» explícito.
enum PopGestureLock {
    private static var started = false
    private static var ticker: Timer?

    static func start() {
        guard !started else { return }
        started = true
        // En Swift estas constantes de ObjC no existen como miembros estáticos;
        // se usan los nombres crudos documentados de UINavigationController.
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
        ticker = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
            PopGestureLock.lockNow()
        }
        lockNow()
        DispatchQueue.main.asyncAfter(deadline: .now() + 20) {
            ticker?.invalidate()
            ticker = nil
        }
    }

    static func lockNow() {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        for scene in scenes {
            for window in scene.windows {
                if let root = window.rootViewController { walk(root) }
            }
        }
    }

    private static func walk(_ viewController: UIViewController) {
        if let nav = viewController as? UINavigationController {
            nav.interactivePopGestureRecognizer?.isEnabled = false
            let selector = NSSelectorFromString("interactiveContentPopGestureRecognizer")
            if nav.responds(to: selector),
               let gesture = nav.value(forKey: "interactiveContentPopGestureRecognizer") as? UIGestureRecognizer {
                gesture.isEnabled = false
            }
            disablePopGestures(in: nav.view)
        }
        for child in viewController.children { walk(child) }
        if let presented = viewController.presentedViewController { walk(presented) }
    }

    private static func disablePopGestures(in view: UIView) {
        for recognizer in view.gestureRecognizers ?? [] {
            let name = String(describing: type(of: recognizer)).lowercased()
            if name.contains("pop") || name.contains("parallax")
                || name.contains("screenedge") || name.contains("interactivecontent") {
                recognizer.isEnabled = false
            }
        }
        for subview in view.subviews { disablePopGestures(in: subview) }
    }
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
