import Foundation

/// One photo, as much as Photo Planetarium needs to know about it. No pixels.
public struct PhotoItem: Identifiable, Hashable, Sendable {
    public enum Kind: String, Codable, CaseIterable, Sendable {
        case photo, live, portrait, selfie, panorama, spatial, screenshot

        /// The name an island of these gets.
        public var plural: String {
            switch self {
            case .photo: "Photos"
            case .live: "Live Photos"
            case .portrait: "Portraits"
            case .selfie: "Selfies"
            case .panorama: "Panoramas"
            case .spatial: "Spatial photos"
            case .screenshot: "Screenshots"
            }
        }

        public var name: String {
            switch self {
            case .photo: "Photo"
            case .live: "Live Photo"
            case .portrait: "Portrait"
            case .selfie: "Selfie"
            case .panorama: "Panorama"
            case .spatial: "Spatial photo"
            case .screenshot: "Screenshot"
            }
        }
    }

    public struct Coordinate: Hashable, Codable, Sendable {
        public var latitude: Double
        public var longitude: Double
        public init(latitude: Double, longitude: Double) {
            self.latitude = latitude
            self.longitude = longitude
        }
    }

    public let id: String
    public let date: Date
    /// When it was last edited, so an old copy of it isn't mistaken for the picture it is now.
    public let modified: Date?
    /// Width over height.
    public let aspect: Float
    public let kind: Kind
    public let isFavorite: Bool
    public let coordinate: Coordinate?
    public var place: String?
    public var albums: [String]

    public init(
        id: String, date: Date, modified: Date? = nil, aspect: Float, kind: Kind = .photo, isFavorite: Bool = false,
        coordinate: Coordinate? = nil, place: String? = nil, albums: [String] = []
    ) {
        self.id = id
        self.date = date
        self.modified = modified
        self.aspect = aspect.isFinite && aspect > 0 ? min(max(aspect, 0.2), 5) : 1
        self.kind = kind
        self.isFavorite = isFavorite
        self.coordinate = coordinate
        self.place = place
        self.albums = albums
    }
}
