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
        setPopGestures(enabled: false)
    }

    func reenableGestureSoon() {
        setPopGestures(enabled: true)
    }

    /// iOS 18+ añade un gesto de "volver" que ocupa TODA la pantalla
    /// (`interactiveContentPopGestureRecognizer`), adicional al del borde.
    /// Si solo se desactiva el del borde, la pantalla entera se puede arrastrar
    /// de derecha a izquierda; aquí se desactivan ambos.
    private func setPopGestures(enabled: Bool) {
        DispatchQueue.main.async { [weak self] in
            guard let nav = self?.nearestNavigationController() else { return }
            nav.interactivePopGestureRecognizer?.isEnabled = enabled
            // iOS moderno añade un gesto de pop que ocupa toda la pantalla; el
            // SDK actual puede no exponerlo como propiedad, así que se accede
            // por runtime (KVC) y además se recorren los reconocedores.
            let selector = NSSelectorFromString("interactiveContentPopGestureRecognizer")
            if nav.responds(to: selector),
               let gesture = nav.value(forKey: "interactiveContentPopGestureRecognizer") as? UIGestureRecognizer {
                gesture.isEnabled = enabled
            }
            for recognizer in nav.view.gestureRecognizers ?? [] {
                let name = String(describing: type(of: recognizer)).lowercased()
                if name.contains("pop") || name.contains("interactive") {
                    recognizer.isEnabled = enabled
                }
            }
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
