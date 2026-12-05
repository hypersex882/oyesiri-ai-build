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
    @State private var seleccion: Set<String> = []

    /// Cualquier operación del limpiador en curso (incluida la re-medición).
    private var ocupado: Bool {
        trabajando || engine.isScanningCache || engine.isCleaningCache
    }

    private var seleccionados: [CacheItem] {
        engine.cacheItems.filter { seleccion.contains($0.id) }
    }

    private var bytesSeleccionados: Int64 {
        seleccionados.reduce(Int64(0)) { $0 + $1.bytes }
    }

    private var todosSeleccionados: Bool {
        !engine.cacheItems.isEmpty && seleccion.count == engine.cacheItems.count
    }

    private var puedeLimpiar: Bool {
        !seleccionados.isEmpty && !ocupado
    }

    private var appsAfectadas: Int {
        Set(seleccionados.map(\.containerID)).count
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
                selectorRapido
                contenidoLista
                pie
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 108)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
        .clipped()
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
                "Se borrará el contenido de \(seleccionados.count) grupos de caché " +
                "(\(Formatting.bytes(bytesSeleccionados))) en \(appsAfectadas) apps. " +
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
                        Text("\(engine.cacheItems.count) grupos · \(seleccionados.count) seleccionados")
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
                engine.isCleaningCache
                    ? "Liberando…"
                    : (seleccionados.isEmpty ? "Liberar espacio" : "Liberar \(Formatting.bytes(bytesSeleccionados))"),
                systemImage: "trash"
            ) {
                confirmarLimpieza = true
            }
            .disabled(!puedeLimpiar)
            .opacity(puedeLimpiar ? 1 : 0.5)
        }
    }

    // MARK: - Lista

    private var selectorRapido: some View {
        HStack(spacing: 8) {
            Button {
                guard !ocupado else { return }
                seleccion = Set(engine.cacheItems.map(\.id))
            } label: {
                Text("Todos")
                    .font(.system(size: 10, weight: .heavy))
                    .kerning(0.9)
                    .foregroundStyle(todosSeleccionados ? Tokens.textTertiary : Tokens.accentHi)
                    .padding(.horizontal, 10)
                    .frame(minHeight: 30)
                    .background(Tokens.surface, in: Capsule())
                    .overlay(Capsule().strokeBorder(Tokens.stroke, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .disabled(engine.cacheItems.isEmpty || ocupado)

            Button {
                guard !ocupado else { return }
                seleccion.removeAll()
            } label: {
                Text("Ninguno")
                    .font(.system(size: 10, weight: .heavy))
                    .kerning(0.9)
                    .foregroundStyle(seleccion.isEmpty ? Tokens.textTertiary : Tokens.accentHi)
                    .padding(.horizontal, 10)
                    .frame(minHeight: 30)
                    .background(Tokens.surface, in: Capsule())
                    .overlay(Capsule().strokeBorder(Tokens.stroke, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .disabled(seleccion.isEmpty || ocupado)

            Spacer(minLength: 6)
            if !seleccionados.isEmpty {
                Text("\(seleccionados.count) de \(engine.cacheItems.count) · \(Formatting.bytes(bytesSeleccionados))")
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
    }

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
        HStack(alignment: .top, spacing: 12) {
            Button {
                toggle(item)
            } label: {
                Image(systemName: seleccion.contains(item.id) ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(seleccion.contains(item.id) ? Tokens.accentHi : Tokens.textTertiary)
                    .padding(.top, 1)
            }
            .buttonStyle(.plain)
            .disabled(ocupado)
            .accessibilityLabel(seleccion.contains(item.id) ? "Quitar de la limpieza" : "Añadir a la limpieza")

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
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCardBackground(cornerRadius: 14)
        .contentShape(Rectangle())
        .onTapGesture { toggle(item) }
    }

    private func toggle(_ item: CacheItem) {
        guard !ocupado else { return }
        if seleccion.contains(item.id) {
            seleccion.remove(item.id)
        } else {
            seleccion.insert(item.id)
        }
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
            seleccion = Set(engine.cacheItems.map(\.id))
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
        let objetivos = seleccionados
        trabajando = true
        Task {
            let freed = await engine.cleanCaches(only: objetivos)
            seleccion = Set(engine.cacheItems.map(\.id))
            trabajando = false
            let liberado = Formatting.bytes(freed)
            if freed > 0 {
                state.showToast("Liberados \(liberado)", style: .success)
                state.appendLog("Limpiador: liberados \(liberado) de caché", kind: .success)
            } else {
                state.showToast("No se pudo liberar nada", style: .info)
                state.appendLog("Limpiador: sin cambios", kind: .info)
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
