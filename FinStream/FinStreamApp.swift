//
//  SwiftJellyApp.swift
//  SwiftJelly
//
//  Created by Zabir Raihan on 27/06/2025.
//

import SwiftUI
import JellyfinAPI
import AVKit

@main
struct FinStreamApp: App {
    #if os(iOS)
    @UIApplicationDelegateAdaptor private var appDelegate: AppDelegate
    #endif
    @State var selectedTab: TabSelection = .home
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView(selectedTab: $selectedTab)
                #if !os(macOS)
                // App-level so playback floating in Picture in Picture, with
                // the player closed, still sees suspension and activation.
                .onChange(of: scenePhase) { _, phase in
                    let model = PlaybackManager.shared.viewModel
                    if phase == .background { model?.didEnterBackground() }
                    else if phase == .active { model?.didBecomeActive() }
                }
                #endif
        }
        #if !os(tvOS)
        .commands {
            AppCommands(selectedTab: $selectedTab)
        }
        #endif
        
        #if os(macOS)
        Window("Media Player", id: "media-player") {
            AVMediaPlayerViewMac()
                .preferredColorScheme(.dark)
        }
        .defaultSize(width: 1024, height: 576)
        .restorationBehavior(.disabled)
        #endif
    }
    
    init() {
        TipStore.start()
        AVPlayer.isObservationEnabled = true
        #if !os(macOS)
        // Only the category is set at launch, off the main thread: both calls block, and activating
        // here interrupted other apps' audio as soon as FinStream opened. Playback activates the
        // session itself when it starts (PlaybackSession.start).
        Task.detached(priority: .utility) {
            try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
        }
        #endif
        #if os(iOS)
        // Register BGContinuedProcessingTask handler before any submit() call.
        DownloadActivityCoordinator.register()
        // Eagerly init so the manager is ready when the first download starts.
        _ = DownloadManager.shared
        #endif
    }
}
