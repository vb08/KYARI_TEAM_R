// PlantSearchView.swift
// Pick a plant by name from the full dataset list (Figma "Seed / Name search").
// Used when identification can't name the plant, or when the user wants to correct it.
import SwiftUI

/// What the user chose: a known plant from the dataset, or just a name they typed.
enum PlantChoice {
    case known(Plant)
    case customName(String)
}

/// Searchable list of all dataset plants (common, botanical and Hinglish names).
struct PlantSearchView: View {
    var onChoose: (PlantChoice) -> Void
    @Environment(PlantStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    var body: some View {
        List {
            ForEach(store.search(query)) { plant in
                Button {
                    onChoose(.known(plant))
                    dismiss()
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 8) {
                            Text(plant.commonName).font(.system(size: 16, weight: .semibold)).foregroundStyle(Color.kInk)
                            // The Hindi name in English letters, for the 37 plants that have one.
                            if let hindi = plant.hinglishName {
                                Text(hindi)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(Color.kGreen)
                                    .padding(.horizontal, 8).padding(.vertical, 2)
                                    .background(Color.kMint, in: Capsule())
                            }
                        }
                        Text(plant.scientificName).font(.system(size: 13)).foregroundStyle(Color.kSubtle)
                    }
                }
            }

            // Lets the user keep a plant we don't have in the dataset (care facts will be missing).
            if !query.trimmingCharacters(in: .whitespaces).isEmpty {
                Button("Use \u{201C}\(query)\u{201D} as the name") {
                    onChoose(.customName(query.trimmingCharacters(in: .whitespaces)))
                    dismiss()
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color.kGreen)
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)   // let our cream background show instead of the system grey
        .background(Color.kBackground)
        // `.searchable` adds the system search field; `.always` keeps it visible without scrolling up.
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search \(store.plants.count) plants")
        .navigationTitle("Choose your plant")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack {
        PlantSearchView(onChoose: { _ in })
    }
    .previewEnvironment()
}
