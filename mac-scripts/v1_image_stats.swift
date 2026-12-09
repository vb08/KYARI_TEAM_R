// Purpose: V1 - list images with unusual size/shape/format that may crash Vision feature extraction.
// Inputs:  <data folder>;  Outputs: lines "path<TAB>w x h<TAB>bitsPerComponent<TAB>colorModel<TAB>uti" for outliers + counts per format.
// Run:     ./v1_image_stats ~/kyari_data   (compile: swiftc -O v1_image_stats.swift -o v1_image_stats)
// Checked: reads header properties only (ImageIO), no pixel decode; outlier rule: min side < 32 px, aspect > 8, or not 8-bit RGB.
import Foundation
import ImageIO
let MIN_SIDE = 32, MAX_ASPECT = 8.0
let data = URL(fileURLWithPath: (CommandLine.arguments[1] as NSString).expandingTildeInPath)
var formats: [String: Int] = [:]
for split in ["train", "val", "test", "test_unseen_source"] {
    let walker = FileManager.default.enumerator(at: data.appendingPathComponent(split), includingPropertiesForKeys: nil)!
    for case let url as URL in walker where !url.hasDirectoryPath {
        autoreleasepool {
            guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let p = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [String: Any] else { print("\(url.path)\tno properties"); return }
            let w = p["PixelWidth"] as? Int ?? 0, h = p["PixelHeight"] as? Int ?? 0
            let bits = p["Depth"] as? Int ?? 0, model = p["ColorModel"] as? String ?? "?"
            let uti = CGImageSourceGetType(src) as String? ?? "?"
            let orient = p["Orientation"] as? Int ?? 1
            formats["\(uti) \(model) \(bits)bit orient\(orient)", default: 0] += 1
            let aspect = Double(max(w, h)) / Double(max(1, min(w, h)))
            if min(w, h) < MIN_SIDE || aspect > MAX_ASPECT || bits != 8 || model != "RGB" {
                print("\(url.path)\t\(w)x\(h)\t\(bits)\t\(model)\t\(uti)")
            }
        }
    }
}
for (k, v) in formats.sorted(by: { $0.value > $1.value }) { print("FORMAT\t\(k)\t\(v)") }
print("DONE")
