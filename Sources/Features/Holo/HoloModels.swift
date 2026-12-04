import SwiftUI
import UIKit

// MARK: - Modelos del Holo (compartidos)
//
// 0.10.17: estos modelos vivían dentro de `HoloArmView` (pestaña eliminada).
// Ahora los comparten la mini-tarjeta de Aim y el selector de Holo.

/// Arte holográfico del arma. Las imágenes reales viajan en `Resources/Holo`.
enum HoloArt: String, CaseIterable, Identifiable {
    case verde
    case fuego
    case calavera
    case sangre
    case halowen

    var id: String { rawValue }

    var asset: String {
        switch self {
        case .verde: return "art-verde"
        case .fuego: return "art-fuego"
        case .calavera: return "art-calavera"
        case .sangre: return "art-sangre"
        case .halowen: return "art-halowen"
        }
    }

    var title: String {
        switch self {
        case .verde: return "HOLO VERDE"
        case .fuego: return "HOLO FUEGO"
        case .calavera: return "HOLO CALAVERA"
        case .sangre: return "HOLO SANGRE"
        case .halowen: return "HOLO HALOWEN"
        }
    }

    var accent: Color {
        switch self {
        case .verde: return Color(red: 0.35, green: 1.0, blue: 0.25)
        case .fuego: return Color(red: 1.0, green: 0.72, blue: 0.20)
        case .calavera: return Color(white: 0.88)
        case .sangre: return Color(red: 1.0, green: 0.25, blue: 0.30)
        case .halowen: return Color(red: 1.0, green: 0.55, blue: 0.15)
        }
    }
}

/// Servidor de destino del Holo.
enum HoloGame: String, CaseIterable, Identifiable {
    case normal
    case max

    var id: String { rawValue }

    var title: String {
        switch self {
        case .normal: return "NORMAL"
        case .max: return "MÁX"
        }
    }

    var subtitle: String {
        switch self {
        case .normal: return "Servidor normal"
        case .max: return "Servidor máximo"
        }
    }
}

// MARK: - Carga de imágenes

/// Carga las fotos reales del arte Holo desde la carpeta `Holo` del bundle.
enum HoloAssetLoader {
    static func image(_ name: String) -> UIImage? {
        let url = Bundle.main.url(forResource: name, withExtension: "webp", subdirectory: "Holo")
            ?? Bundle.main.url(forResource: name, withExtension: "webp")
        guard let url = url else { return nil }
        return UIImage(contentsOfFile: url.path)
    }
}

struct HoloArtImage: View {
    let asset: String

    var body: some View {
        if let image = HoloAssetLoader.image(asset) {
            Image(uiImage: image)
                .resizable()
        } else {
            LinearGradient(
                colors: [Color(red: 0.05, green: 0.08, blue: 0.10), Color.black],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }
}
