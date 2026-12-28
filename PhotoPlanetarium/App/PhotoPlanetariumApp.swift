import SwiftUI

enum SceneID {
    static let welcome = "welcome"
    static let controls = "controls"
    static let space = "space"
}

@main
struct PhotoPlanetariumApp: App {
    @State private var model = SpaceModel()

    var body: some Scene {
        Window("Photo Planetarium", id: SceneID.welcome) {
            WelcomeView().environment(model)
        }
        .windowResizability(.contentSize)
        .defaultLaunchBehavior(.presented)

        Window("Controls", id: SceneID.controls) {
            ControlsView().environment(model)
        }
        .windowResizability(.contentSize)
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)
        // Low and close, like something on a desk, so it's never between you and the photos.
        .defaultWindowPlacement { _, _ in Rehearsal.showsControlsUpFront ? WindowPlacement() : WindowPlacement(.utilityPanel) }

        ImmersiveSpace(id: SceneID.space) {
            SpaceView().environment(model)
        }
        .immersionStyle(selection: .constant(.mixed), in: .mixed)
    }
}
