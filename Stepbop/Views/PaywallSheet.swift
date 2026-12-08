import SwiftUI
import StepbopCore

/// Screen 7, the soft paywall: after the first song (and Save), or at the first second routine or second child.
/// Annual preselected. Prices only from StoreKit. Trial end date, that it renews, Restore, Privacy and Terms,
/// and "Not now". Promises nothing about the child.
struct PaywallSheet: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var purchases: PurchaseService
    @Environment(\.palette) private var palette
    @Environment(\.openURL) private var openURL
    @State private var selected: Plan = .annual
    @State private var working = false
    @State private var message: String?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button(PaywallCopy.notNow) { model.paywallClosed() }
                    .font(BrandFont.body(16, weight: .semibold))
                    .foregroundStyle(palette.inkSoft)
                    .accessibilityIdentifier("paywall.notNow")
            }
            .padding(.top, 16)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HummiView(pose: .rest, night: palette.isNight)
                        .frame(width: 64, height: 64)
                        .accessibilityHidden(true)
                    Text(PaywallCopy.headline)
                        .font(BrandFont.display(30))
                        .foregroundStyle(palette.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text(PaywallCopy.proof)
                        .font(BrandFont.body(17, weight: .medium))
                        .foregroundStyle(palette.inkSoft)
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(PaywallCopy.features, id: \.self) { feature in
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(palette.accent)
                                Text(feature)
                                    .font(BrandFont.body(16))
                                    .foregroundStyle(palette.ink)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .padding(.vertical, 4)

                    VStack(spacing: 10) {
                        ForEach(Plan.allCases, id: \.self) { plan in planCard(plan) }
                    }

                    if let offer = purchases.offers[selected], offer.freeTrial {
                        Text(PaywallCopy.trialLine(price: offer.displayPrice, plan: selected, trialEnds: PaywallCopy.trialEndDate(from: Date())))
                            .font(BrandFont.body(15))
                            .foregroundStyle(palette.ink)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("paywall.trialLine")
                    }
                    Text(PaywallCopy.renewal)
                        .font(BrandFont.body(13))
                        .foregroundStyle(palette.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                    if let message {
                        Text(message)
                            .font(BrandFont.body(15, weight: .medium))
                            .foregroundStyle(palette.ink)
                            .accessibilityIdentifier("paywall.message")
                    }
                    #if DEBUG
                    if purchases.previewPrices {
                        DevBadge(text: "DEV · PRICES FROM Stepbop.storekit")
                    }
                    #endif
                }
                .padding(.top, 4)
                .padding(.bottom, 12)
            }
            .scrollBounceBehavior(.basedOnSize)

            VStack(spacing: 10) {
                Button(ctaTitle) { Task { await buy() } }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(working || purchases.offers[selected] == nil)
                    .opacity(working || purchases.offers[selected] == nil ? 0.5 : 1)
                    .accessibilityIdentifier("paywall.cta")
                HStack(spacing: 18) {
                    Button(PaywallCopy.restore) { Task { await restore() } }
                        .accessibilityIdentifier("paywall.restore")
                    legalLink(PaywallCopy.privacy, url: model.config.privacyURL)
                    legalLink(PaywallCopy.terms, url: model.config.termsURL)
                }
                .font(BrandFont.body(14, weight: .medium))
                .foregroundStyle(palette.inkSoft)
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 12)
        .task { await purchases.loadOffers(userId: model.family.userId) }
        .interactiveDismissDisabled(working)
        .onDisappear { model.family.paywallSeen = true }
    }

    private var ctaTitle: String {
        if working { return PaywallCopy.purchasing }
        return purchases.offers[selected]?.freeTrial == false ? PaywallCopy.subscribe : PaywallCopy.cta
    }

    private func planCard(_ plan: Plan) -> some View {
        let offer = purchases.offers[plan]
        let isSelected = selected == plan
        return Button {
            selected = plan
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                    .font(.system(size: 22))
                    .foregroundStyle(isSelected ? palette.primary : palette.line)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) {
                        Text(plan.displayName)
                            .font(BrandFont.body(17, weight: .semibold))
                            .foregroundStyle(palette.ink)
                        if plan == .annual {
                            Text(PaywallCopy.bestValue)
                                .font(BrandFont.body(12, weight: .bold))
                                .foregroundStyle(palette.primaryText)
                                .padding(.horizontal, 8).padding(.vertical, 2)
                                .background(palette.primary, in: Capsule())
                        }
                    }
                    if let offer {
                        Text(PaywallCopy.priceLine(price: offer.displayPrice, plan: plan))
                            .font(BrandFont.body(15))
                            .foregroundStyle(palette.inkSoft)
                    } else {
                        ProgressView().controlSize(.small)
                    }
                }
                Spacer()
            }
            .padding(14)
            .background(palette.surface.opacity(isSelected ? 1 : 0.5), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(isSelected ? palette.primary : palette.line, lineWidth: isSelected ? 2 : 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("paywall.plan.\(plan.rawValue)")
    }

    @ViewBuilder
    private func legalLink(_ title: String, url: URL?) -> some View {
        if let url {
            Button(title) { openURL(url) }
        } else {
            Text(title).opacity(0.6).accessibilityHint(Copy.Settings.legalPending)
        }
    }

    private func buy() async {
        working = true
        message = nil
        let outcome = await purchases.purchase(selected, userId: model.family.userId)
        working = false
        switch outcome {
        case .paid:
            message = PaywallCopy.restored
            await model.syncReminders()
            try? await Task.sleep(for: .milliseconds(700))
            model.paywallClosed()
        case .cancelled:
            break
        case .pending:
            message = PaywallCopy.pending
            await purchases.refresh()
        case .failed:
            message = PaywallCopy.failed
        }
    }

    private func restore() async {
        working = true
        message = nil
        let paid = await purchases.restore(userId: model.family.userId)
        working = false
        message = paid ? PaywallCopy.restored : PaywallCopy.nothingToRestore
        if paid { await model.syncReminders() }
    }
}
