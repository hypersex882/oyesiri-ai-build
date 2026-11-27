import Foundation

/// Datos de ejemplo de P0. Nada de red ni de sistemas reales.
enum MockData {

    static let device = DeviceInfo(
        model: "iPhone 14 Pro",
        systemName: "iOS 26.1",
        freeBytes: 127_152_537_600,
        appGroupActive: true,
        backendConnected: true,
        kernel: "bad_query"
    )

    static var update: UpdateInfo {
        UpdateInfo(
            installedVersion: "0.1.0 (1)",
            latestVersion: "0.2.0 (2)",
            notes: [
                "Mejoras en la navegación por pestañas.",
                "Nuevos ajustes de apariencia.",
                "Correcciones de accesibilidad."
            ],
            isUpdateAvailable: true
        )
    }

    static var containers: [AppContainer] {
        [
            AppContainer(
                id: UUID(),
                name: "Notas de Aurora",
                bundleID: "com.aurora.notes",
                bytes: 1_932_735_283,
                tint: .violet,
                folders: [
                    AppFolder(
                        id: UUID(),
                        name: "Documentos",
                        detail: "3 archivos",
                        files: [
                            file("nota-01.txt", 12_288, folder: "Documentos"),
                            file("ideas.md", 4_096, folder: "Documentos"),
                            file("lista.json", 2_048, folder: "Documentos")
                        ]
                    ),
                    AppFolder(
                        id: UUID(),
                        name: "Library",
                        detail: "2 archivos",
                        files: [
                            file("prefs.json", 2_048, folder: "Library"),
                            file("cache.db", 155_189_248, folder: "Library")
                        ]
                    ),
                    AppFolder(id: UUID(), name: "tmp", detail: "vacía", files: [])
                ]
            ),
            AppContainer(
                id: UUID(),
                name: "Pixel Studio",
                bundleID: "com.pixel.studio",
                bytes: 650_117_120,
                tint: .teal,
                folders: [
                    AppFolder(
                        id: UUID(),
                        name: "Documentos",
                        detail: "2 archivos",
                        files: [
                            file("proyecto.pxd", 25_165_824, folder: "Documentos"),
                            file("paleta.ase", 8_192, folder: "Documentos")
                        ]
                    ),
                    AppFolder(
                        id: UUID(),
                        name: "Library",
                        detail: "1 archivo",
                        files: [file("ajustes.json", 3_072, folder: "Library")]
                    ),
                    AppFolder(
                        id: UUID(),
                        name: "tmp",
                        detail: "1 archivo",
                        files: [file("render-01.png", 6_291_456, folder: "tmp")]
                    )
                ]
            ),
            AppContainer(
                id: UUID(),
                name: "Vault Player",
                bundleID: "com.vault.player",
                bytes: 2_576_980_378,
                tint: .amber,
                folders: [
                    AppFolder(
                        id: UUID(),
                        name: "Documentos",
                        detail: "1 archivo",
                        files: [file("biblioteca.db", 12_582_912, folder: "Documentos")]
                    ),
                    AppFolder(
                        id: UUID(),
                        name: "Library",
                        detail: "1 archivo",
                        files: [file("historial.json", 5_120, folder: "Library")]
                    ),
                    AppFolder(id: UUID(), name: "tmp", detail: "vacía", files: [])
                ]
            ),
            AppContainer(
                id: UUID(),
                name: "TaskFlow",
                bundleID: "com.taskflow.app",
                bytes: 100_663_296,
                tint: .blue,
                folders: [
                    AppFolder(
                        id: UUID(),
                        name: "Documentos",
                        detail: "1 archivo",
                        files: [file("tareas.json", 7_168, folder: "Documentos")]
                    ),
                    AppFolder(id: UUID(), name: "Library", detail: "vacía", files: []),
                    AppFolder(id: UUID(), name: "tmp", detail: "vacía", files: [])
                ]
            ),
            AppContainer(
                id: UUID(),
                name: "Nimbus Fotos",
                bundleID: "com.nimbus.photos",
                bytes: 1_288_490_188,
                tint: .red,
                folders: [
                    AppFolder(
                        id: UUID(),
                        name: "Documentos",
                        detail: "1 archivo",
                        files: [file("album-01.json", 18_432, folder: "Documentos")]
                    ),
                    AppFolder(
                        id: UUID(),
                        name: "Library",
                        detail: "1 archivo",
                        files: [file("miniatura.jpg", 225_280, folder: "Library")]
                    ),
                    AppFolder(id: UUID(), name: "tmp", detail: "vacía", files: [])
                ]
            )
        ]
    }

    static var patches: [PatchProject] {
        [
            patch(
                name: "Neon Dock",
                bundleID: "com.aurora.notes",
                rulePaths: ["dock.json", "dock.plist", "estilo.plist", "iconos.plist", "tema.cache", "dock.cache"],
                status: .saved,
                daysAgo: 2,
                accentHex: 0xE11D2E
            ),
            patch(
                name: "Borde Cobre",
                bundleID: "com.pixel.studio",
                rulePaths: ["bordes.json", "color.plist", "bordes.cache"],
                status: .applied,
                daysAgo: 5,
                accentHex: 0xF2B545
            ),
            patch(
                name: "Tinta Velvet",
                bundleID: "com.vault.player",
                rulePaths: ["tinta.plist", "velvet.json", "velvet.plist", "tinta.cache"],
                status: .saved,
                daysAgo: 8,
                accentHex: 0x8B5CF6
            ),
            patch(
                name: "Prisma Suave",
                bundleID: "com.taskflow.app",
                rulePaths: ["prisma.json", "prisma.plist"],
                status: .applied,
                daysAgo: 11,
                accentHex: 0x5DE7FF
            )
        ]
    }

    static var wallpapers: [WallpaperPackage] {
        [
            wallpaper("Aurora 01", colors: [0xFF4D5E, 0x8B5CF6, 0x07050A], variants: 3, megabytes: 2.1, installed: false, summary: "Degradado cálido con brillo superior."),
            wallpaper("Cobre", colors: [0xF2B545, 0xE11D2E, 0x1C0C24], variants: 2, megabytes: 1.8, installed: true, summary: "Ámbar y rojo con textura fina."),
            wallpaper("Prisma", colors: [0x8B5CF6, 0xE11D2E, 0x07050A], variants: 3, megabytes: 2.6, installed: false, summary: "Círculo cromático con giro suave."),
            wallpaper("Bruma", colors: [0x5DE7FF, 0x2F6BFF, 0x0B0810], variants: 2, megabytes: 2.2, installed: false, summary: "Azules fríos con niebla interior."),
            wallpaper("Óptica", colors: [0x7A1B4D, 0xE11D2E, 0x07050A], variants: 4, megabytes: 3.0, installed: true, summary: "Cono de luz sobre fondo profundo."),
            wallpaper("Noche", colors: [0x3DDB96, 0xE11D2E, 0x07050A], variants: 2, megabytes: 1.6, installed: false, summary: "Verde y rojo en penumbra.")
        ]
    }

    static var cacheGroups: [CacheGroup] {
        [
            CacheGroup(id: UUID(), name: "Imágenes en caché", bytes: 1_932_735_283),
            CacheGroup(id: UUID(), name: "Vídeos temporales", bytes: 754_974_720),
            CacheGroup(id: UUID(), name: "Miniaturas", bytes: 249_561_088),
            CacheGroup(id: UUID(), name: "Respuestas de red", bytes: 100_663_296)
        ]
    }

    static var repositories: [RepositorySource] {
        [
            RepositorySource(id: UUID(), name: "Repositorio Base", url: "https://repo.ejemplo/base", isAdded: true),
            RepositorySource(id: UUID(), name: "Extras", url: "https://repo.ejemplo/extras", isAdded: false),
            RepositorySource(id: UUID(), name: "Canal Beta", url: "https://repo.ejemplo/beta", isAdded: false)
        ]
    }

    static var gestalt: [GestaltSetting] {
        [
            GestaltSetting(id: UUID(), title: "Animaciones del sistema", subtitle: "Mantiene las transiciones suaves.", isOn: true),
            GestaltSetting(id: UUID(), title: "HUD de rendimiento", subtitle: "Muestra métricas sobre la app.", isOn: false),
            GestaltSetting(id: UUID(), title: "Audio espacial", subtitle: "Activa el procesado de audio.", isOn: true),
            GestaltSetting(id: UUID(), title: "Modo escritorio", subtitle: "Ventanas redimensionables en iPad.", isOn: false)
        ]
    }

    static var logSeed: [LogEntry] {
        let now = Date()
        return [
            LogEntry(id: UUID(), text: "Sesión iniciada · licencia verificada", date: now.addingTimeInterval(-240), kind: .success),
            LogEntry(id: UUID(), text: "Acceso al sistema comprobado", date: now.addingTimeInterval(-1_140), kind: .success),
            LogEntry(id: UUID(), text: "Parche «Borde Cobre» aplicado", date: now.addingTimeInterval(-3_720), kind: .info),
            LogEntry(id: UUID(), text: "Copia de seguridad creada", date: now.addingTimeInterval(-10_800), kind: .info),
            LogEntry(id: UUID(), text: "Fondos actualizados", date: now.addingTimeInterval(-19_200), kind: .info)
        ]
    }

    // MARK: - Constructores

    private static func file(_ name: String, _ bytes: Int64, folder: String) -> FileItem {
        let ext = name.split(separator: ".").last.map(String.init) ?? ""
        return FileItem(
            id: UUID(),
            name: name,
            kind: FileKind.from(extension: ext),
            bytes: bytes,
            path: "\(folder)/\(name)"
        )
    }

    private static func patch(
        name: String,
        bundleID: String,
        rulePaths: [String],
        status: PatchStatus,
        daysAgo: Int,
        accentHex: UInt32
    ) -> PatchProject {
        let rules = rulePaths.map { path in
            PatchRule(id: UUID(), bundleID: bundleID, path: path)
        }
        return PatchProject(
            id: UUID(),
            name: name,
            bundleID: bundleID,
            rules: rules,
            status: status,
            updated: Date().addingTimeInterval(TimeInterval(-daysAgo * 86_400)),
            accentHex: accentHex
        )
    }

    private static func wallpaper(
        _ name: String,
        colors: [UInt32],
        variants: Int,
        megabytes: Double,
        installed: Bool,
        summary: String
    ) -> WallpaperPackage {
        WallpaperPackage(
            id: UUID(),
            name: name,
            colors: colors,
            variants: variants,
            bytes: Int64(megabytes * 1_048_576),
            installed: installed,
            imageData: nil,
            summary: summary
        )
    }
}
