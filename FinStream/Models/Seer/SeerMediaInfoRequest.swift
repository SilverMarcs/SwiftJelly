//
//  SeerMediaInfoRequest.swift
//  SwiftJelly
//
//  Created by Julian Baumann on 13.11.26.
//

import Foundation

/// A request embedded in a media item's info, used to determine which seasons have already been requested.
struct SeerMediaInfoRequest: Decodable, Hashable {
    let status: SeerRequestStatus
    let seasons: [SeerRequestedSeason]?
}
