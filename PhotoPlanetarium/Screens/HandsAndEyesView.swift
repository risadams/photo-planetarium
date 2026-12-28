import SwiftUI

/// The whole manual.
struct HandsAndEyesView: View {
    @Environment(SpaceModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    /// Three columns, or fewer when the words are bigger.
    @ScaledMetric(relativeTo: .body) private var column = 240.0

    private var ways: [(symbol: String, title: String, how: String)] { [
        ("hand.tap", "Open a photo", "Look at it, then tap finger and thumb together. Do the same on empty space to close it. If it's just a speck, the first tap brings it closer."),
        ("hand.draw", "Move a photo", "Pinch and carry it. Pull your hand in, or push it out, to change how far away it sits. Or open it and press Hang closer. It only moves here, never in Photos."),
        ("arrow.trianglehead.2.clockwise.rotate.90", "Turn the space", "Pinch empty space and drag sideways, or use the Look buttons. Hard to find a gap? With Lock photos on, dragging a photo turns the space instead of moving it."),
        ("arrow.up.left.and.arrow.down.right", "Change years", "Pinch with both hands and spread them to pull older years in. Close them to come back."),
        ("circle.lefthalf.filled", "Bring your room back", "Slide Your room to fade it in or out. Double-click the Digital Crown to see it straight away."),
        ("mic", "Find a photo", "Look at the microphone in the search field and say it: \u{201C}\(model.searchExample).\u{201D} Matches gather in front, and the rest step back."),
    ] }

    var body: some View {
        ScrollView { page.frame(minHeight: 640) }
            .scrollBounceBehavior(.basedOnSize)
            .frame(width: 900, height: 640)
            .inkGlass()
    }

    private var page: some View {
        VStack(spacing: 24) {
            VStack(spacing: 6) {
                Text("no controllers").font(Brand.note(30)).foregroundStyle(Brand.rosePale).rotationEffect(.degrees(-2))
                Text("Your eyes point. Your hands do the rest.").font(Brand.title(34)).foregroundStyle(Brand.ink).accessibilityAddTraits(.isHeader)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: min(column, 780)), spacing: 20, alignment: .top)], spacing: 24) {
                ForEach(ways, id: \.title) { way in
                    VStack(alignment: .leading, spacing: 8) {
                        Image(systemName: way.symbol).font(.title).foregroundStyle(Brand.rosePale).frame(height: 36).accessibilityHidden(true)
                        Text(way.title).font(Brand.label(21)).foregroundStyle(Brand.ink)
                        Text(way.how).font(Brand.text(16)).foregroundStyle(Brand.inkSoft).fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                }
            }
            Button("Got it") { dismiss() }.primaryButton()
        }
        .padding(40)
    }
}
