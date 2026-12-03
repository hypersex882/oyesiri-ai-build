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

    private var server: SkinLocalServer?
    private var exportWaiter: CheckedContinuation<[SkinExportFile], Error>?
    private var navigationError: String?
    private var styleInjected = false
    private var currentVersion: SkinGameVersion?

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
                let allowMissingCanvas = Date().timeIntervalSince(startedAt) > 20
                if SkinWebEngine.isUsableReadiness(value, allowMissingCanvas: allowMissingCanvas) {
                    isReady = true
                    stateText = "Preview lista"
                    progress(1)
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

    // MARK: - WebView

    private func makeWebView() -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        let controller = WKUserContentController()
        controller.add(SkinMessageProxy(delegate: self), name: "skin")
        configuration.userContentController = controller
        let view = WKWebView(frame: .zero, configuration: configuration)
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
    var s=document.createElement('style');s.textContent='#welcome-overlay,#preview-message,.preview-message{display:none!important;}header.topbar,.intro,.panel,footer,#fish-menu,.fish-menu,.fish-menu-toggle,.stage-head,.stage-footer{display:none!important;}html,body{background:transparent!important;margin:0!important;overflow:hidden!important;}.workspace{padding:0!important;}.stage{height:100%!important;min-height:100%!important;padding:8px!important;}#viewport{height:100%!important;min-height:320px!important;}';document.documentElement.appendChild(s);
    """

    static let ready = """
    (function(){ try { var c = document.querySelectorAll('canvas').length; return 'listo=' + (window.alokPreviewReady === true) + ' canvas=' + c + ' wardrobe=' + (typeof window.alokWardrobe) + ' export=' + (typeof window.alokExport) + ' tres=' + (typeof window.__THREE__) + ' msg=' + (document.getElementById('preview-message') ? document.getElementById('preview-message').textContent.slice(0,50) : '-'); } catch(e) { return 'ERR ' + e.message; } })();
    """

    static let catalog = """
    (function(){ try { var a = window.alokWardrobe && window.alokWardrobe.assets; if (!a || !a.itemCatalog) { return ''; } var fields = ['hair','top','bottom','shoes','mask','face','action']; var itemCatalog = {}; for (var i = 0; i < fields.length; i++) { var f = fields[i]; var list = a.itemCatalog[f] || []; var out = []; for (var j = 0; j < list.length; j++) { var it = list[j]; out.push({ id: String(it.id), name: String(it.name), isDefault: !!it.default, globalIndex: j }); } itemCatalog[f] = out; } return JSON.stringify({ characterId: a.characterId || '', characterName: a.characterName || '', versionInventory: a.versionInventory || {}, itemCatalog: itemCatalog }); } catch(e) { return ''; } })();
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
