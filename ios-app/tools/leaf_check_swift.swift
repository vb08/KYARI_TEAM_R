// leaf_check_swift.swift — run the app's leaf-check Vision code on the Mac and compare with the Python Core ML answers.
//
// Purpose : prove the iOS Diagnosis code (LeafDiagnoser.swift: VNCoreMLRequest, .centerCrop, EXIF orientation)
//           gives the same answers as the team's Python Core ML check, on the same photos.
// Inputs  : 1) compiled model folder KyariLeafProblem_B.mlmodelc
//           2) answers CSV with columns photo,label,run2b (Team R/vee/run2b_check/run2b_phone_answers.csv)
//           3) photo folder the `photo` paths are relative to (Team R/06_Apps/Kyari_mac_kit/phone_tests)
// Outputs : stdout: photos read, top-1 vs label, agreement with the Python answers, and each disagreement.
// How run : xcrun coremlcompiler compile Kyari/Models/KyariLeafProblem_B.mlpackage /tmp/m
//           swift tools/leaf_check_swift.swift /tmp/m/KyariLeafProblem_B.mlmodelc <answers.csv> <photo dir>
// Note    : Mac Vision, not the phone; Neural Engine / GPU rounding can flip a near-tie answer.
import CoreML
import Foundation
import ImageIO
import Vision

let args = CommandLine.arguments
guard args.count == 4 else { print("usage: leaf_check_swift <mlmodelc> <answers.csv> <photo dir>"); exit(1) }
let model = try VNCoreMLModel(for: MLModel(contentsOf: URL(fileURLWithPath: args[1])))
let lines = try String(contentsOfFile: args[2], encoding: .utf8).split(whereSeparator: \.isNewline).dropFirst()

var n = 0, right = 0, same = 0
var diffs: [String] = []
var confRight: [Float] = [], confWrong: [Float] = []
for line in lines {
    let cols = line.split(separator: ",", omittingEmptySubsequences: false).map(String.init)
    guard cols.count >= 3 else { continue }
    let (photo, label, python) = (cols[0], cols[1], cols[2].trimmingCharacters(in: .whitespacesAndNewlines))
    let url = URL(fileURLWithPath: args[3]).appending(path: photo)
    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(src, 0, nil) else { print("cannot read \(photo)"); continue }
    // Same as the app: hand Vision the EXIF orientation, like UIImage.imageOrientation does on the phone.
    let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any]
    let raw = (props?[kCGImagePropertyOrientation] as? UInt32) ?? 1
    let orientation = CGImagePropertyOrientation(rawValue: raw) ?? .up

    let request = VNCoreMLRequest(model: model)
    request.imageCropAndScaleOption = .centerCrop
    try VNImageRequestHandler(cgImage: image, orientation: orientation).perform([request])
    guard let top = (request.results as? [VNClassificationObservation])?.max(by: { $0.confidence < $1.confidence }) else { continue }
    n += 1
    if top.identifier == label { right += 1; confRight.append(top.confidence) } else { confWrong.append(top.confidence) }
    if top.identifier == python { same += 1 } else { diffs.append("\(photo): swift \(top.identifier) (\(String(format: "%.2f", top.confidence))) vs python \(python), label \(label)") }
}
print("photos \(n) | swift top-1 vs label \(right)/\(n) = \(String(format: "%.1f", 100 * Double(right) / Double(max(n, 1))))% | same answer as python \(same)/\(n)")
func median(_ a: [Float]) -> String { a.isEmpty ? "-" : String(format: "%.2f", a.sorted()[a.count / 2]) }
print("median top confidence: right \(median(confRight)) (\(confRight.count)), wrong \(median(confWrong)) (\(confWrong.count)); right below 0.6: \(confRight.filter { $0 < 0.6 }.count)")
diffs.forEach { print("  differs: \($0)") }
