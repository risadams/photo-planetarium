import PhotoPlanetariumCore
import SwiftUI

/// Everything your hands can do, as buttons, within easy reach. Every gesture that changes the space has a twin here.
struct ControlsView: View {
    @Environment(SpaceModel.self) private var model
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow
    @Environment(\.dismissImmersiveSpace) private var dismissImmersiveSpace
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .body) private var height = 340.0
    @ScaledMetric(relativeTo: .callout) private var yearWidth = 56.0
    @ScaledMetric(relativeTo: .body) private var pickerWidth = 400.0
    @State private var query = ""
    @State private var showsHelp = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    // On one line, until the words need the width.
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 20) { arrangements; Spacer(minLength: 0); turning }
                        VStack(alignment: .leading, spacing: 18) { arrangements; HStack(spacing: 20) { turning } }
                    }

                    // Side by side, until the words need the width.
                    (typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 18)) : AnyLayout(HStackLayout(spacing: 28))) {
                        yearSlider
                        roomSlider
                    }
                    status
                }
                .padding(.horizontal, 32)
                .padding(.bottom, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
            .navigationTitle("Photo Planetarium")
            .searchable(text: $query, prompt: Text(model.searchExample))
            .searchDictationBehavior(.inline(activation: .onLook))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Hands and eyes", systemImage: "hand.pinch") { showsHelp = true } }
                ToolbarItem(placement: .topBarTrailing) { Button("Leave") { Task { await dismissImmersiveSpace() } } }
            }
        }
        .frame(width: 960, height: min(height, 620))
        .inkGlass()
        .sheet(isPresented: $showsHelp) { HandsAndEyesView() }
        .onAppear { query = model.query }
        .task(id: query) {
            // Wait for a pause in the typing, so the space doesn't rearrange itself on every letter.
            try? await Task.sleep(for: .milliseconds(350))
            if !Task.isCancelled { model.search(query) }
        }
        .onChange(of: model.query) { if model.query != query { query = model.query } }
        // Closing the last window only sends it to the background, and so does turning your back on it for a minute. Either way
        // you're still in the space, so the space offers these back rather than throwing you out.
        .onChange(of: scenePhase, initial: true) { model.controlsAreAway = model.isInside && scenePhase == .background }
        .onDisappear { model.controlsAreAway = model.isInside }
        // Watching the query too, so a second search that comes out the same still says so.
        .onChange(of: [model.query, model.findingText]) { if let found = model.findingText { AccessibilityNotification.Announcement(found).post() } }
    }

    private var arrangements: some View {
        Picker("Arrangement", selection: shape) {
            Text("Sphere").tag(Shape.sphere)
            Text("Time spiral").tag(Shape.spiral)
            Text("Islands").tag(Shape.islands)
        }
        .pickerStyle(.segmented)
        .frame(width: min(pickerWidth, 620))
    }

    @ViewBuilder private var turning: some View {
        Toggle("Lock photos", systemImage: model.locksPhotos ? "lock" : "lock.open", isOn: Bindable(model).locksPhotos).toggleStyle(.button)
            .labelStyle(.titleAndIcon)
            .fixedSize()
            .help("Lock photos: pinch and drag anywhere to turn the space, without moving anything")
            .accessibilityHint("When it's on, dragging a photo turns the space instead of moving the photo.")
        Group {
            Button("Look left", systemImage: "arrow.turn.up.left") { model.look(-Self.look) }.help("Look left")
            Button("Look right", systemImage: "arrow.turn.up.right") { model.look(Self.look) }.help("Look right")
        }
        // An open photo stays put, so there's nothing to turn.
        .disabled(model.open != nil)
        .labelStyle(.iconOnly)
        .buttonBorderShape(.circle)
        Toggle("Drift", systemImage: "wind", isOn: Bindable(model).isDrifting).toggleStyle(.button)
            .labelStyle(.iconOnly)
            .buttonBorderShape(.circle)
            .help("Drift: let the space turn slowly by itself")
    }

    private static let look: Float = 0.55

    private enum Shape { case sphere, spiral, islands }
    private var shape: Binding<Shape> {
        Binding {
            switch model.arrangement { case .sphere: .sphere; case .spiral: .spiral; case .islands: .islands }
        } set: {
            switch $0 { case .sphere: model.arrange(.sphere); case .spiral: model.arrange(.spiral); case .islands: model.arrange(.islands(model.grouping)) }
        }
    }

    private var year: String { model.library.isEmpty ? "" : String(model.library.years[min(Int(model.yearPosition), model.library.years.count - 1)].year) }

    private var yearSlider: some View {
        HStack(spacing: 14) {
            Text("Year").font(Brand.text(17)).foregroundStyle(Brand.inkSoft)
            Slider(value: Bindable(model).yearPosition, in: 0...max(Double(model.library.years.count) - 0.001, 0.001)) { Text("Year") }
                .accessibilityValue(model.pageText.map { "Results \($0)" } ?? year)
                .accessibilityAdjustableAction { model.stepYear($0 == .increment ? 1 : -1) }
            Text(year).font(Brand.number(18)).foregroundStyle(Brand.ink).frame(width: yearWidth, alignment: .trailing)
        }
        .disabled(model.library.count < 2)
    }

    private var roomSlider: some View {
        HStack(spacing: 14) {
            Text("Your room").font(Brand.text(17)).foregroundStyle(Brand.inkSoft).fixedSize()
            Slider(value: Bindable(model).room, in: 0...1) { Text("Your room") }
                .accessibilityValue(Text(model.room, format: .percent.precision(.fractionLength(0))))
        }
        .frame(width: 320)
    }

    /// One line if it fits, two if it doesn't.
    private var status: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 16) { about; Spacer(minLength: 0); changes }
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 16) { about; Spacer(minLength: 0) }
                HStack(spacing: 16) { changes; Spacer(minLength: 0) }
            }
        }
        .font(Brand.label(17))
        .frame(minHeight: 60)
    }

    @ViewBuilder private var about: some View {
        if model.library.isEmpty {
            Text(model.note).font(Brand.note(28)).foregroundStyle(Brand.rosePale)
        } else if let finding = model.findingText {
            Text(finding).font(Brand.label(18)).foregroundStyle(Brand.ink)
            Button("Clear") { query = ""; model.search("") }
        } else if case .islands = model.arrangement {
            Text("One island for each").font(Brand.text(17)).foregroundStyle(Brand.inkSoft)
            Picker("One island for each", selection: Binding { model.grouping } set: { model.arrange(.islands($0)) }) {
                Text("Place").tag(Grouping.place)
                if model.hasAlbums { Text("Album").tag(Grouping.album) }
                Text("Kind").tag(Grouping.kind)
            }
            .pickerStyle(.segmented)
            .frame(width: 320)
            if model.isNaming, model.grouping == .place { Text("still naming places").font(Brand.note(24)).foregroundStyle(Brand.rosePale) }
        } else {
            Text(model.note).font(Brand.note(28)).foregroundStyle(Brand.rosePale)
        }
    }

    @ViewBuilder private var changes: some View {
        if model.movedCount > 0 || model.canUndo {
            Text(model.movedCount == 0 ? "Everything's back in place" : model.movedCount == 1 ? "1 moved" : "\(model.movedCount.formatted()) moved").font(Brand.text(17)).foregroundStyle(Brand.inkSoft)
            Button("Undo") { model.undoMove() }.disabled(!model.canUndo)
            if model.movedCount > 0 { Button("Put all back") { model.putAllBack() } }
        }
        if model.isReading {
            ProgressView()
            Text("Reading your library").font(Brand.text(17)).foregroundStyle(Brand.inkSoft)
        } else if model.hasChanges {
            Button("Your library changed. Refresh") { Task { await model.readLibrary() } }
        }
    }
}
