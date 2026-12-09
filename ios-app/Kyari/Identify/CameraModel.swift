// CameraModel.swift
// The live camera for "Add a plant". Wraps AVFoundation (Apple's camera framework) so the
// SwiftUI screen only has to call start(), capture() and stop().
// The iOS Simulator has no camera; then `isAvailable` stays false and the screen offers a sample photo.
@preconcurrency import AVFoundation   // AVCaptureSession is safe to start on a background queue
import SwiftUI
import UIKit

/// Owns the camera session and hands back a UIImage when a photo is taken.
/// It subclasses NSObject because AVFoundation reports finished photos through a delegate,
/// and delegates must be Objective-C compatible objects.
@Observable
final class CameraModel: NSObject, AVCapturePhotoCaptureDelegate {
    /// The running camera session; the preview layer shows what it sees.
    let session = AVCaptureSession()
    private let output = AVCapturePhotoOutput()
    private var configured = false

    /// false on the Simulator or when there is no back camera.
    var isAvailable = false
    /// true when the user said no to camera access (they can change it in Settings).
    var accessDenied = false
    /// Called with every photo taken. Set by the screen.
    var onPhoto: ((UIImage) -> Void)?

    /// Asks for permission the first time, sets the session up once, then starts it.
    func start() async {
        // AVCaptureDevice.requestAccess shows the system "Allow camera?" alert the first time.
        let allowed: Bool
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: allowed = true
        case .notDetermined: allowed = await AVCaptureDevice.requestAccess(for: .video)
        default: allowed = false
        }
        guard allowed else { accessDenied = true; return }

        if !configured { configure() }
        guard isAvailable else { return }

        // startRunning() blocks for a moment, so it must not run on the main (UI) thread.
        let session = self.session
        DispatchQueue.global(qos: .userInitiated).async { session.startRunning() }
    }

    func stop() {
        let session = self.session
        DispatchQueue.global(qos: .userInitiated).async { session.stopRunning() }
    }

    /// Takes a photo. The result arrives in `photoOutput(_:didFinishProcessingPhoto:error:)` below.
    func capture() {
        guard isAvailable else { return }
        output.capturePhoto(with: AVCapturePhotoSettings(), delegate: self)
    }

    /// Connects the back camera to the session. Runs once.
    private func configure() {
        configured = true
        guard let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: camera) else {
            isAvailable = false   // Simulator, or no camera
            return
        }
        // beginConfiguration / commitConfiguration group the changes so they apply together.
        session.beginConfiguration()
        session.sessionPreset = .photo
        if session.canAddInput(input) { session.addInput(input) }
        if session.canAddOutput(output) { session.addOutput(output) }
        session.commitConfiguration()
        isAvailable = true
    }

    // MARK: AVCapturePhotoCaptureDelegate

    /// AVFoundation calls this on its own thread when the photo is ready.
    /// We turn it into a UIImage and pass it to the screen on the main thread.
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        guard error == nil, let data = photo.fileDataRepresentation(), let image = UIImage(data: data) else { return }
        DispatchQueue.main.async { self.onPhoto?(image) }
    }
}

/// Shows the live camera feed. SwiftUI has no camera view of its own, so `UIViewRepresentable`
/// wraps a UIKit view whose backing layer is AVFoundation's preview layer.
struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    /// A UIView whose main layer *is* the camera preview layer, so it resizes with the view.
    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill   // fill the screen, crop the edges
        return view
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {}
}
