// AddPlantSheet.swift
// Small sheet that opens from "Add plant" (Figma "Sheet / Add a plant"): add a plant you own,
// or find plants that suit your space (FindPlantsView).
import SwiftUI

/// Two choices. The first starts the photo + identify flow.
struct AddPlantSheet: View {
    var onOwnPlant: () -> Void
    var onFindPlants: () -> Void = {}

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Add a plant").font(.heading(26)).foregroundStyle(Color.kInk)

            VStack(spacing: 0) {
                Button(action: onOwnPlant) {
                    AddOptionRow(icon: "camera", tint: Color(hex: 0xE3F7E8), iconColor: Color.kGreen,
                                 title: "A plant I own", subtitle: "Take a photo and we identify it")
                }
                .buttonStyle(.plain)

                Rectangle().fill(Color.kHairline).frame(height: 1).padding(.leading, 70)

                Button(action: onFindPlants) {
                    AddOptionRow(icon: "magnifyingglass", tint: Color.kSoilChip, iconColor: Color.kSoilText,
                                 title: "Find plants for my space", subtitle: "Suggestions that suit your space's light")
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)
            .background(.white, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color.kHairline))

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.top, 28)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.kBackground)
    }
}

/// One option row: coloured icon tile, title, subtitle, chevron.
struct AddOptionRow: View {
    let icon: String
    let tint: Color
    let iconColor: Color
    let title: String
    let subtitle: String

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 20))
                .foregroundStyle(iconColor)
                .frame(width: 44, height: 44)
                .background(tint, in: RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 16, weight: .bold)).foregroundStyle(Color.kInk)
                Text(subtitle).font(.system(size: 13)).foregroundStyle(Color.kSubtle)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.kSubtle)
        }
        .padding(.vertical, 14)
        .contentShape(Rectangle())
    }
}

#Preview {
    AddPlantSheet(onOwnPlant: {})
}
