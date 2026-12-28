import MindVisionCore
import SwiftUI

/// Hangs beside the open photo.
struct DetailPanel: View {
    @Environment(SpaceModel.self) private var model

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

                VStack(alignment: .leading, spacing: 10) {
                    fact("Place", photo.place ?? (photo.coordinate == nil ? "No location" : "Still looking it up"))
                    if !photo.albums.isEmpty { fact("Album", photo.albums.joined(separator: ", ")) }
                    fact("Kind", photo.kind.name)
                    if photo.isFavorite { Text("One of your favorites in Photos").font(Brand.note(24)).foregroundStyle(Brand.rosePale) }
                }

                VStack(spacing: 12) {
                    let hasWeek = !model.week.isEmpty || !model.library.neighbors(of: index, limit: 1).isEmpty
                    Button { model.toggleWeek() } label: { Text(model.week.isEmpty ? "Gather this week" : "Let the week go").frame(maxWidth: .infinity) }
                        .primaryButton()
                        .disabled(!hasWeek)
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
        }
    }

    private func fact(_ name: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Text(name).font(Brand.text(16)).foregroundStyle(Brand.inkSoft).frame(width: 56, alignment: .leading)
            Text(value).font(Brand.label(18)).foregroundStyle(Brand.ink).lineLimit(2)
        }
        .accessibilityElement(children: .combine)
    }
}
