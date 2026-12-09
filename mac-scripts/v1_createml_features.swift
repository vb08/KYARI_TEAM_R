// Purpose: V1 workaround - Create ML "plain" leaf model in two stages, because MLImageClassifier crashes on this Mac
//          (macOS 26.5.2, 16 GB) with Vision "CVPixelBufferPool Width = 0, Height = 0" once train > ~5k images,
//          although every one of the 104,253 images passes VNGenerateImageFeaturePrintRequest on its own.
//          Same recipe as 06_Apps/Kyari_mac_kit/createml_leaf.swift (plain): scenePrint revision 2 features +
//          Create ML logistic regressor, maxIterations 50, validation = val. No augmentation.
// Inputs:  <data> with train/val/test/test_unseen_source/<class>/<image>;  <out> folder
// Outputs: <out>/features/<split>_<chunk>.bin (+ .txt labels) cache; <out>/report_plain.md;
//          <out>/KyariLeafCreateML_plain_head.mlmodel (logistic regressor on 768 scenePrint features, NOT an image model:
//          for the app it needs Vision feature print first, or a pipeline model).
// Run:     swiftc -O v1_createml_features.swift -o v1_createml_features && ./v1_createml_features ~/kyari_data ~/kyari_out
// Resume:  features are saved per chunk of CHUNK images; a re-run skips finished chunks.
// Checked: feature extraction ran on all 104,253 images with 0 errors (v1_vision_check.log, 25 Nov); scores below are
//          Create ML evaluation on held-out sets. Differences vs MLImageClassifier: image scaling may differ (Vision default).
import CreateML
import Foundation
import Vision

let CHUNK = 5000
let MAX_ITERATIONS = 50
let FEATURE_REVISION = VNGenerateImageFeaturePrintRequestRevision2
let SPLITS = ["train", "val", "test", "test_unseen_source"]

let args = CommandLine.arguments
let data = URL(fileURLWithPath: (args[1] as NSString).expandingTildeInPath)
let out = URL(fileURLWithPath: (args[2] as NSString).expandingTildeInPath)
let featDir = out.appendingPathComponent("features")
try FileManager.default.createDirectory(at: featDir, withIntermediateDirectories: true)

func log(_ s: String) { print("\(Date()) \(s)"); fflush(stdout) }

/// All (label, url) pairs of a split, sorted so chunks are stable across runs.
func listSplit(_ split: String) -> [(String, URL)] {
    let root = data.appendingPathComponent(split)
    var items: [(String, URL)] = []
    for label in (try? FileManager.default.contentsOfDirectory(atPath: root.path))?.sorted() ?? [] where !label.hasPrefix(".") {
        let dir = root.appendingPathComponent(label)
        for f in ((try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []).sorted() where !f.hasPrefix(".") {
            items.append((label, dir.appendingPathComponent(f)))
        }
    }
    return items
}

/// scenePrint v2 feature vector (768 floats) for one image.
func featurePrint(_ url: URL) throws -> [Float] {
    let req = VNGenerateImageFeaturePrintRequest()
    req.revision = FEATURE_REVISION
    try VNImageRequestHandler(url: url).perform([req])
    guard let obs = req.results?.first else { throw NSError(domain: "kyari", code: 1, userInfo: [NSLocalizedDescriptionKey: "no feature print: \(url.path)"]) }
    return obs.data.withUnsafeBytes { Array($0.bindMemory(to: Float.self)) }
}

/// Extracts (or loads cached) features for a split. Returns labels and flat feature rows.
func features(_ split: String) throws -> (labels: [String], rows: [[Float]]) {
    let items = listSplit(split)
    var labels: [String] = [], rows: [[Float]] = []
    for start in stride(from: 0, to: items.count, by: CHUNK) {
        let name = "\(split)_\(start / CHUNK)"
        let bin = featDir.appendingPathComponent(name + ".bin"), txt = featDir.appendingPathComponent(name + ".txt")
        let part = Array(items[start..<min(start + CHUNK, items.count)])
        if !FileManager.default.fileExists(atPath: txt.path) {
            var flat: [Float] = []
            for (_, url) in part { try autoreleasepool { flat += try featurePrint(url) } }
            try flat.withUnsafeBufferPointer { Data(buffer: $0) }.write(to: bin)
            try part.map { $0.0 }.joined(separator: "\n").write(to: txt, atomically: true, encoding: .utf8)  // written last = chunk done
            log("\(name): extracted \(part.count) images")
        }
        let chunkLabels = try String(contentsOf: txt, encoding: .utf8).components(separatedBy: "\n")
        let flat = try Data(contentsOf: bin).withUnsafeBytes { Array($0.bindMemory(to: Float.self)) }
        let dim = flat.count / chunkLabels.count
        for i in 0..<chunkLabels.count { rows.append(Array(flat[i * dim..<(i + 1) * dim])) }
        labels += chunkLabels
    }
    log("\(split): \(labels.count) images, \(Set(labels).count) classes")
    return (labels, rows)
}

/// Create ML table: "label" + one Double column per feature.
func table(_ f: (labels: [String], rows: [[Float]])) throws -> MLDataTable {
    var dict: [String: MLDataValueConvertible] = ["label": f.labels]
    for j in 0..<f.rows[0].count { dict[String(format: "f%03d", j)] = f.rows.map { Double($0[j]) } }
    return try MLDataTable(dictionary: dict)
}

let t0 = Date()
var tables: [String: MLDataTable] = [:]
for s in SPLITS { tables[s] = try table(try features(s)) }
let featureCols = tables["train"]!.columnNames.filter { $0 != "label" }
log("training logistic regressor on \(featureCols.count) features ...")
let params = MLLogisticRegressionClassifier.ModelParameters(validation: .table(tables["val"]!), maxIterations: MAX_ITERATIONS)
let model = try MLLogisticRegressionClassifier(trainingData: tables["train"]!, targetColumn: "label", featureColumns: featureCols, parameters: params)
let mins = Int(Date().timeIntervalSince(t0) / 60)

func top1(_ m: MLClassifierMetrics) -> String { String(format: "%.1f%%", (1 - m.classificationError) * 100) }
var lines = ["# Kyari leaf model, Create ML (plain), \(mins) min on vandana's Mac (M4, 16 GB, macOS 26.5.2)", "",
             "Method: scenePrint v2 features (Vision) + Create ML logistic regressor, maxIterations \(MAX_ITERATIONS), no augmentation.",
             "Two-stage workaround: MLImageClassifier crashed (Vision CVPixelBufferPool 0x0) on > ~5k train images on this Mac.", "",
             "Score to beat: current BioCLIP model test 94.2%, outside 63.6%; model B outside 69.7% (2,368 photos).", "",
             "| Set | Images | Top-1 accuracy |", "|---|---|---|",
             "| train | \(tables["train"]!.rows.count) | \(top1(model.trainingMetrics)) |",
             "| val | \(tables["val"]!.rows.count) | \(top1(model.validationMetrics)) |"]
var details: [String] = []
for s in ["test", "test_unseen_source"] {
    let m = model.evaluation(on: tables[s]!)
    lines.append("| \(s) | \(tables[s]!.rows.count) | \(top1(m)) |")
    details += ["", "## \(s): precision / recall per class", "```", "\(m.precisionRecall)", "```", "", "## \(s): confusion", "```", "\(m.confusion)", "```"]
}
let report = (lines + details).joined(separator: "\n") + "\n"
try report.write(to: out.appendingPathComponent("report_plain.md"), atomically: true, encoding: .utf8)
try model.write(to: out.appendingPathComponent("KyariLeafCreateML_plain_head.mlmodel"),
                metadata: MLModelMetadata(author: "Team R (vandana)", shortDescription: "Kyari leaf classifier head: logistic regression on Vision scenePrint v2 features (768), 14 classes, plain", version: "1"))
log("DONE"); print(lines.joined(separator: "\n"))
