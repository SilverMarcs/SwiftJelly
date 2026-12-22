import JellyfinAPI

extension Array where Element == ItemFields {
    static var cardFields: Self { [.overview, .customRating, .genres] }
    static var detailFields: Self { cardFields + [.people, .remoteTrailers, .chapters] }
    static var playbackFields: Self { cardFields + [.people, .chapters, .mediaSources, .mediaStreams] }
}
