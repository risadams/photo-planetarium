import Foundation

/// Finds photos by the words around them: places, albums, dates, kinds.
public struct Finder: Sendable {
    private let words: [String]
    private static let filler: Set<String> = ["with", "in", "and", "the", "at", "from", "of", "on", "my", "photo", "photos", "picture", "pictures"]

    public init(library: PhotoLibrary) {
        let calendar = library.calendar, months = calendar.monthSymbols
        words = library.photos.map { photo in
            let parts = calendar.dateComponents([.year, .month], from: photo.date)
            var text = [photo.place ?? "", photo.kind.name, photo.kind.plural, String(parts.year ?? 0), months[(parts.month ?? 1) - 1]] + photo.albums
            if photo.isFavorite { text.append("favorites favourites") }
            // Split the same way as the query, so "Winston-Salem" finds Winston-Salem.
            return " " + Self.split(text.joined(separator: " ")).joined(separator: " ")
        }
    }

    private static func split(_ text: String) -> [String] {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }

    /// `nil` when there's nothing to look for. Every word has to start some word on the photo.
    public func matches(_ query: String) -> [Int]? {
        let tokens = Self.split(query).filter { !Self.filler.contains($0) }
        guard !tokens.isEmpty else { return nil }
        let needles = tokens.map { " " + $0 }
        return words.indices.filter { i in needles.allSatisfy { words[i].contains($0) } }
    }

    /// How many results hang in front of you at once. Any more would be too small to make out, and too many to sharpen.
    public static let perPage = 200

    /// Which of the matches to show when you're at `focus`. Pages are fixed, counted back from the newest, so the wall only
    /// changes when you slide into the next one.
    public static func page(of matches: [Int], around focus: Int) -> Range<Int> {
        guard !matches.isEmpty else { return 0..<0 }
        var low = 0, high = matches.count
        while low < high { let mid = (low + high) / 2; if matches[mid] <= focus { low = mid + 1 } else { high = mid } }
        let end = matches.count - (matches.count - 1 - max(low - 1, 0)) / perPage * perPage
        return max(end - perPage, 0)..<end
    }
}
