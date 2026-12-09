// Theme.swift
// Colours and the heading font from the Figma UI page (file RdQXQvjdKrBxHoj7N0pNI7).
// Keeping them here means a colour change in Figma is a one-line change in the app.
import SwiftUI

extension Color {
    /// Lets us write colours the way Figma shows them, e.g. Color(hex: 0x0B6B35).
    /// The bit shifts pull the red, green and blue bytes out of the number.
    init(hex: UInt32, opacity: Double = 1) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }

    // Figma colour tokens. The `k` prefix keeps them apart from SwiftUI's own colour names.
    static let kBackground = Color(hex: 0xFAF8F3)   // warm off-white page
    static let kInk = Color(hex: 0x1F1F1F)          // main text
    static let kSubtle = Color(hex: 0x5C5A55)       // secondary text
    static let kHairline = Color(hex: 0xECE7DD)     // thin borders and dividers
    static let kGreen = Color(hex: 0x0B6B35)        // buttons, selected tab text
    static let kLime = Color(hex: 0xDDF3BE)         // selected tab pill
    static let kMint = Color(hex: 0xE3F5D6)         // "+2 more" bubble
    static let kAmber = Color(hex: 0xFFC93C)        // "needs care" ring
    static let kSoilChip = Color(hex: 0xFFF1CC)     // pale yellow chips
    static let kSoilText = Color(hex: 0x7A5200)     // text on those chips
    static let kDoneTint = Color(hex: 0xE2F1DF)     // pale green "done" rows and banner
}

extension Font {
    /// Big headings: SF Rounded Heavy, the system font, so nothing extra ships with the app.
    static func heading(_ size: CGFloat) -> Font {
        .system(size: size, weight: .heavy, design: .rounded)
    }
}

/// The two button looks used across the app.
/// Primary: the dark green of "Add plant", white text. Secondary: the lime of the selected tab, green text.
struct KyariButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary }
    var kind: Kind = .primary

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .semibold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .foregroundStyle(kind == .primary ? .white : Color.kGreen)
            .background(kind == .primary ? Color.kGreen : Color.kLime, in: Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)   // a little fade while the finger is down
    }
}

extension ButtonStyle where Self == KyariButtonStyle {
    static var primary: KyariButtonStyle { KyariButtonStyle(kind: .primary) }
    static var secondary: KyariButtonStyle { KyariButtonStyle(kind: .secondary) }
}
