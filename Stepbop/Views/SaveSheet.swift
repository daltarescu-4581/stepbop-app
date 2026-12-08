import SwiftUI
import StepbopCore

/// Screen 6, Save. Email, then a 6-digit code. "Not now" is always there. A small "Sign in with password" link
/// is the App Review path (the demo account is email and password).
struct SaveSheet: View {
    enum Step: Equatable { case email, code, password }

    @EnvironmentObject private var model: AppModel
    @Environment(\.palette) private var palette
    @State private var step: Step = .email
    @State private var email = ""
    @State private var code = ""
    @State private var password = ""
    @State private var working = false
    @State private var error: String?
    @FocusState private var focused: Bool

    private var emailOK: Bool {
        let e = email.trimmingCharacters(in: .whitespaces)
        return e.contains("@") && e.contains(".") && e.count >= 5
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Spacer()
                Button(Copy.Save.notNow) { model.declineSave() }
                    .font(BrandFont.body(16, weight: .semibold))
                    .foregroundStyle(palette.inkSoft)
                    .accessibilityIdentifier("save.notNow")
            }
            .padding(.top, 16)

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HummiView(pose: .rest, night: palette.isNight)
                        .frame(width: 64, height: 64)
                        .accessibilityHidden(true)
                    ScreenTitle(text: step == .code ? Copy.Save.codeTitle : Copy.Save.title)
                    BodyText(step == .code ? Copy.Save.codeSent(to: email) : Copy.Save.why, size: 16)
                    fields
                    if let error {
                        BodyText(error, soft: false, size: 15)
                            .accessibilityIdentifier("save.error")
                    }
                    if !model.account.isAvailable {
                        BodyText(Copy.Save.notAvailable, size: 14)
                    }
                    #if DEBUG
                    if model.account.simulated {
                        DevBadge(text: "SIMULATED BACKEND · CODE \(FakeBackend.code)")
                    }
                    #endif
                }
                .padding(.top, 8)
            }
            .scrollBounceBehavior(.basedOnSize)

            VStack(spacing: 12) {
                Button(primaryTitle) { Task { await primary() } }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(!primaryEnabled || working)
                    .opacity(primaryEnabled && !working ? 1 : 0.45)
                    .accessibilityIdentifier("save.primary")
                secondaryLink
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 12)
        .interactiveDismissDisabled(working)
        .onAppear {
            #if DEBUG
            if let step = model.launch.saveStep {
                email = "parent@example.com"
                self.step = step == "code" ? .code : (step == "password" ? .password : .email)
                if step == "code" { code = "123456" }
            }
            #endif
            focused = true
        }
    }

    @ViewBuilder
    private var fields: some View {
        switch step {
        case .email:
            field(Copy.Save.emailLabel, text: $email, content: .emailAddress, keyboard: .emailAddress, id: "save.email")
        case .code:
            field(Copy.Save.codeLabel, text: $code, content: .oneTimeCode, keyboard: .numberPad, id: "save.code")
                .onChange(of: code) { _, new in
                    let digits = String(new.filter(\.isNumber).prefix(6))
                    if digits != new { code = digits }
                }
        case .password:
            field(Copy.Save.emailLabel, text: $email, content: .username, keyboard: .emailAddress, id: "save.email")
            SecureField(Copy.Save.passwordLabel, text: $password)
                .textContentType(.password)
                .font(BrandFont.body(18))
                .padding(.horizontal, 16)
                .frame(height: 56)
                .background(palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(palette.line, lineWidth: 1))
                .accessibilityIdentifier("save.password")
        }
    }

    private func field(_ label: String, text: Binding<String>, content: UITextContentType, keyboard: UIKeyboardType, id: String) -> some View {
        TextField(label, text: text)
            .font(BrandFont.body(19, weight: .medium))
            .foregroundStyle(palette.ink)
            .textContentType(content)
            .keyboardType(keyboard)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .focused($focused)
            .padding(.horizontal, 16)
            .frame(height: 56)
            .background(palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(palette.line, lineWidth: 1))
            .accessibilityLabel(label)
            .accessibilityIdentifier(id)
    }

    private var primaryTitle: String {
        if working { return Copy.Save.sending }
        switch step {
        case .email: return Copy.Save.sendCode
        case .code: return Copy.Save.verify
        case .password: return Copy.Save.signIn
        }
    }

    private var primaryEnabled: Bool {
        guard model.account.isAvailable else { return false }
        switch step {
        case .email: return emailOK
        case .code: return code.count == 6
        case .password: return emailOK && !password.isEmpty
        }
    }

    @ViewBuilder
    private var secondaryLink: some View {
        switch step {
        case .email, .code:
            Button(Copy.Save.withPassword) {
                error = nil
                step = .password
            }
            .font(BrandFont.body(14, weight: .medium))
            .foregroundStyle(palette.inkSoft)
            .accessibilityIdentifier("save.withPassword")
        case .password:
            Button(Copy.Save.useCode) {
                error = nil
                password = ""
                step = .email
            }
            .font(BrandFont.body(14, weight: .medium))
            .foregroundStyle(palette.inkSoft)
        }
    }

    private func primary() async {
        working = true
        error = nil
        defer { working = false }
        let trimmedEmail = email.trimmingCharacters(in: .whitespaces).lowercased()
        switch step {
        case .email:
            switch await model.sendCode(email: trimmedEmail) {
            case .ok: step = .code
            case .failed(let message): error = message
            }
        case .code:
            switch await model.verify(email: trimmedEmail, code: code) {
            case .ok: model.saveSucceeded()
            case .failed(let message): error = message
            }
        case .password:
            let pw = password
            password = ""
            switch await model.signIn(email: trimmedEmail, password: pw) {
            case .ok: model.saveSucceeded()
            case .failed(let message): error = message
            }
        }
    }
}
