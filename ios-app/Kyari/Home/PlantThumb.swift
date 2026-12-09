// PlantThumb.swift
// Round plant picture used on Home, in the care sheets and on the plant page.
// The photo the user took comes first. Demo plants have a Figma photo; other plants show our Blender render of their stage
// (only the 10 test plants have renders), otherwise a plain leaf.
import SwiftUI

struct PlantThumb: View {
    let plant: GardenPlant
    var size: CGFloat = 52
    /// nil = round; a number = rounded square with that corner radius.
    var cornerRadius: CGFloat? = nil
    @Environment(PlantStore.self) private var store

    var body: some View {
        Group {
            if let data = plant.userPhoto, let image = UIImage(data: data) {
                Image(uiImage: image).resizable().scaledToFill()   // the photo taken when adding it
            } else if let photo = plant.photo {
                Image(photo).resizable().scaledToFill()
            } else if let render = renderImage {
                Image(uiImage: render).resizable().scaledToFit().padding(size * 0.06)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(hex: 0xEDE6DA))   // fills the whole circle, not just the tall render
            } else {
                Image(systemName: "leaf.fill")
                    .font(.system(size: size * 0.42))
                    .foregroundStyle(Color.kGreen)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.kMint)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius ?? size / 2, style: .continuous))
    }

    /// The render for the stage the user picked (or "established" if they skipped it).
    private var renderImage: UIImage? {
        guard let care = plant.dataId.flatMap(store.plant) else { return nil }
        let stage = plant.stage.flatMap(GrowthStage.init(rawValue:)) ?? .established
        return store.stageImage(care, stage)
    }
}

#if DEBUG
#Preview("Thumbs") {
    HStack(spacing: 12) {
        ForEach(Array(Garden.demo.plants.prefix(4))) { PlantThumb(plant: $0) }
    }
    .padding()
    .previewEnvironment()
}
#endif
