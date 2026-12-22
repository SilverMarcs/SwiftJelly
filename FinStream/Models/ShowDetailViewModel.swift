import Foundation
import JellyfinAPI
import SwiftUI

@MainActor
@Observable
class ShowDetailViewModel {
    private static let episodesPlaceholder: [ViewListItem<BaseItemDto>] = withPlaceholderItems(size: 6)
    
    // Input
    private(set) var show: BaseItemDto

    func applyUserData(_ data: UserItemDataDto) {
        show.userData = data
    }
    
    // Seasons / Episodes
    private(set) var seasons: [BaseItemDto] = []
    private(set) var selectedSeason: BaseItemDto?
    
    private(set) var episodes: [ViewListItem] = episodesPlaceholder
    private var episodesBySeason: [String: [BaseItemDto]] = [:]
    private(set) var episodeRequestID = UUID()
    private var progressID = UUID()
    private var refreshID = UUID()
    private let carousel: Bool
    private let seriesID: String
     
    // Next Episode / play button
    private(set) var nextEpisode: BaseItemDto? = nil
    private(set) var hasResolvedNextEpisode = false
    
    // Loading states
    var isLoading: Bool = false
    var isLoadingEpisodes: Bool = false

    var playButtonDisabled: Bool { nextEpisode == nil || isLoading }

    // Match the hero's resume/Next Up choice once it is available for this season.
    var episodeScrollTargetID: String? {
        if let nextID = nextEpisode?.id,
           episodes.contains(where: { $0.base?.id == nextID }) {
            return nextID
        }
        let loaded = episodes.filter { $0.base != nil }
        let inProgress = loaded.first {
            ($0.base?.userData?.playbackPositionTicks ?? 0) > 0 &&
            $0.base?.userData?.isPlayed != true && ($0.base?.playbackProgress ?? 0) < 0.95
        }
        let unwatched = loaded.first {
            $0.base?.userData?.isPlayed != true && ($0.base?.playbackProgress ?? 0) < 0.95
        }
        return (inProgress ?? unwatched ?? loaded.first)?.id
    }

    var canMarkSelectedSeasonWatched: Bool {
        !isLoadingEpisodes && !isMarkingSeasonWatched && hasResolvedEpisodes
    }

    private(set) var isMarkingSeasonWatched = false
    var seasonWatchError: String?

    init(item: BaseItemDto, carousel: Bool = false) {
        self.show = item
        self.carousel = carousel
        self.seriesID = (item.type == .episode ? item.seriesID : nil) ?? item.id ?? ""
    }

    func refreshAll() async {
        guard !seriesID.isEmpty else { return }
        if carousel {
            await refreshProgress()
            return
        }
        let token = UUID()
        refreshID = token
        episodesBySeason.removeAll()
        async let detail: Void = loadShowDetail(token: token)
        await refreshProgress(refreshEpisodes: true)
        await detail
    }

    private func loadShowDetail(token: UUID) async {
        do {
            let initialFavorite = show.userData?.isFavorite
            var updated = try await JFAPI.loadItem(by: seriesID)
            guard token == refreshID, !Task.isCancelled else { return }
            if initialFavorite != show.userData?.isFavorite {
                updated.userData = show.userData
            }
            show = updated
        } catch {
            print("Reload show failed: \(error)")
        }
    }

    private func refreshProgress(refreshEpisodes: Bool = false) async {
        let token = UUID()
        progressID = token
        isLoading = true
        defer {
            if token == progressID {
                isLoading = false
                hasResolvedNextEpisode = true
            }
        }
        let initialSelection = selectedSeason?.id
        async let resume = try? JFAPI.loadResumableEpisode(seriesID: seriesID)
        async let upcoming = try? JFAPI.loadNextUpItems(limit: 1, seriesID: seriesID)
        async let summaries = seasonSummaries()

        var target = await resume
        if target == nil { target = await upcoming?.first }
        guard token == progressID, !Task.isCancelled else { return }

        // The play action needs only the episode. Season summaries can finish independently.
        if let target {
            withAnimation { nextEpisode = target }
            isLoading = false
            hasResolvedNextEpisode = true
        }
        let loaded = await summaries
        guard token == progressID, !Task.isCancelled else { return }
        if let loaded { seasons = loaded }
        if target == nil {
            target = await fallbackEpisode()
            guard token == progressID, !Task.isCancelled else { return }
            withAnimation { nextEpisode = target }
        }
        guard !carousel else { return }
        let current = seasons.first { $0.id == selectedSeason?.id }
        let preferred = seasons.first { $0.id == target?.seasonID }
        // Keep the picker stable during a watched action or a manual season change.
        let keepSelection = !refreshEpisodes || initialSelection != selectedSeason?.id
        selectSeason((keepSelection ? current : preferred) ?? current ?? preferred ?? seasons.first,
                     reload: refreshEpisodes)
    }

    private func seasonSummaries() async -> [BaseItemDto]? {
        guard !carousel else { return nil }
        return try? await JFAPI.loadSeasons(for: BaseItemDto(id: seriesID))
            .sorted { ($0.indexNumber ?? 0) < ($1.indexNumber ?? 0) }
    }

    // Resume and Next Up may both be empty for untouched or fully watched shows.
    // Resolve only the first unfinished season (or the final season for a replay).
    private func fallbackEpisode() async -> BaseItemDto? {
        let unfinished = seasons.first {
            if let count = $0.userData?.unplayedItemCount { return count > 0 }
            return $0.userData?.isPlayed != true
        }
        if let id = (unfinished ?? seasons.last)?.id,
           let items = try? await loadEpisodes(seasonID: id) {
            let unwatched = items.filter { $0.userData?.isPlayed != true && ($0.playbackProgress ?? 0) < 0.95 }
            if let episode = unwatched.first(where: { ($0.userData?.playbackPositionTicks ?? 0) > 0 })
                ?? unwatched.first ?? items.last {
                return episode
            }
        }
        guard !Task.isCancelled else { return nil }
        return try? await JFAPI.loadFirstEpisode(seriesID: seriesID)
    }

    func selectSeason(_ season: BaseItemDto?, reload: Bool = false) {
        let changed = selectedSeason?.id != season?.id
        selectedSeason = season
        guard changed || reload else { return }
        if changed { episodes = season == nil ? [] : Self.episodesPlaceholder }
        isLoadingEpisodes = season != nil
        episodeRequestID = UUID()
    }

    private func loadEpisodes(seasonID: String) async throws -> [BaseItemDto] {
        if let cached = episodesBySeason[seasonID] { return cached }
        let token = refreshID
        let items = try await JFAPI.loadEpisodes(for: BaseItemDto(id: seriesID), seasonID: seasonID)
            .sorted { ($0.indexNumber ?? 0) < ($1.indexNumber ?? 0) }
        try Task.checkCancellation()
        guard token == refreshID else { throw CancellationError() }
        episodesBySeason[seasonID] = items
        return items
    }

    func updateEpisodesForSelectedSeason() async {
        guard let id = selectedSeason?.id else { return }
        let request = episodeRequestID
        let loaded = try? await loadEpisodes(seasonID: id)
        guard !Task.isCancelled, request == episodeRequestID else { return }
        isLoadingEpisodes = false
        if let loaded {
            episodes = loaded.map { ViewListItem(id: $0.id ?? UUID().uuidString, base: $0) }
        } else if !hasResolvedEpisodes {
            episodes = []
        }
    }

    private var hasResolvedEpisodes: Bool { episodes.contains { $0.base != nil } }

    private func applyEpisodeData(_ data: UserItemDataDto, episode: BaseItemDto) {
        if let index = episodes.firstIndex(where: { $0.base?.id == episode.id }) {
            episodes[index].base?.userData = data
        }
        if let id = episode.seasonID, let index = episodesBySeason[id]?.firstIndex(where: { $0.id == episode.id }) {
            episodesBySeason[id]?[index].userData = data
        }
        if nextEpisode?.id == episode.id { nextEpisode?.userData = data }
    }

    func markEpisodePlayed(_ episode: BaseItemDto) async {
        do {
            let server = JFAPI.dataManager.server
            let data = try await JFAPI.toggleItemPlayedStatus(item: episode)
            guard server == JFAPI.dataManager.server else { return }
            applyEpisodeData(data, episode: episode)
            await refreshProgress()
        } catch {
            print("Toggle played failed: \(error)")
        }
    }

    func markSelectedSeasonWatched() async {
        guard canMarkSelectedSeasonWatched else { return }
        isMarkingSeasonWatched = true
        defer { isMarkingSeasonWatched = false }
        let server = JFAPI.dataManager.server
        do {
            for episode in episodes.compactMap({ $0.base }) where episode.userData?.isPlayed != true {
                guard server == JFAPI.dataManager.server else { return }
                guard let id = episode.id else { continue }
                let data = try await JFAPI.markItemPlayed(itemId: id)
                applyEpisodeData(data, episode: episode)
            }
        } catch {
            seasonWatchError = "Some episodes could not be marked as watched. Please try again."
        }
        guard server == JFAPI.dataManager.server else { return }
        await refreshProgress()
    }
}
