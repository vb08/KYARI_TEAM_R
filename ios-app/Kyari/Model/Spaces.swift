// Spaces.swift
// The places where the user's plants grow ("Balcony", "Bedroom window"...), saved on the phone (spaces.json).
// The user describes the light themselves: which side the sun comes from, when the sun is on the spot
// on a clear day (a time range), and what kind of light it is. We do not calculate sun hours; the user
// knows their space better than a sun-path formula that can't see the trees or buildings in front of it.
// PlantFit compares a space with a plant's light_level from the care dataset.
import SwiftUI

/// The kind of place. Picked on "Add a space" (Figma 612:5417).
enum SpaceType: String, Codable, CaseIterable, Identifiable {
    case balcony, terrace, frontYard, windowSill, bedroom, livingRoom, kitchen
    var id: String { rawValue }

    var title: String {
        switch self {
        case .balcony: "Balcony"
        case .terrace: "Terrace"
        case .frontYard: "Front yard"
        case .windowSill: "Window sill"
        case .bedroom: "Bedroom"
        case .livingRoom: "Living room"
        case .kitchen: "Kitchen"
        }
    }

    var icon: String {
        switch self {
        case .balcony: "sun.max"
        case .terrace: "building.2"
        case .frontYard: "house"
        case .windowSill: "window.vertical.closed"
        case .bedroom: "bed.double"
        case .livingRoom: "sofa"
        case .kitchen: "fork.knife"
        }
    }

    var isIndoor: Bool { [.windowSill, .bedroom, .livingRoom, .kitchen].contains(self) }

    /// The light this kind of place usually gets, only used for the "Usually good" hint
    /// before the user has set the space up.
    var usualLight: LightType {
        switch self {
        case .balcony, .terrace, .frontYard: .direct
        case .windowSill: .brightIndirect
        case .bedroom, .livingRoom, .kitchen: .filtered
        }
    }
}

/// Which side the sun comes from (looking out of the window or off the balcony edge).
/// Picked on "Add a space" (Figma 999:5560); nil means "Not sure".
enum Facing: String, Codable, CaseIterable, Identifiable {
    case north, northEast, east, southEast, south, southWest, west, northWest
    var id: String { rawValue }

    var title: String {
        switch self {
        case .north: "North"
        case .northEast: "North-east"
        case .east: "East"
        case .southEast: "South-east"
        case .south: "South"
        case .southWest: "South-west"
        case .west: "West"
        case .northWest: "North-west"
        }
    }

    /// A first guess at when the sun is on the spot on a clear day, as 24-hour clock hours.
    /// Only a starting point for the slider; the user drags it to what they see.
    /// Values from the coordinator's spec (hub message 2026-12-08 20:45). The usual sun path for India;
    /// in south India the midday sun is in the north for part of summer, so the user's range always wins.
    /// North gets no starting range (usually little direct sun).
    var suggestedWindow: SunWindow? {
        switch self {
        case .north: nil
        case .northEast, .east: SunWindow(start: 7, end: 12)
        case .southEast: SunWindow(start: 8, end: 13)
        case .south: SunWindow(start: 9, end: 16)
        case .southWest, .west, .northWest: SunWindow(start: 13, end: 18)
        }
    }
}

/// What kind of light reaches the plants (Figma 999:5625). Each one lines up with the dataset's light_level words.
/// The fourth option differs from Figma's "Blocked": it names how dim the spot is, not what blocks the sun,
/// because a wall can block the sun and still leave a bright spot.
enum LightType: String, Codable, CaseIterable, Identifiable {
    case direct, brightIndirect, filtered, shade
    var id: String { rawValue }

    var title: String {
        switch self {
        case .direct: "Direct sun"
        case .brightIndirect: "Bright, no direct sun"
        case .filtered: "Filtered"
        case .shade: "Shade or dim"
        }
    }

    var subtitle: String {
        switch self {
        case .direct: "Sun falls straight on the plants"
        case .brightIndirect: "Open sky, but no sun patch on the plants"
        case .filtered: "Through a shade net, curtain or tree"
        case .shade: "Deep in a room, or a roof or wall blocks the sky"
        }
    }
}

/// One stretch of direct sun on a clear day, in hours on a 24-hour clock (9.5 = 9:30 am).
struct SunWindow: Codable, Hashable, Identifiable {
    var id = UUID()
    var start: Double
    var end: Double

    var hours: Double { max(0, end - start) }

    /// The slider runs from 6 am to 6 pm, in whole-hour steps.
    static let day: ClosedRange<Double> = 6...18

    /// "9 am to 4 pm"
    var label: String { "\(Self.clock(start)) to \(Self.clock(end))" }

    /// 9 -> "9 am", 12.5 -> "12:30 pm", 16 -> "4 pm".
    static func clock(_ time: Double) -> String {
        let hour = Int(time), minutes = Int((time - Double(hour)) * 60)
        let shown = hour % 12 == 0 ? 12 : hour % 12
        let suffix = hour < 12 ? "am" : "pm"
        return minutes == 0 ? "\(shown) \(suffix)" : "\(shown):\(String(format: "%02d", minutes)) \(suffix)"
    }
}

/// One place where plants grow. Plants point to it by name (GardenPlant.space), so names are unique.
struct Space: Identifiable, Codable, Hashable {
    var id = UUID().uuidString
    var name: String
    var type: SpaceType
    var facing: Facing?
    var light: LightType
    var sunWindows: [SunWindow]   // empty = no direct sun

    var sunHours: Double { sunWindows.reduce(0) { $0 + $1.hours } }

    /// "About 7 hrs of sun", or the light type when the sun never reaches the plants.
    var lightSummary: String {
        sunWindows.isEmpty ? light.title : "\(SunText.hours(sunHours)) of sun"
    }
}

/// Shared wording for sun hours.
enum SunText {
    /// 7 -> "About 7 hrs", 1 -> "About 1 hr", 3.5 -> "About 3.5 hrs".
    static func hours(_ value: Double) -> String {
        let number = value.rounded() == value ? String(Int(value)) : String(format: "%.1f", value)
        return "About \(number) \(value == 1 ? "hr" : "hrs")"
    }

    /// The plain words after the number, as in Figma: "most of the day".
    static func meaning(_ value: Double) -> String {
        switch value {
        case ..<2.5: "a little"
        case ..<5: "about half the day"
        default: "most of the day"
        }
    }
}

// MARK: - Plant fit

/// How well a space suits a plant, from the dataset's light_level and direct_sun_hours text.
/// Sun hours are not compared yet: direct_sun_hours is free text ("0 to 2 hours of gentle morning sun...")
/// and can't be compared with a number. It will be once the dataset has number columns for it.
/// What we can check is *when* the sun comes: morning only, or into the hot afternoon.
struct PlantFit {
    enum Verdict { case good, okay, poor }
    let verdict: Verdict
    let text: String

    var color: Color {
        switch verdict {
        case .good: Color.kGreen
        case .okay: Color(hex: 0xB86E00)
        case .poor: Color(hex: 0xC2410C)
        }
    }

    /// 2 = good, 1 = okay, 0 = poor for each light type, keyed by the dataset's light_level.
    private static let scores: [String: [LightType: Int]] = [
        "Direct Sun":       [.direct: 2, .brightIndirect: 0, .filtered: 1, .shade: 0],
        "Bright Indirect":  [.direct: 0, .brightIndirect: 2, .filtered: 1, .shade: 0],
        "Medium to Bright": [.direct: 0, .brightIndirect: 2, .filtered: 2, .shade: 1],
        "Medium":           [.direct: 0, .brightIndirect: 1, .filtered: 2, .shade: 1],
        "Medium to Low":    [.direct: 0, .brightIndirect: 1, .filtered: 2, .shade: 2],
        "Low":              [.direct: 0, .brightIndirect: 1, .filtered: 1, .shade: 2],
        "Low to Bright":    [.direct: 0, .brightIndirect: 2, .filtered: 2, .shade: 2],
    ]

    /// The fit, or nil when the dataset has no light_level for this plant.
    static func of(_ plant: Plant, light: LightType, windows: [SunWindow]) -> PlantFit? {
        guard let score = scores[plant.lightLevel]?[light] else { return nil }
        let name = plant.commonName
        let likesMorningSun = plant.directSunHours.lowercased().contains("morning sun")   // "0 to 2 hours of gentle morning sun"
        // A range ending by 12 pm counts as morning sun (coordinator spec); anything later reaches the hot afternoon.
        let afternoonSun = windows.contains { $0.end > 12 }

        if light == .direct, likesMorningSun {
            // These plants take gentle morning sun but burn in the afternoon.
            return afternoonSun
                ? PlantFit(verdict: .poor, text: "Afternoon sun may scorch \(name)")
                : PlantFit(verdict: .okay, text: "Okay, morning sun only")
        }

        switch score {
        case 2: return PlantFit(verdict: .good, text: "Good fit")
        case 1: return PlantFit(verdict: .okay, text: "Okay, keep an eye on it")
        default:
            // Direct sun is the brightest option, so a poor fit there means too much; anything else, too little.
            return PlantFit(verdict: .poor, text: light == .direct ? "Too much sun for \(name)" : "Too little light for \(name)")
        }
    }

    static func of(_ plant: Plant, in space: Space) -> PlantFit? {
        of(plant, light: space.light, windows: space.sunWindows)
    }
}

// MARK: - Saved spaces

/// The user's spaces, shared by the add-plant flow and My Garden.
@Observable
final class SpaceStore {
    var spaces: [Space]
    private let fileURL: URL?

    init(spaces: [Space], fileURL: URL? = nil) {
        self.spaces = spaces
        self.fileURL = fileURL
    }

    /// spaces.json in Application Support, on this phone only.
    static var defaultFileURL: URL { URL.applicationSupportDirectory.appending(path: "spaces.json") }

    static func loadSaved(from url: URL = defaultFileURL) -> SpaceStore {
        let spaces = (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode([Space].self, from: $0) } ?? []
        return SpaceStore(spaces: spaces, fileURL: url)
    }

    func add(_ space: Space) {
        spaces.append(space)
        save()
    }

    /// True when no other space already uses this name (plants find their space by name).
    func isNameFree(_ name: String) -> Bool {
        !spaces.contains { $0.name.caseInsensitiveCompare(name) == .orderedSame }
    }

    /// "Balcony", or "Balcony 2" if that name is taken.
    func freeName(for type: SpaceType) -> String {
        if isNameFree(type.title) { return type.title }
        var n = 2
        while !isNameFree("\(type.title) \(n)") { n += 1 }
        return "\(type.title) \(n)"
    }

    func removeAll() {
        spaces = []
        save()
    }

    private func save() {
        guard let fileURL, let data = try? JSONEncoder().encode(spaces) else { return }
        try? FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: fileURL, options: .atomic)
    }

    /// The three spaces of the Figma story, for previews.
    static var demo: SpaceStore {
        SpaceStore(spaces: [
            Space(name: "Balcony", type: .balcony, facing: .east, light: .direct,
                  sunWindows: [SunWindow(start: 7, end: 11)]),
            Space(name: "Back balcony", type: .balcony, facing: .north, light: .filtered, sunWindows: []),
            Space(name: "Bedroom", type: .bedroom, facing: .south, light: .shade, sunWindows: []),
        ])
    }
}
