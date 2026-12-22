import SwiftUI
import JellyfinAPI

struct MovieHeroActions: View {
    @Binding var movie: BaseItemDto
    var externalFocusNamespace: Namespace.ID? = nil
    var playFocus: FocusState<Bool>.Binding? = nil

    var body: some View {
        HeroActionButtons(
            context: .carousel,
            usesGlassContainer: true,
            infoItem: movie,
            markPlayedItem: movie,
            favoriteItem: movie,
            applyUserData: { [id = movie.id] data in
                guard movie.id == id else { return }
                movie.userData = data
            },
            redactWhenEmpty: movie,
            externalFocusNamespace: externalFocusNamespace,
            playFocus: playFocus
        ) {
            MoviePlayButton(item: movie)
        }
        .environment(\.refresh, refresh)
    }

    private func refresh() async {
        guard let id = movie.id, !id.isEmpty else { return }
        do {
            let previous = movie.userData
            let data = try await JFAPI.loadUserData(for: id)
            guard movie.id == id, movie.userData == previous else { return }
            movie.userData = data
        } catch {
            print("Error refreshing movie: \(error)")
        }
    }
}
