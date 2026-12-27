//
//  JFAPI+NextUp.swift
//  SwiftJelly
//
//  Created by Copilot on 01/07/2025.
//

import Foundation
@preconcurrency import JellyfinAPI
import Get

extension JFAPI {
    /// Fetch all three inputs concurrently, regardless of the number of shows.
    static func loadContinueWatchingSmart() async throws -> [BaseItemDto] {
        let context = try getAPIContext()
        async let resume = loadResumeItems(limit: 10, context: context)
        async let nextUp = loadNextUpItems(limit: 10, context: context)
        async let history = try? recentPlayedEpisodes(context: context)
        let inputs = try await (resume, nextUp, history)
        try Task.checkCancellation()
        return continueWatching(resume: inputs.0, nextUp: inputs.1, history: inputs.2 ?? [])
    }

    private static func recentPlayedEpisodes(context: APIContext) async throws -> [BaseItemDto] {
        var parameters = Paths.GetItemsByUserIDParameters()
        parameters.isRecursive = true
        parameters.includeItemTypes = [.episode]
        parameters.filters = [.isPlayed]
        parameters.sortBy = [ItemSortBy.datePlayed.rawValue]
        parameters.sortOrder = [.descending]
        parameters.limit = 50
        parameters.enableImages = false
        parameters.enableUserData = true
        parameters.enableTotalRecordCount = false
        let request = Paths.getItemsByUserID(userID: context.userID, parameters: parameters)
        return try await send(request, context: context).items ?? []
    }

    static func continueWatching(
        resume: [BaseItemDto], nextUp: [BaseItemDto], history: [BaseItemDto]
    ) -> [BaseItemDto] {
        let now = Date()
        var ranked: [(item: BaseItemDto, date: Date)] = []
        for item in resume where item.type == .movie || item.type == .episode {
            let date = item.userData?.lastPlayedDate
                ?? ((item.userData?.playbackPositionTicks ?? 0) > 0 ? now : .distantPast)
            ranked.append((item, date))
        }
        for episode in nextUp where episode.type == .episode {
            // Undated shows retain Jellyfin's order after dated items. Never use a
            // premiere date to displace real progress if history is missing.
            let date = previousPlayedDate(before: episode, in: history) ?? .distantPast
            ranked.append((episode, date))
        }

        // Stable sorting favors Resume on ties and keeps one entry per show.
        var seen = Set<String>()
        return ranked.sorted { $0.date > $1.date }.compactMap { entry in
            let item = entry.item
            let key = item.type == .episode ? item.seriesID : item.id
            guard let key, seen.insert(key).inserted else { return nil }
            return item
        }
    }

    private static func previousPlayedDate(before next: BaseItemDto, in history: [BaseItemDto]) -> Date? {
        guard let series = next.seriesID, let season = next.parentIndexNumber,
              let number = next.indexNumber else { return nil }
        // History is ordered by time. A recent rewatch of an early episode
        // must not be mistaken for the episode immediately preceding Next Up.
        let candidates = history.filter { item in
            guard item.seriesID == series, let previousSeason = item.parentIndexNumber,
                  let end = item.indexNumberEnd ?? item.indexNumber else { return false }
            if number == 1 { return previousSeason > 0 && previousSeason == season - 1 }
            return previousSeason == season && end == number - 1
        }
        let previous = candidates.max { ($0.indexNumber ?? 0) < ($1.indexNumber ?? 0) }
        return previous?.userData?.lastPlayedDate
    }

    /// Loads Next Up items for the current server (episodes to continue watching)
    /// - Parameters:
    ///   - limit: Maximum number of items to return
    ///   - seriesID: Optional series ID to filter results
    /// - Returns: Array of BaseItemDto representing next up items
    static func loadNextUpItems(limit: Int = 10, seriesID: String? = nil, context suppliedContext: APIContext? = nil) async throws -> [BaseItemDto] {
        let context = try suppliedContext ?? getAPIContext()
        var parameters = Paths.GetNextUpParameters()
        parameters.userID = context.userID
        parameters.enableUserData = true
        parameters.enableResumable = false
        parameters.fields = .cardFields
        parameters.limit = limit
        parameters.seriesID = seriesID
        parameters.enableTotalRecordCount = false
        let request = Paths.getNextUp(parameters: parameters)
        let items = try await send(request, context: context).items ?? []
        
        return items
    }
    
    /// Loads resume items (in-progress content)
    /// - Parameters:
    ///   - limit: Maximum number of items to return
    /// - Returns: Array of BaseItemDto representing resume items
    static func loadResumeItems(limit: Int = 10, context suppliedContext: APIContext? = nil) async throws -> [BaseItemDto] {
        let context = try suppliedContext ?? getAPIContext()
        var parameters = Paths.GetResumeItemsParameters()
        parameters.userID = context.userID
        parameters.enableUserData = true
        parameters.fields = .cardFields
        parameters.limit = limit
        parameters.enableTotalRecordCount = false
        let items = try await send(Paths.getResumeItems(parameters: parameters), context: context).items ?? []

        return items
    }
}
