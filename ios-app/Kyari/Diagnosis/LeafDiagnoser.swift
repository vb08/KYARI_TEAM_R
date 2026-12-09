// LeafDiagnoser.swift
// The leaf check "engine" seen from the app's side, like PlantIdentifier for plant names.
// Screens only talk to the LeafDiagnoser protocol. The real one, CoreMLLeafDiagnoser, runs the team's leaf model
// on the phone: KyariLeafProblem_B (BioCLIP 2 run 2 B, 14 classes, 8-bit Core ML, made by Kyari_mac_kit/leaf_coreml.py).
//
// Inputs:  a UIImage (camera or photo library).
// Outputs: the 14 class probabilities, best first.
// Preprocessing: same as training eval and leaf_coreml.py: shorter side to 224, centre crop 224 x 224
//   (Vision's .centerCrop). Scaling to 0...1 and the BioCLIP mean/std are done inside the model.
//   No flip averaging: the phone score below was measured without it.
// Checked: leaf_coreml_check.md (140 photos, Core ML = PyTorch on 100%); team phone set 88 photos, 90.9% top-1
//   (vee8 diagnostics, 8 Dec). tools/leaf_check_swift.swift runs this same Vision code on the Mac for a re-check.
//
// The model file (291 MB) is NOT in git (GitHub's limit is 100 MB). Put KyariLeafProblem_B.mlpackage into
// Kyari/Models/ before building; Xcode compiles it into the app as KyariLeafProblem_B.mlmodelc.
// Without it the app still builds and the Diagnosis tab says the leaf check isn't installed.
import CoreML
import UIKit
import Vision

/// One possible problem and how sure the model is (0...1).
struct LeafGuess: Identifiable, Hashable, Codable {
    let problem: LeafProblem
    let confidence: Double
    var id: String { problem.rawValue }
}

/// What the model said about one photo.
struct LeafDiagnosis: Hashable, Codable {
    /// All 14 classes, most likely first.
    let guesses: [LeafGuess]

    var top: LeafGuess { guesses[0] }
    var second: LeafGuess? { guesses.count > 1 ? guesses[1] : nil }

    /// Below this the report shows "we're not sure" and the second answer next to the first
    /// (fix 7 in "Things need to be improved in the model": confident wrong answers are common,
    /// median confidence was 0.83 when right and 0.59 when wrong on outside photos).
    static let sureThreshold = 0.6

    var isSure: Bool { top.confidence >= Self.sureThreshold }
    /// The photo isn't usable: the model's own "Not a leaf or unclear" class won.
    var isUnclear: Bool { top.problem == .notALeaf }
}

/// Anything that can check a leaf photo. `async` because the model takes a moment.
protocol LeafDiagnoser {
    func diagnose(_ photo: UIImage) async throws -> LeafDiagnosis
}

enum DiagnoseError: LocalizedError {
    case modelMissing
    case badPhoto
    case noAnswer

    var errorDescription: String? {
        switch self {
        case .modelMissing: "The leaf check isn't installed on this phone yet."
        case .badPhoto: "We couldn't read this photo. Try another one."
        case .noAnswer: "The leaf check gave no answer. Try another photo."
        }
    }
}

/// Runs KyariLeafProblem_B on the phone. No network.
final class CoreMLLeafDiagnoser: LeafDiagnoser, @unchecked Sendable {
    static let modelName = "KyariLeafProblem_B"
    /// One copy for the whole app: loading a 291 MB model takes a few seconds, so we do it once.
    static let shared = CoreMLLeafDiagnoser()

    /// Loaded on first use. `NSLock` keeps two checks from loading it twice at the same time.
    private var model: VNCoreMLModel?
    private let lock = NSLock()

    /// true when the compiled model is inside the app.
    static var isInstalled: Bool {
        Bundle.main.url(forResource: modelName, withExtension: "mlmodelc") != nil
    }

    private func loadModel() throws -> VNCoreMLModel {
        lock.lock(); defer { lock.unlock() }
        if let model { return model }
        guard let url = Bundle.main.url(forResource: Self.modelName, withExtension: "mlmodelc") else {
            throw DiagnoseError.modelMissing
        }
        let config = MLModelConfiguration()
        config.computeUnits = .all   // Neural Engine when it can
        let loaded = try VNCoreMLModel(for: MLModel(contentsOf: url, configuration: config))
        model = loaded
        return loaded
    }

    func diagnose(_ photo: UIImage) async throws -> LeafDiagnosis {
        guard let cgImage = photo.cgImage else { throw DiagnoseError.badPhoto }
        let orientation = CGImagePropertyOrientation(photo.imageOrientation)
        // Vision work is slow, so it runs off the main thread; the continuation hands the answer back.
        return try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    let request = VNCoreMLRequest(model: try self.loadModel())
                    request.imageCropAndScaleOption = .centerCrop   // = resize short side 224 + centre crop
                    try VNImageRequestHandler(cgImage: cgImage, orientation: orientation).perform([request])
                    let observations = (request.results as? [VNClassificationObservation]) ?? []
                    let guesses = observations
                        .compactMap { obs in LeafProblem(rawValue: obs.identifier).map { LeafGuess(problem: $0, confidence: Double(obs.confidence)) } }
                        .sorted { $0.confidence > $1.confidence }
                    guard !guesses.isEmpty else { throw DiagnoseError.noAnswer }
                    continuation.resume(returning: LeafDiagnosis(guesses: guesses))
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }
}

/// For previews and the Simulator without the model: always gives the same answer after a short wait.
struct PreviewLeafDiagnoser: LeafDiagnoser {
    var answer: LeafProblem = .leafSpot
    var confidence = 0.82

    func diagnose(_ photo: UIImage) async throws -> LeafDiagnosis {
        try await Task.sleep(for: .seconds(1))
        let rest = LeafProblem.allCases.filter { $0 != answer }
        let restShare = (1 - confidence) / Double(rest.count)
        return LeafDiagnosis(guesses: [LeafGuess(problem: answer, confidence: confidence)]
                             + rest.map { LeafGuess(problem: $0, confidence: restShare) })
    }
}

extension CGImagePropertyOrientation {
    /// Camera photos are stored sideways with an orientation flag; Vision needs that flag to see the leaf upright.
    init(_ orientation: UIImage.Orientation) {
        switch orientation {
        case .up: self = .up
        case .down: self = .down
        case .left: self = .left
        case .right: self = .right
        case .upMirrored: self = .upMirrored
        case .downMirrored: self = .downMirrored
        case .leftMirrored: self = .leftMirrored
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}
