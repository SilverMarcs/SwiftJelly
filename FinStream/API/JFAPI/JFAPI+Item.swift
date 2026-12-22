import Foundation
import Get
import JellyfinAPI

extension JFAPI {
    /// The stop report has no response body. Only the playback state needs refreshing.
    static func loadUserData(for id: String) async throws -> UserItemDataDto {
        let context = try getAPIContext()
        let request = Request<UserItemDataDto>(
            path: "/UserItems/\(id)/UserData",
            query: [("userId", context.userID)]
        )
        return try await send(request, context: context)
    }

    /// Loads a single item (movie, episode, etc) by its id, authenticated for the current user
    static func loadItem(by id: String, fields: [ItemFields]? = nil, context suppliedContext: APIContext? = nil) async throws -> BaseItemDto {
        let context = try suppliedContext ?? getAPIContext()
        var parameters = Paths.GetItemsByUserIDParameters()
        parameters.fields = fields ?? .detailFields
        parameters.ids = [id]
        parameters.enableUserData = true

        let request = Paths.getItemsByUserID(userID: context.userID, parameters: parameters)
        let response = try await send(request, context: context)
        guard let item = response.items?.first else {
            throw JFAPIError.itemNotFound
        }
        return item
    }
    
    /// Loads similar/recommended items for a given item
    static func loadSimilarItems(for item: BaseItemDto, limit: Int = 20) async throws -> [BaseItemDto] {
        let context = try getAPIContext()
        var parameters = Paths.GetSimilarItemsParameters()
        parameters.fields = .cardFields
        parameters.limit = limit
        parameters.userID = context.userID
        
        let request = Paths.getSimilarItems(itemID: item.id ?? "", parameters: parameters)
        let response = try await send(request, context: context)
        return response.items ?? []
    }
}
