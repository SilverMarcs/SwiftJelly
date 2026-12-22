//
//  ContinueWatchingView.swift
//  SwiftJelly
//
//  Created by Zabir Raihan on 27/06/2025.
//

import SwiftUI
import JellyfinAPI

struct ContinueWatchingView: View {
    @AppStorage("continueWatchingStyle") private var continueWatchingStyle: ContinueWatchingStyle = .combined

    var body: some View {
        if continueWatchingStyle == .combined {
            Shelf(header: "Continue Watching") {
                try await JFAPI.loadContinueWatchingSmart()
            }
        } else {
            Shelf(header: "Continue Watching") {
                try await JFAPI.loadResumeItems(limit: 20)
            }

            Shelf(header: "Next Up") {
                try await JFAPI.loadNextUpItems(limit: 20)
            }
        }
    }

    private struct Shelf: View {
        @State private var items: [ViewListItem<BaseItemDto>] = withPlaceholderItems(size: 20)
        @State private var refreshID = UUID()
        @State private var showPlaceholder = true

        let header: String
        let loadItemsAction: @Sendable () async throws -> [BaseItemDto]

        var body: some View {
            SectionContainer(
                isVisible: showPlaceholder || hasResolvedItems,
                showHeader: showPlaceholder || hasResolvedItems
            ) {
                HorizontalShelf(spacing: spacing) {
                    ForEach(items, id: \.id) { item in
                        ContinueWatchingCard(
                            item: item.base,
                            imageURLOverride: item.base != nil ? ImageURLProvider.seriesImageURL(for: item.base!) : nil
                        )
                    }
                }
            } header: {
                Text(header)
            }
            .task { await fetchContinueWatching() }
            .task {
                guard showPlaceholder else { return }
                do { try await Task.sleep(for: .seconds(10)) } catch { return }
                withAnimation { showPlaceholder = false }
            }
            .environment(\.refresh, fetchContinueWatching)
        }

        private var hasResolvedItems: Bool {
            items.contains { $0.base != nil }
        }

        private func fetchContinueWatching() async {
            // A post-stop refresh must supersede a load begun during player dismissal.
            let id = UUID()
            refreshID = id

            do {
                let loadedItems = try await loadItemsAction()
                guard refreshID == id, !Task.isCancelled else { return }
                withAnimation {
                    items.update(with: loadedItems)
                    showPlaceholder = false
                }
            } catch {
                print("Error loading Home items: \(error)")
            }
        }

        private var spacing: CGFloat {
            #if os(tvOS)
            35
            #else
            12
            #endif
        }
    }
}
