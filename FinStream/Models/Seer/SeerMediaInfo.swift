//
//  SeerMediaInfo.swift
//  SwiftJelly
//
//  Created by Julian Baumann on 12.11.26.
//

import Foundation

struct SeerMediaInfo: Decodable, Hashable {
    let tmdbID: Int?
    let mediaType: SeerMediaType?
    let status: SeerMediaStatus?
    let jellyfinMediaID: String?
    let seasons: [SeerSeasonStatus]?
    let downloadStatus: [SeerDownloadStatus]?
    let downloadStatus4k: [SeerDownloadStatus]?
    let requests: [SeerMediaInfoRequest]?

    enum CodingKeys: String, CodingKey {
        case tmdbID = "tmdbId"
        case mediaType
        case status
        case jellyfinMediaID = "jellyfinMediaId"
        case seasons
        case downloadStatus
        case downloadStatus4k
        case requests
    }

    /// Active downloads (regular and 4K), or `nil` if nothing is downloading.
    var downloadProgress: SeerDownloadProgress? {
        let progress = SeerDownloadProgress(statuses: (downloadStatus ?? []) + (downloadStatus4k ?? []))
        return progress.isEmpty ? nil : progress
    }

    /// Whether part of the item may already be in the media server library. Besides (partially) available items this
    /// includes pending and processing ones, because Seer reports a partially available show as pending/processing
    /// while additional seasons are requested.
    var mayBeInLibrary: Bool {
        switch status {
        case .pending, .processing, .partiallyAvailable, .available: true
        case nil, .unknown, .blocklisted, .deleted: false
        }
    }

    /// The season's status, also reflecting open requests that Seer has not yet propagated to the season itself
    /// (e.g. a request that is still waiting for approval).
    func status(forSeason seasonNumber: Int) -> SeerMediaStatus? {
        let seasonStatus = seasons?.first { $0.seasonNumber == seasonNumber }?.status
        switch seasonStatus {
        case nil, .unknown, .deleted:
            return requestedStatus(forSeason: seasonNumber) ?? seasonStatus
        default:
            return seasonStatus
        }
    }

    private func requestedStatus(forSeason seasonNumber: Int) -> SeerMediaStatus? {
        let statuses = (requests ?? []).compactMap { request in
            request.seasons?.first { $0.seasonNumber == seasonNumber }.map { $0.status ?? request.status }
        }
        if statuses.contains(.approved) {
            return .processing
        }
        if statuses.contains(.pending) {
            return .pending
        }
        return nil
    }
}

struct SeerSeasonStatus: Decodable, Hashable {
    let seasonNumber: Int
    let status: SeerMediaStatus
}
