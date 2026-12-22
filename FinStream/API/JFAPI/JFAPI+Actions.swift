import Foundation
import JellyfinAPI

extension JFAPI {
    static func markItemPlayed(itemId: String) async throws -> UserItemDataDto {
        let context = try getAPIContext()
        let request = Paths.markPlayedItem(
            itemID: itemId,
            userID: context.userID
        )
        return try await send(request, context: context)
    }
    
    static func markItemUnplayed(itemId: String) async throws -> UserItemDataDto {
        let context = try getAPIContext()
        let request = Paths.markUnplayedItem(
            itemID: itemId,
            userID: context.userID
        )
        return try await send(request, context: context)
    }
    
    @discardableResult
    static func toggleItemPlayedStatus(item: BaseItemDto) async throws -> UserItemDataDto {
        guard let itemId = item.id else { throw JFAPIError.itemNotFound }
        let isPlayed = item.userData?.isPlayed == true
        if isPlayed {
            return try await markItemUnplayed(itemId: itemId)
        } else {
            return try await markItemPlayed(itemId: itemId)
        }
    }
}
