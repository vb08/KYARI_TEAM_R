// GardenSpots.swift
// Where plants can stand in the My Garden balcony scene, and how a plant's Figma artwork is drawn in any spot.
// Figma "My Garden / Balcony" (235:2731) has one plant hanging, one on the wall shelf and four on the floor.
// Figma has no grid, so the spots are laid out on the balcony picture by hand: nine floor spots, one in the
// middle of each tile of the three tile rows, the shelf (Tulsi only) and two hooks (hanging plants only).
// The Figma plants start where Figma puts them. All numbers are Figma scene points (402 x 635).
import SwiftUI

enum SpotKind { case floor, shelf, hanging }

struct GardenSpot: Identifiable, Equatable {
    let id: String            // saved on the plant, e.g. "floor-4"
    let kind: SpotKind
    let anchor: CGPoint       // floor and shelf: where the bottom of the pot stands; hanging: the hook

    /// The floor is drawn in perspective, so plants further back look smaller.
    var depth: CGFloat { kind == .floor ? Self.depth(at: anchor.y) : 1 }

    /// Size on the floor at a height in the scene: 0.8 at Figma's back pot (y 439), 1.1 at its front pot (y 544).
    static func depth(at y: CGFloat) -> CGFloat { 0.8 + (y - 439) / (544 - 439) * 0.3 }
}

extension BalconyScene {
    static let spots: [GardenSpot] = {
        // Three rows of floor tiles, three tiles each; the pot stands in the middle of its tile.
        // Tile lines in the picture: rows at y 392 / 434 / 497 / 586, columns lean outwards towards the front.
        // The back row (against the wall) is listed last so the ids saved before it was added keep their meaning.
        let rows: [(y: CGFloat, xs: [CGFloat])] = [(470, [62, 180, 313]), (548, [62, 182, 330]), (415, [76, 179, 287])]
        var all: [GardenSpot] = []
        for (r, row) in rows.enumerated() {
            for (c, x) in row.xs.enumerated() {
                all.append(GardenSpot(id: "floor-\(r * 3 + c)", kind: .floor, anchor: CGPoint(x: x, y: row.y)))
            }
        }
        all.append(GardenSpot(id: "shelf", kind: .shelf, anchor: CGPoint(x: 354, y: 241)))
        all.append(GardenSpot(id: "hang-0", kind: .hanging, anchor: CGPoint(x: 62, y: 0)))
        all.append(GardenSpot(id: "hang-1", kind: .hanging, anchor: CGPoint(x: 215, y: 0)))
        return all
    }()

    static func spot(_ id: String?) -> GardenSpot? { spots.first { $0.id == id } }

    /// Which spot each plant stands in, keyed by artwork id: the spot the user moved it to if it is still free,
    /// else its Figma spot, else the first free spot it fits. A plant with no free spot is left out
    /// (it is then not drawn).
    static func layout(_ owned: [(item: GardenItem, plant: GardenPlant)]) -> [String: GardenSpot] {
        var result: [String: GardenSpot] = [:]
        var taken: Set<String> = []
        func put(_ item: GardenItem, _ spot: GardenSpot) { result[item.id] = spot; taken.insert(spot.id) }

        // Plants the user moved go first, so their choice wins over a default.
        for (item, plant) in owned {
            if let spot = spot(plant.spot), item.fits(spot), !taken.contains(spot.id) { put(item, spot) }
        }
        for (item, _) in owned where result[item.id] == nil {
            if let home = spot(item.home), !taken.contains(home.id) { put(item, home); continue }
            if let free = spots.first(where: { item.fits($0) && !taken.contains($0.id) }) { put(item, free) }
        }
        return result
    }
}

extension GardenItem {
    var homeSpot: GardenSpot { BalconyScene.spot(home)! }

    func fits(_ spot: GardenSpot) -> Bool { kinds.contains(spot.kind) }

    /// The floor depth the artwork was drawn for, from where Figma puts it. Only floor artwork goes on the floor.
    private var floorDepth: CGFloat { GardenSpot.depth(at: base.y) }

    /// How much bigger or smaller the artwork is drawn in a spot than in its Figma spot.
    func scale(in spot: GardenSpot) -> CGFloat {
        switch spot.kind {
        case .floor: spot.depth / floorDepth
        case .shelf: min(1, 150 / plantFrame.height)   // keep shelf plants about Tulsi's size
        case .hanging: 1
        }
    }

    /// A Figma frame (plant, shadow) moved so the pot's base lands on the spot, resized for that spot.
    func place(_ frame: CGRect, in spot: GardenSpot) -> CGRect {
        let k = scale(in: spot)
        return CGRect(x: spot.anchor.x + (frame.minX - base.x) * k, y: spot.anchor.y + (frame.minY - base.y) * k,
                      width: frame.width * k, height: frame.height * k)
    }

    /// Where a touch picks up the plant: the pot and the plant just above it, not the see-through edges.
    func grabArea(in spot: GardenSpot) -> CGRect {
        if spot.kind == .hanging {   // the basket hangs about 60 to 240 pt below the hook
            return CGRect(x: spot.anchor.x - 50, y: spot.anchor.y + 60, width: 100, height: 180)
        }
        let k = scale(in: spot) * (spot.kind == .floor ? floorDepth : 1)   // size on screen
        // Pot plus a little above it; taller reached over the plant behind and picked up the wrong one.
        return CGRect(x: spot.anchor.x - 38 * k, y: spot.anchor.y - 70 * k, width: 76 * k, height: 70 * k)
    }

    /// The name pin keeps its Figma place relative to the plant.
    func pin(in spot: GardenSpot) -> CGPoint {
        let k = scale(in: spot)
        return CGPoint(x: spot.anchor.x + (pin.x - base.x) * k, y: spot.anchor.y + (pin.y - base.y) * k)
    }
}
