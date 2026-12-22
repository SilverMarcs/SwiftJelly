import Foundation
import JellyfinAPI
import Get

extension JFAPI {
    /// A series-scoped item query avoids the expensive library-wide Resume lookup.
    static func loadResumableEpisode(seriesID: String) async throws -> BaseItemDto? {
        let context = try getAPIContext()
        var parameters = Paths.GetItemsByUserIDParameters()
        parameters.parentID = seriesID
        parameters.isRecursive = true
        parameters.includeItemTypes = [.episode]
        parameters.filters = [.isResumable]
        parameters.sortBy = [ItemSortBy.datePlayed.rawValue]
        parameters.sortOrder = [.descending]
        parameters.limit = 1
        parameters.enableTotalRecordCount = false
        parameters.enableUserData = true
        parameters.fields = .cardFields
        let request = Paths.getItemsByUserID(userID: context.userID, parameters: parameters)
        return try await send(request, context: context).items?.first
    }

    static func loadSeasons(for show: BaseItemDto) async throws -> [BaseItemDto] {
        let context = try getAPIContext()
        var parameters = Paths.GetSeasonsParameters()
        parameters.userID = context.userID
        parameters.enableUserData = true
        let request = Paths.getSeasons(seriesID: show.id ?? "", parameters: parameters)
        return try await send(request, context: context).items ?? []
    }
    
    static func loadFirstEpisode(seriesID: String) async throws -> BaseItemDto? {
        let context = try getAPIContext()
        var parameters = Paths.GetEpisodesParameters()
        parameters.userID = context.userID
        parameters.limit = 1
        parameters.enableUserData = true
        parameters.fields = .cardFields
        let request = Paths.getEpisodes(seriesID: seriesID, parameters: parameters)
        return try await send(request, context: context).items?.first
    }

    static func loadEpisodes(for show: BaseItemDto, seasonID: String) async throws -> [BaseItemDto] {
        let context = try getAPIContext()
        var parameters = Paths.GetEpisodesParameters()
        parameters.userID = context.userID
        parameters.seasonID = seasonID
        parameters.enableUserData = true
        parameters.fields = .cardFields
        let request = Paths.getEpisodes(seriesID: show.id ?? "", parameters: parameters)
        return try await send(request, context: context).items ?? []
    }
    
    static func loadEpisodesAfter(episode: BaseItemDto) async throws -> [BaseItemDto] {
        guard episode.type == .episode,
              let seriesID = episode.seriesID else {
            return []
        }
        
        let context = try getAPIContext()
        var parameters = Paths.GetEpisodesParameters()
        parameters.userID = context.userID
        parameters.limit = 3
        parameters.startItemID = episode.id
        parameters.enableUserData = true
        parameters.fields = .cardFields
        
        var show = BaseItemDto()
        show.id = seriesID
        let request = Paths.getEpisodes(seriesID: show.id ?? "", parameters: parameters)
        return try await send(request, context: context).items ?? []
    }
    
    static func loadNextEpisode(after episode: BaseItemDto) async throws -> BaseItemDto? {
        guard episode.type == .episode else {
            return nil
        }
        
        let allEpisodes = try await loadEpisodesAfter(episode: episode)
            .sorted { episodeSortComparator(lhs: $0, rhs: $1) }
        
        guard let currentIndex = allEpisodes.firstIndex(where: { candidate in
            matches(candidate, with: episode)
        }) else {
            return nil
        }
        
        let nextIndex = allEpisodes.index(after: currentIndex)
        guard nextIndex < allEpisodes.count else {
            return nil
        }
        
        return allEpisodes[nextIndex]
    }
}

private extension JFAPI {
    static func episodeSortComparator(lhs: BaseItemDto, rhs: BaseItemDto) -> Bool {
        let lhsSeason = lhs.parentIndexNumber ?? Int.max
        let rhsSeason = rhs.parentIndexNumber ?? Int.max
        
        if lhsSeason == rhsSeason {
            return (lhs.indexNumber ?? Int.max) < (rhs.indexNumber ?? Int.max)
        }
        
        return lhsSeason < rhsSeason
    }
    
    static func matches(_ candidate: BaseItemDto, with target: BaseItemDto) -> Bool {
        if let targetID = target.id, let candidateID = candidate.id {
            return candidateID == targetID
        }
        
        let sameSeason = candidate.seasonID == target.seasonID
        let sameEpisodeNumber = candidate.indexNumber == target.indexNumber
        return sameSeason && sameEpisodeNumber
    }
}
