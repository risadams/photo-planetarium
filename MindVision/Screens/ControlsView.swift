import MindVisionCore
import SwiftUI

/// Everything your hands can do, as buttons, within easy reach. Every gesture that changes the space has a twin here.
struct ControlsView: View {
    @Environment(SpaceModel.self) private var model
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow
    @Environment(\.dismissImmersiveSpace) private var dismissImmersiveSpace
    @State private var query = ""
    @State private var showsHelp = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                HStack(spacing: 20) {
                    Picker("Arrangement", selection: shape) {
                        Text("Sphere").tag(Shape.sphere)
                        Text("Time spiral").tag(Shape.spiral)
                        Text("Islands").tag(Shape.islands)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 400)
                    Spacer(minLength: 0)
                    Button("Look left", systemImage: "arrow.turn.up.left") { model.look(-Self.look) }
                    Button("Look right", systemImage: "arrow.turn.up.right") { model.look(Self.look) }
                    Toggle("Drift", systemImage: "wind", isOn: Bindable(model).isDrifting).toggleStyle(.button)
                        .help("Drift: let the space turn slowly by itself")
                }
                .labelStyle(.iconOnly)
                .buttonBorderShape(.circle)

                HStack(spacing: 28) {
                    yearSlider
                    roomSlider
                }
                status
            }
            .padding(.horizontal, 32)
            .padding(.bottom, 24)
            .navigationTitle("MindVision")
            .searchable(text: $query, prompt: Text(model.searchExample))
            .searchDictationBehavior(.inline(activation: .onLook))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Hands and eyes", systemImage: "hand.pinch") { showsHelp = true } }
                ToolbarItem(placement: .topBarTrailing) { Button("Leave") { Task { await dismissImmersiveSpace() } } }
            }
        }
        .frame(width: 960, height: 340)
        .inkGlass()
        .sheet(isPresented: $showsHelp) { HandsAndEyesView() }
        .onAppear { query = model.query }
        .task(id: query) {
            // Wait for a pause in the typing, so the space doesn't rearrange itself on every letter.
            try? await Task.sleep(for: .milliseconds(350))
            if !Task.isCancelled { model.search(query) }
        }
        .onChange(of: model.query) { if model.query != query { query = model.query } }
        .onChange(of: model.isInside) {
            // Leaving, whether by our button, the Digital Crown or the system, always lands on the first screen.
            guard !model.isInside else { return }
            openWindow(id: SceneID.welcome)
            dismissWindow(id: SceneID.controls)
        }
        .onDisappear { if model.isInside { Task { await dismissImmersiveSpace() }; openWindow(id: SceneID.welcome) } }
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
                .accessibilityValue(year)
                .accessibilityAdjustableAction { model.stepYear($0 == .increment ? 1 : -1) }
            Text(year).font(Brand.number(18)).foregroundStyle(Brand.ink).frame(width: 56, alignment: .trailing)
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

    @ViewBuilder private var status: some View {
        HStack(spacing: 16) {
            if let finding = model.findingText {
                Text(finding).font(Brand.label(18)).foregroundStyle(Brand.ink)
                Spacer(minLength: 0)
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
                Spacer(minLength: 0)
            } else {
                Text(model.note).font(Brand.note(28)).foregroundStyle(Brand.rosePale)
                Spacer(minLength: 0)
            }
            if model.movedCount > 0 || model.canUndo {
                Text(model.movedCount == 0 ? "Everything's back in place" : model.movedCount == 1 ? "1 moved" : "\(model.movedCount.formatted()) moved").font(Brand.text(17)).foregroundStyle(Brand.inkSoft)
                Button("Undo") { model.undoMove() }.disabled(!model.canUndo)
                if model.movedCount > 0 { Button("Put all back") { model.putAllBack() } }
            }
            if model.hasChanges { Button("Your library changed. Refresh") { Task { await model.readLibrary() } } }
        }
        .font(Brand.label(17))
        .frame(height: 60)
    }
}
