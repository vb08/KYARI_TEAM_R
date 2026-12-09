// xcode: set sdk=iOS

// LoginView.swift
// Sign-in screen, following the Figma "Sign in" frame (472:4324): pixel-art plant, vines,
// the app name, then a rounded welcome card with Google and Apple buttons.
// Ishant's version had a light and a dark look; that's kept: the card turns black in dark mode.
// The buttons only flip the signed-in flag for now; no account service is called yet.
import SwiftUI

/// Colours used only on this screen (from the Figma frame).
extension Color {
    static let loginBackground = Color(hex: 0xF8F1EA)
    static let loginGrey = Color(hex: 0x80807D)
}

/// The whole sign-in screen: decorative top half, welcome card at the bottom.
struct LoginView: View {
    var onSignIn: () -> Void
    /// `colorScheme` is .light or .dark, following the phone's appearance setting.
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.loginBackground.ignoresSafeArea()

            LoginArt()
                .frame(maxHeight: .infinity, alignment: .top)

            WelcomeCard(dark: colorScheme == .dark, onSignIn: onSignIn)
        }
    }
}

/// The top half: vines, two leaves, the pixel plant and the app name, placed as in Figma.
/// Figma positions are for a 402 pt wide phone; GeometryReader + scaleEffect fit them to any width.
struct LoginArt: View {
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                Image("signin_vine_left").resizable().frame(width: 236, height: 95).offset(x: 0, y: 291)
                Image("signin_vine_right").resizable().frame(width: 72, height: 92).offset(x: 330, y: 190)
                // The leaves are tilted in Figma, so they get the same rotation here.
                Image("signin_leaf_left").resizable().frame(width: 14, height: 26)
                    .rotationEffect(.degrees(40)).offset(x: 54, y: 326)
                Image("signin_leaf_right").resizable().frame(width: 14, height: 26)
                    .rotationEffect(.degrees(-50)).offset(x: 357, y: 195)

                Image("signin_pixel_plant").resizable().scaledToFill()
                    .frame(width: 102, height: 254)
                    .clipShape(RoundedRectangle(cornerRadius: 51, style: .continuous))
                    .offset(x: 232, y: 122)

                Text("Kyari")
                    .font(.heading(50))
                    .foregroundStyle(Color.kGreen)
                    .offset(x: 31, y: 165)

                Text("Made to grow\nwith you.")
                    .font(.system(size: 17))
                    .lineSpacing(4)
                    .foregroundStyle(Color.loginGrey)
                    .offset(x: 34, y: 244)
            }
            .frame(width: 402, height: 456, alignment: .topLeading)
            // Scale the 402 pt design to the real screen width, pinned to the top-left corner.
            .scaleEffect(geo.size.width / 402, anchor: .topLeading)
        }
        .ignoresSafeArea(edges: .top)
        .allowsHitTesting(false)   // decoration only
    }
}

/// White (or black in dark mode) card with the welcome text and the two sign-in buttons.
struct WelcomeCard: View {
    let dark: Bool
    var onSignIn: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Text("Welcome")
                .font(.heading(34))
                .foregroundStyle(dark ? .white : Color.kInk)
                .padding(.top, 56)

            Text("Sign in to start your\nplanting journey")
                .font(.system(size: 17))
                .multilineTextAlignment(.center)
                .foregroundStyle(Color.loginGrey)
                .padding(.top, 10)
                .padding(.bottom, 34)

            VStack(spacing: 10) {
                Button(action: onSignIn) {
                    HStack(spacing: 8) {
                        Image("signin_google_logo").resizable().frame(width: 20, height: 20)
                        Text("Continue with Google").font(.system(size: 18)).foregroundStyle(Color(hex: 0x007AFF))
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(.white, in: Capsule())
                    .overlay(Capsule().stroke(Color(hex: 0x8C8C8C), lineWidth: 1.5))
                }

                Button(action: onSignIn) {
                    Label("Continue with Apple", systemImage: "apple.logo")
                        .font(.system(size: 18))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(.black, in: Capsule())
                        // In dark mode the black button would vanish on the black card, so give it an outline.
                        .overlay(Capsule().stroke(dark ? Color.loginGrey : .clear, lineWidth: 1.5))
                }
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 39)

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 418)
        // Only the top corners are rounded, so the card looks like it rises from the bottom edge.
        // The shape ignores the bottom safe area so the card colour runs under the home indicator too.
        .background {
            UnevenRoundedRectangle(topLeadingRadius: 36, topTrailingRadius: 36)
                .fill(dark ? Color.black : Color.white)
                .ignoresSafeArea(edges: .bottom)
        }
    }
}

#Preview("Light") {
    LoginView(onSignIn: {})
}

#Preview("Dark") {
    LoginView(onSignIn: {}).preferredColorScheme(.dark)
}
