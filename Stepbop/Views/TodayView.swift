import SwiftUI
import StepbopCore

/// Screen 8, Today. One list in time order, the current step open with one Start button, "Add a routine" at
/// the bottom. Hummi once, in the header. No counts.
struct TodayView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.palette) private var palette

    var body: some View {
        let rows = model.todayRows
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(spacing: 12) {
                    ForEach(rows) { row in
                        TodayRowView(row: row)
                    }
                    addRow
                    #if DEBUG
                    if model.account.simulated { DevBadge(text: "SIMULATED BACKEND").padding(.top, 8) }
                    #endif
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            HummiView(pose: .rest, night: palette.isNight)
                .frame(width: 52, height: 52)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(Copy.Today.title(name: model.family.kids.count == 1 ? model.firstKid?.name : nil))
                    .font(BrandFont.display(28))
                    .foregroundStyle(palette.ink)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("today.title")
                Text(Date().formatted(.dateTime.weekday(.wide).month(.wide).day()))
                    .font(BrandFont.body(15))
                    .foregroundStyle(palette.inkSoft)
            }
            Spacer()
            Button {
                model.sheet = .gate
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(palette.ink)
                    .frame(width: 44, height: 44)
                    .background(palette.surface, in: Circle())
            }
            .accessibilityLabel(Copy.Today.settings)
            .accessibilityIdentifier("today.settings")
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 8)
    }

    private var addRow: some View {
        Button {
            model.sheet = .addRoutine
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "plus")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(palette.accent)
                    .frame(width: 56, height: 56)
                    .background(palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                Text(Copy.Today.addRoutine)
                    .font(BrandFont.body(17, weight: .semibold))
                    .foregroundStyle(palette.ink)
                Spacer()
            }
            .padding(12)
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(palette.line, style: StrokeStyle(lineWidth: 1.5, dash: [6, 5])))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityIdentifier("today.addRoutine")
    }
}

struct TodayRowView: View {
    let row: TodayRow
    @EnvironmentObject private var model: AppModel
    @Environment(\.palette) private var palette

    private var routine: FamilyRoutine? { model.family.routine(row.id) }
    private var unlocked: Bool { routine.map(model.isUnlocked) ?? false }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                if row.status == .done {
                    Image("Sticker-\(row.routine.key.artKey)")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 56, height: 56)
                        .accessibilityHidden(true)
                } else {
                    PropImage(key: row.routine.key, size: 56)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(BrandFont.body(17, weight: .semibold))
                        .foregroundStyle(palette.ink)
                    Text(subtitle)
                        .font(BrandFont.body(15, weight: row.expanded ? .semibold : .regular))
                        .foregroundStyle(row.expanded ? palette.accent : palette.inkSoft)
                }
                Spacer(minLength: 4)
                if !unlocked {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(palette.inkSoft)
                        .accessibilityLabel(Copy.Today.locked)
                } else if row.status != .done, !row.expanded {
                    Text(TodayRules.formatTime(row.routine.time))
                        .font(BrandFont.body(15))
                        .foregroundStyle(palette.inkSoft)
                        .opacity(row.status == .upcoming ? 0 : 1)
                }
            }
            if row.expanded, unlocked {
                Button(Copy.Today.start) {
                    Task { await model.start(routineId: row.id) }
                }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("today.start")
            }
        }
        .padding(14)
        .background(
            (row.expanded ? palette.surface : palette.surface.opacity(0.55)),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(row.expanded ? palette.accent.opacity(0.55) : palette.line, lineWidth: row.expanded ? 1.5 : 1)
        )
        .contentShape(Rectangle())
        .onTapGesture { tapped() }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("today.row.\(row.routine.key.rawValue)")
    }

    private var title: String {
        if let kid = row.routine.kidName { return "\(kid) · \(row.routine.key.label)" }
        return row.routine.key.label
    }

    private var subtitle: String {
        if !unlocked { return Copy.Today.locked }
        switch row.status {
        case .now, .next: return "\(row.statusLabel) · \(TodayRules.formatTime(row.routine.time))"
        default: return row.statusLabel
        }
    }

    private func tapped() {
        guard unlocked else {
            model.present(.paywall)
            return
        }
        switch row.status {
        case .notStarted:
            Task { await model.start(routineId: row.id) }
        default:
            model.sheet = .editRoutine(row.id)
        }
    }
}

/// The routine list: each launch routine one tap, with its usual time.
struct AddRoutineSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss
    @State private var kidId: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SheetHeader(title: Copy.Today.routinesTitle) { dismiss() }
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    BodyText(Copy.Today.routinesHint, size: 15)
                    if model.family.kids.count > 1 {
                        Picker(Copy.Today.whichChild, selection: $kidId) {
                            ForEach(model.family.kids) { Text($0.name).tag($0.id) }
                        }
                        .pickerStyle(.segmented)
                    }
                    ForEach(model.visibleRoutineKeys, id: \.self) { key in
                        routineButton(key)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
        }
        .onAppear { if kidId.isEmpty { kidId = model.firstKid?.id ?? "" } }
        .presentationDetents([.large])
    }

    private func routineButton(_ key: RoutineKey) -> some View {
        let existing = model.family.routines.first { $0.kidId == kidId && $0.key == key }
        return Button {
            if existing == nil { model.addRoutine(key, kidId: kidId) }
        } label: {
            HStack(spacing: 14) {
                PropImage(key: key, size: 52)
                VStack(alignment: .leading, spacing: 2) {
                    Text(key.label)
                        .font(BrandFont.body(17, weight: .semibold))
                        .foregroundStyle(palette.ink)
                    Text(TodayRules.formatTime(existing?.time ?? key.defaultTime))
                        .font(BrandFont.body(15))
                        .foregroundStyle(palette.inkSoft)
                }
                Spacer()
                if existing != nil {
                    Label(Copy.Today.added, systemImage: "checkmark")
                        .labelStyle(.titleAndIcon)
                        .font(BrandFont.body(15, weight: .semibold))
                        .foregroundStyle(palette.accent)
                } else {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 26))
                        .foregroundStyle(palette.primary)
                }
            }
            .padding(12)
            .background(palette.surface.opacity(existing == nil ? 0.9 : 0.5), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(palette.line, lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .disabled(existing != nil)
        .accessibilityIdentifier("addRoutine.\(key.rawValue)")
    }
}

/// Change a routine's time, turn its reminder off, or remove it.
struct RoutineEditSheet: View {
    let routineId: String
    @EnvironmentObject private var model: AppModel
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss
    @State private var time = Date()
    @State private var enabled = true
    @State private var loaded = false

    var body: some View {
        let routine = model.family.routine(routineId)
        VStack(alignment: .leading, spacing: 18) {
            SheetHeader(title: routine?.key.label ?? "") { save(); dismiss() }
            if let routine {
                HStack {
                    PropImage(key: routine.key, size: 64)
                    Spacer()
                }
                .padding(.horizontal, 20)
                VStack(spacing: 0) {
                    HStack {
                        Text(Copy.Today.editTime).font(BrandFont.body(17, weight: .semibold)).foregroundStyle(palette.ink)
                        Spacer()
                        DatePicker(Copy.Today.editTime, selection: $time, displayedComponents: .hourAndMinute)
                            .labelsHidden()
                            .tint(palette.accent)
                    }
                    .padding(.horizontal, 16).frame(height: 58)
                    Divider().overlay(palette.line)
                    Toggle(isOn: $enabled) {
                        Text(Copy.Today.editOn).font(BrandFont.body(17, weight: .semibold)).foregroundStyle(palette.ink)
                    }
                    .tint(palette.accent)
                    .padding(.horizontal, 16).frame(height: 58)
                }
                .background(palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .padding(.horizontal, 20)

                if model.family.routines.count > 1 {
                    Button(role: .destructive) {
                        model.removeRoutine(routine.id)
                        dismiss()
                    } label: {
                        Text(Copy.Today.remove).font(BrandFont.body(16, weight: .medium))
                    }
                    .padding(.horizontal, 20)
                }
                Spacer()
                Button(Copy.Today.done) { save(); dismiss() }
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.horizontal, 20)
                    .padding(.bottom, 12)
            }
        }
        .onAppear {
            guard !loaded, let routine else { return }
            loaded = true
            time = SetupView.date(from: routine.time)
            enabled = routine.enabled
        }
        .presentationDetents([.medium, .large])
    }

    private func save() {
        guard model.family.routine(routineId) != nil else { return }
        let c = Calendar.current.dateComponents([.hour, .minute], from: time)
        model.updateRoutine(routineId, time: String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0), enabled: enabled)
    }
}

struct SheetHeader: View {
    let title: String
    let close: () -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        HStack {
            Text(title)
                .font(BrandFont.display(24))
                .foregroundStyle(palette.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button(action: close) {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(palette.ink)
                    .frame(width: 40, height: 40)
                    .background(palette.surface, in: Circle())
            }
            .accessibilityLabel(Copy.close)
            .accessibilityIdentifier("sheet.close")
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
        .padding(.bottom, 8)
    }
}
