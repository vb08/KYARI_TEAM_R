// PlantInfoView.swift
// Plant profile page, based on Figma "Plant info". Opens full screen from a plant pin or a care card.
// Every value comes from the care dataset (plants.json). Anything the dataset leaves empty is not shown.
import SwiftUI

/// The plant page: a big picture on top, then a rounded panel with what the plant needs,
/// how it grows (our Blender renders) and what to watch for.
struct PlantInfoView: View {
    let plant: GardenPlant
    @Environment(PlantStore.self) private var store
    @Environment(Garden.self) private var garden
    @Environment(SpaceStore.self) private var spaces
    /// `dismiss` closes whatever presented this page; for a pushed page it goes back.
    @Environment(\.dismiss) private var dismiss
    /// Which growth stage the big picture shows. Starts at the usual, full-grown look.
    @State private var stage: GrowthStage = .established
    @State private var showMove = false
    @State private var confirmRemove = false

    var body: some View {
        // Care facts for this plant, if the dataset has it. `flatMap` turns "id or nil" into "plant or nil".
        let care = plant.dataId.flatMap(store.plant)

        ScrollView {
            VStack(spacing: 0) {
                hero(care: care)

                VStack(alignment: .leading, spacing: 18) {
                    title(care: care)

                    if let care {
                        needs(care)
                        growthStages(care)
                        textSection("Through the year", text: care.indiaSeasons)
                        textSection("Watch out for", text: care.commonPests)
                    } else {
                        Text("Care details for this plant are coming soon.")
                            .font(.system(size: 15))
                            .foregroundStyle(Color.kSubtle)
                    }
                }
                .padding(20)
                .padding(.bottom, 30)
                .frame(maxWidth: .infinity, alignment: .leading)
                // Only the top corners are rounded, so the panel looks like it slides over the picture.
                .background(Color.kBackground, in: UnevenRoundedRectangle(topLeadingRadius: 32, topTrailingRadius: 32))
                .offset(y: -32)
            }
        }
        .scrollIndicators(.hidden)
        .background(Color.kBackground)
        .ignoresSafeArea(edges: .top)          // let the picture run under the status bar
        .toolbar(.hidden, for: .navigationBar) // we draw our own back button
        // Plants the user added open on the stage they picked.
        .onAppear { if let s = plant.stage.flatMap(GrowthStage.init(rawValue:)) { stage = s } }
        .navigationBarBackButtonHidden()
        .sheet(isPresented: $showMove) {
            SpacePickerSheet(plant: care, selected: plant.space, title: "Move \(plant.name) to") { space in
                garden.moveToSpace(plant.id, space)
                showMove = false
            }
            .environment(store).environment(spaces)
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
        .overlay { if confirmRemove { removeCard } }
    }

    // MARK: Menu

    /// The round "..." button: move to another space, or remove (Figma "Plant profile / Plant menu").
    private var menu: some View {
        Menu {
            Button { showMove = true } label: { Label("Move to another space", systemImage: "sun.max") }
            Button(role: .destructive) { withAnimation { confirmRemove = true } } label: {
                Label("Remove plant", systemImage: "trash")
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color.kInk)
                .frame(width: 44, height: 44)
                .background(.white, in: Circle())
                .shadow(color: .black.opacity(0.08), radius: 4, y: 2)
        }
        .accessibilityLabel("Plant options")
    }

    /// "Remove Tulsi?" card over a dimmed page (Figma "Plant profile / Remove plant").
    private var removeCard: some View {
        ZStack {
            Color.black.opacity(0.35).ignoresSafeArea()
                .onTapGesture { withAnimation { confirmRemove = false } }
            VStack(spacing: 12) {
                PlantThumb(plant: plant, size: 64)
                Text("Remove \(plant.name)?").font(.heading(24)).foregroundStyle(Color.kInk)
                Text("Its photos, care history and journey will be removed. This can't be undone.")
                    .font(.system(size: 14)).foregroundStyle(Color.kSubtle).multilineTextAlignment(.center)
                HStack(spacing: 10) {
                    Button("Cancel") { withAnimation { confirmRemove = false } }
                        .buttonStyle(.secondary)
                    Button("Remove") {
                        garden.remove(plant.id)
                        dismiss()
                    }
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity).padding(.vertical, 12)
                    .background(Color(hex: 0xD93A2B), in: Capsule())
                }
                .padding(.top, 4)
            }
            .padding(20)
            .background(Color.kBackground, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .padding(.horizontal, 28)
            .transition(.scale(scale: 0.9).combined(with: .opacity))
        }
    }

    // MARK: Picture

    /// The selected growth stage of our Blender render, or the plant's photo if we have no render.
    private func hero(care: Plant?) -> some View {
        let render = care.flatMap { store.stageImage($0, stage) }

        return ZStack(alignment: .topLeading) {
            LinearGradient(colors: [Color(hex: 0xEDE6DA), Color(hex: 0xE2D9CB)], startPoint: .top, endPoint: .bottom)

            Group {
                if let render {
                    Image(uiImage: render).resizable().scaledToFit().padding(.top, 60).padding(.bottom, 36)
                } else {
                    PlantThumb(plant: plant, size: 220)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
            // `.id(stage)` makes SwiftUI treat each stage as a new picture, so it cross-fades when it changes.
            .id(stage)
            .transition(.opacity)

            Button { dismiss() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color.kInk)
                    .frame(width: 44, height: 44)
                    .background(.white, in: Circle())
                    .shadow(color: .black.opacity(0.08), radius: 4, y: 2)
            }
            .padding(.leading, 16)
            .padding(.top, 60)

            menu
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, 16)
                .padding(.top, 60)
        }
        .frame(height: 380)
    }

    // MARK: Title

    private func title(care: Plant?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(plant.name).font(.heading(34)).foregroundStyle(Color.kInk)
            if let care {
                Text(care.scientificName).font(.system(size: 14)).italic().foregroundStyle(Color.kSubtle)
                // Pet-safety chip (care.petNote) is hidden for now, by the user's call.
            }
        }
    }

    // MARK: What it needs

    /// Four short facts in a 2-column grid, then the longer ones full width (Figma "What it needs").
    private func needs(_ care: Plant) -> some View {
        // Two flexible columns that share the width equally.
        let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]

        return VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: "What it needs")

            LazyVGrid(columns: columns, spacing: 10) {
                InfoTile(icon: "sun.max", label: "Light", value: care.lightLevel)
                InfoTile(icon: "drop.fill", label: "Water", value: every(care.wateringEveryDays))
                InfoTile(icon: "humidity.fill", label: "Humidity", value: care.idealHumidityPct.isEmpty ? "" : "About \(care.idealHumidityPct)%")
                InfoTile(icon: "thermometer.medium", label: "Temperature", value: temperature(care))
            }

            InfoTile(icon: "sun.horizon", label: "Sun", note: care.directSunHours)
            InfoTile(icon: "cylinder", label: "Pot", note: care.pot)
            InfoTile(icon: "leaf", label: "Soil mix", note: care.soilMix)
            InfoTile(icon: "leaf.arrow.triangle.circlepath", label: "Feeding", note: care.fertilizer)
        }
    }

    private func every(_ days: String) -> String {
        days.isEmpty ? "" : "Every \(days) days"
    }

    private func temperature(_ care: Plant) -> String {
        guard !care.minTempC.isEmpty, !care.maxTempC.isEmpty else { return "" }
        return "\(care.minTempC) to \(care.maxTempC)°C"
    }

    // MARK: How it grows

    /// Small pictures of the four growth stages. Tapping one shows it in the big picture.
    private func growthStages(_ care: Plant) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: "How it grows")

            HStack(spacing: 8) {
                ForEach(GrowthStage.allCases) { option in
                    Button {
                        withAnimation(.easeInOut(duration: 0.25)) { stage = option }
                    } label: {
                        StageThumb(image: store.stageImage(care, option), title: option.title, selected: option == stage)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: Longer text

    /// A titled card for a free-text field. `@ViewBuilder` lets the function return nothing when the text is empty.
    @ViewBuilder
    private func textSection(_ title: String, text: String) -> some View {
        if !text.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(text: title)
                InfoTile(note: text)   // the section title already names it, so the tile has no label
            }
        }
    }
}

/// Bold heading used above each part of the page.
struct SectionTitle: View {
    let text: String

    var body: some View {
        Text(text).font(.heading(20)).foregroundStyle(Color.kInk).padding(.top, 4)
    }
}

/// White tile: small icon + label, then a big value and/or a longer note.
/// Hides itself when the dataset has nothing for it, so we never show an empty box.
struct InfoTile: View {
    var icon: String = ""
    var label: String = ""     // leave empty for a plain text card
    var value: String = ""
    var note: String = ""

    var body: some View {
        if !value.isEmpty || !note.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                if !label.isEmpty {
                    Label(label, systemImage: icon)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Color.kSubtle)
                }
                if !value.isEmpty {
                    Text(value).font(.system(size: 17, weight: .bold)).foregroundStyle(Color.kInk)
                }
                if !note.isEmpty {
                    Text(note).font(.system(size: 13.5)).foregroundStyle(Color.kInk.opacity(0.85))
                }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .padding(14)
            .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color.kHairline))
        }
    }
}

/// One growth-stage button: a small render with its name. Green border when selected.
struct StageThumb: View {
    let image: UIImage?
    let title: String
    let selected: Bool

    var body: some View {
        VStack(spacing: 6) {
            Group {
                if let image {
                    Image(uiImage: image).resizable().scaledToFit()
                } else {
                    Color.clear
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 86)
            .padding(4)
            .background(Color(hex: 0xEDE6DA), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(selected ? Color.kGreen : .clear, lineWidth: 2)
            )

            Text(title)
                .font(.system(size: 11, weight: selected ? .bold : .medium))
                .foregroundStyle(selected ? Color.kGreen : Color.kSubtle)
        }
    }
}

#Preview("Chinese Hibiscus") {
    NavigationStack {
        PlantInfoView(plant: Garden.demo.plant(named: "Chinese Hibiscus")!)
    }
    .previewEnvironment()
}

#Preview("No care data yet") {
    NavigationStack {
        PlantInfoView(plant: Garden.demo.plant(named: "Tulsi")!)
    }
    .previewEnvironment()
}
