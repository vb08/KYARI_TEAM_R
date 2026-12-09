// AddSpaceView.swift
// "Add a space" (Figma 999:5560): a name the way the user says it at home, the kind of place,
// and which side the sun comes from. Continue goes to SpaceSunView, where the direction fills in a first guess.
import SwiftUI

struct AddSpaceView: View {
    @State var type: SpaceType
    let plant: Plant?
    var photo: UIImage? = nil
    var onDone: (String) -> Void

    @Environment(SpaceStore.self) private var spaces
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var facing: Facing?
    @State private var notSure = false
    @State private var showSun = false

    private var trimmed: String { name.trimmingCharacters(in: .whitespaces) }
    private var nameTaken: Bool { !trimmed.isEmpty && !spaces.isNameFree(trimmed) }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    BackButton { dismiss() }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Add a space").font(.heading(28)).foregroundStyle(Color.kInk)
                        Text("Name it the way you would say it at home.")
                            .font(.system(size: 14)).foregroundStyle(Color.kSubtle)
                    }

                    GroupLabel("Name")
                    TextField("e.g. Front balcony", text: $name)
                        .font(.system(size: 16))
                        .padding(14)
                        .cardStyle()
                    if nameTaken {
                        Text("You already have a space called \(trimmed).")
                            .font(.system(size: 13)).foregroundStyle(Color(hex: 0xC2410C))
                    }

                    GroupLabel("Type")
                    SpaceTypeGrid(selected: type) { picked in
                        // Rename only if the user kept our suggested name; never overwrite what they typed.
                        let keptDefault = name.isEmpty || name == spaces.freeName(for: type)
                        type = picked
                        if keptDefault { name = spaces.freeName(for: type) }
                    }

                    GroupLabel("Which side does the sun come from?")
                    Text("East gets morning sun, west gets afternoon sun. We use this to fill in the next step.")
                        .font(.system(size: 13)).foregroundStyle(Color.kSubtle)
                    directionGrid

                    Text("Next, tell us how much sun it gets.")
                        .font(.system(size: 13)).foregroundStyle(Color.kSubtle)
                }
                .padding(18)
            }

            // A direction (or "Not sure") must be picked, so the next step has something to start from.
            PrimaryButton(title: "Continue", enabled: !trimmed.isEmpty && !nameTaken && (facing != nil || notSure)) {
                showSun = true
            }
                .padding(18)
        }
        .background(Color.kBackground)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { if name.isEmpty { name = spaces.freeName(for: type) } }
        .navigationDestination(isPresented: $showSun) {
            SpaceSunView(name: trimmed, type: type, facing: facing, plant: plant, photo: photo, onDone: onDone)
        }
    }

    /// Eight directions and "Not sure", three to a row (Figma pill grid).
    private var directionGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
            ForEach(Facing.allCases) { direction in
                Pill(title: direction.title, isOn: facing == direction) { facing = direction; notSure = false }
            }
            Pill(title: "Not sure", isOn: notSure) { notSure = true; facing = nil }
        }
    }
}

/// Rounded pill button; green when picked.
struct Pill: View {
    let title: String
    let isOn: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .lineLimit(1).minimumScaleFactor(0.85)
                .foregroundStyle(isOn ? .white : Color.kInk)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10).padding(.horizontal, 6)
                .background(isOn ? Color.kGreen : .white, in: Capsule())
                .overlay(Capsule().stroke(isOn ? .clear : Color.kHairline))
        }
        .buttonStyle(.plain)
    }
}

/// Round white back button, as on the Figma screens.
struct BackButton: View {
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "chevron.left")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color.kInk)
                .frame(width: 42, height: 42)
                .background(.white, in: Circle())
                .shadow(color: .black.opacity(0.06), radius: 6, y: 2)
        }
        .buttonStyle(.plain)
    }
}

/// Full-width green button; grey when it can't be used yet.
struct PrimaryButton: View {
    let title: String
    var enabled = true
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .foregroundStyle(.white)
                .background(enabled ? Color.kGreen : Color.kSubtle.opacity(0.4), in: Capsule())
        }
        .disabled(!enabled)
    }
}

#if DEBUG
#Preview("Add a space") {
    NavigationStack {
        AddSpaceView(type: .terrace, plant: nil, onDone: { _ in })
    }
    .previewEnvironment()
}
#endif
