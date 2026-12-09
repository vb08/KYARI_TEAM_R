// DiagnosisView.swift
// The Diagnosis tab (Figma "Diagnosis / Start", node 984:5536, file RdQXQvjdKrBxHoj7N0pNI7):
// title + "Pick a plant, then take a close photo.", search, "Not diagnosed in a while" cards,
// "All plants" with space chips and a 3-column grid (2 rows, then "Show N more plants"), "Past reports".
// New users see the mascot header instead (Figma "First plant / Diagnosis" 595:5336 and "(empty)" 604:5304):
// an empty garden gets "Nothing to check yet" + "Add your first plant", which opens the same
// Add plant / identify flow as Home and My Garden. "Not in my garden" checks a leaf without picking a plant.
// Picking a plant opens DiagnoseFlow (camera -> analysing -> report), which runs the on-device leaf model.
import SwiftUI

/// Which plant the next check is for. nil plant = "a leaf, no plant picked" (empty garden).
struct DiagnoseTarget: Identifiable {
    let id = UUID()
    let plant: GardenPlant?
}

struct DiagnosisView: View {
    @Environment(Garden.self) private var garden
    @Environment(PlantStore.self) private var store
    @Environment(ShellModel.self) private var shell
    @State private var history = DiagnosisHistory.loadSaved()
    @State private var search = ""
    @State private var space: String?          // nil = All
    @State private var showAll = false         // "Show N more plants"
    @State private var target: DiagnoseTarget?
    @State private var openReport: DiagnosisReport?

    /// Figma shows 2 rows of 3 before "Show more" (Hick's law note in the UI/UX viva doc).
    private let firstRows = 6

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                if isNewUser { mascotHeader } else { header }
                if garden.plants.isEmpty {
                    emptyGarden
                } else {
                    searchField
                    if search.isEmpty { notChecked }
                    allPlants
                }
                if !history.reports.isEmpty && search.isEmpty { pastReports }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.immediately)
        .background(Color.kBackground)
        .fullScreenCover(item: $target) { target in
            DiagnoseFlow(plant: target.plant, history: history)
                .environment(store).environment(garden)
        }
        .fullScreenCover(item: $openReport) { report in
            DiagnosisReportView(report: report, isSaved: true,
                                onSave: { _ in }, onRetake: nil, onClose: { openReport = nil },
                                onDelete: { history.remove(report.id); openReport = nil })
                .environment(store).environment(garden)
        }
    }

    /// No plants, or the first plant and no reports yet: the Figma "First plant" screens with the mascot.
    private var isNewUser: Bool { garden.plants.count <= 1 && history.reports.isEmpty }

    // MARK: Sections

    /// Title over the hills with the mascot holding a magnifier (same art and positions as Home's header).
    private var mascotHeader: some View {
        ZStack(alignment: .topLeading) {
            HomeHeaderArt(relaxed: false)
                .overlay(alignment: .topTrailing) {
                    // Figma "Magnifier" (x 309, y 162, 46 pt) in the mascot's paw.
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 30, weight: .heavy))
                        .foregroundStyle(Color(hex: 0xB8772B))
                        .frame(width: 46, height: 46)
                        .padding(.top, 162 - 62)
                        .padding(.trailing, 402 - 309 - 46)
                }
                .padding(.horizontal, -16)   // the hills run edge to edge
            VStack(alignment: .leading, spacing: 4) {
                Text("Diagnosis").font(.heading(34)).foregroundStyle(Color.kInk)
                Text("Pick a plant, then take\na close photo.")
                    .font(.system(size: 15)).foregroundStyle(Color.kSubtle)
            }
            .padding(.top, 34)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .topTrailing) { ProfileButton().padding(.top, -10) }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Diagnosis").font(.heading(34)).foregroundStyle(Color.kInk)
            Text("Pick a plant, then take a close photo.")
                .font(.system(size: 15)).foregroundStyle(Color.kSubtle)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 34)
        .overlay(alignment: .topTrailing) { ProfileButton().padding(.top, -10) }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(Color.kSubtle)
            TextField("Search your plants", text: $search)
                .font(.system(size: 15))
                .autocorrectionDisabled()
        }
        .padding(.horizontal, 14).padding(.vertical, 11)
        .background(.white, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.kHairline))
    }

    /// Plants never checked first, then the longest ago. Only plants not checked in the last 14 days.
    private var stalePlants: [GardenPlant] {
        let cutoff = Calendar.current.date(byAdding: .day, value: -14, to: .now) ?? .now
        return garden.plants
            .filter { (history.lastChecked($0.id) ?? .distantPast) < cutoff }
            .sorted { (history.lastChecked($0.id) ?? .distantPast) < (history.lastChecked($1.id) ?? .distantPast) }
    }

    @ViewBuilder private var notChecked: some View {
        let plants = stalePlants
        if !plants.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("Not diagnosed in a while").font(.heading(20)).foregroundStyle(Color.kInk)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(plants) { plant in
                            StaleCard(plant: plant, badge: badge(for: plant)) { target = DiagnoseTarget(plant: plant) }
                        }
                    }
                    .padding(.vertical, 2)
                }
                .scrollClipDisabled()
            }
        }
    }

    private func badge(for plant: GardenPlant) -> String {
        guard let last = history.lastChecked(plant.id) else { return "Never" }
        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: last),
                                                   to: Calendar.current.startOfDay(for: .now)).day ?? 0
        return days == 1 ? "1 day ago" : "\(days) days ago"
    }

    /// Spaces in the order they first appear, with plant counts, for the chips.
    private var spaceCounts: [(name: String, count: Int)] {
        var order: [String] = []
        var counts: [String: Int] = [:]
        for plant in garden.plants {
            guard let s = plant.space, !s.isEmpty else { continue }
            if counts[s] == nil { order.append(s) }
            counts[s, default: 0] += 1
        }
        return order.map { ($0, counts[$0]!) }
    }

    private var filtered: [GardenPlant] {
        garden.plants.filter { plant in
            (space == nil || plant.space == space) &&
            (search.isEmpty || plant.name.localizedCaseInsensitiveContains(search))
        }
    }

    private var allPlants: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(search.isEmpty ? "All plants" : "Results").font(.heading(20)).foregroundStyle(Color.kInk)
            if search.isEmpty && !spaceCounts.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        SpaceChip(text: "All (\(garden.plants.count))", isOn: space == nil) { space = nil }
                        ForEach(spaceCounts, id: \.name) { item in
                            SpaceChip(text: "\(item.name) (\(item.count))", isOn: space == item.name) { space = item.name }
                        }
                    }
                }
                .scrollClipDisabled()
            }
            let list = filtered
            let shown = (showAll || !search.isEmpty) ? list : Array(list.prefix(firstRows))
            if list.isEmpty {
                Text("No plants match.").font(.system(size: 15)).foregroundStyle(Color.kSubtle)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 16) {
                ForEach(shown) { plant in
                    Button { target = DiagnoseTarget(plant: plant) } label: {
                        VStack(spacing: 6) {
                            PlantThumb(plant: plant, size: 86)
                            Text(plant.name)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Color.kInk)
                                .lineLimit(1).minimumScaleFactor(0.8)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Check \(plant.name)")
                }
                if search.isEmpty && space == nil {
                    Button { target = DiagnoseTarget(plant: nil) } label: {
                        VStack(spacing: 6) {
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 26, weight: .semibold)).foregroundStyle(Color.kSubtle)
                                .frame(width: 86, height: 86)
                                .overlay(Circle().stroke(Color.kSubtle, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
                            Text("Not in my garden")
                                .font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.kInk)
                                .lineLimit(1).minimumScaleFactor(0.8)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            if search.isEmpty && list.count > firstRows {
                Button(showAll ? "Show fewer plants" : "Show \(list.count - firstRows) more plants") {
                    withAnimation { showAll.toggle() }
                }
                .buttonStyle(.secondary)
            }
        }
    }

    /// Figma "First plant / Diagnosis (empty)": nothing to check until a plant is added (by photo or by name).
    private var emptyGarden: some View {
        VStack(spacing: 10) {
            Image("home_empty_pot").resizable().scaledToFit()   // the asset has its own peach square
                .frame(width: 80, height: 80)
            Text("Nothing to check yet").font(.heading(24)).foregroundStyle(Color.kInk)
            Text("Add a plant first, then check it here when a leaf looks off.")
                .font(.system(size: 15)).foregroundStyle(Color.kSubtle).multilineTextAlignment(.center)
            Button { shell.addPlant() } label: { Label("Add your first plant", systemImage: "plus") }
                .buttonStyle(.primary).padding(.top, 6)
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(.white, in: RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).stroke(Color.kHairline))
    }

    private var pastReports: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Past reports").font(.heading(20)).foregroundStyle(Color.kInk)
            VStack(spacing: 0) {
                ForEach(Array(history.newestFirst.prefix(10).enumerated()), id: \.element.id) { index, report in
                    if index > 0 { Divider().overlay(Color.kHairline).padding(.leading, 70) }
                    Button { openReport = report } label: { PastReportRow(report: report) }
                        .buttonStyle(.plain)
                }
            }
            .background(.white, in: RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.kHairline))
        }
    }
}

// MARK: - Small parts

/// White card in "Not diagnosed in a while": badge, round photo, name, "Check now".
private struct StaleCard: View {
    let plant: GardenPlant
    let badge: String
    let onCheck: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            Text(badge)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Color.kSoilText)
                .padding(.horizontal, 8).padding(.vertical, 3)
                .background(Color.kSoilChip, in: Capsule())
                .frame(maxWidth: .infinity, alignment: .trailing)
            PlantThumb(plant: plant, size: 72)
            Text(plant.name).font(.system(size: 15, weight: .bold)).foregroundStyle(Color.kInk).lineLimit(1)
            Button("Check now", action: onCheck)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color.kGreen)
                .frame(maxWidth: .infinity).padding(.vertical, 7)
                .background(Color.kDoneTint, in: Capsule())
        }
        .padding(10)
        .frame(width: 140)
        .background(.white, in: RoundedRectangle(cornerRadius: 20))
    }
}

private struct SpaceChip: View {
    let text: String
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(text)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(isOn ? .white : Color.kInk)
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(isOn ? Color.kGreen : .white, in: Capsule())
                .overlay(Capsule().stroke(isOn ? .clear : Color.kHairline))
        }
        .buttonStyle(.plain)
    }
}

private struct PastReportRow: View {
    let report: DiagnosisReport

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if let data = report.photo, let image = UIImage(data: data) {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    Color.kMint
                }
            }
            .frame(width: 46, height: 46)
            .clipShape(Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text("\(report.plantName ?? "Leaf check") (\(report.date.formatted(.dateTime.day().month(.abbreviated))))")
                    .font(.system(size: 15, weight: .semibold)).foregroundStyle(Color.kInk).lineLimit(1)
                Text(report.diagnosis.top.problem.headline)
                    .font(.system(size: 13)).foregroundStyle(Color.kSubtle)
            }
            Spacer()
            Text("View").font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.kGreen)
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}

#if DEBUG
#Preview("Diagnosis") {
    DiagnosisView().previewEnvironment()
}
#endif
