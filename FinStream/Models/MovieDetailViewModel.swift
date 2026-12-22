import Foundation
import JellyfinAPI
import SwiftUI

@Observable
class MovieDetailViewModel {
    private(set) var movie: BaseItemDto

    func applyUserData(_ data: UserItemDataDto) {
        movie.userData = data
    }

    var isLoading: Bool = false

    init(item: BaseItemDto) {
        self.movie = item
    }

    func refreshProgress() async {
        guard let id = movie.id else { return }
        let previous = movie.userData
        if let data = try? await JFAPI.loadUserData(for: id), movie.userData == previous {
            applyUserData(data)
        }
    }

    func refresh() async {
        isLoading = true
        defer { isLoading = false }
        do {
            let id = movie.id ?? ""
            guard !id.isEmpty else { return }
            let previous = movie.userData
            var loaded = try await JFAPI.loadItem(by: id)
            if movie.userData != previous { loaded.userData = movie.userData }
            movie = loaded
        } catch {
            print("Reload movie failed: \(error)")
        }
    }
}
