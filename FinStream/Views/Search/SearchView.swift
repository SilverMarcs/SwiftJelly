import SwiftUI
import JellyfinAPI

struct SearchView: View {
    @State var searchText: String = ""
    @State private var searchScope: SearchScope = .all
    @State private var mediaResults: [BaseItemDto] = []
    @State private var personResults: [BaseItemDto] = []
    @State private var isLoading = false
    @State private var searchTask: Task<Void, Never>?
    @FocusState private var isSearchFocused: Bool
    @Environment(\.searchFocusRequest) private var searchFocusRequest
    
    var body: some View {
        MediaGrid(items: filteredMediaResults, isLoading: isLoading)
            .navigationTitle("Search")
            .platformNavigationToolbar()
            #if os(iOS)
            .profileToolbarItem()
            #endif
            .searchable(text: $searchText, placement: placement, prompt: "Search movies, shows, or people")
            
            .searchPresentationToolbarBehavior(.avoidHidingContent)
            #if !os(tvOS)
            .searchFocused($isSearchFocused)
            // Focus the field whenever the Search tab is activated or reselected.
            .onChange(of: searchFocusRequest, initial: true) {
                isSearchFocused = true
            }
            #endif
            #if os(tvOS)
            .frame(maxWidth: .infinity, alignment: .leading)
            .focusSection()
            .onChange(of: searchText) { _, _ in startSearch() }
            #else
            .searchScopes($searchScope) {
                ForEach(SearchScope.allCases) { scope in
                    Text(scope.rawValue).tag(scope)
                }
            }
            .onChange(of: searchText) { _, text in
                // SwiftUI can deliver the last keystroke after onSubmit.
                guard text.isEmpty else { return }
                searchTask?.cancel()
                isLoading = false
                mediaResults = []
                personResults = []
            }
            .onSubmit(of: .search) { startSearch() }
            #endif
            .onDisappear {
                searchTask?.cancel()
                isLoading = false
            }
    }

    private var filteredMediaResults: [BaseItemDto] {
        switch searchScope {
        case .all: mediaResults + personResults
        case .movies: mediaResults.filter { $0.type == .movie }
        case .shows: mediaResults.filter { $0.type == .series }
        case .people: personResults
        }
    }

    private func startSearch() {
        searchTask?.cancel()
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        mediaResults = []
        personResults = []
        isLoading = !query.isEmpty
        guard !query.isEmpty else { return }
        searchTask = Task {
            #if os(tvOS)
            do { try await Task.sleep(for: .milliseconds(800)) } catch { return }
            #endif
            // Publish each source as it arrives, keeping media ahead of people.
            await withTaskGroup(of: (SearchScope, [BaseItemDto]).self) { group in
                group.addTask { (.all, (try? await JFAPI.searchMedia(query: query)) ?? []) }
                group.addTask { (.people, (try? await JFAPI.searchPersons(query: query)) ?? []) }
                for await (source, items) in group {
                    guard !Task.isCancelled else { return }
                    if source == .people { personResults = items }
                    else { mediaResults = items }
                }
            }
            if !Task.isCancelled { isLoading = false }
        }
    }

    private var placement: SearchFieldPlacement {
        #if os(tvOS)
        .automatic
        #else
        .toolbarPrincipal
        #endif
    }
}

enum SearchScope: String, CaseIterable, Identifiable {
    case all = "All"
    case movies = "Movies"
    case shows = "Shows"
    case people = "People"
    var id: String { rawValue }
}
