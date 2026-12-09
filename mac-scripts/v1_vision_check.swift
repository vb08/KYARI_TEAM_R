// Purpose: V1 - find the image(s) that make Create ML crash with Vision "CVPixelBufferPool Width = 0, Height = 0".
// Inputs:  <data folder> [split ...] (default train val test test_unseen_source)
// Outputs: stdout: "BAD<TAB>path<TAB>error" per failing image, progress every 5,000 images, "DONE n bad".
// Run:     swiftc -O v1_vision_check.swift -o v1_vision_check && ./v1_vision_check ~/kyari_data > ../logs/v1_vision_check.log
// Checked: runs the same Vision request family Create ML's scenePrint uses (VNGenerateImageFeaturePrintRequest) on each file.
import Foundation
import Vision
let PROGRESS_EVERY = 5000
let args = CommandLine.arguments
let data = URL(fileURLWithPath: (args[1] as NSString).expandingTildeInPath)
let splits = args.count > 2 ? Array(args[2...]) : ["train", "val", "test", "test_unseen_source"]
var n = 0, bad = 0
for split in splits {
    let walker = FileManager.default.enumerator(at: data.appendingPathComponent(split), includingPropertiesForKeys: nil)!
    for case let url as URL in walker where !url.hasDirectoryPath {
        n += 1
        autoreleasepool {
            let req = VNGenerateImageFeaturePrintRequest()
            do { try VNImageRequestHandler(url: url).perform([req]) }
            catch { bad += 1; print("BAD\t\(url.path)\t\(error)"); fflush(stdout) }
        }
        if n % PROGRESS_EVERY == 0 { print("progress \(n) images, \(bad) bad"); fflush(stdout) }
    }
}
print("DONE \(n) images, \(bad) bad")
