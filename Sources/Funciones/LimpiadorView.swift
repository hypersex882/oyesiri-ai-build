import SwiftUI

/// Pantalla «Limpiador»: mide y libera la caché temporal (`Library/Caches` y
/// `tmp`) de los contenedores resueltos. Medir es solo lectura; borrar exige
/// confirmación y nunca toca datos de usuario ni archivos del juego.
struct LimpiadorView: View {
    @EnvironmentObject private var state: AppState
    @ObservedObject private var engine = FuncionesEngine.shared

    @State private var confirmarLimpieza = false
    @State private var trabajando = false
    @State private var valorBarra: Double = 0.12

    /// Cualquier operación del limpiador en curso (incluida la re-medición).
    private var ocupado: Bool {
        trabajando || engine.isScanningCache || engine.isCleaningCache
    }

    private var puedeLimpiar: Bool {
        engine.totalCacheBytes > 0 && !ocupado
    }

    private var appsAfectadas: Int {
        Set(engine.cacheItems.map(\.containerID)).count
    }

    private var pildora: (texto: String, kind: PillKind) {
        if engine.isScanningCache { return ("MIDIENDO", .warn) }
        if engine.isCleaningCache { return ("LIMPIANDO", .warn) }
        if engine.cacheStatus == "Sin escanear" { return ("SIN ESCANEAR", .off) }
        if engine.totalCacheBytes > 0 { return ("POR LIBERAR", .accent) }
        return ("LIMPIO", .ok)
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                ScreenHeader(
                    eyebrow: "MANTENIMIENTO",
                    title: "Limpiador",
                    subtitle: "Mide y libera la caché temporal de las apps detectadas."
                )
                tarjetaResumen
                botones
                WarningBanner(
                    text: "Solo se borra Library/Caches y tmp de las apps listadas; nunca datos de usuario ni el juego."
                )
                SectionLabel(text: "GRUPOS DE CACHÉ")
                contenidoLista
                pie
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 108)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle("Limpiador")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if engine.containers.isEmpty && !engine.isLoadingContainers {
                Task { await engine.reloadContainers() }
            }
        }
        .alert("¿Liberar espacio?", isPresented: $confirmarLimpieza) {
            Button("Cancelar", role: .cancel) {}
            Button("Liberar", role: .destructive) {
                liberar()
            }
        } message: {
            Text(
                "Se borrará el contenido de \(engine.cacheItems.count) grupos de caché " +
                "(\(Formatting.bytes(engine.totalCacheBytes))) en \(appsAfectadas) apps. " +
                "No se tocan datos de usuario ni del juego."
            )
        }
        .task(id: ocupado) {
            await animarBarra()
        }
    }

    // MARK: - Resumen

    private var tarjetaResumen: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 13) {
                HStack(alignment: .top, spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("ESPACIO RECUPERABLE")
                            .font(Typography.micro)
                            .kerning(1.3)
                            .foregroundStyle(Tokens.textTertiary)
                        Text(Formatting.bytes(engine.totalCacheBytes))
                            .font(Typography.numberLarge)
                            .foregroundStyle(Tokens.textPrimary)
                        Text("\(engine.cacheItems.count) grupos medidos")
                            .font(Typography.caption)
                            .foregroundStyle(Tokens.textSecondary)
                    }
                    Spacer(minLength: 8)
                    StatusPill(text: pildora.texto, kind: pildora.kind)
                }

                if ocupado {
                    ProgressBar(value: valorBarra)
                    Text(engine.cacheStatus.isEmpty ? "Trabajando…" : engine.cacheStatus)
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Divider().overlay(Tokens.separator)
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("ESTADO")
                            .font(.system(size: 9, weight: .heavy))
                            .kerning(1.2)
                            .foregroundStyle(Tokens.textTertiary)
                        Spacer(minLength: 8)
                        Text(engine.cacheStatus)
                            .font(Typography.captionStrong)
                            .foregroundStyle(Tokens.textPrimary)
                            .multilineTextAlignment(.trailing)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    // MARK: - Acciones

    private var botones: some View {
        HStack(spacing: 10) {
            SecondaryButton(
                engine.isScanningCache ? "Escaneando…" : "Escanear",
                systemImage: "magnifyingglass"
            ) {
                escanear()
            }
            .disabled(ocupado)
            .opacity(ocupado ? 0.5 : 1)

            PrimaryButton(
                engine.isCleaningCache ? "Liberando…" : "Liberar espacio",
                systemImage: "trash"
            ) {
                confirmarLimpieza = true
            }
            .disabled(!puedeLimpiar)
            .opacity(puedeLimpiar ? 1 : 0.5)
        }
    }

    // MARK: - Lista

    @ViewBuilder
    private var contenidoLista: some View {
        if !engine.cacheItems.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(engine.cacheItems) { item in
                    filaCache(item)
                }
            }
        } else if ocupado {
            EmptyState(
                systemImage: "hourglass",
                title: "Midiendo caché",
                message: engine.cacheStatus
            )
        } else {
            EmptyState(
                systemImage: "sparkles",
                title: "Sin caché medida",
                message: "Pulsa «Escanear» para medir Library/Caches y tmp de las apps detectadas.",
                actionTitle: "Escanear ahora",
                action: { escanear() }
            )
        }
    }

    private func filaCache(_ item: CacheItem) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(nombreApp(item))
                    .font(Typography.rowTitle)
                    .foregroundStyle(Tokens.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text(Formatting.bytes(item.bytes))
                    .font(Typography.captionStrong)
                    .foregroundStyle(Tokens.textPrimary)
            }
            HStack(spacing: 8) {
                Text(item.title)
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textSecondary)
                if item.safe {
                    StatusPill(text: "SEGURO", kind: .ok)
                }
                Spacer(minLength: 0)
            }
            Text(item.path)
                .font(Typography.mono)
                .foregroundStyle(Tokens.textTertiary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCardBackground(cornerRadius: 14)
    }

    private var pie: some View {
        Text("Los tamaños son aproximados: se miden con un presupuesto de tiempo para no bloquear la app.")
            .font(Typography.caption)
            .foregroundStyle(Tokens.textTertiary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 2)
    }

    // MARK: - Acciones

    private func nombreApp(_ item: CacheItem) -> String {
        engine.containers.first(where: { $0.bundleID == item.containerID })?.displayName
            ?? item.containerID
    }

    private func escanear() {
        guard !ocupado else { return }
        trabajando = true
        Task {
            await engine.scanCaches()
            trabajando = false
            let resumen = engine.cacheItems.isEmpty
                ? "No hay caché que liberar"
                : "\(engine.cacheItems.count) grupos · \(Formatting.bytes(engine.totalCacheBytes))"
            state.showToast(resumen, style: .success)
            state.appendLog("Limpiador: \(resumen)", kind: .info)
        }
    }

    private func liberar() {
        guard puedeLimpiar else { return }
        trabajando = true
        Task {
            let freed = await engine.cleanCaches()
            trabajando = false
            let liberado = Formatting.bytes(freed)
            if freed > 0 {
                state.showToast("Liberados \(liberado)", style: .success)
                state.appendLog("Limpiador: liberados \(liberado) de caché", kind: .success)
            } else {
                state.showToast("Liberados \(liberado) · no quedaba caché", style: .info)
                state.appendLog("Limpiador: liberados \(liberado) de caché (sin cambios)", kind: .info)
            }
        }
    }

    private func animarBarra() async {
        valorBarra = 0.12
        guard ocupado else { return }
        while !Task.isCancelled && ocupado {
            withAnimation(.easeInOut(duration: 0.85)) {
                valorBarra = 0.94
            }
            try? await Task.sleep(nanoseconds: 850_000_000)
            guard !Task.isCancelled, ocupado else { return }
            withAnimation(.easeInOut(duration: 0.85)) {
                valorBarra = 0.12
            }
            try? await Task.sleep(nanoseconds: 850_000_000)
        }
    }
}
