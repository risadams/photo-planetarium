import PhotosUI
import SwiftUI

/// The first thing you see, and where you come back to when you leave the space.
struct WelcomeView: View {
    @Environment(SpaceModel.self) private var model
    @Environment(\.openImmersiveSpace) private var openImmersiveSpace
    @Environment(\.dismissImmersiveSpace) private var dismissImmersiveSpace
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @State private var isEntering = false
    @State private var problem: String?
    @State private var showsHelp = Rehearsal.flag("help")

    var body: some View {
        ScrollView { page.frame(minHeight: 648) }
            .scrollBounceBehavior(.basedOnSize)
            .padding(.vertical, 36)
            .frame(width: 860, height: 720)
            .inkGlass()
            .sheet(isPresented: $showsHelp) { HandsAndEyesView() }
            .task(id: scenePhase) {
                // Someone may be back from Settings with a different answer.
                if scenePhase == .active { await model.checkAccess() }
            }
            .task {
                // On its own, because this window goes away in the middle of it.
                Task { await Rehearsal.run(model, enter: enter, closeControls: { dismissWindow(id: SceneID.controls) }, leave: { await dismissImmersiveSpace() }) }
            }
    }

    private var page: some View {
        VStack(spacing: 22) {
            Spacer(minLength: 0)
            switch model.access {
            case _ where model.isReading: reading
            case .unknown: hello
            case .ready: ready
            case .limited: limited
            case .blocked: blocked
            case .empty: empty
            }
            if let problem { Text(problem).font(Brand.text(17)).foregroundStyle(Brand.rosePale) }
            Spacer(minLength: 0)
            Button("Hands and eyes", systemImage: "hand.pinch") { showsHelp = true }
                .font(Brand.text(17)).buttonStyle(.borderless)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 44)
        .frame(maxWidth: .infinity)
    }

    private func words(_ note: String, _ title: String, _ body: String) -> some View {
        VStack(spacing: 14) {
            // The space keeps the last letter's flourish from being cut off.
            Text(note + " ").font(Brand.note(32)).foregroundStyle(Brand.rosePale).rotationEffect(.degrees(-2))
            Text(title).font(Brand.title(46)).foregroundStyle(Brand.ink).accessibilityAddTraits(.isHeader)
            Text(body).font(Brand.text(20)).foregroundStyle(Brand.inkSoft).frame(maxWidth: 600).lineSpacing(3)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var hello: some View {
        Group {
            words("come on in", "Stand in the middle of your photos.",
                  "MindVision reads your iCloud photo library and hangs every picture in the air around you. What you took lately is close enough to touch. The oldest ones are out at the edge.")
            VStack(alignment: .leading, spacing: 8) {
                Label("Your library is never edited, moved or deleted.", systemImage: "lock")
                Label("Apple Maps names your places from a rough location, never the exact spot.", systemImage: "mappin.and.ellipse")
            }
            .font(Brand.text(17)).foregroundStyle(Brand.inkSoft)
            VStack(spacing: 12) {
                Button("Continue") { Task { await model.askForAccess() } }.primaryButton()
                Text("Vision Pro asks next. You can share everything, or choose some photos there.").font(Brand.text(16)).foregroundStyle(Brand.inkSoft)
            }
            Button("Look around with made-up photos") { Task { await model.useSample(); await enter() } }.font(Brand.text(17)).buttonStyle(.borderless)
        }
    }

    private var reading: some View {
        Group {
            words("one moment", "Finding your photos.", "Big libraries take a few seconds. Nothing is being copied or changed.")
            ProgressView()
        }
    }

    private var ready: some View {
        Group {
            words(model.isSample ? "none of this happened" : "there you all are", model.countText + ".",
                  "You don't have to wait for them to load. Small copies come first, newest first, and a photo loads in full when you open it.")
            enterButton("Go in")
            if model.isSample { Button("Use my own photos") { Task { await model.askForAccess() } }.quietButton() }
        }
    }

    private var limited: some View {
        Group {
            words("a small room", model.library.isEmpty ? "You haven't shared any photos yet." : "You've shared \(model.library.count.formatted()).",
                  "Those are the only ones MindVision can see. To share everything, set Photos to full access in Settings. Albums stay hidden until you do.")
            if !model.library.isEmpty { enterButton("Go in with these") }
            HStack(spacing: 16) {
                Button("Choose different photos") { choosePhotos() }.quietButton()
                Button("Open Settings") { openSettings() }.quietButton()
            }
        }
    }

    private var blocked: some View {
        Group {
            words("it's dark in here", "MindVision can't see your photos.",
                  "Photo access is off, so there's nothing to hang. Open Settings, set Photos to full access, then come back here.")
            Button("Open Settings") { openSettings() }.primaryButton()
            Button("Look around with made-up photos") { Task { await model.useSample(); await enter() } }.font(Brand.text(17)).buttonStyle(.borderless)
        }
    }

    private var empty: some View {
        Group {
            words("nothing here yet", "Your library's empty on this Vision Pro.",
                  "If your photos live in iCloud, turn on iCloud Photos in Settings and give it a little while.")
            Button("Look again") { Task { await model.readLibrary() } }.primaryButton()
        }
    }

    private func enterButton(_ title: String) -> some View {
        Button(title) { Task { await enter() } }.primaryButton().disabled(isEntering)
    }

    private func enter() async {
        guard !isEntering, !model.library.isEmpty else { return }
        isEntering = true
        defer { isEntering = false }
        problem = nil
        switch await openImmersiveSpace(id: SceneID.space) {
        case .opened:
            model.controlsAreAway = false
            openWindow(id: SceneID.controls)
            dismissWindow(id: SceneID.welcome)
        case .error, .userCancelled: problem = "The space didn't open. Close any other immersive app, then try again."
        @unknown default: break
        }
    }

    private func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
    }

    /// The system's own picker is the only way to change which photos are shared.
    private func choosePhotos() {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first { $0.activationState == .foregroundActive && $0.keyWindow != nil }
        guard let controller = scene?.keyWindow?.rootViewController else { return }
        Task {
            _ = await PHPhotoLibrary.shared().presentLimitedLibraryPicker(from: controller)
            await model.readLibrary()
        }
    }
}
