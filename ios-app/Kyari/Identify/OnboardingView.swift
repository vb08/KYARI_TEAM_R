// OnboardingView.swift
// First screen after the first sign-in (Figma "First plant / Plant stage (after sign in)").
// Asks what stage the user's first plant is at, then the app opens the camera to add it.
// "Skip for now" goes straight to the (empty) Home screen.
import SwiftUI

/// Thin wrapper around StagePickerView with the onboarding wording and the skip link.
struct OnboardingView: View {
    var onPick: (StartStage) -> Void
    var onSkip: () -> Void

    var body: some View {
        StagePickerView(eyebrow: "Let's start your garden", onPick: onPick, onSkip: onSkip)
            .padding(.top, 60)
            .background(Color.kBackground)
    }
}

#Preview {
    OnboardingView(onPick: { _ in }, onSkip: {})
}
