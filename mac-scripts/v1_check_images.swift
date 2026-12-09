// Purpose: V1 - find images Create ML/Vision cannot read (crash: "CVPixelBufferPool Width = 0, Height = 0").
// Inputs:  <data folder> (e.g. ~/kyari_data) with train/val/test/test_unseen_source/<class>/<image>
// Outputs: prints one line per bad file (path, reason) and a summary per split; writes <out>/bad_images.txt
// Run:     swift v1_check_images.swift ~/kyari_data ~/Kyari_local
// Checked: uses Apple ImageIO (same decoders Vision uses); decodes each image fully, not only the header.
import Foundation
import ImageIO

let args = CommandLine.arguments
let data = URL(fileURLWithPath: (args[1] as NSString).expandingTildeInPath)
let outDir = URL(fileURLWithPath: (args[2] as NSString).expandingTildeInPath)
let splits = ["train", "val", "test", "test_unseen_source"]
var bad: [String] = []

func problem(_ url: URL) -> String? {
    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return "cannot open" }
    guard CGImageSourceGetCount(src) > 0 else { return "no image frames" }
    guard let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return "cannot decode" }
    if img.width == 0 || img.height == 0 { return "zero size" }
    return nil
}

for split in splits {
    let root = data.appendingPathComponent(split)
    guard let walker = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.isRegularFileKey]) else { continue }
    var n = 0, nBad = 0
    for case let url as URL in walker {
        guard (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true else { continue }
        n += 1
        if let why = autoreleasepool(invoking: { problem(url) }) {
            nBad += 1
            let line = "\(url.path)\t\(why)"
            bad.append(line); print(line)
        }
    }
    print("\(split): \(n) files, \(nBad) bad")
}
try bad.joined(separator: "\n").write(to: outDir.appendingPathComponent("bad_images.txt"), atomically: true, encoding: .utf8)
print("DONE: \(bad.count) bad files")
