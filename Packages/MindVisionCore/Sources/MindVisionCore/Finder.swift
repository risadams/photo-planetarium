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
            return " " + Self.fold(text.joined(separator: " "))
        }
    }

    private static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }

    /// `nil` when there's nothing to look for. Every word has to start some word on the photo.
    public func matches(_ query: String) -> [Int]? {
        let tokens = Self.fold(query).split { !$0.isLetter && !$0.isNumber }.map(String.init).filter { !Self.filler.contains($0) }
        guard !tokens.isEmpty else { return nil }
        let needles = tokens.map { " " + $0 }
        return words.indices.filter { i in needles.allSatisfy { words[i].contains($0) } }
    }
}
