// SunResultView.swift
// The sun result (Figma 999:5688): total hours of direct sun, the sunny times on a 6 am to 6 pm bar,
// and how the plant being added fits here. Done saves the space and picks it for the plant.
// The hours are what the user set on SpaceSunView, added up; nothing is calculated from location.
// Figma's city name and night-temperature note are left out: we don't read location or weather.
import SwiftUI

struct SunResultView: View {
    let space: Space
    let plant: Plant?
    var photo: UIImage? = nil
    var onDone: (String) -> Void

    @Environment(SpaceStore.self) private var spaces
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    BackButton { dismiss() }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(caption).font(.system(size: 13, weight: .medium)).foregroundStyle(Color.kSubtle)
                        Text(headline).font(.heading(28)).foregroundStyle(Color.kInk)
                            .lineLimit(2).minimumScaleFactor(0.8)
                    }
                    sunCard
                    if let plant, let fit = PlantFit.of(plant, in: space) {
                        GroupLabel("Plants here")
                        plantRow(plant, fit)
                    }
                }
                .padding(18)
            }
            PrimaryButton(title: "Done") {
                spaces.add(space)
                onDone(space.name)
            }
            .padding(18)
        }
        .background(Color.kBackground)
        .toolbar(.hidden, for: .navigationBar)
    }

    /// "Terrace, sun from the south"
    private var caption: String {
        [space.name, space.facing.map { "sun from the \($0.title.lowercased())" }].compactMap { $0 }.joined(separator: ", ")
    }

    private var headline: String {
        space.sunWindows.isEmpty ? space.light.title : "\(SunText.hours(space.sunHours)) of direct sun"
    }

    // MARK: Sun bar

    private var sunCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Direct sun").font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.kInk)
                Spacer()
                Text(space.sunWindows.isEmpty ? "None" : space.sunWindows.map(\.label).joined(separator: ", "))
                    .font(.system(size: 13)).foregroundStyle(Color.kSubtle)
            }
            SunDayBar(windows: space.sunWindows)
        }
        .padding(16)
        .cardStyle()
    }

    // MARK: Plant row

    /// Figma "Plants here": the photo just taken, the plant's name, and how well it fits.
    private func plantRow(_ plant: Plant, _ fit: PlantFit) -> some View {
        HStack(spacing: 12) {
            if let photo {
                Image(uiImage: photo).resizable().scaledToFill()
                    .frame(width: 44, height: 44).clipShape(Circle())
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(plant.commonName).font(.system(size: 16, weight: .semibold)).foregroundStyle(Color.kInk)
                Text(fit.text).font(.system(size: 13)).foregroundStyle(fit.verdict == .good ? Color.kSubtle : fit.color)
            }
            Spacer()
            Image(systemName: fit.verdict == .good ? "checkmark" : "exclamationmark.triangle.fill")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(fit.color)
        }
        .padding(12)
        .cardStyle()
    }
}

/// A 6 am to 6 pm bar with the sunny times in yellow and a small sun over the first one.
struct SunDayBar: View {
    let windows: [SunWindow]
    private let day = SunWindow.day
    private let marks: [Double] = [6, 9, 12, 15, 18]

    var body: some View {
        GeometryReader { geo in
            let x = { (time: Double) in CGFloat((time - day.lowerBound) / (day.upperBound - day.lowerBound)) * geo.size.width }
            ZStack(alignment: .topLeading) {
                Capsule().fill(Color(hex: 0xE8E3D9)).frame(height: 10).offset(y: 24)
                ForEach(windows) { window in
                    Capsule().fill(Color.kAmber)
                        .frame(width: x(window.end) - x(window.start), height: 10)
                        .offset(x: x(window.start), y: 24)
                }
                if let first = windows.first {
                    Image(systemName: "sun.max.fill").font(.system(size: 16)).foregroundStyle(Color.kAmber)
                        .position(x: x((first.start + first.end) / 2), y: 10)
                }
                ForEach(marks, id: \.self) { mark in
                    Text(SunWindow.clock(mark)).font(.system(size: 11)).foregroundStyle(Color.kSubtle)
                        .fixedSize()
                        .position(x: min(max(x(mark), 16), geo.size.width - 16), y: 50)
                }
            }
        }
        .frame(height: 58)
    }
}

#if DEBUG
#Preview("Sun result") {
    NavigationStack {
        SunResultView(space: Space(name: "Terrace", type: .terrace, facing: .south, light: .direct,
                                   sunWindows: [SunWindow(start: 9, end: 16)]),
                      plant: PlantStore().plants.first { $0.commonName == "Jade Plant" }, onDone: { _ in })
    }
    .previewEnvironment()
}
#endif
