// CameraView.swift
// Full-screen camera for adding a plant (Figma "Add plant / Camera"): live feed, framing corners,
// a hint, close button, gallery button and shutter.
import PhotosUI
import SwiftUI

/// Takes or picks one photo and hands it back through `onPhoto`.
struct CameraView: View {
    var onPhoto: (UIImage) -> Void
    var onClose: () -> Void
    /// The line over the camera. Add plant uses the default; Diagnosis asks for a close leaf.
    var hint: String = "Fit the leaves and pot in the frame"

    @State private var camera = CameraModel()
    /// The item chosen in the photo library picker. Changing it loads the image (see `.onChange`).
    @State private var pickedItem: PhotosPickerItem?

    var body: some View {
        ZStack {
            Color(hex: 0x111111).ignoresSafeArea()

            VStack(spacing: 0) {
                feed
                controls
            }
            .ignoresSafeArea(edges: .top)
        }
        .statusBarHidden(false)
        // `.task` runs when the screen appears and is cancelled when it goes away.
        .task {
            camera.onPhoto = onPhoto
            await camera.start()
        }
        .onDisappear { camera.stop() }
        // When a photo is picked from the library, load its data and turn it into an image.
        .onChange(of: pickedItem) { _, item in
            Task {
                if let data = try? await item?.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                    onPhoto(image)
                }
            }
        }
    }

    /// The camera picture with the dark top shade, close button, hint and corner marks on top.
    private var feed: some View {
        ZStack(alignment: .top) {
            // Color.clear takes exactly the space it is given; the overlay fills it and `clipped` trims the rest.
            // (Putting a `scaledToFill` image straight in the stack would make the whole screen wider than the phone.)
            Color.clear
                .overlay {
                    if camera.isAvailable {
                        CameraPreview(session: camera.session)
                    } else {
                        // No camera (Simulator) or no permission: show the Figma sample so the screen still makes sense.
                        Image("camera_sample_jade").resizable().scaledToFill()
                    }
                }
                .clipped()

            LinearGradient(colors: [.black.opacity(0.45), .clear], startPoint: .top, endPoint: .bottom)
                .frame(height: 170)
                .allowsHitTesting(false)

            FrameCorners()
                .padding(.horizontal, 40)
                .padding(.top, 180)
                .padding(.bottom, 40)
                .allowsHitTesting(false)

            VStack(alignment: .leading, spacing: 24) {
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(.black.opacity(0.35), in: Circle())
                }
                Text(hintText)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .background(.black.opacity(0.5), in: Capsule())
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 16)
            .padding(.top, 60)
        }
    }

    private var hintText: String {
        if camera.accessDenied { return "Allow camera access in Settings, or pick a photo" }
        if !camera.isAvailable { return "No camera here. Tap the shutter to use a sample" }
        return hint
    }

    /// Bottom bar: gallery on the left, shutter in the middle.
    private var controls: some View {
        ZStack {
            // PhotosPicker opens the system photo library. It needs no permission: the user picks one photo.
            HStack {
                PhotosPicker(selection: $pickedItem, matching: .images) {
                    Image(systemName: "photo.on.rectangle")
                        .font(.system(size: 20))
                        .foregroundStyle(.white)
                        .frame(width: 52, height: 52)
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(.white, lineWidth: 2))
                }
                Spacer()
            }
            .padding(.leading, 40)

            Button(action: shoot) {
                ZStack {
                    Image("camera_shutter_ring").resizable().frame(width: 76, height: 76)
                    Image("camera_shutter").resizable().frame(width: 62, height: 62)
                }
            }
            .accessibilityLabel("Take photo")
        }
        .frame(height: 134)
        .frame(maxWidth: .infinity)
        .background(Color(hex: 0x111111))
    }

    /// Takes a real photo, or uses the sample when there is no camera (so the flow can be tested).
    private func shoot() {
        if camera.isAvailable {
            camera.capture()
        } else if let sample = UIImage(named: "camera_sample_jade") {
            onPhoto(sample)
        }
    }
}

/// The four white corner marks that show where to frame the plant.
struct FrameCorners: View {
    private let length: CGFloat = 30
    private let thickness: CGFloat = 3

    var body: some View {
        // Each corner is two short bars; `rotationEffect` turns one corner shape for the other three.
        ZStack {
            corner.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            corner.rotationEffect(.degrees(90)).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            corner.rotationEffect(.degrees(-90)).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            corner.rotationEffect(.degrees(180)).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        }
    }

    private var corner: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 1.5).fill(.white).frame(width: length, height: thickness)
            RoundedRectangle(cornerRadius: 1.5).fill(.white).frame(width: thickness, height: length)
        }
        .frame(width: length, height: length, alignment: .topLeading)
    }
}

#Preview {
    CameraView(onPhoto: { _ in }, onClose: {})
}
