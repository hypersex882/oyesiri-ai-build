import Foundation
import SwiftUI

/// Estado del outfit en el preview AIM.
///
/// Estrategia *stale-while-revalidate*: primero se pinta el último GLB cacheado
/// (si existe) y después se refresca contra el servidor. Un error de red **no**
/// borra el modelo ya cargado: el personaje nunca desaparece.
@MainActor
final class OutfitViewModel: ObservableObject {

    /// Slots cuyo GLB es imprescindible para que el outfit se vea completo. Si falta
    /// alguno, el GLB enseñaría un cuerpo semidesnudo: mejor el personaje de la app.
    private static let coreSlots: Set<String> = ["top", "bottom", "feet", "bundle"]

    enum State: Equatable {
        case idle
        case notLinked
        case loading(cached: Bool)
        case ready(FFOutfit, cacheHit: Bool)
        case fallback(FFError)
    }

    @Published private(set) var state: State = .idle
    /// URL local del GLB a renderizar; `nil` = personaje actual (OBJ/procedural).
    @Published private(set) var modelURL: URL?
    /// PNG del outfit exacto cuando el proveedor no entrega mallas 3D.
    @Published private(set) var previewImageURL: URL?
    /// SHA-256 del GLB aplicado actualmente (0.8.8): permite recargar la escena
    /// cuando el servidor regenera el modelo aunque la ruta local sea la misma.
    private var lastGLBSHA: String?

    @Published private(set) var revision: Int = 0
    @Published private(set) var revision: Int = 0
    @Published private(set) var nickname: String?

    private var task: Task<Void, Never>?
    private var lastInput: (uid: String, region: FFRegion, session: RemoteSession)?

    /// `nonisolated` para poder crear el objeto desde el inicializador de una
    /// propiedad de la vista (contexto no aislado) sin diagnósticos de
    /// concurrencia; todos los campos tienen valor por defecto.
    nonisolated init() {}

    // MARK: - Derivados para la vista

    var isBusy: Bool {
        if case .loading = state { return true }
        return false
    }

    var outfit: FFOutfit? {
        if case .ready(let model, _) = state { return model }
        return nil
    }

    /// Modo DEMO explícito del servidor: es un éxito, no un error; el chip lo
    /// marca como `DEMO · OUTFIT`.
    var isDemo: Bool {
        if case .ready(let model, _) = state { return model.demo }
        return false
    }

    /// Outfit real con alguna prenda sin malla 3D (vista parcial).
    var isPartial: Bool {
        if case .ready(let model, _) = state { return model.partial }
        return false
    }

    var renderedCount: Int {
        if case .ready(let model, _) = state { return model.renderableCount }
        return 0
    }

    var failure: FFError? {
        if case .fallback(let error) = state { return error }
        return nil
    }

    var chipTitle: String {
        switch state {
        case .idle:
            return "SIN OUTFIT"
        case .notLinked:
            return "VINCULAR UID"
        case .loading:
            return "OUTFIT…"
        case .ready(let model, _):
            if model.demo { return "DEMO · OUTFIT" }
            if let nickname, !nickname.isEmpty {
                return "OUTFIT · \(nickname.uppercased())"
            }
            return "OUTFIT FF"
        case .fallback:
            return "SIN OUTFIT"
        }
    }

    var chipIcon: String {
        switch state {
        case .idle: return "person.crop.square"
        case .notLinked: return "person.badge.plus"
        case .loading: return "arrow.triangle.2.circlepath"
        case .ready(let model, _): return model.demo ? "testtube.2" : "checkmark.seal.fill"
        case .fallback: return "exclamationmark.triangle.fill"
        }
    }

    // MARK: - Ciclo de vida

    /// Carga (o recarga) el outfit de la cuenta vinculada. Cancelar la tarea
    /// anterior es seguro: `OutfitService` deduplica y cachea por `cacheKey`.
    func load(uid: String?, region: String?, session: RemoteSession?) {
        task?.cancel()
        guard let uid,
              FFUID.isValid(FFUID.normalize(uid)),
              let regionCode = region,
              let region = FFRegion.from(regionCode),
              let session else {
            clearModel()
            lastInput = nil
            nickname = nil
            previewImageURL = nil
            state = .notLinked
            return
        }
        let cleanUID = FFUID.normalize(uid)
        lastInput = (cleanUID, region, session)
        task = Task { @MainActor [weak self] in
            await self?.run(uid: cleanUID, region: region, session: session)
        }
    }

    func retry() {
        guard let input = lastInput else { return }
        load(uid: input.uid, region: input.region.serverCode, session: input.session)
    }

    func cancel() {
        task?.cancel()
        task = nil
    }

    // MARK: - Interno

    private func run(uid: String, region: FFRegion, session: RemoteSession) async {
        let service = OutfitService.shared
        // El nickname es de la respuesta viva (nunca de la caché): al cambiar de
        // cuenta no debe quedar el de la anterior en el chip.
        nickname = nil

        // 1) Caché: pinta al instante y sigue con la red. El acierto de caché no
        // trae nickname (no se persiste): se usa el de Keychain/memoria si lo hay.
        if let cached = await service.lastCachedOutfit(uid: uid, region: region) {
            guard !Task.isCancelled else { return }
            if modelURL != cached.url {
                modelURL = cached.url
                lastGLBSHA = nil
                revision += 1
            }
            state = .loading(cached: true)
        } else {
            guard !Task.isCancelled else { return }
            state = .loading(cached: false)
        }

        do {
            // 2) Descriptor del servidor.
            var outfit = try await service.fetchOutfit(uid: uid, region: region, session: session)
            try Task.checkCancellation()
            nickname = outfit.nickname

            // 2b) Catálogo disponible pero GLB pendiente de ensamblar: se pide
            // el ensamblado UNA vez y se re-consulta el descriptor.
            if outfit.awaitsServerAssembly {
                state = .loading(cached: false)
                let built = await service.triggerServerAssembly(session: session)
                try Task.checkCancellation()
                if built,
                   let refreshed = try? await service.fetchOutfit(
                       uid: uid, region: region, session: session
                   ),
                   refreshed.isGLBUsable {
                    outfit = refreshed
                    nickname = refreshed.nickname
                }
            }

            guard outfit.isGLBUsable else {
                // 0.8.1: el PNG del API era arte promocional genérico (no el outfit
                // real). Sin GLB 3D se mantiene el personaje de la app con estado
                // "SIN OUTFIT" en el chip; nunca se superpone un cartel 2D.
                previewImageURL = nil
                state = .fallback(.glbUnavailable)
                return
            }
            previewImageURL = nil

            // 0.8.2: se pinta el GLB si AL MENOS UNA prenda principal tiene malla;
            // las que falten (típico: zapatos/efectos sin asset) simplemente no
            // aparecen. Solo sin ninguna prenda principal se vuelve al personaje
            // de la app (evita el "cuerpo semidesnudo" sin ropa).
            let renderableCore = Set(outfit.clothes.filter(\.renderable).map { $0.type.lowercased() })
                .intersection(Self.coreSlots)
            guard !renderableCore.isEmpty else {
                state = .fallback(.glbUnavailable)
                return
            }

            // 3) GLB verificado (caché o descarga autenticada con la sesión).
            let url = try await service.ensureGLB(for: outfit, session: session)
            try Task.checkCancellation()
            let sha = (outfit.glbSHA256 ?? "").lowercased()
            if modelURL != url || lastGLBSHA != sha {
                modelURL = url
                lastGLBSHA = sha
                revision += 1
            }
            state = .ready(outfit, cacheHit: false)
        } catch is CancellationError {
            return
        } catch let error as FFError {
            guard error != .cancelled else { return }
            // No se borra `modelURL`: si había GLB de caché, se queda visible.
            state = .fallback(error)
        } catch {
            state = .fallback(.server)
        }
    }

    private func clearModel() {
        previewImageURL = nil
        lastGLBSHA = nil
        if modelURL != nil {
            modelURL = nil
            revision += 1
        }
    }
}
