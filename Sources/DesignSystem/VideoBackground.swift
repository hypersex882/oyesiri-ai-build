import AVFoundation
import SwiftUI
import UIKit

/// Fondo animado real de la app: reproduce en bucle el vídeo de rayos/nubes
/// (`Resources/Media/background.mp4`) a pantalla completa.
struct LoopingVideoBackground: UIViewRepresentable {

    /// Hay vídeo de fondo empaquetado (en la build pública se quita).
    static var isAvailable: Bool {
        Bundle.main.url(forResource: "background", withExtension: "mp4", subdirectory: "Media") != nil
            || Bundle.main.url(forResource: "background", withExtension: "mp4") != nil
    }

    var resource: String = "background"
    var subdirectory: String = "Media"

    func makeUIView(context: Context) -> VideoPlayerContainerView {
        let view = VideoPlayerContainerView()
        view.backgroundColor = .black
        guard let url = Bundle.main.url(
            forResource: resource,
            withExtension: "mp4",
            subdirectory: subdirectory
        ) ?? Bundle.main.url(forResource: resource, withExtension: "mp4") else {
            return view
        }
        let player = AVPlayer(url: url)
        player.isMuted = true
        player.actionAtItemEnd = .none
        let layer = AVPlayerLayer(player: player)
        layer.videoGravity = .resizeAspectFill
        view.playerLayer = layer
        view.layer.addSublayer(layer)
        context.coordinator.player = player
        context.coordinator.loopObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: player.currentItem,
            queue: .main
        ) { _ in
            player.seek(to: .zero)
            player.play()
        }
        player.play()
        return view
    }

    func updateUIView(_ uiView: VideoPlayerContainerView, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    final class Coordinator {
        var player: AVPlayer?
        var loopObserver: NSObjectProtocol?

        deinit {
            if let loopObserver {
                NotificationCenter.default.removeObserver(loopObserver)
            }
            player?.pause()
        }
    }
}

/// Vista que mantiene la capa del vídeo ajustada al tamaño de la pantalla.
final class VideoPlayerContainerView: UIView {
    var playerLayer: AVPlayerLayer? {
        didSet { setNeedsLayout() }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        playerLayer?.frame = bounds
    }
}

/// Partículas suaves (brasas) que flotan sobre el vídeo, como en la app real.
struct EmberParticlesOverlay: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var count: Int = 26

    var body: some View {
        TimelineView(.animation(minimumInterval: reduceMotion ? 1.0 : 1.0 / 30.0)) { timeline in
            let time = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                for index in 0..<count {
                    let seed = Double(index)
                    let speed = 0.02 + 0.018 * ((seed * 0.618).truncatingRemainder(dividingBy: 1))
                    let progress = (time * speed + seed * 0.173).truncatingRemainder(dividingBy: 1)
                    let x = size.width * CGFloat((seed * 0.754).truncatingRemainder(dividingBy: 1))
                    let y = size.height * CGFloat(1.05 - progress * 1.1)
                    let radius = CGFloat(1.2 + 2.0 * ((seed * 0.37).truncatingRemainder(dividingBy: 1)))
                    context.fill(
                        Path(ellipseIn: CGRect(
                            x: x - radius,
                            y: y - radius,
                            width: radius * 2,
                            height: radius * 2
                        )),
                        with: .color(Tokens.accentHi.opacity(0.10 + 0.25 * (1 - progress)))
                    )
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
