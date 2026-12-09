// PlantIdentifier.swift
// The plant identification "engine" seen from the app's side.
// Screens only ever talk to the PlantIdentifier protocol below. Today the app uses PlaceholderIdentifier,
// which never finds a plant. When the on-device model is ready (BioCLIP 2 as Core ML,
// KyariPlantID_215.mlpackage), we add one new type that conforms to PlantIdentifier and swap it in
// where AddPlantFlow is created. No screen has to change.
import UIKit

/// One possible answer for a photo: a plant from the dataset and how sure the model is (0...1).
struct PlantGuess: Identifiable {
    let plant: Plant
    let confidence: Double
    var id: String { plant.id }
}

/// Anything that can name a plant from a photo.
/// `async` because a real model takes a moment; `throws` so it can say "I can't do this right now".
protocol PlantIdentifier {
    /// Returns the best guesses, most likely first. An empty list means "no idea".
    func identify(_ photo: UIImage) async throws -> [PlantGuess]
}

/// Errors any identifier can report. `LocalizedError` gives each case a sentence we can show on screen.
enum IdentifyError: LocalizedError {
    case modelNotReady

    var errorDescription: String? {
        switch self {
        case .modelNotReady:
            "Plant identification isn't ready yet. Choose your plant from the list instead."
        }
    }
}

/// Stand-in until the real model is added. It waits a moment (so the "Identifying…" state can be seen
/// and tested) and then says the model isn't ready, which sends the user to the plant list.
struct PlaceholderIdentifier: PlantIdentifier {
    var delay: Duration = .seconds(1.5)

    func identify(_ photo: UIImage) async throws -> [PlantGuess] {
        try await Task.sleep(for: delay)
        throw IdentifyError.modelNotReady
    }
}

/// For previews and tests: always "finds" the plants it was given, with made-up confidences.
/// Lets us see the success screen today without a model.
struct PreviewIdentifier: PlantIdentifier {
    let answers: [Plant]

    func identify(_ photo: UIImage) async throws -> [PlantGuess] {
        try await Task.sleep(for: .seconds(0.5))
        return answers.enumerated().map { index, plant in
            PlantGuess(plant: plant, confidence: max(0.1, 0.9 - Double(index) * 0.25))
        }
    }
}
