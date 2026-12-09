// HomeView.swift
// Home tab: greeting, today's Care card and the Garden Moment (demo) or Plant journey (real garden).
// With no plants yet it shows Figma "Home / No plants yet" (14) instead.
import SwiftUI

/// The Home screen. Reads today's tasks from the shared Garden, so rows disappear as jobs get done.
struct HomeView: View {
    @Environment(Garden.self) private var garden
    @Environment(ShellModel.self) private var shell

    /// Figma's sleepy mascot shows when nothing is due; the happy one when there is work or no plants yet.
    private var mascotRelaxed: Bool {
        !garden.plants.isEmpty && garden.openTasks.isEmpty
    }

    var body: some View {
        ScrollView {
          VStack(spacing: 0) {   // no gap between the header and the cards: they start at Figma y 228
            // The hills and mascot sit behind the greeting; the cards start on top of the hills (Figma).
            ZStack(alignment: .top) {
                HomeHeaderArt(relaxed: mascotRelaxed)
                VStack(alignment: .leading, spacing: 0) {
                    header.padding(.horizontal, 4)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 16)
            }
            // Only reserve space down to where the cards start; the front hill runs on under the cards.
            .frame(height: HomeHeaderArt.cardsTop, alignment: .top)
            VStack(alignment: .leading, spacing: 14) {
                if garden.plants.isEmpty {
                    NoPlantsCard { shell.addPlant() }
                    HowItWorksCard()
                } else {
                    careCard
                    if garden.isDemo {
                        GardenMoment()
                    } else if let newest = garden.plants.last {
                        PlantJourneyCard(plant: newest) { shell.openPlant = newest }
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 24)
          }
        }
        .scrollIndicators(.hidden)
        .background(Color.kBackground)
    }

    /// Greeting and a short line about today, stacked on the left and centred on the mascot's height.
    /// The profile button sits in the top-right corner on its own.
    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            // TimelineView re-runs its closure every minute, so the greeting changes
            // from "Good morning" to "Good afternoon" without reopening the app.
            TimelineView(.everyMinute) { context in
                Text(greeting(for: context.date))
                    .font(.heading(31))
                    .foregroundStyle(Color.kInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)   // "Good afternoon!" shrinks a little instead of wrapping
            }
            Text(todayLine)
                .font(.system(size: 15))
                .foregroundStyle(Color.kSubtle)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.trailing, 130)   // keep the text clear of the mascot on the right
        .padding(.top, 34)         // greeting level with the mascot's leaves, above its yellow sparkle marks
        .overlay(alignment: .topTrailing) {
            ProfileButton().padding(.top, -10)   // 10 pt above the safe area, as in Figma
        }
    }

    /// One short line under the greeting, built from the garden (no weather yet: that needs an on-device source).
    private var todayLine: String {
        if garden.plants.isEmpty { return "Let's start your garden." }
        let due = Set(garden.openTasks.map(\.plant.id)).count   // plants with something to do today
        switch due {
        case 0: return "Your plants are all set today."
        case 1: return "1 plant needs you today."
        default: return "\(due) plants need you today."
        }
    }

    /// Picks the greeting from the hour of the day.
    private func greeting(for date: Date) -> String {
        switch Calendar.current.component(.hour, from: date) {
        case 5..<12: "Good morning!"
        case 12..<17: "Good afternoon!"
        case 17..<21: "Good evening!"
        default: "Good night!"
        }
    }

    /// One row per kind of care that still has tasks today. A finished row disappears.
    private var careCard: some View {
        // Only the kinds (water / soil / health) that still have something to do.
        let kinds = CareKind.allCases.filter { !garden.tasks($0).isEmpty }

        let upcoming = Array(garden.upcoming().prefix(3))

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Care").font(.heading(30)).foregroundStyle(Color.kInk)
                Spacer()
                if kinds.isEmpty { CaughtUpPill() }
            }
            .padding(.leading, 6)

            if kinds.isEmpty {
                if upcoming.isEmpty {
                    Text("Nothing to do today.")
                        .font(.system(size: 15))
                        .foregroundStyle(Color.kSubtle)
                        .padding(.leading, 6)
                        .padding(.vertical, 8)
                } else {
                    Text("Upcoming").font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.kSubtle)
                        .padding(.leading, 6)
                    ForEach(upcoming) { item in
                        Button { shell.openPlant = item.plant } label: { UpcomingRow(item: item) }
                            .buttonStyle(.plain)
                    }
                }
            }

            ForEach(kinds) { kind in
                // Tapping a row sets careSheet; AppShell sees the change and opens that sheet.
                Button { shell.careSheet = kind } label: {
                    CareRow(kind: kind, tasks: garden.tasks(kind))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 18)
        .padding(.bottom, 14)
        .background(.white, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(Color.kHairline))
    }
}

/// One Care row: icon and title on the left, the first two plants on the right, "+N more" for the rest.
struct CareRow: View {
    let kind: CareKind
    let tasks: [CareTask]
    private let visible = 2   // how many plant photos fit before we switch to "+N more"

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 0) {
                HStack(spacing: 12) {
                    Image(kind.icon).resizable().frame(width: 50, height: 50)
                    Text(kind.title).font(.system(size: 18, weight: .bold)).foregroundStyle(Color.kInk)
                }
                .frame(width: 150, alignment: .leading)

                Rectangle().fill(Color.kHairline).frame(width: 1, height: 64)

                HStack(alignment: .top, spacing: 8) {
                    // `prefix` takes just the first few tasks.
                    ForEach(tasks.prefix(visible)) { task in
                        PlantAvatar(plant: task.plant, ringed: kind.showsDueRing)
                    }
                    if tasks.count > visible { MorePill(count: tasks.count - visible) }
                }
                .padding(.leading, 10)

                Spacer(minLength: 0)
            }

            if kind == .soil { SoilSummary(tasks: tasks) }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 14)
        .background(Color.kBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        // Makes the empty space in the row tappable too, not just the icon and photos.
        .contentShape(Rectangle())
    }
}

/// Round plant photo with its name. The amber ring means the plant needs you today.
struct PlantAvatar: View {
    let plant: GardenPlant
    var ringed = true
    var size: CGFloat = 52

    var body: some View {
        VStack(spacing: 5) {
            PlantThumb(plant: plant, size: size)
                .padding(3)
                .overlay(Circle().stroke(ringed ? Color.kAmber : .clear, lineWidth: 2.5))
            Text(plant.name)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Color.kSubtle)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .frame(width: size + 8)
        }
    }
}

/// Green "+2 more" bubble for plants that don't fit in the row.
struct MorePill: View {
    let count: Int

    var body: some View {
        VStack(spacing: 0) {
            Text("+\(count)").font(.system(size: 15, weight: .bold))
            Text("more").font(.system(size: 11))
        }
        .foregroundStyle(Color.kGreen)
        .frame(width: 50, height: 66)
        .background(Color.kMint, in: RoundedRectangle(cornerRadius: 25))
    }
}

/// "Feeding (1) | Repotting (1)" under the soil row, counted from the task tags.
struct SoilSummary: View {
    let tasks: [CareTask]

    var body: some View {
        let feeding = tasks.filter { $0.tag == "Feed" }.count
        let repotting = tasks.filter { $0.tag == "Repot" }.count

        HStack(spacing: 10) {
            if feeding > 0 { Text("Feeding (\(feeding))") }
            if feeding > 0 && repotting > 0 { Text("|").foregroundStyle(Color(hex: 0xD8B25A)) }
            if repotting > 0 { Text("Repotting (\(repotting))") }
        }
        .font(.system(size: 12, weight: .semibold))
        .foregroundStyle(Color.kSoilText)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color.kSoilChip, in: Capsule())
    }
}

/// Before and after photos with a handle you can drag to compare.
struct GardenMoment: View {
    /// Where the divider sits, from 0 (left edge) to 1 (right edge).
    @State private var split: CGFloat = 0.5

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Garden Moment").font(.system(size: 13, weight: .bold)).foregroundStyle(Color.kInk)
                Text("Your Tulsi has grown so much!").font(.system(size: 18, weight: .heavy)).foregroundStyle(Color.kInk)
                Text("From a small leafy start to a lush, mature plant.")
                    .font(.system(size: 12.5))
                    .foregroundStyle(Color.kSubtle)
                Spacer(minLength: 0)
                Label("See the growth", systemImage: "arrow.right")
                    .labelStyle(TrailingIcon())
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14).padding(.vertical, 9)
                    .background(Color.kGreen, in: Capsule())
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // GeometryReader gives us the photo box's size, so the divider can be placed in points.
            GeometryReader { geo in
                let w = geo.size.width, h = geo.size.height, x = w * split
                ZStack(alignment: .topLeading) {
                    Image("moment_after").resizable().scaledToFill().frame(width: w, height: h).clipped()
                    // The "before" photo sits on top, and the mask only lets its left part show.
                    Image("moment_before").resizable().scaledToFill().frame(width: w, height: h).clipped()
                        .mask(alignment: .leading) { Rectangle().frame(width: x) }
                    Rectangle().fill(.white).frame(width: 2, height: h).offset(x: x - 1)
                    Image("moment_handle").resizable().frame(width: 28, height: 28).offset(x: x - 14, y: h / 2 - 14)
                    DateChip(text: "Sep 1").offset(x: 8, y: h - 30)
                    DateChip(text: "Dec 1").offset(x: w - 58, y: h - 30)
                }
                .contentShape(Rectangle())
                // Dragging anywhere on the photos moves the divider. min/max keep it off the very edges.
                .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                    split = min(max(drag.location.x / w, 0.05), 0.95)
                })
            }
            .frame(width: 180, height: 170)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .padding(14)
        .background(.white, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(Color.kHairline))
    }
}

/// Small white date label on the photos.
struct DateChip: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(Color.kInk)
            .padding(.horizontal, 7).padding(.vertical, 3)
            .background(.white, in: Capsule())
    }
}

/// A LabelStyle decides how a Label lays out its icon and text.
/// This one puts the icon after the text, like the Figma "See the growth →" button.
struct TrailingIcon: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) { configuration.title; configuration.icon }
    }
}


// MARK: - New user and first plant (Figma 14, 2, 75)

/// Hills, sun rays and the clay mascot behind the greeting (Figma "Home" header).
/// Positions are the Figma frame's points (402 wide). The hills stretch to the screen width;
/// the mascot keeps its distance from the right edge, as in Figma.
struct HomeHeaderArt: View {
    var relaxed: Bool
    /// Figma y that maps to the top of the safe area: the bottom of Figma's status bar (62),
    /// the same as the safe-area top on current iPhones.
    private static let y0: CGFloat = 62
    /// Where the cards start (Figma y 228), so they overlap the front hill.
    static let cardsTop: CGFloat = 228 - y0
    private static let figmaWidth: CGFloat = 402

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let fromRight = { (x: CGFloat) in w - (Self.figmaWidth - x) }
            let y = { (figmaY: CGFloat) in figmaY - Self.y0 }

            ZStack(alignment: .topLeading) {
                Image("home_hills_back").resizable().frame(width: w, height: 90).offset(y: y(160))
                Image("home_hills_mid").resizable().frame(width: w, height: 80).offset(y: y(166))
                Image("home_sun_rays").resizable().frame(width: 27, height: 26)
                    .offset(x: fromRight(relaxed ? 236 : 237), y: y(relaxed ? 134 : 131))
                if relaxed {
                    // Sleepy mascot for "All caught up": drawn whole (object-contain), no separate paws.
                    Image("mascot_relaxed_body").resizable().scaledToFit()
                        .frame(width: 118, height: 157).offset(x: fromRight(249), y: y(78))
                } else {
                    // Happy mascot: body behind the front hill, paws on top of it (Figma component note).
                    Image("mascot_clay_body").resizable().scaledToFill()
                        .frame(width: 118, height: 131).clipped().offset(x: fromRight(234), y: y(91 - 3))
                }
                Image("home_hills_front").resizable().frame(width: w, height: 70).offset(y: y(180))
                if !relaxed {
                    Image("mascot_clay_paws").resizable().scaledToFill()
                        .frame(width: 100, height: 24).clipped().offset(x: fromRight(243), y: y(192))
                }
            }
        }
        .frame(height: 250 - Self.y0)   // bottom of the front hill
        .allowsHitTesting(false)
    }
}

/// "No plants yet" card with the big green button (Figma "Home / No plants yet", node 247:3183).
struct NoPlantsCard: View {
    var onAdd: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            Image("home_empty_pot").resizable().frame(width: 80, height: 80)
            Text("No plants yet").font(.heading(26)).foregroundStyle(Color.kInk)
            Text("Add a plant you own and we will remind you when it needs water, soil care or a check.")
                .font(.system(size: 14))
                .foregroundStyle(Color.kSubtle)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 320)
            Button(action: onAdd) {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                    Text("Add your first plant")
                }
                .font(.system(size: 15, weight: .semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .foregroundStyle(.white)
                .background(Color.kGreen, in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 20)
        .padding(.top, 26)
        .padding(.bottom, 22)
        .frame(maxWidth: .infinity)
        .background(.white, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(Color.kHairline))
    }
}

/// The three steps under "No plants yet" (Figma "How it works", node 247:3197).
struct HowItWorksCard: View {
    private let steps: [(icon: String, tile: Color, tint: Color, title: String, text: String)] = [
        ("camera", Color(hex: 0xE3F7E8), Color.kGreen, "Take a photo", "We identify the plant for you"),
        ("sun.min", Color(hex: 0xFFF1CC), Color.kSoilText, "Place it in a space", "We work out its sunlight"),
        ("drop.fill", Color(hex: 0xE3EEFF), Color(hex: 0x2F6FB5), "Get gentle reminders", "Care times shift with weather and growth"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("How it works").font(.heading(20)).foregroundStyle(Color.kInk)
            ForEach(steps, id: \.title) { step in
                HStack(spacing: 12) {
                    Image(systemName: step.icon)
                        .font(.system(size: 18))
                        .foregroundStyle(step.tint)
                        .frame(width: 42, height: 42)
                        .background(step.tile, in: RoundedRectangle(cornerRadius: 12))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(step.title).font(.system(size: 15, weight: .bold)).foregroundStyle(Color.kInk)
                        Text(step.text).font(.system(size: 12.5)).foregroundStyle(Color.kSubtle)
                    }
                }
                .padding(.vertical, 12)
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 14)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(Color.kHairline))
    }
}

/// Green "All caught up ✓" pill next to the Care title.
struct CaughtUpPill: View {
    var body: some View {
        Label("All caught up", systemImage: "checkmark")
            .labelStyle(TrailingIcon())
            .font(.system(size: 15, weight: .bold))
            .foregroundStyle(Color.kGreen)
            .padding(.horizontal, 12).padding(.vertical, 7)
            .background(Color.kMint, in: Capsule())
    }
}

/// One "Upcoming" row: picture, name, "Water, Front balcony" and when it is due.
struct UpcomingRow: View {
    let item: UpcomingCare

    var body: some View {
        HStack(spacing: 12) {
            PlantThumb(plant: item.plant, size: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.plant.name).font(.system(size: 16, weight: .bold)).foregroundStyle(Color.kInk)
                Text([item.kind.title, item.plant.space].compactMap { $0 }.joined(separator: ", "))
                    .font(.system(size: 13)).foregroundStyle(Color.kSubtle)
            }
            Spacer()
            Text(Self.dayLabel(item.date))
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color(hex: 0x2F6FB5))
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(Color(hex: 0xDDEBFA), in: Capsule())
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color.kBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .contentShape(Rectangle())
    }

    /// "Tomorrow", a weekday this week, "Next week", or the date (Figma "Upcoming" chips).
    static func dayLabel(_ date: Date, today: Date = .now, calendar: Calendar = .current) -> String {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: today),
                                           to: calendar.startOfDay(for: date)).day ?? 0
        switch days {
        case ...0: return "Today"
        case 1: return "Tomorrow"
        case 2...6: return date.formatted(.dateTime.weekday(.wide))
        case 7...13: return "Next week"
        default: return date.formatted(.dateTime.day().month(.abbreviated))
        }
    }
}

/// "Your Jade's journey starts today" card for the newest plant (Figma "Plant journey").
/// Shows our render of its stage until the user can add their own weekly photos.
struct PlantJourneyCard: View {
    let plant: GardenPlant
    var onOpen: () -> Void

    var body: some View {
        let day = (Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: plant.addedAt),
                                                    to: Calendar.current.startOfDay(for: .now)).day ?? 0) + 1
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Plant journey").font(.system(size: 13, weight: .bold)).foregroundStyle(Color.kInk)
                Text(day == 1 ? "Your \(plant.name)'s journey starts today" : "Day \(day) with your \(plant.name)")
                    .font(.system(size: 18, weight: .heavy)).foregroundStyle(Color.kInk)
                Text("Add a photo each week to see it grow.")
                    .font(.system(size: 12.5)).foregroundStyle(Color.kSubtle)
                Spacer(minLength: 0)
                Button(action: onOpen) {
                    Label("See the journey", systemImage: "arrow.right")
                        .labelStyle(TrailingIcon())
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14).padding(.vertical, 9)
                        .background(Color.kGreen, in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            ZStack(alignment: .bottomLeading) {
                PlantThumb(plant: plant, size: 170, cornerRadius: 20)
                DateChip(text: "Day \(day)").padding(8)
            }
            .frame(width: 170, height: 170)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .padding(14)
        .background(.white, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(Color.kHairline))
    }
}

#Preview("Home") {
    HomeView().previewEnvironment()
}

#Preview("Home / No plants yet") {
    HomeView()
        .environment(PlantStore())
        .environment(Garden(plants: [], tasks: [], isDemo: false))
        .environment(ShellModel())
}

#Preview("Home / First plant") {
    HomeView()
        .environment(PlantStore())
        .environment(Garden.firstPlant)
        .environment(ShellModel())
}

#Preview("Garden Moment") {
    GardenMoment().padding()
}
