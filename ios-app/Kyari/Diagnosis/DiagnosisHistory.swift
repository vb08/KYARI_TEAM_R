// DiagnosisHistory.swift
// Saved leaf reports ("Past reports" on the Diagnosis tab, and "52 days ago" on the plant cards).
// Kept on this phone only (diagnoses.json in Application Support), like the garden. Nothing is uploaded.
import SwiftUI
import UIKit

/// One saved check of one leaf photo.
struct DiagnosisReport: Identifiable, Codable, Hashable {
    var id = UUID()
    /// GardenPlant.id, or nil when the user checked a leaf without picking a plant.
    let plantID: String?
    let plantName: String?
    let space: String?
    var date: Date = .now
    let diagnosis: LeafDiagnosis
    /// Small JPEG of the photo (long side 600 px), so the report can show it again.
    let photo: Data?
}

@Observable
final class DiagnosisHistory {
    private(set) var reports: [DiagnosisReport]
    private let fileURL: URL?

    init(reports: [DiagnosisReport] = [], fileURL: URL? = nil) {
        self.reports = reports
        self.fileURL = fileURL
    }

    static var defaultFileURL: URL {
        let dir = URL.applicationSupportDirectory
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appending(path: "diagnoses.json")
    }

    static func loadSaved(from url: URL = defaultFileURL) -> DiagnosisHistory {
        let saved = (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode([DiagnosisReport].self, from: $0) } ?? []
        return DiagnosisHistory(reports: saved, fileURL: url)
    }

    /// Newest first.
    var newestFirst: [DiagnosisReport] { reports.sorted { $0.date > $1.date } }

    func add(_ report: DiagnosisReport) {
        reports.append(report)
        save()
    }

    func remove(_ id: UUID) {
        reports.removeAll { $0.id == id }
        save()
    }

    /// When this plant was last checked, or nil if never.
    func lastChecked(_ plantID: String) -> Date? {
        reports.filter { $0.plantID == plantID }.map(\.date).max()
    }

    private func save() {
        guard let fileURL, let data = try? JSONEncoder().encode(reports) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}

extension UIImage {
    /// A smaller JPEG for saving with a report (long side `maxSide` px).
    func reportJPEG(maxSide: CGFloat = 600) -> Data? {
        let scale = min(1, maxSide / max(size.width, size.height))
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let small = UIGraphicsImageRenderer(size: target, format: format).image { _ in draw(in: CGRect(origin: .zero, size: target)) }
        return small.jpegData(compressionQuality: 0.8)
    }
}
