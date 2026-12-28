import Foundation

/// Every photo, oldest first, with the lookups the arrangements need.
public struct PhotoLibrary: Sendable {
    public struct Year: Hashable, Sendable {
        public let year: Int
        public let range: Range<Int>
    }

    public private(set) var photos: [PhotoItem]
    public let years: [Year]
    /// Position in time measured in years: the year's place in `years`, plus how far through that year's photos this one is.
    public let yearPosition: [Float]
    public let calendar: Calendar
    private let indexByID: [String: Int]

    public static let empty = PhotoLibrary(photos: [])

    public init(photos unsorted: [PhotoItem], calendar: Calendar = .current) {
        let photos = unsorted.sorted { $0.date == $1.date ? $0.id < $1.id : $0.date < $1.date }
        self.photos = photos
        self.calendar = calendar
        var years: [Year] = []
        var positions = [Float](repeating: 0, count: photos.count)
        var start = 0
        while start < photos.count {
            // Jump by year boundary rather than asking the calendar about every photo.
            let year = calendar.component(.year, from: photos[start].date)
            let next = calendar.dateInterval(of: .year, for: photos[start].date)?.end ?? .distantFuture
            var end = start + 1
            while end < photos.count, photos[end].date < next { end += 1 }
            for i in start..<end { positions[i] = Float(years.count) + Float(i - start) / Float(end - start) }
            years.append(Year(year: year, range: start..<end))
            start = end
        }
        self.years = years
        self.yearPosition = positions
        self.indexByID = Dictionary(photos.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    public var count: Int { photos.count }
    public var isEmpty: Bool { photos.isEmpty }
    public func index(of id: String) -> Int? { indexByID[id] }

    /// The other way round: the photo at a position in time, for a slider that gives every year the same room.
    public func index(atYearPosition position: Float) -> Int {
        guard !years.isEmpty else { return 0 }
        let ordinal = min(max(Int(position.rounded(.down)), 0), years.count - 1), range = years[ordinal].range
        let share = min(max(position - Float(ordinal), 0), 1)
        return min(range.lowerBound + Int(share * Float(range.count)), range.upperBound - 1)
    }

    /// Place names arrive long after the photos do. Order never changes, so indices stay good.
    public mutating func setPlaces(_ names: [Int: String]) {
        for (index, name) in names where photos.indices.contains(index) { photos[index].place = name }
    }

    /// The photos taken within `days` either side of this one, not counting it.
    public func neighbors(of index: Int, days: Double = 3.5, limit: Int = 24) -> [Int] {
        guard photos.indices.contains(index) else { return [] }
        let when = photos[index].date, span = days * 86_400
        var low = index, high = index
        var found: [Int] = []
        while found.count < limit {
            let before = low > 0 ? when.timeIntervalSince(photos[low - 1].date) : .infinity
            let after = high < count - 1 ? photos[high + 1].date.timeIntervalSince(when) : .infinity
            guard min(before, after) <= span else { break }
            if before <= after { low -= 1; found.append(low) } else { high += 1; found.append(high) }
        }
        return found.sorted()
    }
}
