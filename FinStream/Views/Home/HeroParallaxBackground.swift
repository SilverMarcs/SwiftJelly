//
//  HeroParallaxBackground.swift
//  SwiftJelly
//
//  Created by Julian Baumann on 25.07.26.
//

#if os(tvOS)
import SwiftUI
import JellyfinAPI
import SwiftMediaViewer

/// The Home scroll offset. `HomeView` clamps it to `0...showcaseHeight`.
///
/// A reference type so only the views that read `offset` update on every scroll frame. Held as
/// `@State` in `HomeView`, it would re-run the whole Home body, and every shelf in it, per frame.
@MainActor
@Observable
final class HeroScrollOffset {
    var value: CGFloat = 0
}

struct HeroParallaxBackground: View {
    let item: BaseItemDto?
    /// Whether the last page change went forward; picks the side the new artwork enters from.
    let forward: Bool
    let scrollOffset: HeroScrollOffset
    let showcaseHeight: CGFloat

    private let parallaxFactor: CGFloat = 0.35
    /// Extra height so the upward parallax never reveals a gap.
    private let overscan: CGFloat = 320

    var body: some View {
        let progress = scrollOffset.value
        let fade = 1 - progress / showcaseHeight

        GeometryReader { proxy in
            ZStack(alignment: .top) {
                if let item, let url = ImageURLProvider.imageURL(for: item, type: .backdrop) {
                    // The image and gradient fade separately: one opacity over both would render
                    // the full-screen pair offscreen on every scroll frame.
                    CachedAsyncImage(url: url, targetSize: 1920)
                        .scaledToFill()
                        .frame(
                            width: proxy.size.width,
                            height: proxy.size.height + overscan,
                            alignment: .top
                        )
                        .clipped()
                        .opacity(fade)
                        .overlay {
                            LinearGradient(
                                gradient: Gradient(stops: [
                                    .init(color: .black, location: 0.0),
                                    .init(color: .black.opacity(0.5), location: 0.35),
                                    .init(color: .black.opacity(0.0), location: 0.75)
                                ]),
                                startPoint: .bottom,
                                endPoint: .top
                            )
                            .opacity(fade)
                        }
                        .offset(y: -progress * parallaxFactor)
                        .id(url)
                        .transition(.asymmetric(
                            insertion: .offset(x: forward ? 240 : -240).combined(with: .opacity),
                            removal: .opacity
                        ))
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
            .clipped()
        }
        .ignoresSafeArea()
        .animation(.smooth(duration: 0.6), value: item?.id)
    }
}
#endif
