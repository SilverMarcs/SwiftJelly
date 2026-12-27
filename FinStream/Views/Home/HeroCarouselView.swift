//
//  HeroCarouselView.swift
//  SwiftJelly
//
//  Created by Zabir Raihan on 06/05/2026.
//

import SwiftUI
import JellyfinAPI
import SwiftMediaViewer

struct HeroCarouselView: View {
    @Binding var items: [BaseItemDto]

    #if os(tvOS)
    @Binding var belowFold: Bool
    @Binding var backdropItem: BaseItemDto?
    /// Whether the last page change went forward. The hero and the backdrop behind it both
    /// enter from that side.
    @Binding var pagesForward: Bool
    #endif

    @State private var scrolledID: String?
    @State private var autoScrollTask: Task<Void, Never>?

    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    /// Written every scroll frame. Kept out of this view's state so a swipe doesn't re-run this body.
    @State private var position = HeroPagePosition()
    @State private var isUserScrolling = false
    @State private var isVisible = false
    /// The page shown by the page control. Only updated once a swipe settles, so the control
    /// isn't pulled back to the old page halfway through an animated scroll.
    @State private var currentPage = 0
    private let autoScrollInterval: Double = 8
    #endif

    #if os(tvOS)
    @Namespace private var heroNamespace
    @FocusState private var playButtonFocused: Bool
    @State private var navigationButtonToRetain: HeroCarouselNavigationButton?
    /// Whether the hero already moved on while scrolled out of view. One page is enough for the
    /// user to find a new item on return; each further page loaded a full-screen backdrop nobody saw.
    @State private var advancedWhileHidden = false
    @FocusState private var focusedNavigationButton: HeroCarouselNavigationButton?
    /// The invisible target past either end of the action row; see `pageEdge`.
    @FocusState private var focusedPageEdge: HeroCarouselNavigationButton?
    #endif

    private var currentIndex: Int {
        guard let scrolledID else { return 0 }
        return items.firstIndex { $0.id == scrolledID } ?? 0
    }

    var body: some View {
        #if os(iOS)
        parallaxCarousel
        #else
        crossFadeCarousel
        #endif
    }

    // MARK: - iOS

    #if os(iOS)
    private var isCompact: Bool { horizontalSizeClass == .compact }
    private var pageHeight: CGFloat { HeroLayoutMetrics.height(isCompact: isCompact) }
    private var backdropHeight: CGFloat {
        pageHeight - (isCompact ? HeroLayoutMetrics.reflectionHeight : 0)
    }

    private let parallaxFactor: CGFloat = 0.14
    /// Draws the backdrop wider than its page so the parallax pan never reveals an edge.
    private let overscanRatio: CGFloat = 1.4

    private var parallaxCarousel: some View {
        ScrollViewReader { proxy in
            ZStack(alignment: .bottom) {
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 0) {
                        ForEach(items, id: \.id) { item in
                            MediaNavigationLink(item: item) {
                                HeroBackdropImage(
                                    item: item,
                                    isCompact: isCompact,
                                    backdropHeight: backdropHeight,
                                    reflectionHeight: HeroLayoutMetrics.reflectionHeight,
                                    parallax: .horizontal(factor: parallaxFactor, overscan: overscanRatio)
                                )
                            }
                            // A GeometryReader width can stick at zero after the lazy page is recycled.
                            .containerRelativeFrame(.horizontal)
                            .id(item.id)
                        }
                    }
                }
                .scrollIndicators(.hidden)
                .scrollTargetBehavior(.paging)
                .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.x } action: { _, newX in
                    position.update(offset: newX)
                }
                .onScrollGeometryChange(for: CGFloat.self) { $0.containerSize.width } action: { _, newWidth in
                    position.update(width: newWidth)
                }
                .onScrollPhaseChange { _, newPhase in
                    isUserScrolling = newPhase != .idle
                    if newPhase == .idle {
                        currentPage = position.nearestIndex(count: items.count)
                    }
                }
                .stretchy()

                detailsLayer

                if items.count > 1 {
                    paginator(proxy: proxy)
                        .padding(.bottom, 12)
                }
            }
        }
        .frame(height: pageHeight)
        .onAppear { isVisible = true }
        .onDisappear { isVisible = false }
    }

    /// Foreground content stays in place and cross-fades with the scroll position.
    private var detailsLayer: some View {
        HeroDetailsLayer(position: position, itemIDs: items.map(\.id)) { index in
            hero(item: itemBinding(at: index), showsBackground: false)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .padding(.bottom, items.count > 1 ? 36 : 0)
        .allowsHitTesting(!isUserScrolling)
    }

    /// The system page control: its timer advances the carousel, and tapping or scrubbing the dots jumps to a page.
    private func paginator(proxy: ScrollViewProxy) -> some View {
        TimedPageControl(
            numberOfPages: items.count,
            currentPage: min(currentPage, max(items.count - 1, 0)),
            duration: autoScrollInterval,
            // A full-screen player covers Home without making it disappear, so the timer
            // would keep paging (and rebuilding pages) behind the video.
            isPaused: isUserScrolling || !isVisible || PlaybackManager.shared.isPlayerPresented,
            tint: .white
        ) { newPage, isScrubbing in
            guard items.indices.contains(newPage) else { return }
            currentPage = newPage
            // Scrubbing jumps straight to each page, like the Apple TV app; an animated scroll per
            // step would settle on in-between pages and drag the control back.
            var transaction = Transaction(animation: isScrubbing ? nil : .easeInOut(duration: 0.4))
            transaction.disablesAnimations = isScrubbing
            withTransaction(transaction) {
                proxy.scrollTo(items[newPage].id, anchor: .leading)
            }
        }
    }
    #endif

    // MARK: - tvOS / macOS

    #if !os(iOS)
    private var crossFadeCarousel: some View {
        ZStack {
            if items.indices.contains(currentIndex) {
                let activeItem = items[currentIndex]
                let activeBinding = itemBinding(at: currentIndex)

                Group {
                    #if os(tvOS)
                    hero(item: activeBinding)
                        .focusSection()
                        .frame(maxHeight: .infinity)
                        .scrollTransition(.interactive(timingCurve: .easeOut), axis: .vertical) { content, phase in
                            content.offset(y: phase.isIdentity ? 0 : -120)
                        }
                    #else
                    MediaNavigationLink(item: activeItem) {
                        hero(item: activeBinding)
                    }
                    #endif
                }
                .id(activeItem.id)
                .transition(heroTransition)
            }
        }
        #if os(tvOS)
        .padding(.horizontal, 40)
        .ignoresSafeArea()
        #else
        .overlay {
            if items.count > 1 {
                HStack {
                    Button {
                        scrollToPrevious()
                        startAutoScroll()
                    } label: {
                        Label("Previous Slide", systemImage: "chevron.left")
                            .labelStyle(.iconOnly)
                    }
                    .disabled(currentIndex <= 0)

                    Spacer()

                    Button {
                        scrollToNext()
                        startAutoScroll()
                    } label: {
                        Label("Next Slide", systemImage: "chevron.right")
                            .labelStyle(.iconOnly)
                    }
                    .disabled(currentIndex >= items.count - 1)
                }
                .buttonBorderShape(.circle)
                .buttonStyle(.glass)
                .foregroundStyle(.primary)
                .controlSize(.large)
                .padding(.horizontal, 16)
            }
        }
        #endif
        .onAppear {
            reconcileSelection()
            #if os(tvOS)
            updateBackdrop()
            if !belowFold { focusPlayButton() }
            #endif
            startAutoScroll()
        }
        .onDisappear { stopAutoScroll() }
        .onChange(of: scrolledID) { _, _ in
            #if os(tvOS)
            updateBackdrop()
            #endif
            startAutoScroll()
        }
        #if os(tvOS)
        .onChange(of: focusedPageEdge) { _, edge in
            switch edge {
            case .next:
                navigate(using: .next)
            case .previous:
                scrollToPrevious()
                // The hero is rebuilt for the new item, so put focus back on its Play button.
                focusPlayButton()
            case nil:
                break
            }
        }
        .onChange(of: belowFold) { _, isBelow in
            // Fold snapping moves the viewport but not focus, so pull focus back onto the hero.
            if !isBelow { focusPlayButton() }
            advancedWhileHidden = false
            startAutoScroll()
        }
        #endif
        .onChange(of: items.count) { _, _ in
            reconcileSelection()
            #if os(tvOS)
            updateBackdrop()
            if !belowFold { focusPlayButton() }
            #endif
            startAutoScroll()
        }
    }

    private func reconcileSelection() {
        if !items.contains(where: { $0.id == scrolledID }) {
            scrolledID = items.first?.id
        }
    }

    private func scrollToPrevious() {
        showItem(at: currentIndex - 1)
    }

    private func scrollToNext() {
        showItem(at: currentIndex + 1)
    }

    /// Pages to an item. `forward` defaults to the index order; the auto-scroll wrap from the last
    /// item to the first passes `true`.
    private func showItem(at index: Int, forward: Bool? = nil) {
        guard items.indices.contains(index), index != currentIndex else { return }
        #if os(tvOS)
        pagesForward = forward ?? (index > currentIndex)
        #endif
        withAnimation(.smooth(duration: 0.6)) {
            scrolledID = items[index].id
        }
    }

    private var heroTransition: AnyTransition {
        #if os(tvOS)
        // The incoming title and buttons drift in from the side being paged towards while the
        // outgoing ones fade, like the Apple TV app.
        .asymmetric(
            insertion: .offset(x: pagesForward ? 80 : -80).combined(with: .opacity),
            removal: .opacity
        )
        #else
        .opacity
        #endif
    }

    private func startAutoScroll() {
        autoScrollTask?.cancel()
        guard items.count > 1 else { return }
        autoScrollTask = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(8))
                guard !Task.isCancelled else { return }
                // Don't page behind a full-screen player.
                guard !PlaybackManager.shared.isPlayerPresented else { continue }
                #if os(tvOS)
                // Rotating while the hero is visible would rebuild it and steal focus from Play.
                guard belowFold, !advancedWhileHidden else { continue }
                #endif
                let nextIndex = (currentIndex + 1) % items.count
                showItem(at: nextIndex, forward: true)
                #if os(tvOS)
                advancedWhileHidden = true
                #endif

                #if os(tvOS)
                if let focusedNavigationButton {
                    retainNavigationFocus(
                        on: navigationButtonToRetain(preferred: focusedNavigationButton, afterMovingTo: nextIndex)
                    )
                }
                #endif
            }
        }
    }
    #endif

    // MARK: - Shared

    @ViewBuilder
    private func hero(item: Binding<BaseItemDto>, showsBackground: Bool = true) -> some View {
        switch item.wrappedValue.type {
        case .movie:
            HeroBackdropView(item: item.wrappedValue, showsBackground: showsBackground, showsOverview: false) {
                heroActionRow {
                    #if os(tvOS)
                    MovieHeroActions(movie: item, externalFocusNamespace: heroNamespace, playFocus: $playButtonFocused)
                    #else
                    MovieHeroActions(movie: item)
                    #endif
                }
            }
        case .series:
            HeroBackdropView(item: item.wrappedValue, showsBackground: showsBackground, showsOverview: false) {
                heroActionRow {
                    #if os(tvOS)
                    ShowHeroActions(show: item, externalFocusNamespace: heroNamespace, playFocus: $playButtonFocused)
                    #else
                    ShowHeroActions(show: item)
                    #endif
                }
            }
        default:
            EmptyView()
        }
    }

    @ViewBuilder
    private func heroActionRow<Actions: View>(@ViewBuilder actions: () -> Actions) -> some View {
        #if os(tvOS)
        HStack(spacing: 0) {
            if currentIndex > 0 {
                pageEdge(.previous, reachable: playButtonFocused)
            }

            HStack(spacing: 15) {
                actions()

                if items.count > 1 {
                    HeroCarouselNavigationButtons(
                        focusedButton: $focusedNavigationButton,
                        showsPrevious: currentIndex > 0,
                        showsNext: currentIndex < items.count - 1,
                        showPrevious: { navigate(using: .previous) },
                        showNext: { navigate(using: .next) }
                    )
                }
            }

            if currentIndex < items.count - 1 {
                pageEdge(.next, reachable: focusedNavigationButton == .next)
            }
        }
        #else
        actions()
        #endif
    }

    private func itemBinding(at index: Int) -> Binding<BaseItemDto> {
        Binding(
            get: { items.indices.contains(index) ? items[index] : BaseItemDto() },
            set: { newValue in
                if items.indices.contains(index) { items[index] = newValue }
            }
        )
    }

    private func stopAutoScroll() {
        autoScrollTask?.cancel()
        autoScrollTask = nil
    }

    #if os(tvOS)
    /// `@FocusState` only moves focus on a value change, and after a navigation round trip the
    /// focus engine can leave it reading `true` while another button is focused. Clearing it first
    /// guarantees a real `false -> true` edge; the repeated assignments win against the engine's
    /// own restoration pass.
    private func focusPlayButton() {
        playButtonFocused = false
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(20))
            playButtonFocused = true
            try? await Task.sleep(for: .milliseconds(120))
            playButtonFocused = true
            try? await Task.sleep(for: .milliseconds(200))
            playButtonFocused = true
        }
    }

    private func updateBackdrop() {
        backdropItem = items.first { $0.id == scrolledID } ?? items.first
    }

    private func navigate(using button: HeroCarouselNavigationButton) {
        guard items.count > 1 else { return }

        let destinationIndex: Int
        switch button {
        case .previous:
            guard currentIndex > 0 else { return }
            destinationIndex = currentIndex - 1
        case .next:
            guard currentIndex < items.count - 1 else { return }
            destinationIndex = currentIndex + 1
        }

        showItem(at: destinationIndex)
        retainNavigationFocus(on: navigationButtonToRetain(preferred: button, afterMovingTo: destinationIndex))
    }

    /// An invisible focus target past one end of the action row. Moving onto it pages the
    /// carousel: right from Next shows the next slide, left from Play the previous one.
    ///
    /// It only takes focus while its neighbouring button has it, so the move that lands on Next or
    /// Play never pages, and focus coming up from the shelves can't land on it.
    private func pageEdge(_ edge: HeroCarouselNavigationButton, reachable: Bool) -> some View {
        Color.clear
            .frame(width: 1, height: 60)
            .focusable(reachable || focusedPageEdge == edge)
            .focused($focusedPageEdge, equals: edge)
    }

    private func navigationButtonToRetain(
        preferred button: HeroCarouselNavigationButton,
        afterMovingTo index: Int
    ) -> HeroCarouselNavigationButton {
        switch button {
        case .previous where index > 0:
            .previous
        case .next where index < items.count - 1:
            .next
        case .previous:
            .next
        case .next:
            .previous
        }
    }

    private func retainNavigationFocus(on button: HeroCarouselNavigationButton) {
        navigationButtonToRetain = button
        Task { @MainActor in
            await Task.yield()
            guard navigationButtonToRetain == button else { return }
            focusedNavigationButton = button
            navigationButtonToRetain = nil
        }
    }
    #endif
}

#if os(iOS)
/// The carousel's scroll position. Only `HeroPageFade` reads the per-frame offset; everything else
/// reads the page values, which change a few times per swipe, so the heroes aren't rebuilt per frame.
@Observable
final class HeroPagePosition {
    @ObservationIgnored private var offset: CGFloat = 0
    @ObservationIgnored private var width: CGFloat = 0
    /// Continuous page position, e.g. `1.5` is halfway between pages 1 and 2.
    private(set) var fraction: CGFloat = 0
    /// The page at or before `fraction`.
    private(set) var leadingPage = 0
    /// Whether the scroll rests between two pages, so both are on screen.
    private(set) var isBetweenPages = false
    private(set) var roundedPage = 0

    func update(offset: CGFloat? = nil, width: CGFloat? = nil) {
        if let offset { self.offset = offset }
        if let width { self.width = width }
        let newFraction = self.width > 0 ? self.offset / self.width : 0
        if fraction != newFraction { fraction = newFraction }
        let leading = newFraction.rounded(.down)
        let newLeadingPage = Int(leading)
        if leadingPage != newLeadingPage { leadingPage = newLeadingPage }
        let between = newFraction != leading
        if isBetweenPages != between { isBetweenPages = between }
        let rounded = Int(newFraction.rounded())
        if roundedPage != rounded { roundedPage = rounded }
    }

    func nearestIndex(count: Int) -> Int {
        guard count > 0 else { return 0 }
        return min(max(roundedPage, 0), count - 1)
    }

    /// Pages less than one page away from `fraction`.
    func visiblePages(count: Int) -> [Int] {
        let pages = isBetweenPages ? [leadingPage, leadingPage + 1] : [leadingPage]
        return pages.filter { (0..<count).contains($0) }
    }
}

/// Foreground content stays in place and cross-fades with the scroll position.
private struct HeroDetailsLayer<Page: View>: View {
    let position: HeroPagePosition
    let itemIDs: [String?]
    @ViewBuilder let page: (Int) -> Page

    var body: some View {
        let nearest = position.nearestIndex(count: itemIDs.count)
        ZStack {
            ForEach(position.visiblePages(count: itemIDs.count), id: \.self) { index in
                page(index)
                    .id(itemIDs[index])
                    .modifier(HeroPageFade(position: position, index: index))
                    .allowsHitTesting(index == nearest)
            }
        }
    }
}

/// The only view that reads the per-frame scroll position.
private struct HeroPageFade: ViewModifier {
    let position: HeroPagePosition
    let index: Int

    func body(content: Content) -> some View {
        content.opacity(Double(1 - abs(CGFloat(index) - position.fraction) * 2))
    }
}
#endif
