// RootView.swift
// The first screen the app decides on. This is where sign-in is connected.
//
// First sign-in, step by step:
//   1. KyariApp (KyariApp.swift) shows RootView.
//   2. Not signed in -> LoginView (Login/LoginView.swift). Google or Apple sets isUserSignedIn = true.
//      (No account service yet: the buttons only flip the flag.)
//   3. Signing in with an empty garden sets askFirstPlant. AppShell (KyariApp.swift) sees it and opens
//      AddPlantFlow(isOnboarding: true) (Identify/AddPlantFlow.swift):
//      stage question (OnboardingView) -> camera (CameraView) -> save screen -> My Garden.
//      "Skip for now" lands on the empty Home, which has its own "Add your first plant" button.
//   4. Settings -> Sign out sets isUserSignedIn = false and we are back at step 2.
import SwiftUI

/// Picks between the login screen and the app.
struct RootView: View {
    /// `@AppStorage` saves the value in UserDefaults, so the user stays signed in after closing the app.
    @AppStorage("isUserSignedIn") private var isUserSignedIn = false
    /// Read by AppShell: ask about the first plant once the app is on screen.
    @AppStorage("askFirstPlant") private var askFirstPlant = false
    @Environment(Garden.self) private var garden

    var body: some View {
        if isUserSignedIn {
            // The closures below run when the user taps sign out / sign in.
            // `withAnimation` makes the swap between the two screens fade instead of jump.
            AppShell(onSignOut: { withAnimation { isUserSignedIn = false } })
        } else {
            LoginView(onSignIn: {
                askFirstPlant = garden.plants.isEmpty   // a new (or emptied) garden gets the stage question
                withAnimation { isUserSignedIn = true }
            })
        }
    }
}

#Preview("Signed out") {
    RootView().previewEnvironment()
}
