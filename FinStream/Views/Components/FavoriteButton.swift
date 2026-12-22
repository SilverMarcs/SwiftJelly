import SwiftUI
import JellyfinAPI

struct FavoriteButton: View {
    let item: BaseItemDto
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: (item.userData?.isFavorite == true) ? "star.fill" : "star")
                .animation(.snappy, value: item.userData?.isFavorite)
                .heroActionIcon()
        }
        .tint((item.userData?.isFavorite == true) ? .yellow : nil)
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        #if os(tvOS)
        .controlSize(.regular)
        #else
        .controlSize(.extraLarge)
        #endif
    }
}
