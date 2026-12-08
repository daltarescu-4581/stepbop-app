import SwiftUI
import StepbopCore

/// Screen 3, "Set it up." One screen: first name and bath time. The card reads "Time for Theo's bath, 6:30 PM"
/// as they type, and one quiet line says whether this name has a name song (bundled list, offline).
struct SetupView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.palette) private var palette
    @State private var name = ""
    @State private var bathTime = SetupView.date(from: RoutineKey.bath.defaultTime)
    @FocusState private var nameFocused: Bool

    private var hhmm: String {
        let c = Calendar.current.dateComponents([.hour, .minute], from: bathTime)
        return String(format: "%02d:%02d", c.hour ?? 18, c.minute ?? 30)
    }

    private var trimmed: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            BackButton { model.go(.consent) }

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    ScreenTitle(text: Copy.Setup.title)
                        .padding(.top, 8)

                    PreviewCard(title: Copy.Setup.cardTitle(name: name, time: TodayRules.formatTime(hhmm)),
                                message: ReminderCopy.body(routine: .bath))
                        .accessibilityIdentifier("setup.card")

                    VStack(alignment: .leading, spacing: 8) {
                        Text(Copy.Setup.nameLabel)
                            .font(BrandFont.body(15, weight: .semibold))
                            .foregroundStyle(palette.ink)
                        TextField(Copy.Setup.namePlaceholder, text: $name)
                            .font(BrandFont.body(20, weight: .medium))
                            .foregroundStyle(palette.ink)
                            .textContentType(.givenName)
                            .textInputAutocapitalization(.words)
                            .autocorrectionDisabled()
                            .submitLabel(.done)
                            .focused($nameFocused)
                            .padding(.horizontal, 16)
                            .frame(height: 56)
                            .background(palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(nameFocused ? palette.accent : palette.line, lineWidth: 1.5))
                            .accessibilityIdentifier("setup.name")
                            .onChange(of: name) { _, new in
                                if new.count > 30 { name = String(new.prefix(30)) }
                            }
                        if let line = Copy.Setup.nameLine(name: name) {
                            Text(line)
                                .font(BrandFont.body(15))
                                .foregroundStyle(palette.inkSoft)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityIdentifier("setup.nameLine")
                                .transition(.opacity)
                        }
                    }
                    .animation(.easeOut(duration: 0.2), value: Copy.Setup.nameLine(name: name))

                    HStack {
                        Text(Copy.Setup.bathTimeLabel)
                            .font(BrandFont.body(17, weight: .semibold))
                            .foregroundStyle(palette.ink)
                        Spacer()
                        DatePicker(Copy.Setup.bathTimeLabel, selection: $bathTime, displayedComponents: .hourAndMinute)
                            .labelsHidden()
                            .tint(palette.accent)
                            .accessibilityIdentifier("setup.time")
                    }
                    .padding(.horizontal, 16)
                    .frame(height: 60)
                    .background(palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(palette.line, lineWidth: 1))
                }
                .padding(.bottom, 16)
            }
            .scrollDismissesKeyboard(.interactively)

            Button(Copy.Setup.continueButton) {
                model.finishSetup(name: trimmed, bathTime: hhmm)
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(trimmed.isEmpty)
            .opacity(trimmed.isEmpty ? 0.45 : 1)
            .accessibilityIdentifier("setup.continue")
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 12)
        .onAppear {
            if let preset = model.launch.setupName { name = preset } else { nameFocused = true }
        }
    }

    static func date(from hhmm: String) -> Date {
        let m = TodayRules.minutes(hhmm)
        return Calendar.current.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: Date()) ?? Date()
    }
}

/// The reminder as a banner, the way it will look when it arrives.
struct PreviewCard: View {
    let title: String
    let message: String

    var body: some View {
        NotificationBanner(title: title, message: message)
            .padding(14)
            .frame(maxWidth: .infinity)
            .background(
                LinearGradient(colors: [Palette.lockScreenTop, Palette.lockScreenBottom], startPoint: .top, endPoint: .bottom),
                in: RoundedRectangle(cornerRadius: 26, style: .continuous)
            )
            .environment(\.colorScheme, .dark)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Reminder preview. \(title). \(message)")
    }
}
