import CoreLocation
import Foundation
import MapKit
import Network
import PhotoPlanetariumCore

/// Turns where photos were taken into names you'd say out loud. Photos only gives coordinates, so this asks Apple Maps,
/// once per area rather than once per photo, and keeps the answers for a while. Apple's terms don't let them be kept for good.
actor PlaceNamer {
    private struct Cell: Hashable { let latitude: Int; let longitude: Int
        /// 11 km a side at most: enough for the right town, and no more detail than that leaves the device.
        init(_ c: PhotoItem.Coordinate) { latitude = Int((c.latitude * 10).rounded()); longitude = Int((c.longitude * 10).rounded()) }
        var key: String { "\(latitude),\(longitude)" }
        var location: CLLocation { CLLocation(latitude: Double(latitude) / 10, longitude: Double(longitude) / 10) }
    }

    private struct Answer: Codable { var name: String; var asked: Date }
    private static let day: TimeInterval = 86_400
    /// Asked again while the old answer still stands, so someone who looks in every week or so never sees a name go missing.
    private static let stale = 20 * day
    /// Gone.
    private static let expired = 30 * day

    private var known: [String: Answer]
    private let file: URL

    init(file: URL = .applicationSupportDirectory.appending(path: "places.json")) {
        self.file = file
        let saved = (try? JSONDecoder().decode([String: Answer].self, from: Data(contentsOf: file))) ?? [:]
        known = saved.filter { $0.value.asked.timeIntervalSinceNow > -Self.expired }
    }

    /// The same photos, with every name we already have. Doing this before anything's laid out or indexed means a search for a
    /// place, and an island for each, are right from the start.
    func withKnownNames(_ photos: [PhotoItem]) -> [PhotoItem] {
        photos.map { photo in
            guard let spot = photo.coordinate, let name = known[Cell(spot).key]?.name, !name.isEmpty else { return photo }
            var photo = photo
            photo.place = name
            return photo
        }
    }

    /// Calls back with the names we didn't have, by photo index, as they're found. Busiest places first. With `again`, checks the
    /// ones that are getting old instead, and only calls back if a name has changed.
    func name(_ photos: [PhotoItem], again: Bool = false, found: @MainActor ([Int: String]) -> Void) async {
        var cells: [Cell: [Int]] = [:]
        for (i, photo) in photos.enumerated() { if let c = photo.coordinate { cells[Cell(c), default: []].append(i) } }

        // The first few names show up within seconds. After that they come in bigger handfuls, so the islands aren't forever
        // rearranging themselves. Each handful is saved, so leaving early doesn't mean starting over.
        let wanted = cells.filter { cell, _ in known[cell.key].map { again && $0.asked.timeIntervalSinceNow < -Self.stale } ?? !again }
        var line = wanted.sorted { $0.value.count > $1.value.count }.map { (cell: $0.key, members: $0.value, tries: 0) }
        var batch: [Int: String] = [:], asked = 0, handful = 3, wait = 20.0
        while !line.isEmpty, !Task.isCancelled {
            var next = line.removeFirst()
            do {
                let item = try await MKReverseGeocodingRequest(location: next.cell.location)?.mapItems.first
                // Maps isn't consistent here: a street in Lisbon can come back as Lisboa while the river beside it says Lisbon,
                // whatever preferredLocale says. Those end up as two islands.
                let name = item?.addressRepresentations?.cityName ?? item?.addressRepresentations?.regionName ?? item?.name ?? ""
                // An empty answer is still an answer: open sea stays open sea.
                if !name.isEmpty, name != known[next.cell.key]?.name { for i in next.members { batch[i] = name } }
                known[next.cell.key] = Answer(name: name, asked: .now)
                wait = 20
            } catch let error as MKError where error.code == .placemarkNotFound {
                known[next.cell.key] = Answer(name: "", asked: .now)
            } catch {
                await handOver(batch, to: found)
                batch = [:]
                asked = 0
                if await wasOnline() {
                    // Maps wants us to slow down, or doesn't like this one.
                    next.tries += 1
                    try? await Task.sleep(for: .seconds(wait))
                    wait = min(wait * 2, 300)
                }
                // To the back of the line, so it can't hold up the rest.
                if next.tries < 6 { line.append(next) }
                continue
            }
            asked += 1
            if asked >= handful {
                await handOver(batch, to: found)
                batch = [:]
                asked = 0
                handful = min(handful * 2, 24)
            }
            try? await Task.sleep(for: .seconds(1.3))
        }
        await handOver(batch, to: found)
    }

    /// If there's no connection, waits for one, however long that takes. A long flight shouldn't cost anyone their place names.
    private func wasOnline() async -> Bool {
        var wasOnline = true
        for await path in NWPathMonitor() {
            if path.status == .satisfied { break }
            wasOnline = false
        }
        return wasOnline
    }

    private func handOver(_ names: [Int: String], to found: @MainActor ([Int: String]) -> Void) async {
        save()
        if !names.isEmpty, !Task.isCancelled { await found(names) }
    }

    private func save() {
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(known).write(to: file, options: [.atomic, .completeFileProtection])
    }
}
