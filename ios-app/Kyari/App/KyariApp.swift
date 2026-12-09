// KyariApp.swift
// Where the app starts. RootView (RootView.swift) decides between sign-in and the app.
import SwiftUI

/// `@main` tells iOS this is the app's entry point.
/// It owns the two shared data objects and hands them to every screen through the environment,
/// so no screen has to pass them along by hand.
@main
struct KyariApp: App {
    /// `@State` keeps these objects alive for the whole run of the app.
    @State private var store = PlantStore()   // care facts + plant pictures
    @State private var garden = Garden.loadSaved()   // the user's plants (saved on the phone) and today's tasks
    @State private var spaces = SpaceStore.loadSaved()   // where the plants grow (saved on the phone)

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(garden)
                .environment(spaces)
        }
    }
}

/// The three tabs at the bottom. An enum keeps the list in one place, and `CaseIterable`
/// lets the tab bar loop over `AppTab.allCases` instead of writing each tab by hand.
enum AppTab: CaseIterable {
    case home, garden, diagnosis

    var title: String {
        switch self {
        case .home: "Home"
        case .garden: "My Garden"
        case .diagnosis: "Diagnosis"
        }
    }

    /// Image name in the asset catalog (exported from Figma).
    var icon: String {
        switch self {
        case .home: "tab_home"
        case .garden: "tab_garden"
        case .diagnosis: "tab_diagnosis"
        }
    }
}

/// What the app is showing right now: the selected tab, any open sheet, and an opened plant page.
/// `@Observable` makes SwiftUI redraw every view that reads one of these values when it changes.
@Observable
final class ShellModel {
    var tab: AppTab = .home
    var showProfile = false
    var careSheet: CareKind?      // non-nil = the Water / Soil / Health sheet is open
    var openPlant: GardenPlant?   // non-nil = the plant profile page is pushed on top
    var showAddPlant = false      // the Add plant flow covers the screen
    var showAddSheet = false      // the small "Add a plant" choice sheet (My Garden)
    var showFindPlants = false    // "Find plants for my space" covers the screen
    var addPlantIsOnboarding = false   // first time after sign-in: "Skip for now" instead of close

    func addPlant(onboarding: Bool = false) {
        addPlantIsOnboarding = onboarding
        showAddPlant = true
    }
}

/// The app frame: the current tab's screen with the tab bar under it.
/// Everything sits in one NavigationStack so a plant page can slide in over the whole screen,
/// tab bar included, the way the Figma plant page looks.
struct AppShell: View {
    var onSignOut: () -> Void
    @State private var shell = ShellModel()
    @Environment(Garden.self) private var garden
    @Environment(PlantStore.self) private var store
    @Environment(SpaceStore.self) private var spaces
    @Environment(\.scenePhase) private var scenePhase
    /// Set by RootView when the user signs in with an empty garden: show the stage question (Figma 79) once.
    /// Skipping it lands on the empty Home, which has its own "Add your first plant" button.
    @AppStorage("askFirstPlant") private var askFirstPlant = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // `Group` lets the switch return different views; they all get the same frame below.
                Group {
                    switch shell.tab {
                    case .home: HomeView()
                    case .garden: MyGardenView()
                    case .diagnosis: DiagnosisView()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                TabBar(selected: $shell.tab)
            }
            .background(Color.kBackground)
            // We draw our own headers, so the system navigation bar stays hidden.
            .toolbar(.hidden, for: .navigationBar)
            // When `openPlant` is set, push the plant page. Clearing it (the back button) pops it.
            .navigationDestination(item: $shell.openPlant) { plant in
                PlantInfoView(plant: plant)
            }
        }
        .environment(shell)
        // Sheets and covers get the shared data passed in explicitly: their content is a separate
        // view tree, and a missing @Environment object crashes the app (seen with the care sheet).
        .sheet(isPresented: $shell.showProfile) {
            SettingsView(onSignOut: onSignOut).sharedEnvironment(store, garden, spaces, shell)
        }
        // `sheet(item:)` opens when careSheet gets a value and closes when it goes back to nil.
        // "A plant I own" closes the sheet, then opens the camera flow.
        .sheet(isPresented: $shell.showAddSheet) {
            AddPlantSheet(onOwnPlant: {
                shell.showAddSheet = false
                shell.addPlant()
            }, onFindPlants: {
                shell.showAddSheet = false
                shell.showFindPlants = true
            })
            .presentationDetents([.height(280)])
            .presentationBackground(Color.kBackground)
        }
        .fullScreenCover(isPresented: $shell.showFindPlants) {
            FindPlantsView().sharedEnvironment(store, garden, spaces, shell)
        }
        .fullScreenCover(isPresented: $shell.showAddPlant) {
            AddPlantFlow(isOnboarding: shell.addPlantIsOnboarding).sharedEnvironment(store, garden, spaces, shell)
        }
        // Step 3 of the first sign-in (see RootView.swift): open the stage question right after login.
        // `.task` runs once the shell is on screen, so the cover has a view to present from.
        .task {
            if askFirstPlant && garden.plants.isEmpty {
                askFirstPlant = false
                shell.addPlant(onboarding: true)
            }
        }
        // A new day can make plants due: rebuild the tasks whenever the app comes back to the front.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { garden.refreshTasks() }
        }
        .sheet(item: $shell.careSheet) { kind in
            CareSheet(kind: kind)
                .sharedEnvironment(store, garden, spaces, shell)
                .presentationDetents([.medium, .large])   // half height first, can be pulled up to full
                .presentationDragIndicator(.visible)      // the small grey handle at the top
                .presentationBackground(Color.kBackground)
        }
    }
}

extension View {
    /// The shared objects every screen may read.
    func sharedEnvironment(_ store: PlantStore, _ garden: Garden, _ spaces: SpaceStore, _ shell: ShellModel) -> some View {
        environment(store).environment(garden).environment(spaces).environment(shell)
    }
}

/// White bar with a hairline on top; the selected tab sits in a lime pill (Figma "Tab bar").
struct TabBar: View {
    /// `@Binding` means the tab bar changes the parent's `tab` value directly.
    @Binding var selected: AppTab

    var body: some View {
        HStack(alignment: .top) {
            // `id: \.self` tells ForEach to tell the tabs apart by their own value.
            ForEach(AppTab.allCases, id: \.self) { tab in
                let isSelected = tab == selected
                Button { selected = tab } label: {
                    VStack(spacing: 2) {
                        // `.template` drops the icon's own colour so `foregroundStyle` can tint it.
                        Image(tab.icon).renderingMode(.template).resizable().frame(width: 26, height: 26)
                        Text(tab.title).font(.system(size: 12, weight: isSelected ? .bold : .semibold))
                    }
                    .foregroundStyle(isSelected ? Color.kGreen : Color.kInk)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 7)
                    .background(isSelected ? Color.kLime : .clear, in: RoundedRectangle(cornerRadius: 22))
                }
                .buttonStyle(.plain)   // no default blue tint / highlight

                if tab != AppTab.allCases.last { Spacer(minLength: 0) }
            }
        }
        .padding(.horizontal, 26)
        .padding(.top, 8)
        .frame(maxWidth: .infinity)
        .background(.white)
        .overlay(alignment: .top) { Rectangle().fill(Color.kHairline).frame(height: 1) }
    }
}

/// Round profile button in the top-right corner of each tab. Opens settings.
struct ProfileButton: View {
    /// Reads the shared ShellModel that AppShell put into the environment.
    @Environment(ShellModel.self) private var shell

    var body: some View {
        Button { shell.showProfile = true } label: {
            Image("icon_profile").resizable().frame(width: 22, height: 22)
                .frame(width: 42, height: 42)
                .background(.white, in: Circle())
                .overlay(Circle().stroke(Color.kHairline))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Previews

/// Screens read their data from the environment, so a preview has to provide it too.
/// `#if DEBUG` keeps this helper out of the App Store build.
#if DEBUG
extension View {
    func previewEnvironment() -> some View {
        self
            .environment(PlantStore())
            .environment(Garden.demo)
            .environment(SpaceStore.demo)
            .environment(ShellModel())
    }
}
#endif

#Preview("App") {
    AppShell(onSignOut: {}).previewEnvironment()
}

#Preview("Tab bar") {
    TabBar(selected: .constant(.garden))   // `.constant` = a fixed value, fine for a preview
}
