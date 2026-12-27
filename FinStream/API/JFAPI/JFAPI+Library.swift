//
//  JFAPI+Library.swift
//  SwiftJelly
//
//  Created by Zabir Raihan on 29/06/2025.
//

import Foundation
import JellyfinAPI
import Get

extension JFAPI {
    /// Loads user libraries/views
    /// - Returns: Array of BaseItemDto representing user libraries
    static func loadLibraries() async throws -> [BaseItemDto] {
        let context = try getAPIContext()
        let parameters = Paths.GetUserViewsParameters(userID: context.userID)
        let request = Paths.getUserViews(parameters: parameters)
        let items = try await send(request, context: context).items ?? []
        return items
    }
    
    /// Loads latest media for a specific library
    /// - Parameters:
    ///   - library: The library to get latest items from
    ///   - limit: Maximum number of items to return (default: 20)
    ///   - itemTypes: Optional list of item types to include
    /// - Returns: Array of BaseItemDto representing latest items in the library
    static func loadLatestMediaInLibrary(limit: Int = 10, itemTypes: [BaseItemKind]? = nil) async throws -> [BaseItemDto] {
        if shouldLoadLatestMediaViaItemsQuery(for: itemTypes) {
            return try await loadLatestMediaViaItemsQuery(limit: limit, itemTypes: itemTypes)
        }

        let context = try getAPIContext()
        var parameters = Paths.GetLatestMediaParameters()
        parameters.userID = context.userID
        parameters.fields = .cardFields
        parameters.includeItemTypes = itemTypes
        parameters.enableUserData = true
        parameters.limit = limit
        
        let request = Paths.getLatestMedia(parameters: parameters)
        return try await send(request, context: context)
    }

    private static func shouldLoadLatestMediaViaItemsQuery(for itemTypes: [BaseItemKind]?) -> Bool {
        guard let itemTypes else { return false }
        return itemTypes.contains(.series)
    }

    private static func loadLatestMediaViaItemsQuery(limit: Int, itemTypes: [BaseItemKind]?) async throws -> [BaseItemDto] {
        let context = try getAPIContext()
        var parameters = Paths.GetItemsByUserIDParameters()
        parameters.isRecursive = true
        parameters.enableUserData = true
        parameters.fields = .cardFields
        parameters.includeItemTypes = itemTypes
        parameters.sortBy = [ItemSortBy.dateCreated.rawValue, ItemSortBy.sortName.rawValue]
        parameters.sortOrder = [.descending, .ascending]
        parameters.limit = limit
        parameters.enableTotalRecordCount = false

        let request = Paths.getItemsByUserID(userID: context.userID, parameters: parameters)
        return try await send(request, context: context).items ?? []
    }
}
