import SwiftUI
import JellyfinAPI

struct MarkPlayedButton: View {
    let item: BaseItemDto?
    let isSeason: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(isSeason ? "Mark Season Watched" : "Toggle Watched", systemImage: "checkmark")
                .labelStyle(.iconOnly)
                .heroActionIcon()
        }
        .tint(item?.userData?.isPlayed == true ? Color.green : nil)
        #if os(tvOS)
        .controlSize(.regular)
        #else
        .controlSize(.extraLarge)
        #endif
        .buttonBorderShape(.circle)
        .buttonStyle(.glass)
    }
}
