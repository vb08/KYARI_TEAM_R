// FindPlantsView.swift
// "Find plants for my space" (Figma "Find plants / Questions" and "Find plants / Results").
// Three quick choices (space, kind of plant, care time), then dataset plants that suit that space's light,
// best fits first. "Plant now" adds the plant to the garden as a seed in that space.
//
// Differences from Figma, because of the data: the kinds are the dataset's own groups (it has no vegetables
// and one herb), and there's no "Good to plant now" by season or "Save" list yet.
import SwiftUI

/// What kind of plant the user wants, mapped onto the dataset's sub_category groups.
enum PlantKind: String, CaseIterable, Identifiable {
    case anything = "Anything", flowers = "Flowers", leafy = "Leafy green", succulents = "Succulents", herbs = "Herbs"
    var id: Self { self }

    func includes(_ plant: Plant) -> Bool {
        let group = plant.subCategory.lowercased()
        switch self {
        case .anything: return true
        case .flowers: return group.contains("flowering")
        case .succulents: return group.contains("succulent") || group.contains("cact")
        case .herbs: return group.contains("herb")
        case .leafy: return !group.contains("flowering") && !group.contains("succulent")
                         && !group.contains("cact") && !group.contains("herb")
        }
    }
}

/// How much time the user can give, judged by how often the plant needs water.
enum CareTime: CaseIterable, Identifiable {
    case weekly, fewDays, daily
    var id: Self { self }

    var title: String {
        switch self {
        case .weekly: "A few minutes a week"
        case .fewDays: "A little every few days"
        case .daily: "I enjoy daily gardening"
        }
    }
    var subtitle: String {
        switch self {
        case .weekly: "Hardy plants that forgive missed water"
        case .fewDays: "Most flowers and leafy plants"
        case .daily: "Thirsty and fussier plants too"
        }
    }
    var chip: String {
        switch self {
        case .weekly: "Little care"
        case .fewDays: "Some care"
        case .daily: "Any care"
        }
    }

    /// Water every N days, from the dataset. Weekly people get plants that last a week between waterings.
    func allows(_ plant: Plant) -> Bool {
        guard let every = Int(plant.wateringEveryDays) else { return self == .daily }
        switch self {
        case .weekly: return every >= 7
        case .fewDays: return every >= 3
        case .daily: return true
        }
    }
}

// MARK: - Questions

struct FindPlantsView: View {
    @Environment(SpaceStore.self) private var spaces
    @Environment(\.dismiss) private var dismiss

    @State private var space: String?
    @State private var kind: PlantKind = .anything
    @State private var time: CareTime = .fewDays
    @State private var addingSpace = false
    @State private var showResults = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    CloseButton { dismiss() }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Find plants").font(.heading(32)).foregroundStyle(Color.kInk)
                        Text("Three quick choices").font(.system(size: 15)).foregroundStyle(Color.kSubtle)
                    }
                    question(1, "Where will it grow?")
                    spaceCards
                    question(2, "What do you want to grow?")
                    ChipRow(options: PlantKind.allCases.map(\.rawValue), selected: kind.rawValue) {
                        kind = PlantKind(rawValue: $0) ?? .anything
                    }
                    question(3, "How much time can you give?")
                    timeChoices
                }
                .padding(18)
            }
            .safeAreaInset(edge: .bottom) {
                Button("Show plants") { showResults = true }
                    .buttonStyle(.primary)
                    .disabled(space == nil)
                    .opacity(space == nil ? 0.5 : 1)
                    .padding(.horizontal, 18).padding(.bottom, 8)
            }
            .background(Color.kBackground)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $showResults) {
                if let picked = spaces.spaces.first(where: { $0.name == space }) {
                    FindPlantsResults(space: picked, kind: kind, time: time)
                }
            }
            .sheet(isPresented: $addingSpace) {
                SpacePickerSheet(plant: nil, selected: space, title: "Add a space") { name in
                    space = name
                    addingSpace = false
                }
                .environment(spaces)
            }
            // Start on the first space, so one tap on "Show plants" is enough.
            .onAppear { if space == nil { space = spaces.spaces.first?.name } }
        }
    }

    private func question(_ number: Int, _ text: String) -> some View {
        HStack(spacing: 8) {
            Text("\(number)")
                .font(.system(size: 12, weight: .bold)).foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(Color.kGreen, in: Circle())
            Text(text).font(.system(size: 17, weight: .semibold)).foregroundStyle(Color.kInk)
        }
        .padding(.top, 6)
    }

    /// The user's spaces side by side, then a dashed "Add space" card.
    private var spaceCards: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(spaces.spaces) { item in
                    let isOn = item.name == space
                    Button { space = item.name } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                SpaceIcon(type: item.type, size: 30)
                                Spacer()
                                if isOn { Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.kGreen) }
                            }
                            Text(item.name).font(.system(size: 16, weight: .semibold)).foregroundStyle(Color.kInk)
                            Text(item.lightSummary).font(.system(size: 12)).foregroundStyle(Color.kSubtle).lineLimit(1)
                        }
                        .padding(14)
                        .frame(width: 170, alignment: .leading)
                        .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(isOn ? Color.kGreen : Color.kHairline, lineWidth: isOn ? 2 : 1))
                    }
                    .buttonStyle(.plain)
                }
                Button { addingSpace = true } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        Image(systemName: "plus").font(.system(size: 18)).foregroundStyle(Color.kGreen)
                            .frame(height: 30)
                        Text("Add space").font(.system(size: 16, weight: .semibold)).foregroundStyle(Color.kInk)
                        Text("Set up a new spot").font(.system(size: 12)).foregroundStyle(Color.kSubtle)
                    }
                    .padding(14)
                    .frame(width: 170, alignment: .leading)
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color.kSubtle.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [5])))
                }
                .buttonStyle(.plain)
            }
            .padding(2)
        }
    }

    private var timeChoices: some View {
        VStack(spacing: 0) {
            ForEach(CareTime.allCases) { option in
                Button { time = option } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(option.title).font(.system(size: 16, weight: .semibold)).foregroundStyle(Color.kInk)
                            Text(option.subtitle).font(.system(size: 13)).foregroundStyle(Color.kSubtle)
                        }
                        Spacer()
                        Image(systemName: option == time ? "largecircle.fill.circle" : "circle")
                            .font(.system(size: 22))
                            .foregroundStyle(option == time ? Color.kGreen : Color.kHairline)
                    }
                    .padding(.horizontal, 14).padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if option != CareTime.allCases.last { Divider().padding(.leading, 14) }
            }
        }
        .cardStyle()
    }
}

// MARK: - Results

struct FindPlantsResults: View {
    let space: Space
    let kind: PlantKind
    let time: CareTime

    @Environment(PlantStore.self) private var store
    @Environment(Garden.self) private var garden
    @Environment(\.dismiss) private var dismiss
    /// Plants added from this list, so their button turns into "Added".
    @State private var added: Set<String> = []

    var body: some View {
        // Plants that pass the kind and time choices, judged against the space's light. Poor fits are left out.
        let matches = store.plants
            .filter { kind.includes($0) && time.allows($0) }
            .compactMap { plant in PlantFit.of(plant, in: space).map { (plant, $0) } }
        // Plants we have artwork for come first, so the list doesn't open on blank tiles.
        let hasArt = { (plant: Plant) in Bundle.main.path(forResource: "stage_\(plant.plantId)_s\(GrowthStage.established.rawValue)", ofType: "png") != nil }
        let sorted = matches.filter { hasArt($0.0) } + matches.filter { !hasArt($0.0) }
        let good = sorted.filter { $0.1.verdict == .good }
        let okay = sorted.filter { $0.1.verdict == .okay }

        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                BackButton { dismiss() }
                Text("Find plants").font(.heading(32)).foregroundStyle(Color.kInk)
                HStack(spacing: 8) {
                    FilterChip(text: space.name, filled: true)
                    FilterChip(text: kind == .anything ? "Any type" : kind.rawValue)
                    FilterChip(text: time.chip)
                }
                if matches.isEmpty {
                    Text("Nothing in our list suits \(space.name) with these choices. Try another kind or more care time.")
                        .font(.system(size: 15)).foregroundStyle(Color.kSubtle).padding(.top, 20)
                }
                section("Good for your \(space.name.lowercased())", good)
                section("Can work with care", okay)
            }
            .padding(18)
        }
        .background(Color.kBackground)
        .toolbar(.hidden, for: .navigationBar)
    }

    @ViewBuilder
    private func section(_ title: String, _ items: [(Plant, PlantFit)]) -> some View {
        if !items.isEmpty {
            HStack {
                Text(title).font(.system(size: 19, weight: .bold)).foregroundStyle(Color.kInk)
                Spacer()
                Text("\(items.count)").font(.system(size: 14)).foregroundStyle(Color.kSubtle)
            }
            .padding(.top, 10)
            ForEach(items, id: \.0.id) { plant, fit in card(plant, fit) }
        }
    }

    private func card(_ plant: Plant, _ fit: PlantFit) -> some View {
        HStack(spacing: 12) {
            picture(plant)
            VStack(alignment: .leading, spacing: 4) {
                Text(plant.commonName).font(.system(size: 17, weight: .semibold)).foregroundStyle(Color.kInk)
                Text(plant.scientificName).font(.system(size: 13)).italic().foregroundStyle(Color.kSubtle)
                Label(fit.verdict == .good ? "Good for your \(space.name.lowercased())" : fit.text, systemImage: fit.verdict == .good ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(fit.color)
                    .lineLimit(2)
                Button(added.contains(plant.id) ? "Added" : "Plant now") { plantNow(plant) }
                    .buttonStyle(SmallChipButton(done: added.contains(plant.id)))
                    .disabled(added.contains(plant.id))
                    .padding(.top, 2)
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .cardStyle()
    }

    /// Our Blender render if we have one, otherwise a leaf on a pale green tile.
    @ViewBuilder
    private func picture(_ plant: Plant) -> some View {
        Group {
            if let image = store.stageImage(plant, .established) {
                Image(uiImage: image).resizable().scaledToFit().padding(4)
            } else {
                Image(systemName: "leaf").font(.system(size: 28)).foregroundStyle(Color.kGreen)
            }
        }
        .frame(width: 84, height: 96)
        .background(Color.kMint.opacity(0.6), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    /// Start it as a seed in the chosen space; watering follows the dataset like any added plant.
    private func plantNow(_ plant: Plant) {
        garden.add(GardenPlant(name: plant.commonName, dataId: Int(plant.plantId), stage: StartStage.seed.growthStage.rawValue,
                               space: space.name, waterEveryDays: Int(plant.wateringEveryDays)))
        added.insert(plant.id)
    }
}

// MARK: - Small pieces

/// One-choice row of pills; the picked one is filled green with a tick.
struct ChipRow: View {
    let options: [String]
    let selected: String
    var onTap: (String) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(options, id: \.self) { option in
                    let isOn = option == selected
                    Button { onTap(option) } label: {
                        Label(option, systemImage: "checkmark")
                            .labelStyle(TickIf(isOn))
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(isOn ? .white : Color.kInk)
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(isOn ? Color.kGreen : .white, in: Capsule())
                            .overlay(Capsule().stroke(isOn ? .clear : Color.kHairline))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(1)
        }
    }
}

/// Shows the label's icon only when `show` is true.
struct TickIf: LabelStyle {
    let show: Bool
    init(_ show: Bool) { self.show = show }
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 5) {
            if show { configuration.icon }
            configuration.title
        }
    }
}

/// Summary pill above the results (space, kind, care).
struct FilterChip: View {
    let text: String
    var filled = false
    var body: some View {
        Text(text)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(filled ? .white : Color.kInk)
            .padding(.horizontal, 12).padding(.vertical, 7)
            .background(filled ? Color.kGreen : .white, in: Capsule())
            .overlay(Capsule().stroke(filled ? .clear : Color.kHairline))
    }
}

/// The small "Plant now" pill on a result card: secondary (lime) look, a tick once added.
struct SmallChipButton: ButtonStyle {
    var done = false
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            if done { Image(systemName: "checkmark") }
            configuration.label
        }
        .font(.system(size: 13, weight: .semibold))
        .foregroundStyle(Color.kGreen)
        .padding(.horizontal, 12).padding(.vertical, 6)
        .background(Color.kLime, in: Capsule())
        .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

#Preview("Questions") {
    FindPlantsView().previewEnvironment()
}

#Preview("Results") {
    NavigationStack {
        FindPlantsResults(space: SpaceStore.demo.spaces[0], kind: .anything, time: .fewDays)
    }
    .previewEnvironment()
}
