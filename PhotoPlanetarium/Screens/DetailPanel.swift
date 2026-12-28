import PhotoPlanetariumCore
import SwiftUI

/// Hangs beside the open photo.
struct DetailPanel: View {
    @Environment(SpaceModel.self) private var model
    @ScaledMetric(relativeTo: .body) private var factWidth = 56.0
    @AccessibilityFocusState private var isHeard: Bool

    var body: some View {
        if let index = model.open, model.library.photos.indices.contains(index) {
            let photo = model.library.photos[index]
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(photo.date, format: .dateTime.day().month(.wide).year()).font(Brand.title(28)).foregroundStyle(Brand.ink)
                    Text([photo.date.formatted(.dateTime.weekday(.wide)), photo.date.formatted(date: .omitted, time: .shortened)].joined(separator: ", "))
                        .font(Brand.text(17)).foregroundStyle(Brand.inkSoft)
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($isHeard)

                VStack(alignment: .leading, spacing: 10) {
                    fact("Place", photo.place ?? (photo.coordinate == nil ? "No location" : model.isNaming ? "Still looking it up" : "No name yet"))
                    if !photo.albums.isEmpty { fact("Album", photo.albums.joined(separator: ", ")) }
                    fact("Kind", photo.kind.name)
                    if photo.isFavorite { Text("one of your favorites in Photos").font(Brand.note(24)).foregroundStyle(Brand.rosePale) }
                    if model.isOpenStuck { Text("The sharp copy isn't down from iCloud yet. I'll keep trying.").font(Brand.text(16)).foregroundStyle(Brand.inkSoft) }
                }

                VStack(spacing: 12) {
                    let hasWeek = !model.week.isEmpty || !model.library.neighbors(of: index, limit: 1).isEmpty
                    Button { model.toggleWeek() } label: { Text(model.week.isEmpty ? "Gather this week" : "Let the week go").frame(maxWidth: .infinity) }
                        .primaryButton()
                        .disabled(!hasWeek)
                    if !model.week.isEmpty, model.weekTotal > model.week.count {
                        Text("Showing \(model.week.count) of \(model.weekTotal.formatted()) from that week").font(Brand.text(16)).foregroundStyle(Brand.inkSoft)
                    }
                    HStack(spacing: 12) {
                        Button { model.nudge(index, closer: true) } label: { Text("Hang closer").frame(maxWidth: .infinity) }
                        Button { model.nudge(index, closer: false) } label: { Text("Hang farther").frame(maxWidth: .infinity) }
                    }
                    .quietButton()
                    if model.isMoved(index) {
                        Button { model.putBack(index) } label: { Text("Put it back").frame(maxWidth: .infinity) }.quietButton()
                    }
                    HStack(spacing: 12) {
                        Button("Earlier", systemImage: "chevron.left") { model.openNext(-1) }
                            .disabled(model.neighbor(of: index, by: -1) == nil)
                        Button("Later", systemImage: "chevron.right") { model.openNext(1) }
                            .disabled(model.neighbor(of: index, by: 1) == nil)
                        Spacer(minLength: 0)
                        Button("Close", systemImage: "xmark") { model.closePhoto() }
                    }
                    .labelStyle(.iconOnly)
                    .buttonBorderShape(.circle)
                    .quietButton()
                }
            }
            .padding(28)
            .frame(width: 400, alignment: .leading)
            .inkGlass()
            .glassBackgroundEffect()
            .task(id: index) {
                // So VoiceOver goes to what just opened, and reads its date.
                AccessibilityNotification.ScreenChanged().post()
                isHeard = true
            }
        }
    }

    private func fact(_ name: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Text(name).font(Brand.text(16)).foregroundStyle(Brand.inkSoft).frame(width: factWidth, alignment: .leading)
            Text(value).font(Brand.label(18)).foregroundStyle(Brand.ink).lineLimit(2)
        }
        .accessibilityElement(children: .combine)
    }
}
