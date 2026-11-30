import SwiftUI
import UIKit

/// Desactiva el gesto interactivo de “volver” (swipe desde el borde) mientras
/// una pantalla concreta está visible. Evita que el contenido se desplace de
/// derecha a izquierda por un swipe accidental; la navegación se hace con el
/// botón Atrás explícito.
///
/// El controlador se engancha en `viewDidAppear`/`viewDidLayoutSubviews`: en
/// una NavigationStack el `navigationController` del representable puede ser
/// nil durante `updateUIViewController` y el gesto volvía a habilitarse al
/// entrar en Dispositivo. También se recorre la cadena de parents.
struct InteractivePopDisabled: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UIViewController {
        DisableInteractivePopController()
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {
        (uiViewController as? DisableInteractivePopController)?.disableGestureSoon()
    }

    static func dismantleUIViewController(_ uiViewController: UIViewController, coordinator: ()) {
        (uiViewController as? DisableInteractivePopController)?.reenableGestureSoon()
    }
}

private final class DisableInteractivePopController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        view.isUserInteractionEnabled = false
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        disableGestureSoon()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        disableGestureSoon()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        disableGestureSoon()
    }

    func disableGestureSoon() {
        DispatchQueue.main.async { [weak self] in
            self?.nearestNavigationController()?.interactivePopGestureRecognizer?.isEnabled = false
        }
    }

    func reenableGestureSoon() {
        DispatchQueue.main.async { [weak self] in
            self?.nearestNavigationController()?.interactivePopGestureRecognizer?.isEnabled = true
        }
    }

    private func nearestNavigationController() -> UINavigationController? {
        var current: UIViewController? = self
        while let vc = current {
            if let nav = vc as? UINavigationController { return nav }
            if let nav = vc.navigationController { return nav }
            current = vc.parent
        }
        return nil
    }
}
