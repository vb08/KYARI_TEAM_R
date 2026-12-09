// DiagnosisReportView.swift
// The leaf report (Figma "Diagnosis / Report (Money plant, full scroll)" 362:3758 and
// "Report (Tulsi, looks healthy)" 899:5540): photo on top, then a rounded sheet with
// plant + space, the answer, chips, "What we noticed", the possible causes and "What to do", Save / Retake.
//
// Where each line comes from (no text is made up here):
// - The answer and how sure: the on-device leaf model (LeafDiagnosis).
// - Causes, signs, steps, when to get help, sources: 02_Data/Kyari_causes_solutions.csv (Resources/leaf_causes.json).
// - "Common pests for <plant>": common_pests / pest_warning in the plant care dataset (plants.json).
// The Figma report also uses weather and the care log ("Dry air this week (45%)"). The app has neither on-device
// yet, so those lines are left out instead of invented.
import SwiftUI

struct DiagnosisReportView: View {
    let report: DiagnosisReport
    /// true when opened from "Past reports" (Done / Delete instead of Save / Retake).
    let isSaved: Bool
    var onSave: (DiagnosisReport) -> Void
    var onRetake: (() -> Void)?
    var onClose: () -> Void
    var onDelete: (() -> Void)? = nil

    @Environment(PlantStore.self) private var store
    @Environment(Garden.self) private var garden

    private var diagnosis: LeafDiagnosis { report.diagnosis }
    private var problem: LeafProblem { diagnosis.top.problem }
    private var causes: [LeafCause] { LeafCauses.causes(for: problem) }

    /// Care facts for the plant, when it is a dataset plant.
    private var care: Plant? {
        guard let id = report.plantID, let plant = garden.plants.first(where: { $0.id == id }),
              let dataId = plant.dataId else { return nil }
        return store.plant(dataId)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                photo
                sheet
                    .padding(.top, -28)   // the sheet overlaps the photo, as in Figma
            }
        }
        .ignoresSafeArea(edges: .top)
        .background(Color.kBackground)
        .overlay(alignment: .topLeading) {
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 17, weight: .semibold)).foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(.black.opacity(0.35), in: Circle())
            }
            .accessibilityLabel("Close")
            .padding(.leading, 16)
        }
    }

    private var photo: some View {
        Color.clear
            .frame(height: 320)
            .overlay {
                if let data = report.photo, let image = UIImage(data: data) {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    Color.kMint
                }
            }
            .clipped()
    }

    private var sheet: some View {
        VStack(alignment: .leading, spacing: 22) {
            title
            noticed
            if !causes.isEmpty { causesSection }
            plantPests
            sourcesLine
            buttons
        }
        .padding(.horizontal, 16)
        .padding(.top, 22)
        .padding(.bottom, 30)
        .background(Color.kBackground, in: UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28))
    }

    // MARK: Title

    private var title: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let name = report.plantName {
                Text(report.space.map { "\(name) (\($0))" } ?? name)
                    .font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.kSubtle)
            }
            Text(diagnosis.isSure ? problem.headline : "Maybe \(problem.headline.lowercased())")
                .font(.heading(28)).foregroundStyle(Color.kInk)
            HStack(spacing: 8) {
                Chip(symbol: problem.symbol, text: problem == .healthy ? "No problems found" : problem.rawValue,
                     style: problem == .healthy ? .good : .warn)
                Chip(symbol: nil, text: dateText, style: .plain)
            }
        }
    }

    private var dateText: String {
        Calendar.current.isDateInToday(report.date)
            ? "Checked today"
            : "Report from \(report.date.formatted(.dateTime.day().month(.abbreviated)))"
    }

    // MARK: What we noticed (the model's answer, in plain words)

    private var noticed: some View {
        Section(title: "What we noticed") {
            Row(symbol: problem.symbol, tint: problem == .healthy ? .kGreen : .kSoilText,
                text: "Our leaf check says \(problem.rawValue.lowercased()) (\(percent(diagnosis.top.confidence)) sure)")
            if let second = diagnosis.second, !diagnosis.isSure {
                Row(symbol: "questionmark.circle", tint: .kSubtle,
                    text: "Not sure: it could also be \(second.problem.rawValue.lowercased()) (\(percent(second.confidence)))")
            }
            if problem.isWeakClass {
                Row(symbol: "info.circle", tint: .kSubtle,
                    text: "\(problem.rawValue) is hard for our leaf check to spot. Compare your leaf with the signs below.")
            }
            Row(symbol: "lock.shield", tint: .kSubtle, text: "Checked on this phone. The photo was not uploaded.")
        }
    }

    private func percent(_ value: Double) -> String { "\(Int((value * 100).rounded()))%" }

    // MARK: Causes and steps (Kyari_causes_solutions.csv)

    private var causesSection: some View {
        Section(title: problem == .healthy ? "Keep it healthy" : (causes.count > 1 ? "What it could be" : "What to do")) {
            ForEach(Array(causes.enumerated()), id: \.element.id) { index, cause in
                CauseBlock(number: causes.count > 1 ? index + 1 : nil, cause: cause, showName: problem != .healthy)
            }
        }
    }

    /// The plant's own pest facts from the care dataset, when the answer is about insects.
    @ViewBuilder private var plantPests: some View {
        if let care, problem == .visiblePests || problem == .insectChewing,
           !care.commonPests.isEmpty || !care.pestWarning.isEmpty {
            Section(title: "Common pests for \(care.commonName)") {
                if !care.commonPests.isEmpty { Row(symbol: "ant", tint: .kSoilText, text: care.commonPests) }
                if !care.pestWarning.isEmpty { Row(symbol: "exclamationmark.triangle", tint: .kSoilText, text: care.pestWarning) }
            }
        }
    }

    /// Short list of the sites the steps come from, as links.
    @ViewBuilder private var sourcesLine: some View {
        let urls = causes.flatMap { $0.sources.split(separator: ";") }
            .compactMap { URL(string: $0.trimmingCharacters(in: .whitespaces)) }
            .filter { $0.host != nil }
        let unique = urls.reduce(into: [URL]()) { list, url in if !list.contains(where: { $0.host == url.host }) { list.append(url) } }
        if !unique.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text("Sources").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.kSubtle)
                ForEach(unique, id: \.self) { url in
                    Link(url.host(percentEncoded: false) ?? url.absoluteString, destination: url)
                        .font(.system(size: 13)).foregroundStyle(Color.kGreen)
                }
            }
        }
    }

    // MARK: Buttons

    @ViewBuilder private var buttons: some View {
        VStack(spacing: 12) {
            if isSaved {
                Button("Done", action: onClose).buttonStyle(.primary)
                if let onDelete {
                    Button("Delete report", role: .destructive, action: onDelete).font(.system(size: 15, weight: .semibold))
                }
            } else {
                Button("Save report") { onSave(report) }.buttonStyle(.primary)
                if let onRetake {
                    Button("Retake photo", action: onRetake)
                        .font(.system(size: 15, weight: .semibold)).foregroundStyle(Color.kGreen)
                }
            }
        }
        .padding(.top, 4)
    }
}

// MARK: - Parts

/// White rounded card with a heading above it (Figma "What we noticed" etc.).
private struct Section<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.heading(20)).foregroundStyle(Color.kInk)
            VStack(alignment: .leading, spacing: 12) { content }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.white, in: RoundedRectangle(cornerRadius: 18))
                .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.kHairline))
        }
    }
}

private struct Row: View {
    let symbol: String
    let tint: Color
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: symbol).foregroundStyle(tint).frame(width: 20)
            Text(text).font(.system(size: 15)).foregroundStyle(Color.kInk).fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// One cause from the table: its name, what to look for, first steps, and the later steps if any.
private struct CauseBlock: View {
    let number: Int?
    let cause: LeafCause
    let showName: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            if let number {
                Text("\(number)")
                    .font(.system(size: 13, weight: .bold)).foregroundStyle(Color.kGreen)
                    .frame(width: 24, height: 24)
                    .background(Color.kDoneTint, in: Circle())
            }
            VStack(alignment: .leading, spacing: 6) {
                if showName {
                    Text(cause.cause).font(.system(size: 15, weight: .bold)).foregroundStyle(Color.kInk)
                }
                line("Look for", cause.signsToCheck)
                line("First", cause.firstSteps)
                line("If it continues", cause.ifItContinues)
                line("Get help", cause.whenToGetHelp)
            }
        }
    }

    @ViewBuilder private func line(_ label: String, _ text: String) -> some View {
        if !text.isEmpty {
            (Text(label + ": ").bold() + Text(text))
                .font(.system(size: 14)).foregroundStyle(Color.kInk)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct Chip: View {
    enum Style { case good, warn, plain }
    let symbol: String?
    let text: String
    let style: Style

    var body: some View {
        HStack(spacing: 4) {
            if let symbol { Image(systemName: symbol).font(.system(size: 11)) }
            Text(text).font(.system(size: 13, weight: .semibold))
        }
        .foregroundStyle(style == .good ? Color.kGreen : style == .warn ? Color.kSoilText : Color.kSubtle)
        .padding(.horizontal, 10).padding(.vertical, 5)
        .background(style == .good ? Color.kDoneTint : style == .warn ? Color.kSoilChip : Color.kHairline, in: Capsule())
    }
}

#if DEBUG
#Preview("Report, leaf spot") {
    DiagnosisReportView(
        report: DiagnosisReport(plantID: nil, plantName: "Money plant", space: "Balcony",
                                diagnosis: LeafDiagnosis(guesses: [LeafGuess(problem: .leafSpot, confidence: 0.55),
                                                                   LeafGuess(problem: .insectChewing, confidence: 0.3)]),
                                photo: nil),
        isSaved: false, onSave: { _ in }, onRetake: {}, onClose: {})
    .previewEnvironment()
}
#endif
