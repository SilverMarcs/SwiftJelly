import SwiftUI
import JellyfinAPI

struct ShowHeroActions: View {
    @Binding private var show: BaseItemDto
    /// Owned by the view so the loaded next episode survives the carousel recreating it.
    @State private var vm: ShowDetailViewModel
    private let externalFocusNamespace: Namespace.ID?
    private let playFocus: FocusState<Bool>.Binding?

    init(show: Binding<BaseItemDto>, externalFocusNamespace: Namespace.ID? = nil, playFocus: FocusState<Bool>.Binding? = nil) {
        self._show = show
        self._vm = State(initialValue: ShowDetailViewModel(item: show.wrappedValue, carousel: true))
        self.externalFocusNamespace = externalFocusNamespace
        self.playFocus = playFocus
    }

    var body: some View {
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
            await vm.refreshAll()
        }
    }

    private func refreshAllAndSync() async {
        await vm.refreshAll()
        guard show.id == vm.show.id else { return }
        show = vm.show
    }
}
