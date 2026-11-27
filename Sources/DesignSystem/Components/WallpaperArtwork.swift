import SwiftUI
import UIKit

/// Previsualización abstracta propia: degradado de la paleta o imagen importada.
struct WallpaperArtwork: View {
    let package: WallpaperPackage

    var body: some View {
        ZStack {
            if let data = package.imageData, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                LinearGradient(
                    colors: package.colors.map { Tokens.color(hex: $0) },
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                RadialGradient(
                    colors: [Color.white.opacity(0.16), Color.clear],
                    center: .topTrailing,
                    startRadius: 4,
                    endRadius: 200
                )
            }
        }
        .clipped()
    }
}
