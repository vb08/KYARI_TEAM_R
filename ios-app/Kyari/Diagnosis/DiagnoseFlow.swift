// DiagnoseFlow.swift
// One leaf check, full screen: camera (Figma "Diagnosis / Camera" 362:3663) -> analysing (362:3701)
// -> report (362:3758 problem / 899:5540 healthy), or "photo not clear" (896:5582) when the model's
// own "Not a leaf or unclear" class wins. The model runs on the phone (CoreMLLeafDiagnoser); no network.
import SwiftUI

/// Where the check is for the current photo.
enum DiagnoseStep {
    case camera
    case analysing(UIImage)
    case unclear(UIImage, LeafDiagnosis)
    case report(UIImage, LeafDiagnosis)
    case failed(UIImage, String)
}

struct DiagnoseFlow: View {
    let plant: GardenPlant?
    let history: DiagnosisHistory
    /// The real model when it is in the app; otherwise nothing is guessed: the flow says it isn't installed.
    var diagnoser: any LeafDiagnoser = CoreMLLeafDiagnoser.shared

    @Environment(\.dismiss) private var dismiss
    @State private var step: DiagnoseStep = .camera
    /// Changes with every photo, so `.task(id:)` restarts the check after a retake and Cancel stops it.
    @State private var checkID = UUID()

    var body: some View {
        Group {
            switch step {
            case .camera:
                CameraView(onPhoto: { image in
                    step = .analysing(image)
                    checkID = UUID()
                }, onClose: { dismiss() }, hint: "Show the leaf from close")
            case .analysing(let photo):
                PhotoBackdrop(photo: photo) {
                    AnalysingCard(name: plant?.name) { step = .camera }
                }
            case .unclear(let photo, let diagnosis):
                PhotoBackdrop(photo: photo, blurred: true) {
                    UnclearCard(onRetake: { step = .camera },
                                onUseAnyway: { step = .report(photo, diagnosis.withoutUnclear) })
                }
            case .failed(let photo, let message):
                PhotoBackdrop(photo: photo, blurred: true) {
                    MessageCard(symbol: "exclamationmark.triangle", title: "Leaf check not available",
                                message: message, button: "Close") { dismiss() }
                }
            case .report(let photo, let diagnosis):
                DiagnosisReportView(
                    report: DiagnosisReport(plantID: plant?.id, plantName: plant?.name, space: plant?.space,
                                            diagnosis: diagnosis, photo: photo.reportJPEG()),
                    isSaved: false,
                    onSave: { report in history.add(report); dismiss() },
                    onRetake: { step = .camera },
                    onClose: { dismiss() })
            }
        }
        // Runs the model whenever a new photo arrives. Leaving the analysing step cancels it.
        .task(id: checkID) {
            guard case .analysing(let photo) = step else { return }
            do {
                let diagnosis = try await diagnoser.diagnose(photo)
                guard !Task.isCancelled, case .analysing = step else { return }
                step = diagnosis.isUnclear ? .unclear(photo, diagnosis) : .report(photo, diagnosis)
            } catch {
                guard !Task.isCancelled else { return }
                step = .failed(photo, error.localizedDescription)
            }
        }
    }
}

extension LeafDiagnosis {
    /// "Use it anyway": drop the "Not a leaf or unclear" answer and show the rest, so the report never
    /// pretends the photo was fine (confidences are left as the model gave them, so it reads "not sure").
    var withoutUnclear: LeafDiagnosis {
        let rest = guesses.filter { $0.problem != .notALeaf }
        return rest.isEmpty ? self : LeafDiagnosis(guesses: rest)
    }
}

// MARK: - Parts

/// The photo filling the screen with a card near the bottom (analysing, unclear, failed).
private struct PhotoBackdrop<Card: View>: View {
    let photo: UIImage
    var blurred = false
    @ViewBuilder let card: Card

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.ignoresSafeArea()
            Color.clear
                .overlay { Image(uiImage: photo).resizable().scaledToFill().blur(radius: blurred ? 12 : 0) }
                .clipped()
                .ignoresSafeArea()
            card
                .padding(20)
                .frame(maxWidth: .infinity)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24))
                .padding(.horizontal, 32)
                .padding(.bottom, 40)
        }
    }
}

private struct AnalysingCard: View {
    let name: String?
    let onCancel: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            ProgressView().controlSize(.large)
            Text(name.map { "Checking your \($0)" } ?? "Checking the leaf")
                .font(.system(size: 17, weight: .semibold)).foregroundStyle(Color.kInk)
            Text("This takes a few seconds").font(.system(size: 14)).foregroundStyle(Color.kSubtle)
            Button("Cancel", action: onCancel)
                .font(.system(size: 15, weight: .semibold)).foregroundStyle(Color.kGreen)
                .padding(.top, 4)
        }
    }
}

private struct UnclearCard: View {
    let onRetake: () -> Void
    let onUseAnyway: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "camera").font(.system(size: 28)).foregroundStyle(Color.kSoilText)
            Text("We can't see a leaf clearly").font(.system(size: 17, weight: .semibold)).foregroundStyle(Color.kInk)
            // From Kyari_causes_solutions.csv, "Not a leaf or unclear" first steps (shortened in Figma 896:5582).
            Text("Get close to one leaf and hold still. Daylight works best.")
                .font(.system(size: 14)).foregroundStyle(Color.kSubtle).multilineTextAlignment(.center)
            Button("Retake photo", action: onRetake).buttonStyle(.primary).padding(.top, 4)
            Button("Use it anyway", action: onUseAnyway)
                .font(.system(size: 15, weight: .semibold)).foregroundStyle(Color.kGreen)
        }
    }
}

private struct MessageCard: View {
    let symbol: String
    let title: String
    let message: String
    let button: String
    let action: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: symbol).font(.system(size: 28)).foregroundStyle(Color.kSoilText)
            Text(title).font(.system(size: 17, weight: .semibold)).foregroundStyle(Color.kInk)
            Text(message).font(.system(size: 14)).foregroundStyle(Color.kSubtle).multilineTextAlignment(.center)
            Button(button, action: action).buttonStyle(.primary).padding(.top, 4)
        }
    }
}

#if DEBUG
#Preview("Flow, preview model") {
    DiagnoseFlow(plant: Garden.demo.plants.first, history: DiagnosisHistory(), diagnoser: PreviewLeafDiagnoser())
        .previewEnvironment()
}
#endif
