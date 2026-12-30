//
//  ContentView.swift
//  SwiftJelly
//
//  Created by Zabir Raihan on 27/06/2025.
//

import SwiftUI
import JellyfinAPI

struct ContentView: View {
    @Binding var selectedTab: TabSelection

    @State private var dataManager = DataManager.shared
    @State private var playbackManager = PlaybackManager.shared
    @State private var searchFocusRequest = 0
    @State private var showTipPrompt = false

    #if os(iOS)
    @Namespace private var detailZoomNamespace
    @Namespace private var playerZoomNamespace
    @State private var showingSettings = false
    #endif
    
    #if os(tvOS)
    @State private var isTopShelfNavigationActive = false
    @State private var topShelfNavigationItem: BaseItemDto?
    #endif

    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    private var isCompactSize: Bool {
        horizontalSizeClass == .compact
    }
    #else
    private var isCompactSize: Bool { false }
    #endif

    var body: some View {
        if dataManager.servers.isEmpty {
            NoServerView()
        } else {
            TabView(selection: tabSelection) {
                ForEach(primaryTabs, id: \.self) { tab in
                    Tab(tab.title,
                        systemImage: tab.systemImage,
                        value: tab,
                        role: tab == .search ? .search : .none
                    ) {
                        NavigationStack {
                            tabWithNavigationDestinations(tab: tab)
                        }
                        .environment(\.searchFocusRequest, searchFocusRequest)
                    }
                }

                if !isCompactSize {
                    libraryTabs()
                }
            }
            .modifier(ProfileSidebarAccessory())
            .onChange(of: selectedTab) { _, newTab in
                if newTab == .search {
                    searchFocusRequest += 1
                }
            }
            #if os(iOS)
            .sheet(isPresented: $showingSettings) {
                NavigationStack {
                    SettingsView()
                        .toolbar {
                            ToolbarItem(placement: .automatic) {
                                Button(role: .close) { showingSettings = false }
                            }
                        }
                }
            }
            #endif
            #if os(tvOS)
            .onOpenURL { url in
                handleTopShelfURL(url)
            }
            .onChange(of: selectedTab) { _, _ in
                isTopShelfNavigationActive = false
                topShelfNavigationItem = nil
            }
            #endif
            .tabViewStyle(.sidebarAdaptable)
            #if !os(tvOS)
            .tabViewSearchActivation(.automatic)
            #endif
            #if os(iOS)
            .tabBarMinimizeBehavior(.never)
            #endif
            #if os(macOS)
            .onChange(of: playbackManager.completedItemID) { _, id in
                if id != nil { presentTipIfReady() }
            }
            #else
            .fullScreenCover(isPresented: $playbackManager.isPlayerPresented, onDismiss: presentTipIfReady) {
                #if os(tvOS)
                AVMediaPlayerViewTVOS()
                    .ignoresSafeArea()
                #else
                AVMediaPlayerViewIOS()
                    .ignoresSafeArea()
                    .zoomTransitionDestination(sourceID: playbackManager.zoomSourceID, in: playerZoomNamespace)
                #endif
            }
            #endif
            .onChange(of: playbackManager.isPlayerPresented) { _, playing in
                if playing { showTipPrompt = false }
            }
            .tipPrompt(appName: "FinStream", isPresented: $showTipPrompt)
            #if os(iOS)
            .environment(\.detailZoomNamespace, detailZoomNamespace)
            .environment(\.playerZoomNamespace, playerZoomNamespace)
            #endif
        }
    }

    private func presentTipIfReady() {
        guard let id = playbackManager.completedItemID, playbackManager.viewModel == nil else { return }
        playbackManager.completedItemID = nil
        guard TipStore.canPrompt else { return }
        let key = "tipFirstCompletedItemID"
        let defaults = UserDefaults.standard
        if let previous = defaults.string(forKey: key) {
            guard previous != id else { return }
            defaults.removeObject(forKey: key)
            showTipPrompt = true
        } else {
            defaults.set(id, forKey: key)
        }
    }

    /// Wraps the selection so reselecting the already-active Search tab also requests search focus.
    private var tabSelection: Binding<TabSelection> {
        Binding {
            selectedTab
        } set: { newTab in
            if newTab == .search && selectedTab == .search {
                searchFocusRequest += 1
            }
            selectedTab = newTab
        }
    }

    private func tabWithNavigationDestinations(tab: TabSelection) -> some View {
        tab.tabView
            // Rebuild content tabs when the active server changes so they reload.
            // Tabs that host Settings reload in place instead, so switching
            // servers doesn't pop the user out of the server list.
            .id(tab.hostsSettings ? nil : dataManager.server?.id)
            .navigationRouteDestinations()
        #if os(iOS)
            // Each tab root adds the profile menu to its own toolbar so it stays at the trailing edge.
            .environment(\.profileToolbarSettingsAction, isCompactSize ? { showingSettings = true } : nil)
        #endif
        #if os(macOS)
            .frame(minWidth: 800)
        #endif
        #if os(tvOS)
            .navigationDestination(isPresented: $isTopShelfNavigationActive) {
                if let item = topShelfNavigationItem {
                    MediaDestinationView(item: item)
                } else {
                    ContentUnavailableView("Missing Item", systemImage: "questionmark.circle")
                        .focusable(true)
                }
            }
            .onChange(of: isTopShelfNavigationActive) { _, isPresented in
                if !isPresented {
                    topShelfNavigationItem = nil
                }
            }
        #endif
    }
    
    @TabContentBuilder<TabSelection>
    private func libraryTabs() -> some TabContent<TabSelection> {
        TabSection {
            ForEach(TabSelection.extendedlibraryTabs, id: \.self) { libraryTab in
                Tab(libraryTab.title,
                    systemImage: libraryTab.systemImage,
                    value: libraryTab
                ) {
                    NavigationStack {
                        tabWithNavigationDestinations(tab: libraryTab)
                    }
                }
            }
        } header: {
            Text("Media")
        }
    }

    private var primaryTabs: [TabSelection] {
        let tabs = isCompactSize ? TabSelection.compactTabs : TabSelection.extendedTabs
        #if os(tvOS)
        // tabViewSidebarHeader requires tvOS 27, so older versions show the profile as a tab.
        if #unavailable(tvOS 27.0) {
            return [.profile] + tabs
        }
        #endif
        return tabs
    }

    #if os(tvOS)
    private func handleTopShelfURL(_ url: URL) {
        guard let deepLink = TopShelfDeepLink.parse(url) else { return }
        
        Task {
            do {
                let item = try await JFAPI.loadItem(by: deepLink.itemID)
                await MainActor.run {
                    switch deepLink.action {
                    case .play:
                        PlaybackManager.shared.startPlayback(for: item, refresh: nil)
                    case .open:
                        topShelfNavigationItem = item
                        isTopShelfNavigationActive = true
                    }
                }
            } catch {
                print("Error handling Top Shelf deep link: \(error)")
            }
        }
    }
    #endif
}

private struct ProfileSidebarAccessory: ViewModifier {
    #if os(iOS)
    @Environment(\.colorScheme) private var colorScheme
    #endif

    func body(content: Content) -> some View {
        #if os(tvOS)
        if #available(tvOS 27.0, *) {
            content.tabViewSidebarHeader {
                // No horizontal padding: the button's own highlight insets its
                // content and lines up with the system sidebar rows.
                ProfileSidebarButton()
                    .padding(.top, 8)
            }
        } else {
            content
        }
        #else
        // Pinned to the bottom of the iPad and Mac sidebar, below the tabs.
        content.tabViewSidebarBottomBar {
            ProfileSidebarButton()
                #if os(iOS)
                // The iPad sidebar can retain the appearance it had when it first opened.
                .environment(\.colorScheme, colorScheme)
                #endif
        }
        #endif
    }
}
