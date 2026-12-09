// LeafProblem.swift
// The leaf model's 14 classes and the sourced causes / first steps for each.
// Class names are the model's labels word for word (leaf_labels.txt, same order).
// Causes come from 02_Data/Kyari_causes_solutions.csv, copied into Resources/leaf_causes.json by
// tools/import_leaf_causes.py. The app never writes its own advice: every line on the report is from that table.
import Foundation

/// One leaf-model class. The raw value is the model's label, so Vision's answer maps straight onto it.
enum LeafProblem: String, CaseIterable, Codable, Identifiable {
    case downyMildew = "Downy mildew"
    case healthy = "Healthy"
    case insectChewing = "Insect chewing damage"
    case leafBlight = "Leaf blight"
    case leafCurl = "Leaf curl"
    case leafSpot = "Leaf spot"
    case mosaicVirus = "Mosaic virus"
    case notALeaf = "Not a leaf or unclear"
    case powderyMildew = "Powdery mildew"
    case rotAndWilt = "Rot and wilt"
    case rust = "Rust"
    case scorch = "Scorch and dry leaf"
    case visiblePests = "Visible pests"
    case yellowing = "Yellowing"

    var id: String { rawValue }

    /// Report heading, e.g. "Looks healthy" or "Leaf spot".
    var headline: String { self == .healthy ? "Looks healthy" : rawValue }

    /// Classes the model is known to be weak on (outside recall under 50%, run 2 B, 8 Dec diagnostics).
    /// The report says so, and asks the user to check the signs themselves.
    var isWeakClass: Bool { self == .yellowing || self == .rotAndWilt || self == .scorch }

    /// SF Symbol for the chip and the "noticed" rows.
    var symbol: String {
        switch self {
        case .healthy: "checkmark.circle.fill"
        case .visiblePests, .insectChewing: "ant.fill"
        case .notALeaf: "camera.fill"
        default: "exclamationmark.circle.fill"
        }
    }
}

/// One row of Kyari_causes_solutions.csv.
struct LeafCause: Codable, Hashable, Identifiable {
    let problemClass: String
    let cause: String
    let signsToCheck: String
    let firstSteps: String
    let ifItContinues: String
    let whenToGetHelp: String
    let sources: String
    let note: String

    var id: String { problemClass + "|" + cause }

    enum CodingKeys: String, CodingKey {
        case problemClass = "class", cause, signsToCheck = "signs_to_check", firstSteps = "first_steps"
        case ifItContinues = "if_it_continues", whenToGetHelp = "when_to_give_up_or_get_help", sources, note
    }
}

/// Loads leaf_causes.json once and hands out the causes for a class.
enum LeafCauses {
    static let all: [LeafCause] = {
        guard let url = Bundle.main.url(forResource: "leaf_causes", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let list = try? JSONDecoder().decode([LeafCause].self, from: data) else { return [] }
        return list
    }()

    static func causes(for problem: LeafProblem) -> [LeafCause] {
        all.filter { $0.problemClass == problem.rawValue }
    }
}
