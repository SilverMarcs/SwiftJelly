//
//  HomeView.swift
//  SwiftJelly
//
//  Created by Zabir Raihan on 27/06/2025.
//

import SwiftUI
import JellyfinAPI

enum FocusField {
    case featured, content
}

struct HomeView: View {
    @State private var genres = HomeGenres()
    @State private var showScrollEffect = false
#if os(tvOS)
    @State private var belowFold = false
    /// Read only by the backdrop, so scrolling doesn't re-run this body every frame.
    @State private var heroScrollOffset = HeroScrollOffset()
    @State private var heroBackdropItem: BaseItemDto?
    @State private var heroPagesForward = true
#endif

    var body: some View {
#if os(tvOS)
        let showcaseHeight = HeroLayoutMetrics.height()
        ZStack(alignment: .top) {
            HeroParallaxBackground(
                item: heroBackdropItem,
                forward: heroPagesForward,
                scrollOffset: heroScrollOffset,
                showcaseHeight: showcaseHeight
            )

            scrollContent
                .onScrollGeometryChange(for: CGFloat.self) { geometry in
                    // Clamped to the hero: past it the backdrop is fully faded, so scrolling
                    // between shelves below produces no updates at all.
                    let offset = geometry.contentOffset.y + geometry.contentInsets.top
                    return min(max(offset, 0), showcaseHeight)
                } action: { _, newValue in
                    heroScrollOffset.value = newValue
                }
        }
        .ignoresSafeArea(edges: .top)
#else
        scrollContent
#endif
    }

    private var scrollContent: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: spacing) {
                #if os(tvOS)
                HomeHeroView(
                    showScrollEffect: $showScrollEffect,
                    belowFold: $belowFold,
                    backdropItem: $heroBackdropItem,
                    pagesForward: $heroPagesForward
                )
                #else
                HomeHeroView(showScrollEffect: $showScrollEffect)
                #endif

                ContinueWatchingView()

                MediaShelf(header: "Favorites", filter: .favorites) {
                    try await JFAPI.loadFavoriteItems(limit: 15)
                }

                GenreCarouselView(genres: genres)

                MediaShelf(header: "Recently Added Movies", filter: .recentlyAdded(.movie)) {
                    try await JFAPI.loadLatestMediaInLibrary(limit: 15, itemTypes: [.movie])
                }

                LibrariesView()

                MediaShelf(header: "Recently Added Shows", filter: .recentlyAdded(.series)) {
                    try await JFAPI.loadLatestMediaInLibrary(limit: 15, itemTypes: [.series])
                }
            }
            .scenePadding(.bottom)
        }
        #if os(tvOS)
        .scrollTargetBehavior(FoldSnappingScrollTargetBehavior(aboveFold: !belowFold, showcaseHeight: HeroLayoutMetrics.height()))
        .scrollEdgeEffectStyle(.soft, for: .all)
        #else
        .scrollEdgeEffectStyle(.soft, for: .top)
        #endif
        .scrollEdgeEffectHidden(showScrollEffect, for: .top)
        .ignoresSafeArea(edges: .top)
        .scrollClipDisabled()
        #if os(tvOS)
        // The navigation bar is hidden on tvOS, so a changing title only adds work at the fold.
        .navigationTitle("Home")
        #else
        .navigationTitle(showScrollEffect ? "" : "Home")
        #endif
        // Start before the lazy stack brings the genre row on screen.
        .task(id: DataManager.shared.server) {
            await genres.load(for: DataManager.shared.server)
        }
        .platformNavigationToolbar()
        #if os(macOS)
        .toolbarBackgroundVisibility(showScrollEffect ? .hidden : .automatic, for: .windowToolbar)
        #endif
        #if os(iOS)
        .profileToolbarItem()
        #endif
    }

    private var spacing: CGFloat {
        #if os(tvOS)
        80
        #else
        25
        #endif
    }
}
