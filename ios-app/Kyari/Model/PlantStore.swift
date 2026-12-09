// PlantStore.swift
// Reads the care facts (plants.json) and the growth-stage pictures that ship inside the app.
// Nothing is downloaded at runtime.
import SwiftUI
import UIKit

/// Loads the plant data once at launch and hands out plants and their pictures.
/// `@Observable` so it can go into the environment like the Garden does.
@Observable
final class PlantStore {
    let plants: [Plant]

    init() {
        // `guard ... else` handles the "file missing or broken" case first and leaves an empty list,
        // so the app still opens and just shows no care facts.
        guard let url = Bundle.main.url(forResource: "plants", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let list = try? JSONDecoder().decode([Plant].self, from: data) else {
            plants = []
            return
        }
        plants = list
    }

    /// Plants whose common, botanical or Hindi (Hinglish) name contains the text, A to Z.
    /// Empty text gives every plant. Searching "Genda" finds Marigold.
    func search(_ text: String) -> [Plant] {
        let query = text.trimmingCharacters(in: .whitespaces)
        let matches = query.isEmpty ? plants : plants.filter {
            $0.commonName.localizedCaseInsensitiveContains(query) || $0.scientificName.localizedCaseInsensitiveContains(query)
                || ($0.hinglishName?.localizedCaseInsensitiveContains(query) ?? false)
        }
        return matches.sorted { $0.commonName.localizedCaseInsensitiveCompare($1.commonName) == .orderedAscending }
    }

    /// Care facts for a dataset plant_id, or nil if this plant isn't in plants.json.
    func plant(_ id: Int) -> Plant? {
        plants.first { $0.plantId == String(id) }
    }

    /// Our Blender render of the plant at a growth stage, e.g. stage_67_s3.png.
    /// These PNGs are plain bundle files (not in the asset catalog), so we load them by path.
    func stageImage(_ plant: Plant, _ stage: GrowthStage) -> UIImage? {
        guard let path = Bundle.main.path(forResource: "stage_\(plant.plantId)_s\(stage.rawValue)", ofType: "png") else {
            return nil
        }
        return UIImage(contentsOfFile: path)
    }
}
