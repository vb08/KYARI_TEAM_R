// StagePickerView.swift
// "What stage is your plant at right now?" (Figma "Add plant / Stage" and the onboarding version
// "First plant / Plant stage (after sign in)"). Four choices, each a row with an icon.
import SwiftUI

/// The four answers to "What stage is your plant at right now?", worded as in Figma.
/// They are not the same as the four Blender growth stages (seedling, young, established, mature),
/// so each answer maps to the closest growth stage through `growthStage`.
enum StartStage: CaseIterable, Identifiable {
    case seed, smallSeedling, young, established
    var id: Self { self }

    var title: String {
        switch self {
        case .seed: "Seed or just sprouting"
        case .smallSeedling: "Small seedling"
        case .young: "Young plant"
        case .established: "Established plant"
        }
    }

    var subtitle: String {
        switch self {
        case .seed: "Sown seeds or the first tiny shoots"
        case .smallSeedling: "Tiny leaves, too young to tell"
        case .young: "Real leaves you can recognise"
        case .established: "Fully grown, may flower or fruit"
        }
    }

    var icon: String {
        switch self {
        case .seed: "sparkles"
        case .smallSeedling: "leaf"
        case .young: "leaf.fill"
        case .established: "tree"
        }
    }

    /// The growth stage we store and draw for this answer.
    var growthStage: GrowthStage {
        switch self {
        case .seed, .smallSeedling: .seedling
        case .young: .young
        case .established: .established
        }
    }

    /// The answer that matches a stored growth stage (used to show the current choice).
    init(_ stage: GrowthStage) {
        switch stage {
        case .seedling: self = .smallSeedling
        case .young: self = .young
        case .established, .mature: self = .established
        }
    }
}

/// The stage question. `eyebrow` is the small green line above the title
/// ("Add a plant" or "Let's start your garden"). `onSkip` adds the "Skip for now" link (onboarding only).
struct StagePickerView: View {
    var eyebrow = "Add a plant"
    var onPick: (StartStage) -> Void
    var onSkip: (() -> Void)? = nil
    var onClose: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let onClose {
                CloseButton(action: onClose).padding(.bottom, 24)
            }

            Text(eyebrow).font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.kGreen)
            Text("What stage is your plant at right now?")
                .font(.heading(30))
                .foregroundStyle(Color.kInk)
                .padding(.top, 6)
                .padding(.bottom, 22)

            VStack(spacing: 0) {
                ForEach(StartStage.allCases) { stage in
                    Button { onPick(stage) } label: { StageRow(stage: stage) }
                        .buttonStyle(.plain)
                    if stage != StartStage.allCases.last {
                        Rectangle().fill(Color.kHairline).frame(height: 1)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 4)
            .background(.white, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Color.kHairline))

            if let onSkip {
                Button("Skip for now", action: onSkip)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color.kGreen)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 28)
            }

            Spacer()
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(alignment: .bottom) { MascotHills().ignoresSafeArea(edges: .bottom) }
        .background(Color.kBackground)
    }
}

/// One stage option: green icon tile, title and subtitle, chevron.
struct StageRow: View {
    let stage: StartStage

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: stage.icon)
                .font(.system(size: 20))
                .foregroundStyle(Color.kGreen)
                .frame(width: 46, height: 46)
                .background(Color(hex: 0xE3F7E8), in: RoundedRectangle(cornerRadius: 14))
            VStack(alignment: .leading, spacing: 3) {
                Text(stage.title).font(.system(size: 16, weight: .bold)).foregroundStyle(Color.kInk)
                Text(stage.subtitle).font(.system(size: 13)).foregroundStyle(Color.kSubtle)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.kSubtle)
        }
        .padding(.vertical, 14)
        .contentShape(Rectangle())   // the whole row is tappable, not just the text
    }
}

/// The clay mascot sitting behind three green hills at the bottom of the screen (Figma).
struct MascotHills: View {
    var body: some View {
        ZStack(alignment: .bottom) {
            Image("hills_back").resizable().frame(height: 90)
            Image("hills_mid").resizable().frame(height: 80)
            Image("mascot_body").resizable().scaledToFit().frame(width: 118, height: 131)
                .frame(maxWidth: .infinity, alignment: .trailing).padding(.trailing, 50).offset(y: -28)
            Image("hills_front").resizable().frame(height: 70)
            Image("mascot_paws").resizable().scaledToFit().frame(width: 100, height: 24)
                .frame(maxWidth: .infinity, alignment: .trailing).padding(.trailing, 59).offset(y: -34)
        }
        .frame(height: 160)
        .ignoresSafeArea(edges: .bottom)
        .allowsHitTesting(false)
    }
}

/// Round white close (×) button used at the top of full-screen flows.
struct CloseButton: View {
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Color.kInk)
                .frame(width: 44, height: 44)
                .background(.white, in: Circle())
                .overlay(Circle().stroke(Color.kHairline))
        }
        .buttonStyle(.plain)
    }
}

#Preview("Add plant") {
    StagePickerView(onPick: { _ in }, onClose: {})
}

#Preview("Onboarding") {
    StagePickerView(eyebrow: "Let's start your garden", onPick: { _ in }, onSkip: {})
}
