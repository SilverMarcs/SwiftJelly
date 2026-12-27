import AVFoundation
import AVKit
import CoreMedia
import Foundation
import JellyfinAPI

enum MediaNavigationMarkerBuilder {
    /// Jellyfin tags only chapters with an extracted image; untagged requests 404.
    static func hasChapterArtwork(_ chapters: [ChapterInfo]?) -> Bool {
        chapters?.contains { hasImageTag($0.imageTag) } ?? false
    }

    private static func hasImageTag(_ tag: String?) -> Bool {
        guard let tag else { return false }
        return !tag.isEmpty
    }

    static func makeNavigationMarkerGroups(
        for item: BaseItemDto,
        chapters: [ChapterInfo]?,
        durationSeconds: Double?,
        includeArtwork: Bool = true
    ) async -> [AVNavigationMarkersGroup] {
        guard let chapters, !chapters.isEmpty else {
            return []
        }

        let normalized = chapters.enumerated()
            .compactMap { index, chapter -> (index: Int, title: String, startSeconds: Double, imageTag: String?)? in
                guard let ticks = chapter.startPositionTicks else { return nil }
                let startSeconds = Double(ticks) / 10_000_000
                guard startSeconds.isFinite, startSeconds >= 0 else { return nil }
                let title = chapter.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                return (index: index, title: title, startSeconds: startSeconds, imageTag: chapter.imageTag)
            }
            .sorted { $0.startSeconds < $1.startSeconds }

        guard !normalized.isEmpty else {
            return []
        }

        let resolvedDurationSeconds: Double? = {
            guard let durationSeconds,
                  durationSeconds.isFinite,
                  durationSeconds > 0 else {
                return nil
            }
            return durationSeconds
        }()

        var timedGroups: [AVTimedMetadataGroup] = []
        timedGroups.reserveCapacity(normalized.count)

        let artworkDataByIndex = includeArtwork ? await loadChapterArtworkData(for: item, chapters: normalized) : [:]

        for (offset, chapter) in normalized.enumerated() {
            let title = chapter.title.isEmpty ? "Chapter \(offset + 1)" : chapter.title
            let start = chapter.startSeconds
            let end: Double = {
                if offset + 1 < normalized.count {
                    return normalized[offset + 1].startSeconds
                }
                if let duration = resolvedDurationSeconds {
                    return duration
                }
                return start + 1
            }()
            let safeEnd = end > start ? end : start + 1

            var metadata = [makeMetadataItem(.commonIdentifierTitle, value: title)]
            if let artworkData = artworkDataByIndex[chapter.index] {
                metadata.append(makeArtworkMetadataItem(artworkData))
            }
            let timeRange = CMTimeRangeFromTimeToTime(
                start: CMTime(seconds: start, preferredTimescale: 600),
                end: CMTime(seconds: safeEnd, preferredTimescale: 600)
            )

            timedGroups.append(AVTimedMetadataGroup(items: metadata, timeRange: timeRange))
        }

        return [AVNavigationMarkersGroup(title: nil, timedNavigationMarkers: timedGroups)]
    }

    private static func makeMetadataItem(_ identifier: AVMetadataIdentifier, value: String) -> AVMetadataItem {
        let item = AVMutableMetadataItem()
        item.identifier = identifier
        item.value = value as NSString
        item.extendedLanguageTag = "und"
        return item.copy() as? AVMetadataItem ?? item
    }

    private static func makeArtworkMetadataItem(_ data: Data) -> AVMetadataItem {
        let item = AVMutableMetadataItem()
        item.identifier = .commonIdentifierArtwork
        item.value = data as NSData
        item.dataType = kCMMetadataBaseDataType_JPEG as String
        return item.copy() as? AVMetadataItem ?? item
    }

    private static func loadChapterArtworkData(
        for item: BaseItemDto,
        chapters: [(index: Int, title: String, startSeconds: Double, imageTag: String?)]
    ) async -> [Int: Data] {
        await withTaskGroup(of: (Int, Data?).self, returning: [Int: Data].self) { group in
            for chapter in chapters where hasImageTag(chapter.imageTag) {
                group.addTask {
                    let data = await fetchChapterArtworkData(
                        for: item,
                        chapterIndex: chapter.index,
                        imageTag: chapter.imageTag
                    )
                    return (chapter.index, data)
                }
            }

            var results: [Int: Data] = [:]
            for await (index, data) in group {
                if let data {
                    results[index] = data
                }
            }
            return results
        }
    }

    private static func fetchChapterArtworkData(
        for item: BaseItemDto,
        chapterIndex: Int,
        imageTag: String?
    ) async -> Data? {
        guard let url = ImageURLProvider.chapterImageURL(
            for: item,
            chapterIndex: chapterIndex,
            imageTag: imageTag
        ) else {
            return nil
        }

        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode != 200 {
                return nil
            }
            return data
        } catch {
            return nil
        }
    }
}
