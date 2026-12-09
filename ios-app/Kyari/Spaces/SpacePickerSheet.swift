// SpacePickerSheet.swift
// "Where does it grow?" (Figma 476:4340). Opens from the Space row on the save screen.
// Lists the user's spaces with how well each suits this plant, and the kinds of space they can add.
// Adding one goes: AddSpaceView (name, type, direction) -> SpaceSunView (sun times, kind of light)
// -> SunResultView (hours and fit; Done saves the space).
import SwiftUI

struct SpacePickerSheet: View {
    /// The plant being saved; nil when the user typed their own name (then we can't judge the fit).
    let plant: Plant?
    let selected: String?
    /// "Where does it grow?" when saving; "Move Tulsi to" from the plant page menu (Figma 400:4122).
    var title = "Where does it grow?"
    /// The photo just taken, shown on the sun result next to the plant.
    var photo: UIImage? = nil
    /// Called with the chosen space's name, also right after a new space is made.
    var onPick: (String) -> Void

    @Environment(SpaceStore.self) private var spaces
    /// Set when a type tile is tapped; pushes "Add a space" with that type picked.
    @State private var newType: SpaceType?

    var body: some View {
        // The sheet has its own NavigationStack so "Add a space" and the light screen push inside it.
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    header
                    if !spaces.spaces.isEmpty {
                        GroupLabel("Your spaces")
                        yourSpaces
                    }
                    GroupLabel(spaces.spaces.isEmpty ? "Add your first space" : "New space")
                    SpaceTypeGrid(selected: nil, hint: hint(for:)) { newType = $0 }
                }
                .padding(18)
            }
            .background(Color.kBackground)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(item: $newType) { type in
                AddSpaceView(type: type, plant: plant, photo: photo, onDone: onPick)
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.heading(26)).foregroundStyle(Color.kInk)
            if let plant, !plant.lightLevel.isEmpty {
                Text("\(plant.commonName) likes \(plant.lightLevel.lowercased()) light")
                    .font(.system(size: 14)).foregroundStyle(Color.kSubtle)
            }
        }
        .padding(.top, 10)
    }

    private var yourSpaces: some View {
        VStack(spacing: 0) {
            ForEach(spaces.spaces) { space in
                Button { onPick(space.name) } label: { row(space) }
                    .buttonStyle(.plain)
                if space.id != spaces.spaces.last?.id { Divider().padding(.leading, 66) }
            }
        }
        .cardStyle()
    }

    private func row(_ space: Space) -> some View {
        let fit = plant.flatMap { PlantFit.of($0, in: space) }
        return HStack(spacing: 12) {
            SpaceIcon(type: space.type, size: 42)
            VStack(alignment: .leading, spacing: 2) {
                Text(space.name).font(.system(size: 16, weight: .semibold)).foregroundStyle(Color.kInk)
                // With a known plant, say how well it fits; otherwise describe the light.
                Text(fit.map { "\($0.text), \(space.lightSummary.lowercased())" } ?? space.lightSummary)
                    .font(.system(size: 13))
                    .foregroundStyle(fit?.color ?? Color.kSubtle)
            }
            Spacer()
            Image(systemName: space.name == selected ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 22))
                .foregroundStyle(space.name == selected ? Color.kGreen : Color.kHairline)
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .contentShape(Rectangle())   // the whole row is tappable, not just the text
    }

    /// "Usually good" under each new-space tile, from the light that kind of place usually gets.
    private func hint(for type: SpaceType) -> (String, Color)? {
        guard let plant else { return nil }
        // Sunny places suit morning-sun plants only when they face east, so we can't say yet.
        if type.usualLight == .direct, plant.directSunHours.lowercased().contains("morning sun") {
            return ("Depends on direction", Color(hex: 0xB86E00))
        }
        // Sunny kinds of place are judged with a typical midday stretch; others with no direct sun.
        let windows = type.usualLight == .direct ? [SunWindow(start: 10, end: 14)] : []
        guard let fit = PlantFit.of(plant, light: type.usualLight, windows: windows) else { return nil }
        switch fit.verdict {
        case .good: return ("Usually good", fit.color)
        case .okay: return ("Can work", fit.color)
        case .poor: return (type.usualLight == .direct ? "Usually too sunny" : "Usually too dark", fit.color)
        }
    }
}

// MARK: - Shared pieces

/// Small grey label above a group, e.g. "Your spaces".
struct GroupLabel: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text).font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.kSubtle)
            .padding(.top, 4)
    }
}

/// The type's icon on a pale green tile.
struct SpaceIcon: View {
    let type: SpaceType
    var size: CGFloat = 42

    var body: some View {
        Image(systemName: type.icon)
            .font(.system(size: size * 0.42))
            .foregroundStyle(Color.kGreen)
            .frame(width: size, height: size)
            .background(Color.kMint, in: RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
    }
}

/// Three-column grid of space types. Used by the picker (with fit hints) and by "Add a space" (selectable).
struct SpaceTypeGrid: View {
    let selected: SpaceType?
    /// Optional line under each tile and its colour.
    var hint: (SpaceType) -> (String, Color)? = { _ in nil }
    var onTap: (SpaceType) -> Void

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 3)

    var body: some View {
        LazyVGrid(columns: columns, spacing: 10) {
            ForEach(SpaceType.allCases) { type in
                Button { onTap(type) } label: { tile(type) }
                    .buttonStyle(.plain)
            }
        }
    }

    private func tile(_ type: SpaceType) -> some View {
        let isSelected = type == selected
        let line = hint(type)
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: type.icon).font(.system(size: 18)).foregroundStyle(Color.kInk)
                Spacer()
                if isSelected { Image(systemName: "checkmark").font(.system(size: 14, weight: .bold)).foregroundStyle(Color.kGreen) }
            }
            Text(type.title).font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.kInk)
                .lineLimit(2).minimumScaleFactor(0.85)
            Text(line?.0 ?? (type.isIndoor ? "Indoor" : "Outdoor"))
                .font(.system(size: 11.5, weight: line == nil ? .regular : .semibold))
                .foregroundStyle(line?.1 ?? Color.kSubtle)
        }
        .frame(maxWidth: .infinity, minHeight: 78, alignment: .topLeading)
        .padding(12)
        .background(.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
            .stroke(isSelected ? Color.kGreen : Color.kHairline, lineWidth: isSelected ? 2 : 1))
    }
}

extension View {
    /// White rounded card with a hairline border, as on the save screen.
    func cardStyle() -> some View {
        background(.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.kHairline))
    }
}

#if DEBUG
#Preview("Where does it grow?") {
    SpacePickerSheet(plant: PlantStore().plants.first { $0.commonName == "Jade Plant" },
                     selected: "Balcony", onPick: { _ in })
        .previewEnvironment()
}

#Preview("First space") {
    SpacePickerSheet(plant: nil, selected: nil, onPick: { _ in })
        .environment(SpaceStore(spaces: []))
        .previewEnvironment()
}
#endif
