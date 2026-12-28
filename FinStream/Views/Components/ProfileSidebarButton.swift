//
//  ProfileSidebarButton.swift
//  SwiftJelly
//
//  Created by Julian Baumann on 25.07.26.
//

import SwiftUI

struct ProfileSidebarButton: View {
    private var dataManager = DataManager.shared

    @State private var showingSwitcher = false

    var body: some View {
        Button {
            showingSwitcher = true
        } label: {
            HStack(spacing: avatarSpacing) {
                if let server = dataManager.server {
                    let username = server.username.flatMap { $0.isEmpty ? nil : $0 }
                    UserAvatarView(server: server, size: avatarSize)

                    VStack(alignment: .leading, spacing: 0) {
                        Text(username ?? server.name)
                            #if os(macOS)
                            .font(.title3.weight(.semibold))
                            #elseif os(iOS)
                            .font(.callout.weight(.semibold))
                            #else
                            .padding(.bottom, 2)
                            #endif
                        if username != nil {
                            Text(server.name)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                } else {
                    Image(systemName: "person.crop.circle")
                        .font(.title2)
                    Text("Profile")
                        .font(.headline)
                }

                #if os(tvOS)
                Spacer(minLength: 8)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                #endif
            }
            .lineLimit(1)
            #if os(macOS)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 12)
            #elseif os(iOS)
            .foregroundStyle(Color.primary, Color.primary.opacity(0.72))
            // Center the avatar on the sidebar icons and align the name with the tab titles.
            .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
            .padding(.horizontal, 34)
            #endif
            .contentShape(.rect)
        }
        #if os(tvOS)
        .buttonStyle(SidebarHeaderButtonStyle())
        .fullScreenCover(isPresented: $showingSwitcher) {
            ServerSwitcherView()
        }
        #else
        .buttonStyle(.plain)
        .accessibilityHint("Switch Profile")
        .sheet(isPresented: $showingSwitcher) {
            ServerSwitcherView()
        }
        #endif
    }

    #if os(tvOS)
    private let avatarSize: CGFloat = 60
    private let avatarSpacing: CGFloat = 12
    #elseif os(macOS)
    private let avatarSize: CGFloat = 28
    private let avatarSpacing: CGFloat = 14
    #else
    private let avatarSize: CGFloat = 32
    private let avatarSpacing: CGFloat = 8
    #endif
}

#if os(tvOS)
/// Matches the system sidebar rows: an in-bounds highlight on focus instead of
/// the plain style's lift, which scaled the full-width row past the sidebar edges.
private struct SidebarHeaderButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        SidebarHeaderButtonBody(configuration: configuration)
    }
}

private struct SidebarHeaderButtonBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.isFocused) private var isFocused

    var body: some View {
        configuration.label
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .foregroundStyle(isFocused ? Color.black : Color.primary)
            .background {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(.white)
                    .shadow(color: .black.opacity(0.35), radius: 12, y: 8)
                    .opacity(isFocused ? 1 : 0)
            }
            // Same small lift as the system rows (320pt → 328pt), which keeps it inside the sidebar.
            .scaleEffect(configuration.isPressed ? 0.97 : (isFocused ? 1.025 : 1))
            .animation(.easeOut(duration: 0.15), value: isFocused)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}
#endif
