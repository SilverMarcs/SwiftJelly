//
//  JFAPI+Genres.swift
//  SwiftJelly
//
//  Created by Zabir Raihan on 13/12/2025.
//

import Foundation
import JellyfinAPI
import Get

extension JFAPI {
    static func loadGenres(limit: Int = 20) async throws -> [BaseItemDto] {
        let context = try getAPIContext()
        var parameters = Paths.GetGenresParameters()
        parameters.userID = context.userID
        parameters.includeItemTypes = [.movie, .series]
        parameters.startIndex = 0
        parameters.limit = limit
        parameters.enableImages = false
        parameters.enableTotalRecordCount = false
        parameters.sortBy = [.sortName]
        parameters.sortOrder = [.ascending]

        let request = Paths.getGenres(parameters: parameters)
        return try await send(request, context: context).items ?? []
    }
}

