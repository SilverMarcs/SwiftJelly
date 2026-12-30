//
//  PlaybackManager.swift
//  SwiftJelly
//
//  Created by Zabir Raihan on 11/01/2026.
//

import Foundation
import JellyfinAPI
import AVFoundation

@MainActor
@Observable final class PlaybackManager {
    static let shared = PlaybackManager()
    private init() {}

    /// The view model for the currently active playback session, if any.
    private(set) var viewModel: MediaPlaybackViewModel?

    /// A closure to call when playback ends to refresh the UI.
    var refreshHandler: (() async -> Void)?

    /// Whether the player UI should be presented (non-macOS platforms).
    var isPlayerPresented = false
    var completedItemID: String?

    #if os(iOS)
    var zoomSourceID = ""
    #endif

    /// Starts playback for the given item and optional refresh handler.
    /// - Parameters:
    ///   - item: The item to play.
    ///   - refresh: An optional closure to call when playback ends.
    func startPlayback(for item: BaseItemDto, refresh: (() async -> Void)? = nil) {
        completedItemID = nil
        // If the same item is already loaded, just resume playback
        if let currentViewModel = viewModel, currentViewModel.item.id == item.id {
            currentViewModel.player?.play()
            isPlayerPresented = true
            return
        }
        
        // Different item - clean up old playback silently and start new
        viewModel?.stop()
        refreshHandler = refresh
        viewModel = makeViewModel(for: item)
        isPlayerPresented = true
    }

    private func makeViewModel(for item: BaseItemDto) -> MediaPlaybackViewModel {
        let model = MediaPlaybackViewModel(item: item)
        #if os(iOS) || os(tvOS)
        model.playerHost.onPresentationRequest = { [weak self] presented in
            self?.isPlayerPresented = presented
        }
        model.playerHost.onPictureInPictureDismissed = { [weak self, weak model] in
            // Closing the floating window ends this playback.
            guard let self, self.viewModel === model else { return }
            self.endPlayback()
        }
        #endif
        return model
    }

    /// Called when the player UI goes away. A video floating in Picture in
    /// Picture keeps playing; anything else ends playback.
    func playerDidDisappear() {
        guard let viewModel else { return }
        #if os(iOS) || os(tvOS)
        if viewModel.playerHost.isPictureInPictureActive { return }
        #endif
        // Capture progress before stop() clears the player. Autoplay replaces
        // the item in place, so only a return to browsing can qualify.
        let duration = viewModel.durationSeconds
        let position = viewModel.currentSeconds
        let credits = viewModel.creditsStartSeconds ?? 0
        if !viewModel.isAutoLoadingNext, !viewModel.isLoading, viewModel.errorDescription == nil,
           viewModel.item.type == .movie || viewModel.item.type == .episode,
           duration.isFinite, duration > 0, position.isFinite,
           position >= 0.9 * duration || (credits > 0 && position >= credits) {
            completedItemID = viewModel.item.id
        }
        endPlayback()
    }
    
    /// Pauses the currently playing item if any.
    func pausePlayback() {
        viewModel?.player?.pause()
    }

    /// Stops local playback immediately, then finishes server/reporting work asynchronously.
    func endPlayback() {
        guard let activeViewModel = viewModel else {
            isPlayerPresented = false
            refreshHandler = nil
            return
        }

        let handler = refreshHandler
        refreshHandler = nil
        viewModel = nil
        isPlayerPresented = false

        activeViewModel.stop()

        Task { @MainActor in
            await activeViewModel.finishStoppingPlayback()

            if let handler {
                try? await Task.sleep(for: .milliseconds(100))
                await handler()
            }
        }
    }
}
