import CoreLocation
import Foundation
import MapKit
import MindVisionCore

/// Turns where photos were taken into names you'd say out loud. Photos only gives coordinates, so this asks Apple Maps,
/// once per neighborhood rather than once per photo, and keeps the answers.
actor PlaceNamer {
    private struct Cell: Hashable { let latitude: Int; let longitude: Int
        /// About 11 km a side: enough for the right town, and no more detail than that leaves the device.
        init(_ c: PhotoItem.Coordinate) { latitude = Int((c.latitude * 10).rounded()); longitude = Int((c.longitude * 10).rounded()) }
        var key: String { "\(latitude),\(longitude)" }
        var location: CLLocation { CLLocation(latitude: Double(latitude) / 10, longitude: Double(longitude) / 10) }
    }

    private var known: [String: String]
    private let file: URL

    init(file: URL = .applicationSupportDirectory.appending(path: "places.json")) {
        self.file = file
        known = (try? JSONDecoder().decode([String: String].self, from: Data(contentsOf: file))) ?? [:]
    }

    /// Calls back with names by photo index: everything already known at once, then the rest as they're found, busiest places first.
    func name(_ photos: [PhotoItem], found: @MainActor ([Int: String]) -> Void) async {
        var cells: [Cell: [Int]] = [:]
        for (i, photo) in photos.enumerated() { if let c = photo.coordinate { cells[Cell(c), default: []].append(i) } }
        var ready: [Int: String] = [:]
        for (cell, members) in cells { if let name = known[cell.key], !name.isEmpty { for i in members { ready[i] = name } } }
        if !ready.isEmpty { await found(ready) }

        // The first few names show up within seconds. After that they come in bigger handfuls, so the islands aren't forever
        // rearranging themselves. Each handful is saved, so leaving early doesn't mean starting over.
        var batch: [Int: String] = [:], misses = 0, asked = 0, handful = 3
        for (cell, members) in cells.sorted(by: { $0.value.count > $1.value.count }) where known[cell.key] == nil {
            if Task.isCancelled { return }
            do {
                let request = MKReverseGeocodingRequest(location: cell.location)
                // Maps isn't consistent here: a street in Lisbon can come back as Lisboa while the river beside it says Lisbon,
                // whatever preferredLocale says. Those end up as two islands.
                let item = try await request?.mapItems.first
                let name = item?.addressRepresentations?.cityName ?? item?.addressRepresentations?.regionName ?? item?.name ?? ""
                // An empty answer is still an answer: open sea stays open sea.
                known[cell.key] = name
                misses = 0
                if !name.isEmpty { for i in members { batch[i] = name } }
            } catch {
                // Maps limits how often you can ask. Back off, and give up for now if it keeps saying no.
                misses += 1
                if misses >= 4 { break }
                try? await Task.sleep(for: .seconds(20 * misses))
            }
            asked += 1
            if asked >= handful {
                save()
                if !batch.isEmpty { await found(batch) }
                batch = [:]
                asked = 0
                handful = min(handful * 2, 24)
            }
            try? await Task.sleep(for: .seconds(1.3))
        }
        save()
        if !batch.isEmpty, !Task.isCancelled { await found(batch) }
    }

    private func save() {
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(known).write(to: file, options: [.atomic, .completeFileProtection])
    }
}
