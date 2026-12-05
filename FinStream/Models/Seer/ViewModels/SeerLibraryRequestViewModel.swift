//
//  SeerLibraryRequestViewModel.swift
//  SwiftJelly
//
//  Created by Julian Baumann on 12.11.26.
//

import Foundation
import JellyfinAPI

/// Seer request state for an item that already exists in the Jellyfin library
/// (e.g. a partially available show with seasons that can still be requested or are downloading).
@MainActor
@Observable
final class SeerLibraryRequestViewModel {
    private(set) var requestModel: SeerRequestViewModel?
    private var loadedItemID: String?

    var showsRequestMore: Bool {
        guard let requestModel, requestModel.hasLoaded else { return false }
        return !requestModel.requestableSeasons.isEmpty
    }

    var isProcessing: Bool {
        requestModel?.isProcessing ?? false
    }

    func load(for item: BaseItemDto) async {
        guard SeerAPI.isConfigured, let itemID = item.id, loadedItemID != itemID else { return }

        let mediaType: SeerMediaType
        switch item.type {
        case .series: mediaType = .tv
        case .movie: mediaType = .movie
        default: return
        }
        guard let tmdbID = await SeerLibraryResolver.tmdbID(for: item) else { return }

        let model = SeerRequestViewModel(reference: SeerMediaReference(mediaType: mediaType, tmdbID: tmdbID))
        await model.load()
        requestModel = model
        loadedItemID = itemID
    }

    func pollWhileProcessing() async {
        await requestModel?.pollWhileProcessing()
    }
}
