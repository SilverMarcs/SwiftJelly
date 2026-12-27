import SwiftUI
import AVKit
import JellyfinAPI

struct AVMediaPlayerViewTVOS: View {
    @State private var playbackManager = PlaybackManager.shared

    var body: some View {
        Group {
            if let model = playbackManager.viewModel, let error = model.errorDescription {
                PlaybackFailureView(message: error) { Task { await model.load() } }
            } else if let model = playbackManager.viewModel, let player = model.player {
                AVPlayerTvOS(
                    player: player,
                    host: model.playerHost,
                    item: model.item,
                    isTransitioning: model.isAutoLoadingNext,
                    showSkipIntro: model.shouldShowSkipIntro,
                    nextEpisode: model.nextEpisode,
                    creditsStartSeconds: model.creditsStartSeconds,
                    onSkipIntro: { Task { await model.skipIntro() } },
                    onSelectEpisode: { episode in
                        Task { await model.transition(to: episode) }
                    },
                    onNextEpisode: { Task { await model.transitionToNextEpisode() } },
                    onDismiss: {
                        playbackManager.playerDidDisappear()
                    }
                )
            } else if let model = playbackManager.viewModel, model.isLoading {
                ProgressView()
                    .tint(.white)
                    .controlSize(.extraLarge)
                    .scaleEffect(1.5)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(.black, ignoresSafeAreaEdges: .all)
                    .task(id: model.item.id) {
                        await model.load()
                    }
            }
        }
        .onDisappear { playbackManager.playerDidDisappear() }
    }
}
