import SwiftUI

/// Ink on glass: the system's glass, with the brand's ink, type and one accent.
enum Brand {
    static let ink = Color(red: 0.957, green: 0.925, blue: 0.867)
    static let inkSoft = Color(red: 0.867, green: 0.820, blue: 0.733)
    static let rose = Color(red: 0.886, green: 0.290, blue: 0.541)
    static let rosePale = Color(red: 0.937, green: 0.498, blue: 0.675)
    static let onRose = Color(red: 0.102, green: 0.086, blue: 0.078)

    static func title(_ size: CGFloat) -> Font { .custom("Fraunces-SemiBold", size: size, relativeTo: .title) }
    static func text(_ size: CGFloat = 19) -> Font { .custom("Fraunces-Regular", size: size, relativeTo: .body) }
    static func label(_ size: CGFloat = 19) -> Font { .custom("Fraunces-SemiBold", size: size, relativeTo: .body) }
    static func note(_ size: CGFloat = 26) -> Font { .custom("CaveatRoman-Bold", size: size, relativeTo: .title3) }
    static func number(_ size: CGFloat = 16) -> Font { .custom("JetBrainsMono-Regular", size: size, relativeTo: .callout) }
}

extension View {
    /// Tints the system's glass toward ink, so soft text stays readable in front of a bright window or a snowy photo.
    func inkGlass() -> some View { background(Color(red: 0.102, green: 0.086, blue: 0.078).opacity(0.62)) }

    /// The one thing to do next.
    func primaryButton() -> some View {
        self.font(Brand.label()).foregroundStyle(Brand.onRose).buttonStyle(.borderedProminent).tint(Brand.rose).controlSize(.large)
    }

    func quietButton() -> some View {
        self.font(Brand.label()).foregroundStyle(Brand.ink).buttonStyle(.bordered).controlSize(.large)
    }
}
