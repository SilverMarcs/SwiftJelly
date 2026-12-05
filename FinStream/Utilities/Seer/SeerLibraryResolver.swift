//
//  SeerLibraryResolver.swift
//  SwiftJelly
//
//  Created by Julian Baumann on 12.11.26.
//

import Foundation
import JellyfinAPI

enum SeerLibraryResolver {
    static func libraryItems(for jellyfinIDs: [String]) async -> [String: BaseItemDto] {
        let ids = Array(Set(jellyfinIDs.filter { !$0.isEmpty }))
        guard !ids.isEmpty, let items = try? await JFAPI.loadItems(ids: ids) else { return [:] }

        return items.reduce(into: [:]) { result, item in
            if let id = item.id {
                result[id] = item
            }
        }
    }

    /// Finds the Jellyfin library item for a Seer title. Prefers the Jellyfin ID linked by Seer and, if the item may be
    /// in the library but has no (valid) link, falls back to a title search matched by TMDB ID.
    static func libraryItem(for reference: SeerMediaReference, mediaInfo: SeerMediaInfo?, title: String?) async -> BaseItemDto? {
        if let jellyfinMediaID = mediaInfo?.jellyfinMediaID,
           let item = await libraryItems(for: [jellyfinMediaID])[jellyfinMediaID] {
            return item
        }
        guard mediaInfo?.mayBeInLibrary == true else { return nil }
        return await searchLibrary(for: reference, title: title)
    }

    static func tmdbID(for item: BaseItemDto) async -> Int? {
        guard let id = item.id,
              let detailed = try? await JFAPI.loadItem(by: id, fields: [.providerIDs]) else {
            return nil
        }
        return detailed.tmdbReference?.tmdbID
    }

    /// Searches the Jellyfin library by title and returns the result whose TMDB ID matches the reference.
    static func searchLibrary(for reference: SeerMediaReference, title: String?) async -> BaseItemDto? {
        guard let title, !title.isEmpty,
              let results = try? await JFAPI.searchMedia(query: title) else {
            return nil
        }
        return results.first { $0.tmdbReference == reference }
    }
}
