//
//  GenreCarouselView.swift
//  SwiftJelly
//
//  Created by Zabir Raihan on 13/12/2025.
//

import SwiftUI
import JellyfinAPI

struct GenreCarouselView: View {
    let genres: HomeGenres

    var body: some View {
        if !genres.items.isEmpty {
            SectionContainer {
                HorizontalShelf(spacing: spacing) {
                    ForEach(genres.items) { genre in
                        MediaNavigationLink(item: genre.base) {
                            GenreCardView(name: genre.base?.name ?? " ")
                        }
                    }
                }
            } header: {
                Text("Genres")
            }
        }
    }

    private var spacing: CGFloat {
        #if os(tvOS)
        30
        #else
        10
        #endif
    }
}

@Observable
final class HomeGenres {
    private(set) var items: [ViewListItem<BaseItemDto>] = withPlaceholderItems(size: 10)

    func load() async {
        items = withPlaceholderItems(size: 10)
        do {
            let genres = try await JFAPI.loadGenres()
            try Task.checkCancellation()
            items.update(with: genres.shuffled())
        } catch {
            if !Task.isCancelled { items = [] }
        }
    }
}

#Preview {
    GenreCarouselView(genres: HomeGenres())
}
