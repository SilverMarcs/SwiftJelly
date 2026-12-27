//
//  ImageURLProvider.swift
//  SwiftJelly
//
//  Created by Zabir Raihan on 28/06/2025.
//

import Foundation
import JellyfinAPI

enum ImageURLProvider {
    static func imageURL(
        for item: BaseItemDto,
        type: ImageType = .primary,
        maxWidth: Int? = nil
    ) -> URL? {
        guard let id = item.id else { return nil }
        let kind: ImageType = (item.type == .episode || item.collectionType != nil) ? .primary : type
        let tag = kind == .backdrop ? item.backdropImageTags?.first : item.imageTags?[kind.rawValue]
        guard let tag, !tag.isEmpty else { return nil }

        let width = kind == .backdrop ? 1920 : 600
        return url(forItemID: id, imageType: kind, width: maxWidth ?? width, tag: tag)
    }

    /// - Parameters:
    ///   - personId: The ID of the person to get the image for
    /// - Returns: URL for the person's image or nil if not available
    static func personImageURL(for personId: String?) -> URL? {
        guard let id = personId else { return nil }

        return url(forItemID: id, imageType: .primary, width: 400)
    }

    /// Works for any server, not just the active one. The user may have no image set.
    static func userImageURL(for server: Server) -> URL? {
        guard let userID = server.jellyfinUserID else { return nil }
        return server.url.appending(path: "Users/\(userID)/Images/Primary").appending(queryItems: [URLQueryItem(name: "maxWidth", value: "256")])
    }

    /// Builds a series image URL for episode items when available.
    static func seriesImageURL(for item: BaseItemDto) -> URL? {
        if let tag = item.parentThumbImageTag,
           let parentID = item.parentThumbItemID,
           !tag.isEmpty {
            return url(forItemID: parentID, imageType: .thumb, width: 600, tag: tag)
        }

        return nil
    }

    /// Best-effort backdrop URL. For an episode this returns the *show's*
    /// backdrop (via `parentBackdropItemID`) rather than the episode's
    /// thumbnail; for movies it returns the item's own backdrop. Falls back
    /// to thumb / primary if a backdrop tag isn't present.
    static func bestBackdropURL(for item: BaseItemDto) -> URL? {
        if item.type == .episode {
            if let tags = item.parentBackdropImageTags, !tags.isEmpty,
               let parentID = item.parentBackdropItemID {
                return url(forItemID: parentID, imageType: .backdrop, width: 600, tag: tags.first)
            }
            if let tag = item.parentThumbImageTag, !tag.isEmpty,
               let parentID = item.parentThumbItemID {
                return url(forItemID: parentID, imageType: .thumb, width: 600, tag: tag)
            }
        }
        return imageURL(for: item, type: .backdrop, maxWidth: 600)
            ?? imageURL(for: item, type: .thumb)
            ?? imageURL(for: item, type: .primary)
    }

    static func genreImageURL(forGenreName name: String) -> URL? {
        guard let client = try? JFAPI.getClient() else { return nil }
        guard let encodedName = name.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else { return nil }

        let request = Paths.getGenreImage(name: encodedName, imageType: ImageType.primary.rawValue)
        return client.fullURL(with: request, queryAPIKey: true)
    }

    static func chapterImageURL(
        for item: BaseItemDto,
        chapterIndex: Int,
        imageTag: String?
    ) -> URL? {
        guard let id = item.id else { return nil }
        guard let client = try? JFAPI.getClient() else { return nil }

        var parameters = Paths.GetItemImageParameters()
        parameters.tag = imageTag
        parameters.imageIndex = chapterIndex
        parameters.maxWidth = 800
        parameters.format = .jpg

        let request = Paths.getItemImage(itemID: id, imageType: ImageType.chapter.rawValue, parameters: parameters)
        return client.fullURL(with: request)
    }
}

private extension ImageURLProvider {
    static func url(forItemID id: String, imageType: ImageType, width: Int, tag: String? = nil) -> URL? {
        guard let client = try? JFAPI.getClient() else { return nil }
        var parameters = Paths.GetItemImageParameters()
        parameters.maxWidth = width
        parameters.tag = tag
        let request = Paths.getItemImage(itemID: id, imageType: imageType.rawValue, parameters: parameters)
        return client.fullURL(with: request)
    }
}
