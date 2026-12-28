import SwiftUI
import JellyfinAPI

struct ShowHeroActions: View {
    @Binding private var show: BaseItemDto
    @Environment(\.showHeroModels) private var sharedModels
    /// Only used when no carousel supplies its models.
    @State private var ownModels = ShowHeroModels()
    private let externalFocusNamespace: Namespace.ID?
    private let playFocus: FocusState<Bool>.Binding?

    init(show: Binding<BaseItemDto>, externalFocusNamespace: Namespace.ID? = nil, playFocus: FocusState<Bool>.Binding? = nil) {
        self._show = show
        self.externalFocusNamespace = externalFocusNamespace
        self.playFocus = playFocus
    }

    /// The carousel rebuilds this view on every slide change, so the model lives outside it.
    private var vm: ShowDetailViewModel {
        (sharedModels ?? ownModels).model(for: show)
    }

    var body: some View {
        let vm = vm
        HeroActionButtons(
            context: .carousel,
            usesGlassContainer: true,
            infoItem: show,
            markPlayedItem: nil,
            favoriteItem: vm.show,
            applyUserData: { data in
                guard show.id == vm.show.id else { return }
                vm.applyUserData(data)
                show.userData = data
            },
            externalFocusNamespace: externalFocusNamespace,
            playFocus: playFocus
        ) {
            ShowPlayButton(vm: vm)
        }
        .environment(\.refresh, refreshAllAndSync)
        .task(id: show.id) {
            vm.adopt(show)
            await vm.loadNextEpisodeIfNeeded()
        }
        // The item list can be replaced under the same slide, e.g. trending after recently added.
        .onChange(of: show) { _, newShow in
            vm.adopt(newShow)
        }
    }

    private func refreshAllAndSync() async {
        let vm = vm
        await vm.refreshAll()
        guard show.id == vm.show.id else { return }
        show = vm.show
    }
}

/// One model per series, so a show coming round again in the carousel keeps its next episode
/// instead of asking the server on every slide. Post-playback refresh still reloads it.
@MainActor
final class ShowHeroModels {
    private var models: [String: ShowDetailViewModel] = [:]

    func model(for show: BaseItemDto) -> ShowDetailViewModel {
        let key = show.id ?? ""
        if let model = models[key] { return model }
        let model = ShowDetailViewModel(item: show, carousel: true)
        models[key] = model
        return model
    }
}

extension EnvironmentValues {
    @Entry var showHeroModels: ShowHeroModels? = nil
}
