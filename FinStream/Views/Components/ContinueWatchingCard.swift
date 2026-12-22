//
//  ContinueWatchingCard.swift
//  SwiftJelly
//
//  Created by Zabir Raihan on 10/07/2025.
//

import SwiftUI
import JellyfinAPI

struct ContinueWatchingCard: View {
    @Environment(\.refresh) var refresh
    @Environment(\.isInSeasonView) private var isInSeasonView

    let item: BaseItemDto?
    let imageURLOverride: URL?

    var body: some View {
        PlayMediaButton(item: item) {
            LandscapeImageView(item: item, imageURLOverride: imageURLOverride) {
                Image(systemName: "ellipsis")
                    .font(.title)
                    .foregroundStyle(.secondary)
            }
            .frame(width: cardWidth, height: cardHeight, alignment: .center)
            .background(.background.secondary)
            .overlay(alignment: .bottomLeading) {
                if let item = item {
                    ProgressBarOverlay(item: item)
                        .padding(.horizontal, overlayPadding)
                        .padding(.vertical, overlayPadding - 5)
                        .background(LinearGradient(colors: [.clear, .black.opacity(0.7), .black.opacity(0.9)], startPoint: .top, endPoint: .bottom))
                }
            }
            .cardBorder()
        }
        .adaptiveCardButtonStyle()
        .contextMenu {
            if let item = item {
                if !isInSeasonView {
                    Section {
                        MediaNavigationLink(item: item) {
                            PlayableItemTypeLabel(item: item)
                        }

                        if item.type == .episode {
                            NavigationLink(value: NavigationRoute.media(item)) {
                                Label("Go to Episode", systemImage: "play.rectangle")
                            }
                        }
                    }
                }

                Button {
                    Task {
                        do {
                            try await JFAPI.toggleItemPlayedStatus(item: item)
                            // Completing an episode can replace it with a different Next Up item.
                            await refresh()
                        } catch {
                            print("Toggle played failed: \(error)")
                        }
                    }
                } label: {
                    Label(
                        item.userData?.isPlayed == true ? "Mark as Unwatched" : "Mark as Watched",
                        systemImage: item.userData?.isPlayed == true ? "eye.slash" : "eye"
                    )
                }
            }
        }
    }
    
    private var cardWidth: CGFloat {
        #if os(tvOS)
        420
        #else
        Device.isMacOrPad ? 300 : 250
        #endif
    }
    
    private var overlayPadding: CGFloat {
        #if os(tvOS)
        25
        #else
        15
        #endif
    }

    private var cardHeight: CGFloat { cardWidth * 0.5625 } // 16:9 Aspect Ratio
}
