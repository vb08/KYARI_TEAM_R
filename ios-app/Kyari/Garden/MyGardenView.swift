// MyGardenView.swift
// My Garden tab, based on Figma "My Garden / Balcony".
// The balcony picture, plant shadows, plants and name pins are the Figma layers. They are placed on the
// 402 x 635 Figma scene and then scaled up to fill the space between the header and the tab bar.
import SwiftUI

/// Where one plant sits in the balcony scene. All numbers are Figma scene points (402 x 635).
struct GardenItem: Identifiable {
    let id: String            // plant name as drawn in Figma
    let dataId: Int?          // dataset plant_id this artwork shows (nil if the plant isn't in the dataset)
    let plant: String         // plant image in the asset catalog
    let plantFrame: CGRect
    let pin: CGPoint          // top-left corner of the name pin
    let base: CGPoint         // bottom of the pot (top of the hook for hanging plants) in the Figma layout
    let home: String          // the spot it stands in on the Figma screen (GardenSpots.swift)
    let kinds: Set<SpotKind>  // where this artwork can go: only Tulsi goes on the shelf, only baskets hang
}

/// The balcony layout copied from Figma. An enum with only static values is just a namespace:
/// it can't be created by mistake and keeps the numbers together.
enum BalconyScene {
    static let size = CGSize(width: 402, height: 635)

    static let items: [GardenItem] = [
        GardenItem(id: "Money plant", dataId: 2, plant: "gplant_money", plantFrame: CGRect(x: 0, y: 0, width: 124, height: 270.5),
                   pin: CGPoint(x: 10, y: 141), base: CGPoint(x: 62, y: 0), home: "hang-0", kinds: [.hanging]),
        GardenItem(id: "Tulsi", dataId: nil, plant: "gplant_tulsi", plantFrame: CGRect(x: 323, y: 93, width: 62, height: 148.5),
                   pin: CGPoint(x: 318, y: 182), base: CGPoint(x: 354, y: 241), home: "shelf", kinds: [.shelf]),
        GardenItem(id: "Chinese Hibiscus", dataId: 67, plant: "gplant_hibiscus", plantFrame: CGRect(x: 238.5, y: 320, width: 86.5, height: 119),
                   pin: CGPoint(x: 215, y: 384), base: CGPoint(x: 282, y: 439), home: "floor-2", kinds: [.floor]),
        GardenItem(id: "Marigold", dataId: 903, plant: "gplant_marigold", plantFrame: CGRect(x: 33, y: 359.5, width: 74.5, height: 123),
                   pin: CGPoint(x: 25, y: 418), base: CGPoint(x: 70, y: 482), home: "floor-0", kinds: [.floor]),
        GardenItem(id: "Spider plant", dataId: 12, plant: "gplant_spider", plantFrame: CGRect(x: 157.5, y: 401.5, width: 244.5, height: 219.5),
                   pin: CGPoint(x: 244, y: 468), base: CGPoint(x: 296, y: 528), home: "floor-5", kinds: [.floor]),
        GardenItem(id: "Aloe vera", dataId: 62, plant: "gplant_aloe", plantFrame: CGRect(x: 62, y: 426.5, width: 160.5, height: 121.5),
                   pin: CGPoint(x: 89, y: 479), base: CGPoint(x: 142, y: 544), home: "floor-4", kinds: [.floor]),
    ]
}

/// The My Garden screen: a compact header, then the balcony scene filling the rest.
struct MyGardenView: View {
    @Environment(ShellModel.self) private var shell
    @Environment(Garden.self) private var garden
    @Environment(SpaceStore.self) private var spaces
    @State private var picked: String?   // the space chosen in the header menu; nil = the first one
    @State private var showSpaces = false
    @State private var headerHeight: CGFloat = 0
    @State private var dragging: String?        // artwork id of the plant being moved
    @State private var dragOffset: CGSize = .zero

    var body: some View {
        VStack(spacing: 0) {
            header

            if garden.plants.isEmpty {
                // A new user has no plants yet, so there is nothing to place in a space.
                NoPlantsCard { shell.addPlant() }
                    .padding(.horizontal, 12)
                    .padding(.top, 20)
                Spacer()
            } else {
                sceneArea
            }
        }
        .background(Color.kBackground)
        .overlay(alignment: .topLeading) { if showSpaces { spaceDropdown } }
    }

    /// The balcony scene, scaled to fill the space under the header.
    private var sceneArea: some View {
            // GeometryReader tells us how much room is left under the header,
            // so the 402 x 635 scene can be scaled to fill it.
            GeometryReader { geo in
                // Use the bigger of the two ratios so the scene always fills the space;
                // the sides get trimmed a little on tall phones.
                let scale = max(geo.size.height / BalconyScene.size.height, geo.size.width / BalconyScene.size.width)
                let leftShift = (geo.size.width - BalconyScene.size.width * scale) / 2   // keep it centred

                scene
                    .frame(width: BalconyScene.size.width, height: BalconyScene.size.height, alignment: .topLeading)
                    // scaleEffect grows the drawing (and its tap areas) without changing the layout,
                    // and `.topLeading` keeps the top-left corner pinned while it grows.
                    .scaleEffect(scale, anchor: .topLeading)
                    .offset(x: leftShift)
                    .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
                    .clipped()
                    .overlay(alignment: .top) { topFade }
                    .overlay(alignment: .bottom) { bottomBar }
            }
    }

    /// Space name (a menu to switch spaces), weather and profile on one row, so the scene gets the height.
    private var header: some View {
        HStack(spacing: 10) {
            // Tapping the name opens a small list of the user's spaces (spaceDropdown).
            // Only the balcony has artwork so far, so every space uses that scene for now.
            Button { showSpaces.toggle() } label: {
                HStack(spacing: 6) {
                    Text(currentSpace).font(.heading(34)).lineLimit(1).minimumScaleFactor(0.7)
                    Image(systemName: "chevron.down").font(.system(size: 15, weight: .bold))
                        .rotationEffect(.degrees(showSpaces ? 180 : 0))
                }
                .foregroundStyle(Color.kInk)
            }
            .buttonStyle(.plain)
            Spacer(minLength: 4)
            WeatherCard(sunLine: sunLine)
            ProfileButton()
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 10)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }   // the list opens just below
    }

    /// The space list: only as wide as the names, the picked one on a darker row (no tick).
    /// A tap anywhere else closes it.
    private var spaceDropdown: some View {
        ZStack(alignment: .topLeading) {
            Color.black.opacity(0.001)   // nearly clear, but still catches the tap that closes the list
                .ignoresSafeArea()
                .onTapGesture { showSpaces = false }

            VStack(alignment: .leading, spacing: 2) {
                ForEach(spaceNames, id: \.self) { name in
                    Button {
                        picked = name
                        showSpaces = false
                    } label: {
                        Text(name)
                            .font(.system(size: 16, weight: name == currentSpace ? .semibold : .regular))
                            .foregroundStyle(Color.kInk)
                            .frame(minWidth: 120, alignment: .leading)
                            .padding(.horizontal, 12).padding(.vertical, 9)
                            .background(name == currentSpace ? Color.kInk.opacity(0.08) : .clear,
                                        in: RoundedRectangle(cornerRadius: 10))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(5)
            .fixedSize()
            .background(.white, in: RoundedRectangle(cornerRadius: 14))
            .shadow(color: Color(hex: 0x4D4066, opacity: 0.15), radius: 10, y: 4)
            .padding(.leading, 16)
            .padding(.top, headerHeight - 4)
        }
    }

    /// Backdrop, then all shadows, then all plants, then all pins, so pins always sit on top.
    private var scene: some View {
        ZStack(alignment: .topLeading) {
            Image("garden_backdrop_balcony").resizable().scaledToFill()
                .frame(width: BalconyScene.size.width, height: BalconyScene.size.height)
                .clipped()

            // Shadows are made from each plant's own picture where it stands now, so they follow it around.
            ForEach(placedItems) { item in
                if let spot = layout[item.id] {
                    PlantShadow(item: item, spot: spot)
                        .offset(dragging == item.id ? dragOffset : .zero)
                        .allowsHitTesting(false)   // shadows should never steal a tap
                }
            }

            if let id = dragging, let item = BalconyScene.items.first(where: { $0.id == id }) { spotMarkers(for: item) }

            // Back to front, so nearer pots overlap the ones behind them. Hold and drag a plant to move it.
            ForEach(placedItems.sorted { (layout[$0.id]?.anchor.y ?? 0) < (layout[$1.id]?.anchor.y ?? 0) }) { item in
                if let spot = layout[item.id] {
                    let frame = item.place(item.plantFrame, in: spot)
                    Image(item.plant).resizable().scaledToFill()
                        .frame(width: frame.width, height: frame.height)
                        .offset(x: frame.minX, y: frame.minY)
                        .offset(dragging == item.id ? dragOffset : .zero)
                        .scaleEffect(dragging == item.id ? 1.05 : 1, anchor: .bottom)
                        .zIndex(dragging == item.id ? 1 : 0)
                        .allowsHitTesting(false)   // the pictures have wide see-through edges; touches go to grabArea
                }
            }

            // One touch area per plant, around its pot, so a big plant can't catch a touch meant for its neighbour.
            ForEach(placedItems) { item in
                if let spot = layout[item.id] {
                    let area = item.grabArea(in: spot)
                    Color.clear
                        .contentShape(Rectangle())
                        .frame(width: area.width, height: area.height)
                        .offset(x: area.minX, y: area.minY)
                        .offset(dragging == item.id ? dragOffset : .zero)
                        .onTapGesture { shell.openPlant = owner(of: item) }
                        .gesture(moveGesture(for: item))
                        .accessibilityLabel(owner(of: item)?.name ?? item.id)
                }
            }

            let pins = pinPlaces
            ForEach(placedItems) { item in
                if let pin = pins[item.id] {
                    Button { shell.openPlant = owner(of: item) } label: {
                        GardenPin(label: owner(of: item)?.name ?? item.id, needsCare: needsCare(owner(of: item)))
                    }
                    .buttonStyle(.plain)
                    .offset(x: pin.x, y: pin.y)
                    .offset(dragging == item.id ? dragOffset : .zero)
                }
            }
        }
        .coordinateSpace(name: "garden")   // drag positions in Figma scene points, whatever the zoom
    }

    // MARK: Name pins

    /// Where each name pin goes. Starts at its Figma place next to the plant and is kept on screen.
    /// Front plants are placed first and keep their place; a pin further back that would cover one moves
    /// up above it, onto its own plant's leaves, instead of sliding down over a pot.
    private var pinPlaces: [String: CGPoint] {
        let spots = layout
        var placed: [String: CGPoint] = [:]
        var taken: [CGRect] = []
        let items = placedItems.compactMap { item in spots[item.id].map { (item, item.pin(in: $0)) } }
        for (item, start) in items.sorted(by: { ($0.1.y, $0.1.x) > ($1.1.y, $1.1.x) }) {
            let size = GardenPin.size(for: owner(of: item)?.name ?? item.id)
            var rect = CGRect(origin: start, size: size)
            rect.origin.x = min(max(rect.minX, 4), BalconyScene.size.width - size.width - 4)
            while let hit = taken.first(where: { $0.insetBy(dx: -2, dy: -2).intersects(rect) }) {
                rect.origin.y = max(hit.minY - size.height - 4, 4)
                if rect.minY <= 4 { rect.origin.x = hit.maxX + 4; break }   // no room above: sit beside it
            }
            taken.append(rect)
            placed[item.id] = rect.origin
        }
        return placed
    }

    // MARK: Moving plants

    /// Spots in the scene, keyed by artwork id (see BalconyScene.layout).
    private var layout: [String: GardenSpot] {
        BalconyScene.layout(BalconyScene.items.compactMap { item in owner(of: item).map { (item, $0) } })
    }

    /// The spot a dragged plant would land in: the nearest one it fits, if the finger is close enough.
    private func target(for item: GardenItem) -> GardenSpot? {
        guard let from = layout[item.id] else { return nil }
        let point = CGPoint(x: from.anchor.x + dragOffset.width, y: from.anchor.y + dragOffset.height)
        func distance(_ spot: GardenSpot) -> CGFloat { hypot(spot.anchor.x - point.x, spot.anchor.y - point.y) }
        guard let nearest = BalconyScene.spots.filter(item.fits).min(by: { distance($0) < distance($1) }),
              distance(nearest) < 80 else { return nil }
        return nearest
    }

    private func moveGesture(for item: GardenItem) -> some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .named("garden"))
            .onChanged { value in
                dragging = item.id
                dragOffset = value.translation
            }
            .onEnded { _ in
                drop(item)
                withAnimation(.spring(duration: 0.3)) { dragging = nil; dragOffset = .zero }
            }
    }

    /// Puts the plant in the spot under it. If another plant is there, the two swap places,
    /// as long as that plant fits where this one came from (a floor pot can't go up on a hook).
    private func drop(_ item: GardenItem) {
        let current = layout
        guard let from = current[item.id], let to = target(for: item), to != from, let plant = owner(of: item) else { return }
        if let otherID = current.first(where: { $0.value == to })?.key {
            guard let other = BalconyScene.items.first(where: { $0.id == otherID }), other.fits(from),
                  let otherPlant = owner(of: other) else { return }
            garden.move(otherPlant.id, to: from.id)
        }
        garden.move(plant.id, to: to.id)
    }

    /// While dragging: a soft ring on every spot the plant fits, green on the one it would land in.
    private func spotMarkers(for item: GardenItem) -> some View {
        let landing = target(for: item)
        return ForEach(BalconyScene.spots.filter(item.fits)) { spot in
            let on = spot == landing
            let size = spot.kind == .hanging ? CGSize(width: 18, height: 18) : CGSize(width: 64 * spot.depth, height: 22 * spot.depth)
            Ellipse()
                .fill(.white.opacity(on ? 0.55 : 0.3))
                .overlay(Ellipse().stroke(on ? Color.kGreen : .white, lineWidth: on ? 3 : 1.5))
                .frame(width: size.width, height: size.height)
                .position(x: spot.anchor.x, y: spot.anchor.y + (spot.kind == .hanging ? 12 : 0))
                .allowsHitTesting(false)
        }
    }

    /// Saved spaces, plus any space name a plant points to that isn't saved (plants added before spaces existed).
    /// "Balcony" when there are none, as in the Figma demo garden.
    private var spaceNames: [String] {
        var names = spaces.spaces.map(\.name)
        for name in garden.plants.compactMap(\.space) where !names.contains(name) { names.append(name) }
        return names.isEmpty ? ["Balcony"] : names
    }

    private var currentSpace: String {
        if let picked, spaceNames.contains(picked) { return picked }
        return spaceNames[0]
    }

    /// The space's own sun, from its setup ("About 3 hrs of sun"). A space name that only a plant
    /// mentions was never set up, so it has no sun to show.
    private var sunLine: String {
        spaces.spaces.first { $0.name == currentSpace }?.lightSummary ?? "Sun not set up yet"
    }

    /// Plants in the space shown. Plants with no space (the demo garden) count as being in the first one.
    private var plantsHere: [GardenPlant] {
        garden.plants.filter { ($0.space ?? spaceNames[0]) == currentSpace }
    }

    /// The Figma balcony has artwork for six plants. Only those are shown; plants without artwork stay off the scene for now.
    private var placedItems: [GardenItem] {
        let spots = layout
        return BalconyScene.items.filter { spots[$0.id] != nil }
    }

    /// The user's plant drawn by this artwork: same dataset plant, or (for Tulsi, not in the dataset) same name.
    private func owner(of item: GardenItem) -> GardenPlant? {
        plantsHere.first { plant in
            if let id = item.dataId { return plant.dataId == id }
            return plant.name == item.id
        }
    }

    /// Soft cream fade at the top of the scene, so the picture blends into the header.
    private var topFade: some View {
        LinearGradient(colors: [Color(hex: 0xF6F1E9), Color(hex: 0xF6F1E9, opacity: 0)], startPoint: .top, endPoint: .bottom)
            .frame(height: 40)
            .allowsHitTesting(false)
    }

    /// "Add plant" button and the space page dots, floating over the bottom of the scene.
    private var bottomBar: some View {
        addPlantRow
        .padding(.horizontal, 14)
        .padding(.bottom, 14)
    }

    private var addPlantRow: some View {
        HStack {
            Button { shell.showAddSheet = true } label: {
                HStack(spacing: 8) {
                    Text("+").font(.system(size: 18, weight: .bold))
                    Text("Add plant").font(.system(size: 12.5, weight: .semibold))
                }
                .foregroundStyle(.white)
                .padding(.leading, 10).padding(.trailing, 12).padding(.vertical, 8)
                .background(Color.kGreen, in: Capsule())
            }
            .buttonStyle(.plain)
            Spacer()
        }
        .overlay { Image("page_dots").resizable().frame(width: 56, height: 24) }
    }

    /// A plant needs care if any of today's tasks is for it.
    private func needsCare(_ plant: GardenPlant?) -> Bool {
        guard let plant else { return false }
        return garden.openTasks.contains { $0.plant.id == plant.id }
    }
}

/// Name label over a plant. Amber dot = needs care today, green dot = all good (Figma "Pin").
struct GardenPin: View {
    let label: String
    let needsCare: Bool

    /// The pin's size, measured the same way it is drawn, so the scene can keep pins from covering each other.
    static func size(for label: String) -> CGSize {
        let font = UIFont.systemFont(ofSize: 12, weight: .semibold)
        let text = (label as NSString).size(withAttributes: [.font: font])
        return CGSize(width: ceil(text.width) + 10 + 7 + 6 + 11, height: ceil(text.height) + 10)
    }

    var body: some View {
        HStack(spacing: 6) {
            Image(needsCare ? "pin_dot_due" : "pin_dot_healthy").resizable().frame(width: 7, height: 7)
            Text(label).font(.system(size: 12, weight: .semibold)).foregroundStyle(Color(hex: 0x1D2A1F))
        }
        .padding(.leading, 10).padding(.trailing, 11).padding(.vertical, 5)
        .background(.white.opacity(0.96), in: RoundedRectangle(cornerRadius: 12))
        .shadow(color: Color(hex: 0x291F0F, opacity: 0.16), radius: 2, y: 2)
    }
}

/// Small white weather card in the header (Figma "Weather"). Fixed text until we have real weather.
/// Weather and the space's sun. The weather line is still a placeholder (no weather source yet).
struct WeatherCard: View {
    var sunLine = "About 4 hrs of sun"

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "sun.min")
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(Color(hex: 0xF2A900))
            VStack(alignment: .leading, spacing: 0) {
                Text("Sunny 22°C").font(.system(size: 14, weight: .bold)).foregroundStyle(Color.kInk)
                Text(sunLine).font(.system(size: 11)).foregroundStyle(Color.kSubtle)
            }
            .lineLimit(1)
            .fixedSize()   // never wrap; the card grows to fit instead
        }
        .padding(.leading, 12).padding(.trailing, 14).padding(.vertical, 7)
        .background(.white, in: RoundedRectangle(cornerRadius: 24))
        .shadow(color: Color(hex: 0x4D4066, opacity: 0.12), radius: 7, y: 4)
    }
}

#Preview("My Garden") {
    MyGardenView().previewEnvironment()
}

#Preview("My Garden, empty") {
    MyGardenView()
        .environment(PlantStore())
        .environment(Garden(plants: [], tasks: [], isDemo: false))
        .environment(SpaceStore(spaces: []))
        .environment(ShellModel())
}

#Preview("Pins") {
    VStack(spacing: 12) {
        GardenPin(label: "Marigold", needsCare: true)
        GardenPin(label: "Spider plant", needsCare: false)
        WeatherCard()
    }
    .padding()
    .background(Color.kBackground)
}

/// A plant's shadow, worked out from where it stands and how big it is drawn, so it follows the plant.
/// Floor plants: a dark patch under the pot plus a soft one stretching right, the way the railing's
/// shadows fall in the balcony picture (light from the left). Hanging and shelf plants: a soft dark
/// copy of the plant on the wall just behind it.
struct PlantShadow: View {
    let item: GardenItem
    let spot: GardenSpot

    private let ink = Color(hex: 0x2A2118)

    var body: some View {
        let frame = item.place(item.plantFrame, in: spot)
        let k = frame.height / item.plantFrame.height
        // The pot is about 60 points wide at full size; the leaves decide how long the shadow is.
        let pot = 60 * k
        let length = min(frame.width, 170 * k) * 1.1

        if spot.kind == .floor {
            ZStack(alignment: .topLeading) {
                Ellipse()
                    .fill(ink.opacity(0.22))
                    .frame(width: length, height: pot * 0.38)
                    .blur(radius: 6 * k)
                    .offset(x: spot.anchor.x - pot * 0.3, y: spot.anchor.y - pot * 0.3)
                Ellipse()
                    .fill(ink.opacity(0.35))
                    .frame(width: pot * 1.05, height: pot * 0.22)
                    .blur(radius: 3 * k)
                    .offset(x: spot.anchor.x - pot * 0.5, y: spot.anchor.y - pot * 0.14)
            }
        } else {
            Image(item.plant).renderingMode(.template).resizable().scaledToFill()
                .foregroundStyle(ink)
                .frame(width: frame.width, height: frame.height)
                .blur(radius: 5)
                .opacity(0.16)
                .offset(x: frame.minX + 10, y: frame.minY + 8)
        }
    }
}
