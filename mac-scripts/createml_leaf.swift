// Kyari leaf problem model with Apple Create ML (runs on a Mac, M-series).
// Uses the same photo split as Colab: <data>/train, val, test, test_unseen_source (one folder per class).
// Usage:  swift createml_leaf.swift <data folder> <out folder> [plain|aug]
//   plain = no augmentation (faster, ~1 h on M4); aug = crop + flip augmentation (slower, several hours).
// Output: KyariLeafCreateML_<mode>.mlmodel (only a few MB: Apple's image model is already inside iOS) + report_<mode>.md
import CreateML
import Foundation

let args = CommandLine.arguments
guard args.count >= 3 else { print("usage: swift createml_leaf.swift <data folder> <out folder> [plain|aug]"); exit(1) }
let data = URL(fileURLWithPath: (args[1] as NSString).expandingTildeInPath)
let out = URL(fileURLWithPath: (args[2] as NSString).expandingTildeInPath)
let mode = args.count > 3 ? args[3] : "plain"
try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
func dir(_ s: String) -> MLImageClassifier.DataSource { .labeledDirectories(at: data.appendingPathComponent(s)) }

let aug: MLImageClassifier.ImageAugmentationOptions = mode == "aug" ? [.crop, .flip] : []
let params = MLImageClassifier.ModelParameters(
    validation: .dataSource(dir("val")),
    maxIterations: 50,
    augmentation: aug,
    algorithm: .transferLearning(featureExtractor: .scenePrint(revision: 2), classifier: .logisticRegressor))

let t0 = Date()
print("Training (\(mode)) ... this prints progress; it can take a while.")
let model = try MLImageClassifier(trainingData: dir("train"), parameters: params)
let mins = Int(Date().timeIntervalSince(t0) / 60)

var lines = ["# Kyari leaf model, Create ML (\(mode)), trained in \(mins) min on this Mac", "",
             "Score to beat (current BioCLIP model): test top-1 94.2%, outside top-1 63.6%.", "",
             "| Set | Top-1 accuracy |", "|---|---|",
             String(format: "| train | %.1f%% |", (1 - model.trainingMetrics.classificationError) * 100),
             String(format: "| val | %.1f%% |", (1 - model.validationMetrics.classificationError) * 100)]
var details: [String] = []
for s in ["test", "test_unseen_source"] {
    let m = model.evaluation(on: dir(s))
    lines.append(String(format: "| %@ | %.1f%% |", s, (1 - m.classificationError) * 100))
    details += ["", "## \(s): precision / recall per class", "```", "\(m.precisionRecall)", "```"]
}
let report = (lines + details).joined(separator: "\n") + "\n"
try report.write(to: out.appendingPathComponent("report_\(mode).md"), atomically: true, encoding: .utf8)
try model.write(to: out.appendingPathComponent("KyariLeafCreateML_\(mode).mlmodel"),
                metadata: MLModelMetadata(author: "Team R", shortDescription: "Kyari leaf problem classifier (Create ML, \(mode), 14 classes)", version: "1"))
print(report)
