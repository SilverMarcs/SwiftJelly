//
//  SeerLibraryProcessingChip.swift
//  SwiftJelly
//
//  Created by Julian Baumann on 13.11.26.
//

import SwiftUI
import JellyfinAPI

/// Shows the Seer processing chip for a Jellyfin library item while Seer reports it (or one of its seasons) as processing.
struct SeerLibraryProcessingChip: View {
    let model: SeerLibraryRequestViewModel

    var body: some View {
        Group {
            if model.isProcessing {
                SeerProcessingChip(progress: model.requestModel?.downloadProgress)
            }
        }
        .task(id: model.isProcessing) {
            await model.pollWhileProcessing()
        }
    }
}
