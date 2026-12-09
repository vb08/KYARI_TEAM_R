// CareSheet.swift
// The sheet that opens from a Care row (Figma "Sheet / Water", "Sheet / Soil", "Sheet / Health").
// One card per task with numbered steps. A finished task stays, showing when it was done
// (Figma "Sheet / Water (done)", "Soil (done)", "Health (done)"); when all are done a banner replaces the button.
import SwiftUI

/// The care sheet for one kind of care. Lists today's tasks of that kind from the shared Garden.
struct CareSheet: View {
    let kind: CareKind
    @Environment(Garden.self) private var garden
    @Environment(ShellModel.self) private var shell
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let tasks = garden.todaysTasks(kind)
        let open = tasks.filter { !$0.isDone }.count

        ScrollView {
            VStack(spacing: 12) {
                header(count: tasks.count, open: open)
                if open == 0 { allDoneBanner } else { markAllButton(count: open) }

                ForEach(tasks) { task in
                    // Closures: what "done" does, what "undo" does, and what tapping the plant does.
                    TaskCard(task: task,
                             onDone: { garden.complete(task) },
                             onRemind: { garden.complete(task, note: "We'll remind you in 3 days") },
                             onUndo: { garden.undo(task) },
                             onOpenPlant: { openPlantPage(task.plant) })
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 20)
            .padding(.bottom, 30)
        }
    }

    /// Soft green bar in place of the button once everything is done.
    private var allDoneBanner: some View {
        Label("All done for today", systemImage: "checkmark")
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(Color.kGreen)
            .frame(maxWidth: .infinity)
            .padding(14)
            .background(Color.kDoneTint, in: Capsule())
    }

    /// Icon, title (and for health a short count), and the round close button.
    private func header(count: Int, open: Int) -> some View {
        HStack(spacing: 12) {
            Image(kind.icon).resizable().frame(width: 48, height: 48)
            VStack(alignment: .leading, spacing: 2) {
                Text(kind.title).font(.heading(26)).foregroundStyle(Color.kInk)
                if kind == .health {
                    Text(open == 0 ? (count == 2 ? "Both checked, nothing found" : "All checked, nothing found")
                                   : "\(open) thing\(open == 1 ? "" : "s") to watch this week")
                        .font(.system(size: 13))
                        .foregroundStyle(Color.kSubtle)
                }
            }
            Spacer()
            Button { dismiss() } label: {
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

    /// The big green button that finishes every task in this sheet at once.
    private func markAllButton(count: Int) -> some View {
        Button {
            garden.completeAll(kind)
        } label: {
            Label(kind == .health ? "Mark All as Checked (\(count))" : "Mark All Done", systemImage: "checkmark")
                .font(.system(size: 16, weight: .semibold))
                .frame(maxWidth: .infinity)
                .padding(14)
                .foregroundStyle(.white)
                .background(Color.kGreen, in: Capsule())
                .shadow(color: Color(hex: 0x0A401F, opacity: 0.25), radius: 2, y: 3)
        }
        .buttonStyle(.plain)
    }

    /// Close the sheet, then open the plant's profile page behind it.
    private func openPlantPage(_ plant: GardenPlant) {
        shell.careSheet = nil
        shell.openPlant = plant
    }
}

/// One plant's task: photo, name (or the health headline), an optional tag, then the steps.
struct TaskCard: View {
    let task: CareTask
    var onDone: () -> Void
    var onRemind: () -> Void = {}
    var onUndo: () -> Void = {}
    var onOpenPlant: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // The photo and name open the plant page.
            Button(action: onOpenPlant) { titleRow }
                .buttonStyle(.plain)

            if let doneAt = task.doneAt {
                doneRow(doneAt)
            } else {
                StepList(steps: task.steps)

                if let prevent = task.prevent {
                    Text("Prevent: \(prevent.lowercasedFirst)")
                        .font(.system(size: 11.5))
                        .foregroundStyle(Color.kGreen)
                }
            }

            // Health tasks are checks, so they get their own two answers instead of the big button.
            if task.kind == .health, !task.isDone {
                HStack(spacing: 10) {
                    Button("All clear", action: onDone).buttonStyle(.primary)
                    Button("Remind me in 3 days", action: onRemind).buttonStyle(.secondary)
                }
            }
        }
        .padding(12)
        .background(.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.kHairline))
    }

    /// Green line that replaces the steps once the task is done: "Watered today, 7:40 am".
    private func doneRow(_ time: Date) -> some View {
        HStack {
            Label(task.doneNote ?? doneText(time), systemImage: task.doneNote == nil ? "checkmark" : "bell")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.kGreen)
            Spacer()
            if task.kind == .health {
                Button("Undo", action: onUndo)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.kInk)
                    .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 9)
        .background(Color.kDoneTint, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func doneText(_ time: Date) -> String {
        switch task.kind {
        case .water: "Watered today, \(time.clockText)"
        case .soil: "Done today, \(time.clockText)"
        case .health: "Checked today, looks fine"
        }
    }

    private var titleRow: some View {
        HStack(spacing: 12) {
            PlantThumb(plant: task.plant, size: 44)
                .padding(2)
                .overlay(Circle().stroke(Color.kAmber, lineWidth: 2.5))

            VStack(alignment: .leading, spacing: 2) {
                // Health cards lead with the problem; the others lead with the plant name.
                Text(task.headline ?? task.plant.name)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Color.kInk)
                if task.headline != nil {
                    Text(task.plant.name).font(.system(size: 13)).foregroundStyle(Color.kSubtle)
                }
            }

            Spacer()

            if task.isDone, task.kind != .water {
                Text(task.kind != .health ? "Done" : task.doneNote == nil ? "Checked" : "Later")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.kGreen)
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(Color.kDoneTint, in: Capsule())
            } else if let tag = task.tag {
                Text(tag)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.kSoilText)
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(Color.kSoilChip, in: Capsule())
            }
        }
        .contentShape(Rectangle())
    }
}

/// Numbered steps in a soft beige box.
struct StepList: View {
    let steps: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // `enumerated()` pairs each step with its position, so we can print 1, 2, 3...
            // The offset is unique, so it doubles as the ForEach id.
            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("\(index + 1)").fontWeight(.bold).foregroundStyle(Color.kGreen)
                    Text(step).foregroundStyle(Color.kInk)
                }
            }
        }
        .font(.system(size: 13))
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color(hex: 0xF6F3EC), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

/// A ButtonStyle controls how a button looks, including while it's pressed.

private extension String {
    /// "Mist the leaves" -> "mist the leaves", so it reads well after "Prevent:".
    var lowercasedFirst: String { prefix(1).lowercased() + dropFirst() }
}

#Preview("Water") {
    CareSheet(kind: .water).previewEnvironment()
}

#Preview("Soil") {
    CareSheet(kind: .soil).previewEnvironment()
}

#Preview("Health") {
    CareSheet(kind: .health).previewEnvironment()
}

/// Figma "Sheet / Water (done)": every water task finished.
#Preview("Water (done)") {
    let garden = Garden.demo
    garden.completeAll(.water)
    return CareSheet(kind: .water).previewEnvironment().environment(garden)
}

extension Date {
    /// "7:40 am": the short clock time used in done rows.
    var clockText: String {
        formatted(.dateTime.hour(.defaultDigits(amPM: .abbreviated)).minute()).lowercased()
    }
}
