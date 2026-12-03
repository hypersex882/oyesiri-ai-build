import SwiftUI
import WebKit

/// Embebe el `WKWebView` del motor de Skins dentro de una tarjeta SwiftUI.
///
/// El `WKWebView` lo crea y lo posee `SkinWebEngine.shared`; esta vista solo lo
/// adjunta/desadjunta de un contenedor estable para que SwiftUI no lo recree en
/// cada actualización del layout.
struct SkinPreviewWebView: UIViewRepresentable {
    let webView: WKWebView?

    func makeUIView(context: Context) -> SkinPreviewContainer {
        let container = SkinPreviewContainer()
        container.backgroundColor = .clear
        container.isOpaque = false
        // El preview no debe consumir ningún gesto: los arrastres van a la
        // página (scroll vertical) y no pueden mover nada de lado a lado.
        container.isUserInteractionEnabled = false
        container.attach(webView: webView)
        return container
    }

    func updateUIView(_ uiView: SkinPreviewContainer, context: Context) {
        uiView.attach(webView: webView)
    }
}

/// Contenedor que mantiene el WKWebView con constraints a los bordes.
final class SkinPreviewContainer: UIView {
    private weak var attachedWebView: WKWebView?

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil {
            SkinWebEngine.shared.notePreviewAttached(size: bounds.size)
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if window != nil {
            SkinWebEngine.shared.notePreviewAttached(size: bounds.size)
        }
    }

    func attach(webView: WKWebView?) {
        guard let webView else {
            detach()
            return
        }
        if attachedWebView === webView, webView.superview === self {
            return
        }
        detach()
        attachedWebView = webView
        webView.translatesAutoresizingMaskIntoConstraints = false
        webView.isOpaque = false
        webView.isUserInteractionEnabled = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.isUserInteractionEnabled = false
        webView.scrollView.bounces = false
        addSubview(webView)
        NSLayoutConstraint.activate([
            webView.leadingAnchor.constraint(equalTo: leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: trailingAnchor),
            webView.topAnchor.constraint(equalTo: topAnchor),
            webView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    func detach() {
        attachedWebView?.removeFromSuperview()
        attachedWebView = nil
    }
}
