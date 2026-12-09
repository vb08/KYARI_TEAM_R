// Garden.swift
// The user's plants and their care tasks. Home, the care sheets and My Garden all read from here,
// so marking something done updates every screen at once.
// A new user starts with an empty garden that is saved on the phone (garden.json, no network).
// Garden.demo is the Figma story, used by previews and the Settings "Load demo garden" switch.
import SwiftUI

/// A plant the user owns. `Hashable` is needed so a plant can drive navigation (push its page),
/// `Codable` so the garden can be saved as JSON.
struct GardenPlant: Identifiable, Hashable, Codable {
    let id: String                // unique key (a UUID for plants the user adds)
    var name: String              // display name, from the dataset's common_name
    var photo: String? = nil      // avatar in the asset catalog (demo plants only)
    let dataId: Int?              // plant_id in the care dataset; nil if we have no care facts yet
    var addedAt: Date = .now
    var stage: Int? = nil         // GrowthStage raw value the user picked when adding
    var space: String? = nil      // where it grows, e.g. "Balcony"
    var waterEveryDays: Int? = nil   // watering_every_days from the dataset, copied when added
    var lastWatered: Date? = nil
    var userPhoto: Data? = nil    // the photo the user took when adding it (small JPEG), saved with the garden
    var spot: String? = nil       // where it stands in its space's My Garden scene, e.g. "floor-4" (GardenSpots.swift)
    var journey: [JourneyPhoto]? = nil   // photos added later from the plant page, oldest first

    /// Every photo of this plant in date order: the one taken when it was added, then the journey photos.
    var journeyPhotos: [JourneyPhoto] {
        var all = journey ?? []
        if let userPhoto { all.insert(JourneyPhoto(id: "first", date: addedAt, note: "Added to the garden", image: userPhoto), at: 0) }
        return all
    }

    /// Day 1 is the day it was added.
    func day(of date: Date, calendar: Calendar = .current) -> Int {
        (calendar.dateComponents([.day], from: calendar.startOfDay(for: addedAt), to: calendar.startOfDay(for: date)).day ?? 0) + 1
    }

    /// Demo plants: the name is the id, as before.
    init(id: String, photo: String, dataId: Int?) {
        self.id = id; self.name = id; self.photo = photo; self.dataId = dataId
    }

    /// A plant the user adds from the dataset.
    init(name: String, dataId: Int?, stage: Int?, space: String?, waterEveryDays: Int?,
         userPhoto: Data? = nil, addedAt: Date = .now) {
        self.id = UUID().uuidString
        self.name = name; self.dataId = dataId; self.stage = stage; self.space = space
        self.waterEveryDays = waterEveryDays; self.userPhoto = userPhoto; self.addedAt = addedAt
    }

    /// Next watering day: the last watering (or the day it was added) plus the dataset's interval.
    func nextWatering(calendar: Calendar = .current) -> Date? {
        guard let every = waterEveryDays, every > 0 else { return nil }
        let start = calendar.startOfDay(for: lastWatered ?? addedAt)
        return calendar.date(byAdding: .day, value: every, to: start)
    }
}

/// The three kinds of care on the Home screen. `CaseIterable` lets Home list them in order,
/// and `Identifiable` lets a kind open its own sheet with `.sheet(item:)`.
enum CareKind: String, CaseIterable, Identifiable {
    case water, soil, health
    var id: String { rawValue }

    var title: String { rawValue.capitalized }   // "water" -> "Water"
    var icon: String { "care_\(rawValue)" }       // matches the Figma icon names in the asset catalog
    /// Water and health avatars get the amber "needs you" ring; soil jobs are not urgent.
    var showsDueRing: Bool { self != .soil }
}

/// One job for one plant, e.g. "water the marigold". Optional fields are only used by some kinds.
struct CareTask: Identifiable {
    let id = UUID()               // a fresh id so two tasks for the same plant stay apart
    let kind: CareKind
    let plant: GardenPlant
    var headline: String? = nil   // health only, e.g. "Spider mites likely"
    var tag: String? = nil        // small chip, e.g. "Feed", "Repot", "This week"
    let steps: [String]
    var prevent: String? = nil    // health only
    var doneAt: Date? = nil       // set when finished; the sheet keeps showing it as done for the day
    var doneNote: String? = nil   // replaces the usual done line, e.g. "Reminder in 3 days"

    var isDone: Bool { doneAt != nil }
}

/// A care job that is not due yet, for the "Upcoming" list on Home.
struct UpcomingCare: Identifiable {
    let plant: GardenPlant
    let kind: CareKind
    let date: Date
    var id: String { plant.id + kind.rawValue }
}

/// The shared garden. A class (not a struct) so every screen looks at the same copy,
/// and `@Observable` so screens redraw when `plants` or `tasks` change.
@Observable
final class Garden {
    var plants: [GardenPlant]
    var tasks: [CareTask]
    /// The demo garden keeps its fixed Figma tasks; a real garden builds tasks from the schedule.
    private(set) var isDemo: Bool
    /// Where the real garden is saved. nil = never saved (previews, demo).
    private let fileURL: URL?

    init(plants: [GardenPlant], tasks: [CareTask], isDemo: Bool = true, fileURL: URL? = nil) {
        self.plants = plants
        self.tasks = tasks
        self.isDemo = isDemo
        self.fileURL = fileURL
    }

    // MARK: Saved garden

    /// garden.json in Application Support, on this phone only.
    static var defaultFileURL: URL {
        let dir = URL.applicationSupportDirectory
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appending(path: "garden.json")
    }

    /// The user's saved garden, or an empty one for a new user.
    static func loadSaved(from url: URL = defaultFileURL) -> Garden {
        let plants = (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode([GardenPlant].self, from: $0) } ?? []
        let garden = Garden(plants: plants, tasks: [], isDemo: false, fileURL: url)
        garden.refreshTasks()
        return garden
    }

    private func save() {
        guard !isDemo, let fileURL, let data = try? JSONEncoder().encode(plants) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    // MARK: Schedule

    /// Rebuild today's tasks from each plant's next watering day. Only water is scheduled for now:
    /// it is the one care interval the dataset gives as a number (watering_every_days).
    func refreshTasks(today: Date = .now, calendar: Calendar = .current) {
        guard !isDemo else { return }
        let endOfToday = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: today))!
        let doneToday = tasks.filter { $0.isDone && calendar.isDate($0.doneAt!, inSameDayAs: today) }
        tasks = doneToday + plants.compactMap { plant in
            guard let due = plant.nextWatering(calendar: calendar), due < endOfToday,
                  let every = plant.waterEveryDays else { return nil }
            let overdue = calendar.dateComponents([.day], from: due, to: calendar.startOfDay(for: today)).day ?? 0
            return CareTask(kind: .water, plant: plant,
                            tag: overdue > 0 ? "\(overdue) day\(overdue == 1 ? "" : "s") late" : nil,
                            steps: ["Water every \(every) days (Kyari care data)",
                                    "Tap Mark All Done when you have watered"])
        }
    }

    /// Care that is not due today, soonest first.
    func upcoming(today: Date = .now, calendar: Calendar = .current) -> [UpcomingCare] {
        let endOfToday = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: today))!
        return plants
            .compactMap { p in p.nextWatering(calendar: calendar).map { UpcomingCare(plant: p, kind: .water, date: $0) } }
            .filter { $0.date >= endOfToday }
            .sorted { $0.date < $1.date }
    }

    // MARK: Changes

    func add(_ plant: GardenPlant) {
        if isDemo { plants = []; tasks = []; isDemo = false }
        withAnimation { plants.append(plant) }
        save()
        refreshTasks()
    }

    /// My Garden: the user dragged the plant to another spot in the scene.
    func move(_ plantID: String, to spot: String) {
        guard let i = plants.firstIndex(where: { $0.id == plantID }) else { return }
        plants[i].spot = spot
        save()
    }

    /// Plant page menu: the plant now grows in another space. It gets a fresh spot in that scene.
    func moveToSpace(_ plantID: String, _ space: String) {
        guard let i = plants.firstIndex(where: { $0.id == plantID }) else { return }
        plants[i].space = space
        plants[i].spot = nil
        save()
    }

    /// Plant page: a new photo for the growth journey.
    func addJourneyPhoto(_ plantID: String, image: Data, note: String?, at date: Date = .now) {
        guard let i = plants.firstIndex(where: { $0.id == plantID }) else { return }
        plants[i].journey = (plants[i].journey ?? []) + [JourneyPhoto(date: date, note: note, image: image)]
        save()
    }

    /// Plant page menu: remove the plant, its photo and its tasks.
    func remove(_ plantID: String) {
        plants.removeAll { $0.id == plantID }
        tasks.removeAll { $0.plant.id == plantID }
        save()
    }

    /// Today's tasks still to do, all kinds. Home and the garden pins count only these.
    var openTasks: [CareTask] { tasks.filter { !$0.isDone } }

    /// Today's tasks of one kind still to do, in the order they were added.
    func tasks(_ kind: CareKind) -> [CareTask] {
        openTasks.filter { $0.kind == kind }
    }

    /// Everything of one kind for today, done ones included, for the care sheet's done state.
    func todaysTasks(_ kind: CareKind) -> [CareTask] {
        tasks.filter { $0.kind == kind }
    }

    func plant(named name: String) -> GardenPlant? {
        plants.first { $0.name == name }
    }

    /// Done, all clear and remind-me all mark the task done for today. It stays in the care sheet
    /// with the time it was done (Figma "Sheet / Water (done)") and leaves Home's to-do counts.
    /// For a real garden, watering also moves that plant's next watering day.
    func complete(_ task: CareTask, at time: Date = .now, note: String? = nil) {
        guard let t = tasks.firstIndex(where: { $0.id == task.id }), !tasks[t].isDone else { return }
        if !isDemo, task.kind == .water, let i = plants.firstIndex(where: { $0.id == task.plant.id }) {
            plants[i].lastWatered = time
            save()
        }
        withAnimation { tasks[t].doneAt = time; tasks[t].doneNote = note }
    }

    /// Health "Undo": the check goes back on today's list. Watering is not undone (the plant was watered).
    func undo(_ task: CareTask) {
        guard let t = tasks.firstIndex(where: { $0.id == task.id }) else { return }
        withAnimation { tasks[t].doneAt = nil; tasks[t].doneNote = nil }
    }

    func completeAll(_ kind: CareKind) {
        tasks(kind).forEach { complete($0) }
    }

    #if DEBUG
    /// Settings (debug builds): swap in the Figma demo, or wipe the saved garden to test a new user.
    func loadDemo() {
        let demo = Garden.demo
        plants = demo.plants; tasks = demo.tasks; isDemo = true
    }

    func removeAll() {
        isDemo = false; plants = []; tasks = []
        save()
    }
    #endif
}

// MARK: - Demo garden (the Figma story)

extension Garden {
    /// The plants and tasks shown in the Figma prototype. A computed property, so every call
    /// returns a fresh garden (previews don't share state with each other).
    static var demo: Garden {
        let marigold = GardenPlant(id: "Marigold", photo: "avatar_marigold", dataId: 903)
        let hibiscus = GardenPlant(id: "Chinese Hibiscus", photo: "avatar_hibiscus", dataId: 67)
        let aloe = GardenPlant(id: "Aloe vera", photo: "avatar_aloe", dataId: 62)
        let spider = GardenPlant(id: "Spider plant", photo: "dx_spider", dataId: 12)
        let money = GardenPlant(id: "Money plant", photo: "dx_money", dataId: 2)
        let tulsi = GardenPlant(id: "Tulsi", photo: "dx_tulsi", dataId: nil)

        return Garden(
            plants: [money, tulsi, hibiscus, marigold, spider, aloe],
            tasks: [
                CareTask(kind: .water, plant: marigold,
                         steps: ["Water the soil, not the flowers", "Stop when water drains from the bottom"]),
                CareTask(kind: .water, plant: hibiscus,
                         steps: ["Push a finger 2 cm in. Water only if dry", "Water until it drains, then let the top dry"]),
                CareTask(kind: .soil, plant: hibiscus, tag: "Feed",
                         steps: ["A handful of vermicompost around the edge", "Water lightly after so it soaks in"]),
                CareTask(kind: .soil, plant: aloe, tag: "Repot",
                         steps: ["Use a shallow clay pot 2 sizes bigger, with holes",
                                 "Gritty mix: coarse sand 35%, garden soil 30%, perlite 25%, vermicompost 10%"]),
                CareTask(kind: .health, plant: marigold, headline: "Spider mites likely", tag: "This week",
                         steps: ["Warm, dry air (45%) is when mites spread fast",
                                 "Look under the leaves for fine webbing and tiny pale dots"],
                         prevent: "Mist the undersides of the leaves on warm mornings"),
                CareTask(kind: .health, plant: hibiscus, headline: "Aphids on new shoots", tag: "This week",
                         steps: ["Warming days bring aphids to soft new growth",
                                 "Check the newest leaves and flower buds for small green clusters"],
                         prevent: "A strong spray of plain water knocks them off"),
            ]
        )
    }

    /// Preview: a new user with one plant added today (Figma "First plant / Home").
    static var firstPlant: Garden {
        let g = Garden(plants: [], tasks: [], isDemo: false)
        g.plants = [GardenPlant(name: "Jade Plant", dataId: 26, stage: GrowthStage.established.rawValue,
                                space: "Front balcony", waterEveryDays: 14)]
        g.refreshTasks()
        return g
    }
}

/// One photo on a plant's growth journey.
struct JourneyPhoto: Identifiable, Hashable, Codable {
    var id = UUID().uuidString
    var date: Date
    var note: String?
    var image: Data       // small JPEG
}
