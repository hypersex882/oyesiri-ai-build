import Combine
import Foundation
import WebKit

// MARK: - Motor web de Skins (WKWebView + bridge JS)
//
// Réplica del SkinEngine de la app original: crea un WKWebView que carga
// `index_xhr.html` desde el SkinLocalServer, oculta la UI de la página, espera a
// que el motor de wardrobe esté listo, sincroniza la selección y ejecuta
// `alokExport` para obtener el ZIP del skin. El ZIP lo descomprime la propia
// página (fflate) y lo envía por el message handler "skin".

@MainActor
final class SkinWebEngine: NSObject, ObservableObject {

    static let shared = SkinWebEngine()

    @Published private(set) var webView: WKWebView?
    @Published private(set) var isReady: Bool = false
    @Published private(set) var stateText: String = ""
    /// `true` si el canvas 3D ha dibujado contenido tras el chequeo; `nil` si aún no se sabe.
    @Published private(set) var previewDraws: Bool?
    /// Detalle de diagnóstico de la preview (para la UI y para soporte).
    @Published private(set) var previewDetail: String = ""

    private var server: SkinLocalServer?
    private var exportWaiter: CheckedContinuation<[SkinExportFile], Error>?
    private var navigationError: String?
    private var styleInjected = false
    private var currentVersion: SkinGameVersion?
    private var attachedSize: CGSize = .zero
    private var refreshScheduled = false
    private var overlaysDismissed = false
    private var jsErrors: [String] = []

    private override init() {
        super.init()
    }

    // MARK: - Preparación

    /// Descarga (si hace falta) los archivos del motor, arranca el servidor local,
    /// crea el WKWebView y espera a que la preview esté lista.
    func ensureReady(progress: @escaping (Double) -> Void) async throws {
        if isReady, webView != nil {
            progress(1)
            return
        }
        stateText = "Descargando assets de Skins…"
        try await SkinAssets.ensureDownloaded(progress: progress)

        stateText = "Preparando el motor…"
        let localServer: SkinLocalServer
        if let server {
            localServer = server
        } else {
            localServer = try SkinLocalServer()
            self.server = localServer
        }
        let port: UInt16
        if localServer.port > 0 {
            port = localServer.port
        } else {
            port = try localServer.start()
        }
        guard port > 0 else {
            throw SkinError.serverFailed("puerto local no disponible")
        }

        if webView == nil {
            webView = makeWebView()
        }
        navigationError = nil
        styleInjected = false
        stateText = "Cargando preview 3D…"

        guard let url = URL(string: "http://127.0.0.1:\(port)/index_xhr.html") else {
            throw SkinError.serverFailed("URL local no válida")
        }
        var request = URLRequest(url: url)
        request.timeoutInterval = 60
        request.cachePolicy = .reloadIgnoringLocalCacheData
        webView?.load(request)

        let startedAt = Date()
        let deadline = Date().addingTimeInterval(150)
        while Date() < deadline {
            try Task.checkCancellation()
            if let navigationError {
                throw SkinError.previewFailed(navigationError)
            }
            if let value = try? await evaluateString(SkinScript.ready) {
                if !styleInjected {
                    _ = try? await evaluateString(SkinScript.hide)
                    styleInjected = true
                }
                await dismissEngineOverlays()
                let allowMissingCanvas = Date().timeIntervalSince(startedAt) > 20
                if SkinWebEngine.isUsableReadiness(value, allowMissingCanvas: allowMissingCanvas) {
                    isReady = true
                    stateText = "Preview lista"
                    progress(1)
                    // El WKWebView pudo arrancar antes de estar adjunto/tamaño
                    // real: se fuerza un resize y se comprueba que el canvas
                    // dibuja. Si no, la UI ofrece «Recargar preview».
                    await finishPreviewCheck()
                    return
                }
            }
            try await Task.sleep(nanoseconds: 300_000_000)
        }
        throw SkinError.previewTimeout
    }

    // MARK: - Catálogo

    /// Devuelve el JSON real del catálogo del motor:
    /// `{characterId, characterName, versionInventory, itemCatalog: {campo: [{id,name,isDefault,globalIndex}]}}`.
    func loadCatalogJSON() async throws -> Data {
        guard isReady else { throw SkinError.notReady }
        let raw = try await evaluateString(SkinScript.catalog)
        guard !raw.isEmpty, let data = raw.data(using: .utf8) else {
            throw SkinError.engineUnavailable("el catálogo llegó vacío")
        }
        return data
    }

    // MARK: - Selección

    /// Aplica la selección (índices globales del catálogo) y la versión.
    func setSelection(_ selection: [String: Int], version: SkinGameVersion) {
        let previous = currentVersion
        currentVersion = version
        applySelection(selection, version: version)
        // Al cambiar de versión la página repuebla sus selectores; se reaplica
        // tras un tick para que el estado quede consistente.
        if let previous, previous != version {
            Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 350_000_000)
                self?.applySelection(selection, version: version)
            }
        }
    }

    private func applySelection(_ selection: [String: Int], version: SkinGameVersion) {
        guard let webView else { return }
        let script = SkinScript.selection(SkinWebEngine.selectionJSON(selection), version: version.rawValue)
        webView.evaluateJavaScript(script, completionHandler: nil)
    }

    // MARK: - Generación

    /// Ejecuta el export del motor y devuelve los archivos del ZIP. Timeout 180 s
    /// (la primera generación del original tarda ~14 s porque carga 30 MB de payload).
    func generate(selection: [String: Int], version: SkinGameVersion) async throws -> [SkinExportFile] {
        guard isReady, let webView else { throw SkinError.notReady }
        guard exportWaiter == nil else {
            throw SkinError.exportFailed("ya hay una generación en curso")
        }
        setSelection(selection, version: version)
        try await Task.sleep(nanoseconds: 120_000_000)
        let script = SkinScript.export(SkinWebEngine.selectionJSON(selection), version: version.rawValue)

        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<[SkinExportFile], Error>) in
            self.exportWaiter = continuation
            Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 180_000_000_000)
                guard let self else { return }
                if let waiter = self.exportWaiter {
                    self.exportWaiter = nil
                    waiter.resume(throwing: SkinError.exportTimeout)
                }
            }
            webView.evaluateJavaScript(script) { [weak self] _, error in
                guard let self, let error else { return }
                if let waiter = self.exportWaiter {
                    self.exportWaiter = nil
                    waiter.resume(throwing: SkinError.exportFailed(error.localizedDescription))
                }
            }
        }
    }

    // MARK: - Cierre

    func shutdown() {
        server?.stop()
        server = nil
        webView?.configuration.userContentController.removeScriptMessageHandler(forName: "skin")
        webView?.stopLoading()
        webView?.navigationDelegate = nil
        webView = nil
        isReady = false
        styleInjected = false
        if let waiter = exportWaiter {
            exportWaiter = nil
            waiter.resume(throwing: SkinError.notReady)
        }
    }

    // MARK: - Preview: tamaño, adjunto y diagnóstico

    /// La `SkinPreviewContainer` avisa cuando el WKWebView se adjunta a la
    /// jerarquía SwiftUI con un tamaño real. Si la página ya está cargada, se
    /// fuerza el resize y la comprobación de dibujo.
    func notePreviewAttached(size: CGSize) {
        guard size.width > 1, size.height > 1 else { return }
        let firstRealSize = attachedSize.width <= 1 || attachedSize.height <= 1
        attachedSize = size
        guard webView != nil, !refreshScheduled else { return }
        if firstRealSize {
            refreshScheduled = true
            Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 400_000_000)
                await self?.kickAndCheckPreview(reloadPolicy: true)
            }
        }
    }

    /// Oculta/elimina la pantalla de bienvenida y cualquier overlay de la página
    /// que tape el canvas 3D. Es idempotente y se ejecuta varias veces.
    private func dismissEngineOverlays() async {
        guard !overlaysDismissed else { return }
        if let result = try? await evaluateString(SkinScript.dismissOverlays) {
            overlaysDismissed = result.contains("\"hasOverlay\":false") || !result.contains("error")
        }
    }

    private func overlayDismissedReset() {
        overlaysDismissed = false
    }

    /// Botón «Recargar preview»: recarga la página del motor y vuelve a comprobar.
    func reloadPreview() async {
        guard let webView, let server else { return }
        let port = server.port
        guard port > 0, let url = URL(string: "http://127.0.0.1:\(port)/index_xhr.html") else { return }
        isReady = false
        previewDraws = nil
        previewDetail = ""
        jsErrors.removeAll()
        overlayDismissedReset()
        navigationError = nil
        styleInjected = false
        let reloadStarted = Date()
        var request = URLRequest(url: url)
        request.timeoutInterval = 60
        request.cachePolicy = .reloadIgnoringLocalCacheData
        webView.load(request)
        let deadline = Date().addingTimeInterval(90)
        while Date() < deadline {
            if let value = try? await evaluateString(SkinScript.ready) {
                if !styleInjected {
                    _ = try? await evaluateString(SkinScript.hide)
                    styleInjected = true
                }
                await dismissEngineOverlays()
                if SkinWebEngine.isUsableReadiness(value, allowMissingCanvas: Date().timeIntervalSince(reloadStarted) > 20) {
                    isReady = true
                    await finishPreviewCheck()
                    return
                }
            }
            try? await Task.sleep(nanoseconds: 500_000_000)
        }
        previewDraws = false
        previewDetail = "La página no volvió a estar lista al recargar."
    }

    private func finishPreviewCheck() async {
        // Tres intentos de resize separados; el ResizeObserver de la página
        // reajusta el renderer cuando el WKWebView tiene tamaño real.
        for attempt in 0..<3 {
            await dismissEngineOverlays()
            await kickPreview()
            try? await Task.sleep(nanoseconds: attempt == 0 ? 500_000_000 : 900_000_000)
            if await checkPreviewCanvas() {
                return
            }
        }
        previewDraws = false
    }

    /// Reintenta una sola vez (auto-recuperación) y actualiza el diagnóstico.
    private func kickAndCheckPreview(reloadPolicy: Bool) async {
        await kickPreview()
        try? await Task.sleep(nanoseconds: 700_000_000)
        if await checkPreviewCanvas() { return }
        if reloadPolicy {
            await reloadPreview()
        }
    }

    private func kickPreview() async {
        _ = try? await evaluateString(SkinScript.kickLayout)
    }

    private func checkPreviewCanvas() async -> Bool {
        let started = Date()
        guard let raw = try? await evaluateString(SkinScript.canvasCheck),
              let data = raw.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            previewDraws = false
            previewDetail = "No se pudo comprobar el canvas 3D."
            stateText = "Preview no confirmada"
            return false
        }
        let ok = object["ok"] as? Bool ?? false
        previewDraws = ok
        let width = object["w"] as? Int ?? 0
        let height = object["h"] as? Int ?? 0
        let bytes = object["bytes"] as? Int ?? 0
        let hidden = object["hidden"] as? Bool ?? false
        let overlay = object["overlay"] as? Bool ?? false
        let reason = object["reason"] as? String ?? ""
        if let errors = object["errors"] as? [String], let first = errors.first, !first.isEmpty {
            jsErrors = [first]
        }
        let firstError = jsErrors.first ?? ""
        if ok {
            previewDetail = "Canvas \(width)×\(height) · \(bytes) B"
            stateText = "Preview lista"
        } else {
            let time = String(format: "%.1f", Date().timeIntervalSince(started) + 2.4)
            previewDetail = "Canvas \(width)×\(height) · bytes=\(bytes) · overlay=\(overlay) · hidden=\(hidden) · \(reason) \(firstError) [\(time)s]"
            stateText = "Preview sin imagen 3D (toca Recargar preview)"
            await kickPreview()
        }
        return ok
    }

    // MARK: - WebView

    private func makeWebView() -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        let controller = WKUserContentController()
        controller.add(SkinMessageProxy(delegate: self), name: "skin")
        controller.addUserScript(
            WKUserScript(
                source: SkinScript.bootstrap,
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            )
        )
        configuration.userContentController = controller
        let view = WKWebView(frame: CGRect(x: 0, y: 0, width: 360, height: 460), configuration: configuration)
        view.isOpaque = false
        view.backgroundColor = .clear
        view.scrollView.isScrollEnabled = false
        view.scrollView.backgroundColor = .clear
        view.allowsBackForwardNavigationGestures = false
        view.navigationDelegate = self
        return view
    }

    private func evaluateString(_ script: String) async throws -> String {
        guard let webView else { throw SkinError.notReady }
        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<String, Error>) in
            webView.evaluateJavaScript(script) { result, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                if let text = result as? String {
                    continuation.resume(returning: text)
                } else if let value = result {
                    continuation.resume(returning: String(describing: value))
                } else {
                    continuation.resume(returning: "")
                }
            }
        }
    }

    /// `allowMissingCanvas`: a los ~20 s sin canvas (WebGL lento o no disponible)
    /// se acepta el motor igualmente: la generación del skin no necesita canvas.
    private static func isUsableReadiness(_ value: String, allowMissingCanvas: Bool = false) -> Bool {
        guard !value.hasPrefix("ERR") else { return false }
        let wardrobe = value.contains("wardrobe=object")
        let export = value.contains("export=function")
        guard wardrobe, export else { return false }
        if value.contains("listo=true") { return true }
        if value.contains("canvas=0") && !allowMissingCanvas { return false }
        // Fallback: la página cargó el motor aunque el canvas 3D aún no marque
        // `alokPreviewReady` (p. ej. WebGL lento). La generación igual funciona.
        return true
    }

    private static func selectionJSON(_ selection: [String: Int]) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: selection, options: [.sortedKeys]),
              let text = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return text
    }

    private func parseExport(_ data: Data) -> [SkinExportFile]? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let files = object["files"] as? [[String: Any]],
              !files.isEmpty else { return nil }
        var result: [SkinExportFile] = []
        result.reserveCapacity(files.count)
        for file in files {
            guard let name = file["n"] as? String,
                  let encoded = file["d"] as? String,
                  let bytes = Data(base64Encoded: encoded) else { continue }
            result.append(SkinExportFile(path: name, data: bytes))
        }
        return result.isEmpty ? nil : result
    }
}

// MARK: - Bridge JS

extension SkinWebEngine: WKScriptMessageHandler {

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == "skin" else { return }
        guard let waiter = exportWaiter else { return }
        exportWaiter = nil
        guard let text = message.body as? String else {
            waiter.resume(throwing: SkinError.exportFailed("respuesta no reconocida del motor"))
            return
        }
        if text.hasPrefix("ERR:") {
            let detail = String(text.dropFirst(4))
            if detail == "zip" {
                waiter.resume(throwing: SkinError.exportFailed("el ZIP del motor no es válido"))
            } else {
                waiter.resume(throwing: SkinError.exportFailed(detail))
            }
            return
        }
        guard let data = text.data(using: .utf8), let files = parseExport(data) else {
            waiter.resume(throwing: SkinError.exportFailed("respuesta no reconocida del motor"))
            return
        }
        waiter.resume(returning: files)
    }
}

// MARK: - Navegación

extension SkinWebEngine: WKNavigationDelegate {

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        // La pantalla de bienvenida de la página se oculta desde documentStart,
        // pero se refuerza en cuanto termina de cargar y se elimina del DOM.
        Task { @MainActor [weak self] in
            guard let self else { return }
            _ = try? await self.evaluateString(SkinScript.hide)
            await self.dismissEngineOverlays()
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        navigationError = error.localizedDescription
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        navigationError = error.localizedDescription
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        isReady = false
        navigationError = nil
        stateText = "El motor se reinició; vuelve a entrar en Skins."
    }
}

// MARK: - Proxy débil para el message handler

private final class SkinMessageProxy: NSObject, WKScriptMessageHandler {

    weak var delegate: WKScriptMessageHandler?

    init(delegate: WKScriptMessageHandler) {
        self.delegate = delegate
        super.init()
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        delegate?.userContentController(userContentController, didReceive: message)
    }
}

// MARK: - Guiones JS (idénticos a los de la app original)

private enum SkinScript {

    static let hide = """
    var s=document.createElement('style');s.textContent='#welcome-overlay,#preview-message,.preview-message{display:none!important;}header.topbar,.intro,.panel,footer,#fish-menu,.fish-menu,.fish-menu-toggle,.stage-head,.stage-footer{display:none!important;}html,body{background:transparent!important;margin:0!important;overflow:hidden!important;}.workspace{padding:0!important;}.stage{height:100%!important;min-height:100%!important;padding:8px!important;}#viewport{height:100%!important;min-height:320px!important;}html,body{touch-action:pan-y!important;overscroll-behavior:none!important;}#viewport,#viewport canvas,.stage{touch-action:pan-y!important;}';document.documentElement.appendChild(s);
    """

    static let ready = """
    (function(){ try { var c = document.querySelectorAll('canvas').length; return 'listo=' + (window.alokPreviewReady === true) + ' canvas=' + c + ' wardrobe=' + (typeof window.alokWardrobe) + ' export=' + (typeof window.alokExport) + ' tres=' + (typeof window.__THREE__) + ' msg=' + (document.getElementById('preview-message') ? document.getElementById('preview-message').textContent.slice(0,50) : '-'); } catch(e) { return 'ERR ' + e.message; } })();
    """

    static let catalog = """
    (function(){ try { var a = window.alokWardrobe && window.alokWardrobe.assets; if (!a || !a.itemCatalog) { return ''; } var fields = ['hair','top','bottom','shoes','mask','face','action']; var itemCatalog = {}; for (var i = 0; i < fields.length; i++) { var f = fields[i]; var list = a.itemCatalog[f] || []; var out = []; for (var j = 0; j < list.length; j++) { var it = list[j]; out.push({ id: String(it.id), name: String(it.name), isDefault: !!it.default, globalIndex: j }); } itemCatalog[f] = out; } return JSON.stringify({ characterId: a.characterId || '', characterName: a.characterName || '', versionInventory: a.versionInventory || {}, itemCatalog: itemCatalog }); } catch(e) { return ''; } })();
    """

    static let bootstrap = """
    (function(){ try {
      window.__jarvisJSErrors = [];
      window.addEventListener('error', function(e){ try { window.__jarvisJSErrors.push(String((e && e.message) || e)); } catch(x){} });
      window.addEventListener('unhandledrejection', function(e){ try { var r = e && e.reason; window.__jarvisJSErrors.push('reject: ' + String((r && r.message) || r)); } catch(x){} });
      // Bloqueo defensivo: aunque alguna capa reenvíe eventos al motor, un
      // arrastre horizontal no debe mover nada (el vertical sigue permitido).
      try {
        var hsX = 0, hsY = 0, hsActive = false;
        document.addEventListener('touchstart', function(e){ try { if (e.touches && e.touches.length === 1) { hsX = e.touches[0].clientX; hsY = e.touches[0].clientY; hsActive = true; } } catch(x){} }, { capture: true, passive: true });
        document.addEventListener('touchmove', function(e){ try { if (!hsActive || !e.touches || e.touches.length !== 1) return; var dx = e.touches[0].clientX - hsX; var dy = e.touches[0].clientY - hsY; if (Math.abs(dx) > 6 && Math.abs(dx) > Math.abs(dy)) { e.preventDefault(); e.stopPropagation(); } } catch(x){} }, { capture: true, passive: false });
        document.addEventListener('touchend', function(){ hsActive = false; }, { capture: true, passive: true });
        document.addEventListener('gesturestart', function(e){ try { e.preventDefault(); } catch(x){} }, { capture: true, passive: false });
        var psX = 0, psY = 0, psActive = false;
        document.addEventListener('pointerdown', function(e){ try { if (e.pointerType === 'mouse') return; psX = e.clientX; psY = e.clientY; psActive = true; } catch(x){} }, { capture: true, passive: true });
        document.addEventListener('pointermove', function(e){ try { if (!psActive) return; var dx = e.clientX - psX; var dy = e.clientY - psY; if (Math.abs(dx) > 6 && Math.abs(dx) > Math.abs(dy)) { e.preventDefault(); e.stopPropagation(); } } catch(x){} }, { capture: true, passive: false });
        document.addEventListener('pointerup', function(){ psActive = false; }, { capture: true, passive: true });
      } catch (x) {}
      var css = '#welcome-overlay,.welcome-card,#preview-message,.preview-message{display:none!important;opacity:0!important;visibility:hidden!important;pointer-events:none!important;}header.topbar,.intro,.panel,footer,#fish-menu,.fish-menu,.fish-menu-toggle,.stage-head,.stage-footer{display:none!important;}html,body{background:transparent!important;margin:0!important;overflow:hidden!important;}.workspace{padding:0!important;}.stage{height:100%!important;min-height:100%!important;padding:8px!important;}#viewport{height:100%!important;min-height:320px!important;}html,body{touch-action:pan-y!important;overscroll-behavior:none!important;}#viewport,#viewport canvas,.stage{touch-action:pan-y!important;}';
      var inject = function(){ try { var s = document.createElement('style'); s.textContent = css; (document.head || document.documentElement).appendChild(s); } catch(e) {} };
      if (document.documentElement) { inject(); } else { document.addEventListener('DOMContentLoaded', inject); }
      document.addEventListener('DOMContentLoaded', inject);
    } catch(e) {} })();
    """

    static let dismissOverlays = """
    (function(){ try {
      var removed = 0, clicked = false;
      try { sessionStorage.setItem('nminhios-welcome-seen', '1'); } catch(e) {}
      var enter = document.getElementById('welcome-enter');
      if (enter) { try { enter.click(); clicked = true; } catch(e) {} }
      try {
        var overlay = document.getElementById('welcome-overlay');
        if (overlay) {
          overlay.style.setProperty('display', 'none', 'important');
          overlay.style.setProperty('pointer-events', 'none', 'important');
          if (overlay.parentNode) { overlay.parentNode.removeChild(overlay); removed++; }
        }
      } catch(e) {}
      try {
        var nodes = document.querySelectorAll('#welcome-overlay,.welcome-card,.welcome-splash,[role="dialog"]');
        for (var i = 0; i < nodes.length; i++) {
          var n = nodes[i];
          if (n.querySelector && n.querySelector('canvas')) continue;
          n.style.setProperty('display', 'none', 'important');
          if (n.parentNode) { n.parentNode.removeChild(n); removed++; }
        }
      } catch(e) {}
      try {
        var s = document.createElement('style');
        s.textContent = '#welcome-overlay,.welcome-card,.welcome-splash{display:none!important;}';
        document.documentElement.appendChild(s);
      } catch(e) {}
      return JSON.stringify({ removed: removed, clicked: clicked, hasOverlay: !!document.querySelector('#welcome-overlay') });
    } catch(e) { return JSON.stringify({ error: String(e) }); } })();
    """

    static let errorCapture = """
    window.__jarvisJSErrors = [];
    window.addEventListener('error', function(e){ try { window.__jarvisJSErrors.push(String((e && e.message) || e)); } catch(x){} });
    window.addEventListener('unhandledrejection', function(e){ try { var r = e && e.reason; window.__jarvisJSErrors.push('reject: ' + String((r && r.message) || r)); } catch(x){} });
    """

    static let kickLayout = """
    (function(){ try {
      var vp = document.getElementById('viewport');
      if (vp) { vp.style.height = '100%'; vp.style.minHeight = '320px'; }
      var stage = document.querySelector('.stage');
      if (stage) { stage.style.height = '100%'; stage.style.minHeight = '100%'; }
      window.dispatchEvent(new Event('resize'));
      document.dispatchEvent(new Event('visibilitychange'));
      window.scrollTo(0, 0);
    } catch(e) {} })();
    """

    static let canvasCheck = """
    (function(){ try {
      window.__jarvisJSErrors = window.__jarvisJSErrors || [];
      var c = document.querySelector('#viewport canvas');
      if (!c) { return JSON.stringify({ ok: false, reason: 'sin-canvas', errors: window.__jarvisJSErrors.slice(0, 1) }); }
      var r = c.getBoundingClientRect();
      var data = '';
      try { data = c.toDataURL('image/png'); } catch (e) {
        return JSON.stringify({ ok: false, w: Math.round(r.width), h: Math.round(r.height), reason: 'canvas-protegido', errors: window.__jarvisJSErrors.slice(0, 1) });
      }
      var ok = r.width > 10 && r.height > 10 && data.length > 5000;
      return JSON.stringify({
        ok: ok,
        w: Math.round(r.width),
        h: Math.round(r.height),
        bytes: data.length,
        overlay: !!document.getElementById('welcome-overlay'),
        hidden: document.hidden === true,
        reason: document.hidden === true ? 'documento-oculto' : (window.alokPreviewReady === true ? '' : 'preview-no-lista'),
        errors: window.__jarvisJSErrors.slice(0, 1)
      });
    } catch(e) { return JSON.stringify({ ok: false, reason: String(e) }); } })();
    """

    static func selection(_ selectionJSON: String, version: String) -> String {
        return """
        (function(){
          var sel = \(selectionJSON);
          for (var k in sel) { var el = document.getElementById(k); if (el) el.value = String(sel[k]); }
          var v = document.getElementById('version');
          if (v) { v.value = '\(version)'; }
          if (window.currentAlokVersion !== undefined) { window.currentAlokVersion = '\(version)'; }
          if (typeof window.alokWardrobe === 'object' && window.alokWardrobe) { try { window.alokWardrobe.getVersion = function(){ return '\(version)'; }; } catch(e) {} }
          try { window.dispatchEvent(new CustomEvent('wardrobe-change', { detail: sel })); } catch(e) {}
        })();
        """
    }

    static func export(_ selectionJSON: String, version: String) -> String {
        return """
        (function(){
          try {
            var sel = \(selectionJSON);
            var ver = '\(version)';
            var pre = (typeof window.alokEnsureExport === 'function')
              ? window.alokEnsureExport(function(){}, undefined)
              : Promise.resolve();
            pre.then(function(){
              return window.alokExport(sel, ver, function(){});
            }).then(function(bytes){
              var entries = null;
              try { entries = window.fflate.unzipSync(bytes); } catch(err) { entries = null; }
              if (!entries) {
                window.webkit.messageHandlers.skin.postMessage('ERR:zip');
                return;
              }
              var out = [];
              for (var name in entries) {
                var d = entries[name];
                var s = '';
                for (var i = 0; i < d.length; i++) { s += String.fromCharCode(d[i]); }
                out.push({ n: name, d: btoa(s) });
              }
              window.webkit.messageHandlers.skin.postMessage(JSON.stringify({ files: out }));
            }).catch(function(e){
              window.webkit.messageHandlers.skin.postMessage('ERR:' + (e && e.message ? e.message : String(e)));
            });
          } catch(e) {
            window.webkit.messageHandlers.skin.postMessage('ERR:' + (e && e.message ? e.message : String(e)));
          }
        })();
        """
    }
}
