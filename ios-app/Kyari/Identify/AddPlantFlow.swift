// AddPlantFlow.swift
// Adding a plant you own: take or pick a photo, let the identifier name it, check the details, save.
// Screens: (first time only) OnboardingView -> CameraView -> SavePlantView (Figma "Add plant / Save"), with PlantSearchView and
// StagePickerView pushed on top when the user wants to change the name or the stage.
// Identification goes through the PlantIdentifier protocol; today that's PlaceholderIdentifier,
// so the name card always ends with "choose from the list".
import SwiftUI

/// Where the identifier is in its work for the current photo.
enum IdentifyState {
    case identifying
    case found([PlantGuess])   // best first
    case failed(String)        // message to show
}

/// The whole add-a-plant flow, shown full screen. Owns the photo and the answers so far.
struct AddPlantFlow: View {
    /// true right after the first sign-in: ask the plant's stage first, with "Skip for now".
    var isOnboarding = false
    /// Which identifier to use. The real Core ML one will be passed in here later.
    var identifier: any PlantIdentifier = PlaceholderIdentifier()

    @Environment(Garden.self) private var garden
    @Environment(ShellModel.self) private var shell
    @Environment(\.dismiss) private var dismiss

    @State private var photo: UIImage?
    /// A new id for every photo, so `.task(id:)` re-runs identification when the user retakes.
    @State private var photoID = UUID()
    /// Stage picked on the onboarding screen. nil = not asked yet (onboarding) or set on the save screen.
    @State private var startStage: StartStage?

    var body: some View {
        NavigationStack {
            Group {
                if isOnboarding && startStage == nil {
                    OnboardingView(onPick: { startStage = $0 }, onSkip: { dismiss() })
                } else if let photo {
                    SavePlantView(photo: photo, photoID: photoID, startStage: startStage, identifier: identifier,
                                  onRetake: { self.photo = nil },
                                  onSave: save,
                                  onClose: { dismiss() })
                } else {
                    CameraView(onPhoto: { image in
                        photo = image
                        photoID = UUID()
                    }, onClose: { dismiss() })
                }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    /// Adds the plant to the garden. `addAnother` keeps the flow open on the camera for the next one.
    private func save(_ plant: GardenPlant, addAnother: Bool) {
        garden.add(plant)
        if addAnother {
            photo = nil
        } else {
            shell.tab = .garden
            dismiss()
        }
    }
}

/// The save screen: the photo on top, then the plant name (from the identifier or the list),
/// nickname, stage and space, and the save buttons.
struct SavePlantView: View {
    let photo: UIImage
    let photoID: UUID
    let startStage: StartStage?
    let identifier: any PlantIdentifier
    var onRetake: () -> Void
    var onSave: (GardenPlant, _ addAnother: Bool) -> Void
    var onClose: () -> Void

    @State private var state: IdentifyState = .identifying
    @State private var choice: PlantChoice?
    @State private var nickname = ""
    @State private var stage: StartStage = .established
    @State private var space: String?          // nil until the user picks where it grows
    @State private var showSpacePicker = false
    @State private var showSearch = false
    @State private var showStagePicker = false
    /// The photo we already identified. Coming back from the list or the stage picker makes this screen
    /// "appear" again, and we must not start over (that would wipe the user's choice).
    @State private var identifiedPhoto: UUID?

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                header
                VStack(spacing: 12) {
                    nameCard
                    detailsCard
                    if case .known(let plant) = choice { FitNote(plant: plant) }
                    saveButtons
                }
                .padding(16)
                .background(Color.kBackground, in: UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28))
                .offset(y: -28)
            }
        }
        .scrollIndicators(.hidden)
        .background(Color.kBackground)
        .ignoresSafeArea(edges: .top)
        // Runs the identifier once per photo. Changing `photoID` (a retake) cancels the old run and starts again.
        .task(id: photoID) { await identify() }
        // Pushed screens for changing the name and the stage.
        .navigationDestination(isPresented: $showSearch) {
            PlantSearchView(onChoose: { choice = $0 })
        }
        // "Where does it grow?" picks one of the user's spaces or makes a new one (Spaces/ folder).
        .sheet(isPresented: $showSpacePicker) {
            SpacePickerSheet(plant: knownPlant, selected: space, photo: photo) { picked in
                space = picked
                showSpacePicker = false
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
        .navigationDestination(isPresented: $showStagePicker) {
            StagePickerView(onPick: { picked in
                stage = picked
                showStagePicker = false
            })
            .toolbar(.visible, for: .navigationBar)
        }
    }

    // MARK: Identification

    /// Asks the identifier about the photo. The top guess becomes the plant name; errors become a message.
    private func identify() async {
        guard identifiedPhoto != photoID else { return }   // already done for this photo
        identifiedPhoto = photoID
        if let startStage { stage = startStage }           // stage from onboarding, set once per photo
        state = .identifying
        choice = nil
        do {
            let guesses = try await identifier.identify(photo)
            state = guesses.isEmpty ? .failed("We couldn't tell which plant this is.") : .found(guesses)
            if let best = guesses.first { choice = .known(best.plant) }
        } catch is CancellationError {
            // The user retook the photo while we were working; the new run takes over.
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    // MARK: Parts of the screen

    /// The photo with a close button and a "Retake" chip.
    private var header: some View {
        Image(uiImage: photo)
            .resizable()
            .scaledToFill()
            .frame(height: 340)
            .frame(maxWidth: .infinity)
            .clipped()
            .overlay(alignment: .topLeading) {
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Color.kInk)
                        .frame(width: 44, height: 44)
                        .background(.white.opacity(0.9), in: Circle())
                }
                .padding(.leading, 16)
                .padding(.top, 60)
            }
            .overlay(alignment: .bottomTrailing) {
                Button(action: onRetake) {
                    Label("Retake", systemImage: "camera")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12).padding(.vertical, 7)
                        .background(.black.opacity(0.55), in: Capsule())
                }
                .padding(.trailing, 14)
                .padding(.bottom, 42)
            }
    }

    /// "Plant name" card. Shows progress, the identified plant, or a way to choose it from the list.
    private var nameCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Plant name").font(.system(size: 12, weight: .medium)).foregroundStyle(Color.kSubtle)

            switch (choice, state) {
            case (.some(let picked), _):
                chosenName(picked)
            case (nil, .identifying):
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Identifying your plant…").font(.system(size: 16, weight: .semibold)).foregroundStyle(Color.kInk)
                }
                .padding(.vertical, 6)
            case (nil, .failed(let message)):
                Text(message).font(.system(size: 14)).foregroundStyle(Color.kSubtle)
                chooseFromListButton
            case (nil, .found):
                chooseFromListButton
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.kHairline))
    }

    /// The chosen plant's name with an edit pencil, its botanical name, and other matches if any.
    @ViewBuilder
    private func chosenName(_ picked: PlantChoice) -> some View {
        HStack {
            Text(displayName(picked)).font(.heading(26)).foregroundStyle(Color.kInk)
            Spacer()
            Button { showSearch = true } label: {
                Image(systemName: "pencil").font(.system(size: 17, weight: .semibold)).foregroundStyle(Color.kInk)
            }
            .accessibilityLabel("Change plant")
        }
        if case .known(let plant) = picked {
            Rectangle().fill(Color.kHairline).frame(height: 1)
            HStack {
                Text("Botanical name").font(.system(size: 14)).foregroundStyle(Color.kSubtle)
                Spacer()
                Text(plant.scientificName).font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.kInk)
            }
        }
        // Other guesses from the identifier, as quick switches.
        if case .found(let guesses) = state, guesses.count > 1 {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(guesses.dropFirst()) { guess in
                        Button(guess.plant.commonName) { choice = .known(guess.plant) }
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Color.kGreen)
                            .padding(.horizontal, 12).padding(.vertical, 6)
                            .background(Color.kMint, in: Capsule())
                    }
                }
            }
        }
    }

    private var chooseFromListButton: some View {
        Button { showSearch = true } label: {
            Label("Choose from the list", systemImage: "list.bullet")
                .font(.system(size: 16, weight: .semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .foregroundStyle(Color.kGreen)
                .background(Color.kMint, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    /// Nickname, stage and space.
    private var detailsCard: some View {
        VStack(spacing: 0) {
            TextField("Nickname (optional)", text: $nickname)
                .font(.system(size: 15))
                .padding(.vertical, 14)
            Divider()
            DetailRow(title: "Stage", value: stage.title) { showStagePicker = true }
            Divider()
            // Green "Choose" until a space is picked, as in Figma 595:5092.
            DetailRow(title: "Space", value: space ?? "Choose", valueColor: space == nil ? Color.kGreen : nil) {
                showSpacePicker = true
            }
        }
        .padding(.horizontal, 16)
        .background(.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.kHairline))
    }

    private var saveButtons: some View {
        VStack(spacing: 14) {
            Button { save(addAnother: false) } label: {
                Text("Save the plant")
                    .font(.system(size: 17, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .foregroundStyle(.white)
                    .background(canSave ? Color.kGreen : Color.kSubtle.opacity(0.4), in: Capsule())
            }
            .disabled(!canSave)   // a plant needs a name and a space before it can be saved

            Button("Save and add another") { save(addAnother: true) }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(canSave ? Color.kGreen : Color.kSubtle.opacity(0.5))
                .disabled(!canSave)
        }
        .padding(.top, 6)
    }

    // MARK: Saving

    private var canSave: Bool { choice != nil && space != nil }

    /// The dataset plant, when the name came from the identifier or the list (not typed by hand).
    private var knownPlant: Plant? {
        if case .known(let plant) = choice { return plant }
        return nil
    }

    private func displayName(_ picked: PlantChoice) -> String {
        switch picked {
        case .known(let plant): plant.commonName
        case .customName(let name): name
        }
    }

    /// Builds the garden plant from what's on screen. The photo is shrunk first so the garden stays light.
    private func save(addAnother: Bool) {
        guard let choice, let space else { return }
        var dataId: Int?
        if case .known(let plant) = choice { dataId = Int(plant.plantId) }
        let name = nickname.trimmingCharacters(in: .whitespaces)
        var waterEvery: Int?
        if case .known(let plant) = choice { waterEvery = Int(plant.wateringEveryDays) }   // drives the watering schedule
        let plant = GardenPlant(name: name.isEmpty ? displayName(choice) : name,
                                dataId: dataId,
                                stage: stage.growthStage.rawValue,
                                space: space,
                                waterEveryDays: waterEvery,
                                userPhoto: photo.resized(maxSide: 900).jpegData(compressionQuality: 0.75))
        onSave(plant, addAnother)
    }
}

/// A tappable "Title ........ Value >" row.
struct DetailRow: View {
    let title: String
    let value: String
    var valueColor: Color? = nil
    var action: () -> Void

    var body: some View {
        Button(action: action) { DetailRowLabel(title: title, value: value, valueColor: valueColor) }
            .buttonStyle(.plain)
    }
}

/// The look of a detail row, shared by buttons and menus.
struct DetailRowLabel: View {
    let title: String
    let value: String
    var valueColor: Color? = nil

    var body: some View {
        HStack {
            Text(title).font(.system(size: 15, weight: .semibold)).foregroundStyle(Color.kInk)
            Spacer()
            Text(value).font(.system(size: 15)).foregroundStyle(valueColor ?? Color.kSubtle)
            Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.kSubtle)
        }
        .padding(.vertical, 14)
        .contentShape(Rectangle())
    }
}

/// Green note under the details: a short summary of what the plant likes, from the dataset.
struct FitNote: View {
    let plant: Plant

    var body: some View {
        let parts = [plant.lightLevel.isEmpty ? nil : "Likes \(plant.lightLevel.lowercased()) light",
                     plant.wateringEveryDays.isEmpty ? nil : "water about every \(plant.wateringEveryDays) days"]
        let text = parts.compactMap { $0 }.joined(separator: ", ")   // compactMap drops the nils

        if !text.isEmpty {
            Label(text + ".", systemImage: "checkmark.circle.fill")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Color.kGreen)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background(Color(hex: 0xE3F7E8), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }
}

extension UIImage {
    /// A smaller copy whose longest side is at most `maxSide` points. Phone photos are ~4000 px;
    /// we don't need that much for an avatar.
    func resized(maxSide: CGFloat) -> UIImage {
        let scale = min(1, maxSide / max(size.width, size.height))
        guard scale < 1 else { return self }
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        // UIGraphicsImageRenderer draws into a new image of the target size.
        return UIGraphicsImageRenderer(size: target).image { _ in draw(in: CGRect(origin: .zero, size: target)) }
    }
}

#Preview("Placeholder (no model yet)") {
    NavigationStack {
        SavePlantView(photo: UIImage(named: "camera_sample_jade")!, photoID: UUID(), startStage: nil,
                      identifier: PlaceholderIdentifier(delay: .seconds(1)),
                      onRetake: {}, onSave: { _, _ in }, onClose: {})
    }
    .previewEnvironment()
}

#Preview("Identified (fake model)") {
    let store = PlantStore()
    let answers = [26, 62, 24].compactMap(store.plant)   // Jade, Aloe, Golden Barrel
    return NavigationStack {
        SavePlantView(photo: UIImage(named: "camera_sample_jade")!, photoID: UUID(), startStage: .established,
                      identifier: PreviewIdentifier(answers: answers),
                      onRetake: {}, onSave: { _, _ in }, onClose: {})
    }
    .previewEnvironment()
}

#Preview("Whole flow") {
    AddPlantFlow().previewEnvironment()
}

#Preview("Onboarding flow") {
    AddPlantFlow(isOnboarding: true).previewEnvironment()
}
