//
//  FilteredMediaViewModel.swift
//  SwiftJelly
//
//  Created by Zabir Raihan on 22/09/2025.
//

import SwiftUI
import JellyfinAPI

@Observable
class FilteredMediaViewModel {
    var items: [BaseItemDto] = []
    var isLoading = false
    var isSorting = false
    var hasNextPage = true
    var sortOption: MediaSortOption = .none
    
    @ObservationIgnored private let filter: MediaFilter
    /// Divisible by 2, 3, 4, 6 and 8 columns, and twice `MediaGrid.loadMoreLookahead`.
    @ObservationIgnored private let pageSize = 48
    @ObservationIgnored private var currentPage = 0
    /// Unstable orders such as random can repeat an item across pages; `ForEach` needs unique ids.
    @ObservationIgnored private var loadedIDs: Set<String> = []
    
    init(filter: MediaFilter) {
        self.filter = filter
    }
    
    func setSortOption(_ option: MediaSortOption) async {
        guard option != sortOption, !isLoading else { return }
        sortOption = option
        isSorting = true
        await loadInitialItems()
        isSorting = false
    }
    
    func loadInitialItems() async {
        guard !isLoading else { return }
        isLoading = true
        
        do {
            let newItems = try await loadItems(page: 0)
            loadedIDs = []
            let unique = uniqueItems(from: newItems)
            withAnimation {
                items = unique
            }
            hasNextPage = newItems.count >= pageSize
            currentPage = 1
        } catch {
            print("Error loading items: \(error.localizedDescription)")
        }
        
        isLoading = false
    }
    
    func loadNextPage() async {
        guard hasNextPage, !isLoading else { return }
        
        isLoading = true
        
        do {
            let newItems = try await loadItems(page: currentPage)
            items.append(contentsOf: uniqueItems(from: newItems))
            hasNextPage = newItems.count >= pageSize
            currentPage += 1
        } catch {
            // The page stays pending; the next tail cell to appear asks for it again.
            print("Error loading items: \(error.localizedDescription)")
        }
        
        isLoading = false
    }
    
    private func uniqueItems(from newItems: [BaseItemDto]) -> [BaseItemDto] {
        newItems.filter { item in
            guard let id = item.id else { return true }
            return loadedIDs.insert(id).inserted
        }
    }

    private func loadItems(page: Int) async throws -> [BaseItemDto] {
        let context = try JFAPI.getAPIContext()
        var parameters = Paths.GetItemsByUserIDParameters()
        parameters.enableUserData = true
        parameters.fields = .cardFields
        
        switch sortOption {
        case .none:
            break
        case .random:
            parameters.sortBy = ["Random"]
        case .nameAscending:
            parameters.sortBy = [ItemSortBy.sortName.rawValue]
            parameters.sortOrder = [.ascending]
        case .nameDescending:
            parameters.sortBy = [ItemSortBy.sortName.rawValue]
            parameters.sortOrder = [.descending]
        case .ratingDescending:
            parameters.sortBy = [ItemSortBy.communityRating.rawValue]
            parameters.sortOrder = [.descending]
        case .ratingAscending:
            parameters.sortBy = [ItemSortBy.communityRating.rawValue]
            parameters.sortOrder = [.ascending]
        case .criticRatingDescending:
            parameters.sortBy = [ItemSortBy.criticRating.rawValue]
            parameters.sortOrder = [.descending]
        case .criticRatingAscending:
            parameters.sortBy = [ItemSortBy.criticRating.rawValue]
            parameters.sortOrder = [.ascending]
        case .yearDescending:
            parameters.sortBy = [ItemSortBy.premiereDate.rawValue]
            parameters.sortOrder = [.descending]
        case .yearAscending:
            parameters.sortBy = [ItemSortBy.premiereDate.rawValue]
            parameters.sortOrder = [.ascending]
        }
        
        parameters.limit = pageSize
        parameters.startIndex = page * pageSize
        // Paging stops on a short page, so the server can skip its COUNT query.
        parameters.enableTotalRecordCount = false
        
        switch filter {
        case .library(let library):
            parameters.parentID = library.id
            parameters.isRecursive = true
            switch library.collectionType {
            case .movies:
                parameters.includeItemTypes = [.movie]
            case .tvshows:
                parameters.includeItemTypes = [.series]
            case .boxsets:
                parameters.includeItemTypes = [.boxSet]
            case .folders:
                parameters.includeItemTypes = [.folder]
            case .music:
                parameters.includeItemTypes = [.musicAlbum]
            case .books:
                parameters.includeItemTypes = [.book]
            case .photos:
                parameters.includeItemTypes = [.photo]
            default:
                parameters.includeItemTypes = [.movie, .series, .musicAlbum, .book, .photo]
            }
        case .genre(let genre):
            parameters.genres = [genre]
            parameters.isRecursive = true
            parameters.includeItemTypes = [.movie, .series]
        case .studio(let studio):
            parameters.studioIDs = [studio.id!]
            parameters.isRecursive = true
            parameters.includeItemTypes = [.movie, .series]
        case .favorites:
            parameters.isFavorite = true
            parameters.isRecursive = true
            parameters.includeItemTypes = [.movie, .series, .boxSet]
        case .person(let id, _):
            parameters.personIDs = [id]
            parameters.isRecursive = true
            parameters.includeItemTypes = [.movie, .series]
        case .recentlyAdded(let kind):
            parameters.isRecursive = true
            parameters.includeItemTypes = [kind]
            if sortOption == .none {
                parameters.sortBy = [ItemSortBy.dateCreated.rawValue]
                parameters.sortOrder = [.descending]
            }
        }
        
        let request = Paths.getItemsByUserID(userID: context.userID, parameters: parameters)
        return try await JFAPI.send(request, context: context).items ?? []
    }
}
