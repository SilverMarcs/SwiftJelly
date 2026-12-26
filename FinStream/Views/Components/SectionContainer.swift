//
//  SectionContainer.swift
//  SwiftJelly
//
//  Created by Zabir Raihan on 13/12/2025.
//

import SwiftUI

/// A section wrapper with a consistent header treatment across platforms.
/// If `isVisible` is `false`, nothing is rendered.
/// - tvOS: wraps the content in a `Section`.
/// - other platforms: uses a `VStack` with a bold `title3` header and horizontal scene padding.
struct SectionContainer<RowContent: View, HeaderContent: View>: View {
    @ViewBuilder let header: () -> HeaderContent

    let isVisible: Bool
    @ViewBuilder let content: () -> RowContent
    
    init(
        isVisible: Bool = true,
        @ViewBuilder content: @escaping () -> RowContent,
        @ViewBuilder header: @escaping () -> HeaderContent
    ) {
        self.header = header
        self.isVisible = isVisible
        self.content = content
    }
    
    var body: some View {
        if isVisible {
#if os(tvOS)
            Group {
                Section {
                    content()
                } header: {
                    header()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .focusSection()
#else
            VStack(alignment: .leading) {
                header()
                    .font(.title3.bold())
                    .scenePadding(.horizontal)

                content()
            }
#endif
        }
    }
}
