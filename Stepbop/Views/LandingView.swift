import SwiftUI
import StepbopCore

/// Screen 1, "Hear it". Wordmark, the promise, a bath reminder on a lock-screen card, one button.
/// Tapping the card plays the bundled bath song in place. No form, no account, no network.
struct LandingView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Image(palette.isNight ? "WordmarkNight" : "WordmarkDay")
                .resizable()
                .scaledToFit()
                .frame(height: 30)
                .accessibilityLabel(Copy.appName)
                .padding(.top, 8)

            Text(Copy.taglineTwoLines)
                .font(BrandFont.display(32))
                .foregroundStyle(palette.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 28)

            Spacer(minLength: 20)

            LockScreenCard(routine: .bath, kidName: nil, time: RoutineKey.bath.defaultTime) {
                model.hearIt()
            }

            Text(Copy.tapTheReminder)
                .font(BrandFont.body(15))
                .foregroundStyle(palette.inkSoft)
                .frame(maxWidth: .infinity)
                .padding(.top, 14)

            Spacer(minLength: 20)

            Button(Copy.setUpRoutine) { model.startSetup() }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("landing.setup")
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 12)
    }
}

/// A reminder as it arrives on a lock screen: always the dark lock-screen look, whatever the time of day.
struct LockScreenCard: View {
    let routine: RoutineKey
    let kidName: String?
    let time: String
    let onTap: () -> Void

    @Environment(\.stepbopReduceMotion) private var reduceMotion
    @State private var invite = false

    private var dateLine: String {
        Date().formatted(.dateTime.weekday(.wide).month(.wide).day())
    }

    private var clock: String {
        String(TodayRules.formatTime(time).split(separator: " ").first ?? "")
    }

    var body: some View {
        let title = ReminderCopy.title(name: kidName, routine: routine)
        let body = ReminderCopy.body(routine: routine)
        Button(action: onTap) {
            VStack(spacing: 0) {
                Text(dateLine)
                    .font(BrandFont.body(15, weight: .semibold))
                    .foregroundStyle(Palette.moonlight.opacity(0.8))
                    .padding(.top, 22)
                Text(clock)
                    .font(.system(size: 76, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Palette.moonlight)
                    .padding(.top, -2)
                Spacer(minLength: 18)
                NotificationBanner(title: title, message: body)
                    .scaleEffect(invite ? 1.015 : 1)
                    .shadow(color: .black.opacity(invite ? 0.28 : 0.12), radius: invite ? 16 : 8, y: 4)
                    .padding(12)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 300)
            .background(
                LinearGradient(colors: [Palette.lockScreenTop, Palette.lockScreenBottom], startPoint: .top, endPoint: .bottom),
                in: RoundedRectangle(cornerRadius: 34, style: .continuous)
            )
            .overlay(RoundedRectangle(cornerRadius: 34, style: .continuous).stroke(.white.opacity(0.06), lineWidth: 1))
            .environment(\.colorScheme, .dark)
        }
        .buttonStyle(PressableStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Reminder. \(title). \(body)")
        .accessibilityHint("Plays the \(routine.noun) song.")
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("landing.reminderCard")
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true).delay(0.6)) { invite = true }
        }
    }
}

struct NotificationBanner: View {
    let title: String
    let message: String

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image("NotificationIcon")
                .resizable()
                .frame(width: 38, height: 38)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline) {
                    Text(title)
                        .font(.system(size: 15, weight: .semibold))
                    Spacer(minLength: 8)
                    Text(Copy.notificationNow)
                        .font(.system(size: 13))
                        .foregroundStyle(.white.opacity(0.6))
                }
                Text(message)
                    .font(.system(size: 15))
                    .foregroundStyle(.white.opacity(0.92))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(.white.opacity(0.16), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .multilineTextAlignment(.leading)
    }
}

struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
