import SwiftUI
import StepbopCore

/// Screen 4, "Their evening." The reminder as it will arrive, Today underneath, and a real local notification
/// in 10 seconds. Says honestly that the reminder can arrive with Stepbop closed.
struct EveningView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.palette) private var palette

    var body: some View {
        let kid = model.firstKid
        let bath = model.family.routines.first { $0.kidId == kid?.id && $0.key == .bath }
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ScreenTitle(text: Copy.Evening.title(name: kid?.name ?? ""))
                        .padding(.top, 16)
                        .accessibilityIdentifier("evening.title")

                    if let kid, let bath {
                        LockScreenCard(routine: .bath, kidName: kid.name, time: bath.time) {
                            Task { await model.start(routineId: bath.id) }
                        }
                        .accessibilityIdentifier("evening.card")
                    }

                    VStack(spacing: 0) {
                        ForEach(model.todayRows) { row in
                            CompactTodayRow(row: row)
                            if row.id != model.todayRows.last?.id { Divider().overlay(palette.line) }
                        }
                    }
                    .background(palette.surface.opacity(0.6), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(palette.line, lineWidth: 1))

                    statusLine
                }
                .padding(.bottom, 12)
            }
            .scrollBounceBehavior(.basedOnSize)

            VStack(spacing: 10) {
                BodyText(Copy.remindersCanArriveClosed, size: 14)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                Button(Copy.tryReminderIn10) {
                    Task { await model.tryReminder() }
                }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("evening.try")
                Button(Copy.Evening.seeToday) { model.go(.today) }
                    .buttonStyle(QuietButtonStyle())
                    .accessibilityIdentifier("evening.today")
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 12)
    }

    @ViewBuilder
    private var statusLine: some View {
        switch model.tryStatus {
        case .idle:
            EmptyView()
        case .scheduled:
            BodyText(Copy.Evening.scheduled, soft: false, size: 15)
                .accessibilityIdentifier("evening.scheduled")
                #if DEBUG
                .accessibilityValue(model.reminders.uiTestSummary)
                #endif
        case .denied:
            VStack(alignment: .leading, spacing: 8) {
                BodyText(Copy.Evening.notificationsOff, soft: false, size: 15)
                Button(Copy.Evening.openSettings) { model.reminders.openSystemSettings() }
                    .font(BrandFont.body(15, weight: .semibold))
                    .foregroundStyle(palette.primary)
            }
        }
    }
}

/// One line per routine for the evening screen: prop, name, status. No counts.
struct CompactTodayRow: View {
    let row: TodayRow
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 12) {
            PropImage(key: row.routine.key, size: 40)
            Text(row.routine.key.label)
                .font(BrandFont.body(16, weight: .semibold))
                .foregroundStyle(palette.ink)
            Spacer()
            Text(row.status == .done ? "Done" : row.statusLabel)
                .font(BrandFont.body(15, weight: row.expanded ? .semibold : .regular))
                .foregroundStyle(row.expanded ? palette.accent : palette.inkSoft)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .accessibilityElement(children: .combine)
    }
}

struct PropImage: View {
    let key: RoutineKey
    var size: CGFloat = 56
    @Environment(\.palette) private var palette

    var body: some View {
        Image("Prop-\(key.artKey)-\(palette.isNight ? "night" : "day")")
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
