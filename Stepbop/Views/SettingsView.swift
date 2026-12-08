import StoreKit
import SwiftUI
import StepbopCore

/// "For grown-ups": press and hold for 2 seconds. Stays open 15 minutes.
struct GrownUpGateSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss
    @State private var progress: CGFloat = 0
    @State private var holding = false

    static var unlockedUntil: Date = .distantPast

    var body: some View {
        VStack(spacing: 22) {
            SheetHeader(title: Copy.Gate.title) { dismiss() }
            Spacer()
            ZStack {
                Circle().stroke(palette.line, lineWidth: 8)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(palette.accent, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text(Copy.Gate.hold)
                    .font(BrandFont.body(17, weight: .semibold))
                    .foregroundStyle(palette.ink)
            }
            .frame(width: 170, height: 170)
            .contentShape(Circle())
            .onLongPressGesture(minimumDuration: 2, maximumDistance: 40) {
                Self.unlockedUntil = Date().addingTimeInterval(15 * 60)
                open()
            } onPressingChanged: { pressing in
                holding = pressing
                withAnimation(pressing ? .linear(duration: 2) : .easeOut(duration: 0.2)) { progress = pressing ? 1 : 0 }
            }
            .accessibilityElement()
            .accessibilityLabel(Copy.Gate.hold)
            .accessibilityHint(Copy.Gate.hint)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { // VoiceOver: a double-tap and hold is hard; the action still asks for intent.
                Self.unlockedUntil = Date().addingTimeInterval(15 * 60)
                open()
            }
            .accessibilityIdentifier("gate.hold")
            BodyText(Copy.Gate.hint, size: 16)
            Spacer()
            Spacer()
        }
        .presentationDetents([.medium])
        .onAppear {
            if Date() < Self.unlockedUntil { open() }
        }
    }

    private func open() {
        model.present(.settings)
    }
}

/// Screen 9, Settings: reminders, children, subscription, privacy and terms, sign out, delete account.
struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var purchases: PurchaseService
    @Environment(\.palette) private var palette
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss
    @State private var newChild = ""
    @State private var restoreMessage: String?
    @State private var showManage = false
    @State private var confirmSignOut = false

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: Copy.Settings.title) { dismiss() }
            List {
                Section(Copy.Settings.reminders) {
                    Toggle(Copy.Settings.remindersOn, isOn: Binding(
                        get: { model.family.remindersOn },
                        set: { on in Task { await model.setRemindersOn(on) } }
                    ))
                    .tint(palette.accent)
                    .accessibilityIdentifier("settings.reminders")
                    if model.reminders.status == .denied {
                        Button(Copy.Evening.openSettings) { model.reminders.openSystemSettings() }
                    }
                }

                Section(Copy.Settings.children) {
                    ForEach(model.family.kids) { kid in
                        Text(kid.name).font(BrandFont.body(17, weight: .medium))
                    }
                    if !model.gate.atKidLimit(in: model.family), !model.family.kids.isEmpty {
                        HStack {
                            TextField(Copy.Settings.childName, text: $newChild)
                                .textInputAutocapitalization(.words)
                                .autocorrectionDisabled()
                                .accessibilityIdentifier("settings.childName")
                            Button(Copy.Settings.add) {
                                if model.addKid(name: newChild) { newChild = "" }
                            }
                            .disabled(newChild.trimmingCharacters(in: .whitespaces).isEmpty)
                        }
                    }
                }

                if purchases.available {
                    Section(Copy.Settings.subscription) {
                        Text(purchases.isPaid ? Copy.Settings.active : Copy.Settings.free)
                            .font(BrandFont.body(15))
                            .foregroundStyle(palette.inkSoft)
                        if !purchases.isPaid {
                            Button(Copy.Settings.seePlans) { model.present(.paywall) }
                        }
                        Button(Copy.Settings.restore) {
                            Task {
                                let paid = await purchases.restore(userId: model.family.userId)
                                restoreMessage = paid ? PaywallCopy.restored : PaywallCopy.nothingToRestore
                                if paid { await model.syncReminders() }
                            }
                        }
                        .accessibilityIdentifier("settings.restore")
                        if let restoreMessage {
                            Text(restoreMessage).font(BrandFont.body(14)).foregroundStyle(palette.inkSoft)
                        }
                        Button(Copy.Settings.manage) { showManage = true }
                    }
                }

                Section(Copy.Settings.legal) {
                    if let privacy = model.config.privacyURL, let terms = model.config.termsURL {
                        Button(Copy.Settings.privacy) { openURL(privacy) }
                        Button(Copy.Settings.terms) { openURL(terms) }
                    } else {
                        Text(Copy.Settings.privacy).foregroundStyle(palette.inkSoft)
                        Text(Copy.Settings.terms).foregroundStyle(palette.inkSoft)
                        Text(Copy.Settings.legalPending).font(BrandFont.body(13)).foregroundStyle(palette.inkSoft)
                    }
                }

                Section(Copy.Settings.account) {
                    if let email = model.family.email, model.family.isSignedIn {
                        Text(Copy.Settings.signedInAs(email)).font(BrandFont.body(15)).foregroundStyle(palette.inkSoft)
                        Button(Copy.Settings.signOut) { confirmSignOut = true }
                            .accessibilityIdentifier("settings.signOut")
                        Button(Copy.Settings.deleteAccount, role: .destructive) { model.present(.deleteAccount) }
                            .accessibilityIdentifier("settings.delete")
                    } else {
                        Text(Copy.Settings.notSaved).font(BrandFont.body(15)).foregroundStyle(palette.inkSoft)
                        if model.account.isAvailable {
                            Button(Copy.Settings.save) { model.present(.save) }
                        }
                    }
                }

                #if DEBUG
                Section("Developer build") {
                    Text(devNote).font(.system(size: 12, design: .monospaced)).foregroundStyle(palette.inkSoft)
                }
                #endif
            }
            .scrollContentBackground(.hidden)
            .font(BrandFont.body(17))
            .tint(palette.primary)
        }
        .manageSubscriptionsSheet(isPresented: $showManage)
        .confirmationDialog(Copy.Settings.signOutNote, isPresented: $confirmSignOut, titleVisibility: .visible) {
            Button(Copy.Settings.signOut, role: .destructive) { Task { await model.signOut() } }
        }
        .accessibilityIdentifier("settings")
    }

    #if DEBUG
    private var devNote: String {
        var lines: [String] = []
        lines.append("Backend: " + (model.account.simulated ? "simulated" : (model.config.hasBackend ? "staging" : "no Secrets.plist")))
        switch purchases.mode {
        case .revenueCat: lines.append("Purchases: RevenueCat")
        case .storeKit: lines.append("Purchases: StoreKit 2, no RevenueCat key")
        case .off: lines.append(PaywallCopy.noKeyNote)
        }
        lines.append("Hands candidate song: " + (FeatureFlags.current.handsCandidateSong ? "ON (dev only)" : "off"))
        return lines.joined(separator: "\n")
    }
    #endif
}

/// Typed confirmation, then `POST /account/delete`. Says the App Store subscription is separate (5.1.1(v)).
struct DeleteAccountSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss
    @State private var typed = ""
    @State private var working = false
    @State private var failed = false

    private var confirmed: Bool { typed.trimmingCharacters(in: .whitespaces).uppercased() == Copy.Delete.confirmWord }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SheetHeader(title: Copy.Delete.title) { dismiss() }
            VStack(alignment: .leading, spacing: 14) {
                BodyText(Copy.Delete.what, soft: false, size: 17)
                Text(Copy.deleteAccountSubscriptionNote)
                    .font(BrandFont.body(16, weight: .semibold))
                    .foregroundStyle(palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("delete.subscriptionNote")
                BodyText(Copy.Delete.typeToConfirm, size: 15)
                TextField(Copy.Delete.confirmWord, text: $typed)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .font(BrandFont.body(18, weight: .medium))
                    .padding(.horizontal, 16)
                    .frame(height: 54)
                    .background(palette.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(palette.line, lineWidth: 1))
                    .accessibilityIdentifier("delete.field")
                if failed {
                    BodyText(Copy.Delete.failed, soft: false, size: 15)
                }
                #if DEBUG
                if model.account.simulated { DevBadge(text: "SIMULATED BACKEND") }
                #endif
            }
            .padding(.horizontal, 20)
            Spacer()
            VStack(spacing: 10) {
                Button(working ? Copy.Delete.working : Copy.Delete.button) {
                    Task {
                        working = true
                        failed = false
                        let ok = await model.deleteAccount()
                        working = false
                        failed = !ok
                    }
                }
                .buttonStyle(DestructiveButtonStyle())
                .disabled(!confirmed || working)
                .opacity(confirmed && !working ? 1 : 0.45)
                .accessibilityIdentifier("delete.confirm")
                Button(Copy.Delete.cancel) { dismiss() }
                    .buttonStyle(QuietButtonStyle())
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
        }
        .interactiveDismissDisabled(working)
    }
}

struct DestructiveButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(BrandFont.body(18, weight: .semibold, relativeTo: .headline))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(Color(hex: 0xB3261E), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}
