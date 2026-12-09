// SpaceSunView.swift
// "Sun on your <space>" (Figma 999:5625). The user says when the sun is on the spot on a clear day
// (a 6 am to 6 pm range slider, up to two stretches) and what kind of light it is.
// The direction picked on "Add a space" fills in the first guess; the user drags it to what they see.
// Continue shows SunResultView with the total hours and how the plant fits.
import SwiftUI

struct SpaceSunView: View {
    let name: String
    let type: SpaceType
    let facing: Facing?
    let plant: Plant?
    var photo: UIImage? = nil
    var onDone: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var windows: [SunWindow]
    @State private var light: LightType
    @State private var showResult = false

    /// At most two stretches of sun, e.g. morning and late afternoon.
    private let maxWindows = 2

    init(name: String, type: SpaceType, facing: Facing?, plant: Plant?, photo: UIImage? = nil,
         onDone: @escaping (String) -> Void) {
        self.name = name; self.type = type; self.facing = facing
        self.plant = plant; self.photo = photo; self.onDone = onDone
        // Start from the direction's guess. North and "Not sure" start with no range: the user drags one in or keeps "No direct sun".
        let guess = facing?.suggestedWindow
        _windows = State(initialValue: guess.map { [$0] } ?? [])
        _light = State(initialValue: guess == nil ? .brightIndirect : type.usualLight)
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    BackButton { dismiss() }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Sun on your \(name)").font(.heading(28)).foregroundStyle(Color.kInk)
                            .lineLimit(2).minimumScaleFactor(0.8)
                        Text("Think of a normal clear day.").font(.system(size: 14)).foregroundStyle(Color.kSubtle)
                    }
                    whenSection
                    kindSection
                }
                .padding(18)
            }
            PrimaryButton(title: "Continue") { showResult = true }.padding(18)
        }
        .background(Color.kBackground)
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(isPresented: $showResult) {
            SunResultView(space: Space(name: name, type: type, facing: facing, light: light, sunWindows: windows),
                          plant: plant, photo: photo, onDone: onDone)
        }
    }

    // MARK: When the sun is there

    private var whenSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                GroupLabel("When does sun fall on the spot?")
                if let facing {
                    Text("Set from \"sun from the \(facing.title.lowercased())\". Drag the ends to match a clear day.")
                        .font(.system(size: 13)).foregroundStyle(Color.kSubtle)
                }
            }

            if windows.isEmpty {
                Text("No direct sun on the plants").font(.system(size: 16, weight: .semibold)).foregroundStyle(Color.kInk)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16).cardStyle()
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    // $windows gives a binding to each stretch, so each slider edits its own one.
                    ForEach($windows) { $window in
                        windowRow($window)
                        if window.id != windows.last?.id { Divider() }
                    }
                }
                .padding(16).cardStyle()
            }

            HStack {
                Pill(title: "No direct sun", isOn: windows.isEmpty) { setNoSun() }
                    .fixedSize()
                Spacer()
                if windows.count < maxWindows {
                    Button(windows.isEmpty ? "+ Add a time" : "+ Add another time") { addWindow() }
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Color.kGreen)
                }
            }
        }
    }

    private func windowRow(_ window: Binding<SunWindow>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(window.wrappedValue.label).font(.system(size: 20, weight: .semibold)).foregroundStyle(Color.kInk)
                Spacer()
                if windows.count > 1 {
                    Button { windows.removeAll { $0.id == window.wrappedValue.id } } label: {
                        Image(systemName: "xmark.circle.fill").font(.system(size: 18)).foregroundStyle(Color.kSubtle.opacity(0.5))
                    }
                    .accessibilityLabel("Remove this time")
                }
            }
            Text(summary).font(.system(size: 13)).foregroundStyle(Color.kSubtle)
            SunRangeSlider(window: window).padding(.top, 6)
        }
    }

    /// "About 7 hrs of direct sun, most of the day", for all stretches together.
    private var summary: String {
        let total = windows.reduce(0) { $0 + $1.hours }
        return "\(SunText.hours(total)) of direct sun, \(SunText.meaning(total))"
    }

    private func setNoSun() {
        windows = []
        if light == .direct { light = .brightIndirect }   // direct sun with no sun times would contradict itself
    }

    /// A second stretch goes on the other side of the day from the first.
    private func addWindow() {
        guard let first = windows.first else {
            windows = [facing?.suggestedWindow ?? SunWindow(start: 9, end: 12)]
            return
        }
        windows.append(first.end <= 14 ? SunWindow(start: 15, end: 17) : SunWindow(start: 7, end: 9))
    }

    // MARK: Kind of light

    private var kindSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            GroupLabel("What kind of light is it?")
            VStack(spacing: 0) {
                ForEach(LightType.allCases) { option in
                    Button { setLight(option) } label: { lightRow(option) }
                        .buttonStyle(.plain)
                    if option != LightType.allCases.last { Divider().padding(.leading, 16) }
                }
            }
            .cardStyle()
        }
    }

    private func lightRow(_ option: LightType) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(option.title).font(.system(size: 15, weight: .semibold)).foregroundStyle(Color.kInk)
                Text(option.subtitle).font(.system(size: 12.5)).foregroundStyle(Color.kSubtle)
            }
            Spacer()
            // Figma radio: a filled green dot when picked, an empty ring otherwise.
            Circle()
                .strokeBorder(option == light ? Color.kGreen : Color.kSubtle.opacity(0.35), lineWidth: option == light ? 6 : 1.5)
                .frame(width: 22, height: 22)
        }
        .padding(.horizontal, 16).padding(.vertical, 11)
        .contentShape(Rectangle())
    }

    /// Bright or shade means the sun never touches the plants, so the sun times are cleared.
    /// Picking direct sun with no times brings back the direction's guess.
    private func setLight(_ option: LightType) {
        light = option
        if option == .brightIndirect || option == .shade { windows = [] }
        else if windows.isEmpty { addWindow() }
    }
}

// MARK: - Range slider

/// Two-handle slider from 6 am to 6 pm in whole-hour steps, with the sunny part in yellow (Figma "Day range slider").
struct SunRangeSlider: View {
    @Binding var window: SunWindow

    private let thumb: CGFloat = 26
    private let day = SunWindow.day
    private let marks: [Double] = [6, 9, 12, 15, 18]

    var body: some View {
        GeometryReader { geo in
            let usable = geo.size.width - thumb
            // Converts a time to an x position and back. The thumbs' centres stay inside the track.
            let x = { (time: Double) in thumb / 2 + CGFloat((time - day.lowerBound) / (day.upperBound - day.lowerBound)) * usable }
            let time = { (pos: CGFloat) in
                let raw = day.lowerBound + Double((pos - thumb / 2) / usable) * (day.upperBound - day.lowerBound)
                return min(max(raw.rounded(), day.lowerBound), day.upperBound)   // snap to whole hours
            }

            ZStack {
                Capsule().fill(Color(hex: 0xE8E3D9))
                    .frame(width: usable, height: 6).position(x: geo.size.width / 2, y: thumb / 2)
                Capsule().fill(Color.kAmber)
                    .frame(width: max(0, x(window.end) - x(window.start)), height: 6)
                    .position(x: (x(window.start) + x(window.end)) / 2, y: thumb / 2)

                handle.position(x: x(window.start), y: thumb / 2)
                    .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .named("sunTrack")).onChanged { drag in
                        window.start = min(time(drag.location.x), window.end - 1)
                    })
                    .accessibilityLabel("Sun starts")
                    .accessibilityValue(SunWindow.clock(window.start))
                handle.position(x: x(window.end), y: thumb / 2)
                    .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .named("sunTrack")).onChanged { drag in
                        window.end = max(time(drag.location.x), window.start + 1)
                    })
                    .accessibilityLabel("Sun ends")
                    .accessibilityValue(SunWindow.clock(window.end))

                ForEach(marks, id: \.self) { mark in
                    Text(SunWindow.clock(mark)).font(.system(size: 11)).foregroundStyle(Color.kSubtle)
                        .fixedSize()
                        .position(x: min(max(x(mark), 16), geo.size.width - 16), y: thumb + 14)   // keep "6 am" on screen
                }
            }
            .coordinateSpace(name: "sunTrack")
        }
        .frame(height: thumb + 24)
    }

    private var handle: some View {
        Circle().fill(.white)
            .overlay(Circle().stroke(Color.kGreen, lineWidth: 3))
            .frame(width: thumb, height: thumb)
            .contentShape(Circle().inset(by: -8))   // a bigger area to grab than the drawn circle
    }
}

#if DEBUG
#Preview("Sun on your Terrace") {
    NavigationStack {
        SpaceSunView(name: "Terrace", type: .terrace, facing: .south,
                     plant: PlantStore().plants.first { $0.commonName == "Jade Plant" }, onDone: { _ in })
    }
    .previewEnvironment()
}
#endif
