import Foundation
import JellyfinAPI
import SwiftUI

@Observable
class EpisodeDetailViewModel {
    private(set) var episode: BaseItemDto
    private(set) var show: BaseItemDto?

    func applyUserData(_ data: UserItemDataDto) {
        episode.userData = data
    }

    var isLoading: Bool = false

    init(item: BaseItemDto) {
        self.episode = item
    }

    func refreshProgress() async {
        guard let id = episode.id else { return }
        let previous = episode.userData
        if let data = try? await JFAPI.loadUserData(for: id), episode.userData == previous {
            applyUserData(data)
        }
    }

    func refresh() async {
        isLoading = true
        defer { isLoading = false }

        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.loadEpisode() }
            group.addTask { await self.loadShow() }
        }
    }

    private func loadEpisode() async {
        let id = episode.id ?? ""
        guard !id.isEmpty else { return }
        let previous = episode.userData
        if var fresh = try? await JFAPI.loadItem(by: id) {
            if episode.userData != previous { fresh.userData = episode.userData }
            episode = fresh
        }
    }

    private func loadShow() async {
        guard let seriesID = episode.seriesID, !seriesID.isEmpty else { return }
        if show?.id == seriesID { return }
        if let loaded = try? await JFAPI.loadItem(by: seriesID, fields: .cardFields) {
            show = loaded
        }
    }
}
