import SwiftUI
import StepbopCore

/// Screen 2, "A parent says yes first." Verbatim copy (brief §6). Stored on the phone at once; it goes to the
/// account after sign-in.
struct ConsentView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.palette) private var palette
    @Environment(\.openURL) private var openURL
    @State private var adult = false
    @State private var guardian = false

    private var both: Bool { adult && guardian }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            BackButton { model.go(.landing) }

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ScreenTitle(text: Copy.Consent.title)
                        .padding(.top, 8)
                    BodyText(Copy.Consent.forTheGrownUp, soft: false, size: 17)
                    BodyText(Copy.Consent.elevenLabs, size: 16)
                    privacyLink
                    VStack(spacing: 12) {
                        CheckRow(label: Copy.Consent.adult, isOn: $adult, id: "consent.adult")
                        CheckRow(label: Copy.Consent.guardian, isOn: $guardian, id: "consent.guardian")
                    }
                    .padding(.top, 8)
                }
                .padding(.bottom, 16)
            }
            .scrollBounceBehavior(.basedOnSize)

            VStack(spacing: 10) {
                if !both {
                    Text(Copy.Consent.hint)
                        .font(BrandFont.body(15))
                        .foregroundStyle(palette.inkSoft)
                        .frame(maxWidth: .infinity)
                        .accessibilityIdentifier("consent.hint")
                }
                Button(Copy.Consent.agree) { model.agreeToConsent() }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(!both)
                    .opacity(both ? 1 : 0.45)
                    .accessibilityIdentifier("consent.agree")
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 12)
    }

    @ViewBuilder
    private var privacyLink: some View {
        if let url = model.config.privacyURL {
            Button {
                openURL(url)
            } label: {
                Text(Copy.Consent.privacyPolicy)
                    .font(BrandFont.body(16, weight: .semibold))
                    .underline()
                    .foregroundStyle(palette.primary)
            }
            .accessibilityAddTraits(.isLink)
        } else {
            // Privacy URL comes from Secrets.plist; Dave approves the hosted page (QUESTIONS.md).
            Text(Copy.Consent.privacyPolicy)
                .font(BrandFont.body(16, weight: .semibold))
                .underline()
                .foregroundStyle(palette.inkSoft)
                .accessibilityHint(Copy.Settings.legalPending)
        }
    }
}

struct CheckRow: View {
    let label: String
    @Binding var isOn: Bool
    var id: String = ""
    @Environment(\.palette) private var palette

    var body: some View {
        Button {
            isOn.toggle()
        } label: {
            HStack(alignment: .center, spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(isOn ? palette.primary : palette.surface)
                        .frame(width: 28, height: 28)
                        .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).stroke(isOn ? palette.primary : palette.line, lineWidth: 1.5))
                    if isOn {
                        Image(systemName: "checkmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(palette.primaryText)
                    }
                }
                Text(label)
                    .font(BrandFont.body(17, weight: .medium))
                    .foregroundStyle(palette.ink)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(16)
            .background(palette.surface.opacity(0.6), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(palette.line, lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(isOn ? "Checked" : "Not checked")
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier(id)
    }
}

struct BackButton: View {
    let action: () -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        Button(action: action) {
            Image(systemName: "chevron.left")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(palette.ink)
                .frame(width: 44, height: 44)
                .background(palette.surface, in: Circle())
        }
        .accessibilityLabel("Back")
        .padding(.top, 8)
    }
}
