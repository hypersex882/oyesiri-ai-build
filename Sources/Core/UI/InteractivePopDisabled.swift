import SwiftUI
import UIKit

/// Desactiva el gesto interactivo de “volver” (swipe desde el borde) mientras
/// una pantalla concreta está visible. Evita que el contenido se desplace de
/// derecha a izquierda por un swipe accidental; la navegación se hace con el
/// botón Atrás explícito.
struct InteractivePopDisabled: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UIViewController {
        let controller = UIViewController()
        controller.view.backgroundColor = .clear
        controller.view.isUserInteractionEnabled = false
        return controller
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {
        DispatchQueue.main.async {
            uiViewController.navigationController?.interactivePopGestureRecognizer?.isEnabled = false
        }
    }

    static func dismantleUIViewController(_ uiViewController: UIViewController, coordinator: ()) {
        DispatchQueue.main.async {
            uiViewController.navigationController?.interactivePopGestureRecognizer?.isEnabled = true
        }
    }
}
