//
//  BaseItemDto+Seer.swift
//  SwiftJelly
//
//  Created by Julian Baumann on 12.11.26.
//

import Foundation
import JellyfinAPI

extension BaseItemDto {
    var isSeerItem: Bool {
        serverID == SeerMediaReference.serverID
    }

    var seerReference: SeerMediaReference? {
        guard isSeerItem, let id else { return nil }
        return SeerMediaReference(itemID: id)
    }

    /// The Seer reference matching a Jellyfin library item, derived from its TMDB provider ID.
    /// Requires the item to be loaded with the `providerIDs` field.
    var tmdbReference: SeerMediaReference? {
        let mediaType: SeerMediaType
        switch type {
        case .movie: mediaType = .movie
        case .series: mediaType = .tv
        default: return nil
        }
        guard let value = providerIDs?.first(where: { $0.key.lowercased() == "tmdb" })?.value,
              let tmdbID = Int(value) else {
            return nil
        }
        return SeerMediaReference(mediaType: mediaType, tmdbID: tmdbID)
    }
}
