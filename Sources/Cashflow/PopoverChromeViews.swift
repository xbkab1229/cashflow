import AppKit
import CashflowCore
import SwiftUI

extension PopoverContentView {
    // MARK: - Main Header (Fixed Geometry)

    var headerBar: some View {
        HStack(spacing: 11) {
            CompanyLogoView(
                logoItem: store.resolvedLogo,
                customImage: store.customLogoImage,
                companyName: store.salaryConfig.companyName,
                fallbackColorHex: store.activeAccentHex,
                size: 38
            )

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(store.salaryConfig.displayCompanyName(in: store.language))
                        .font(.system(size: 14, weight: .semibold))
                        .lineLimit(1)

                    if store.salaryConfig.monthlySalary > 0 {
                        Text(l10n.monthsPill(store.salaryConfig.formattedMonths))
                            .font(.system(size: 11, weight: .medium))
                            .monospacedDigit()
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(palette.accentBg, in: Capsule())
                            .foregroundStyle(palette.accentText)
                    }
                }

                Text(l10n.headerSubtitle(store.salaryConfig.currency.rawValue))
                    .font(.system(size: 11))
                    .foregroundStyle(palette.muted)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            HoverCircleIconButton(
                systemImage: store.salaryConfig.privacyMasked ? "eye.slash" : "eye",
                isActive: store.salaryConfig.privacyMasked,
                palette: palette,
                tooltip: l10n.privacyTooltip
            ) {
                withAnimation(CashflowMotion.micro) {
                    store.togglePrivacy()
                }
            }

            HoverCircleIconButton(
                systemImage: "gearshape",
                isActive: false,
                palette: palette,
                tooltip: l10n.settingsTooltip
            ) {
                nav.setShowingSettings(true)
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 62)
        .background(palette.background)
    }

    // MARK: - Main Segmented Tabs

    var tabBar: some View {
        SlidingSegmentedControl(
            options: PopoverTab.allCases,
            selection: nav.activeTab,
            title: { $0.title(l10n) },
            palette: palette,
            height: 30,
            cornerRadius: 10,
            fontSize: 12.5
        ) { tab in
            nav.selectTab(tab)
            if tab == .market && store.isOAuthConnected && store.holdings.isEmpty && store.marketUpdatedAt == nil {
                Task { await store.refreshHoldings() }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
    }

    // MARK: - Footer (Fixed Geometry)

    var footerBar: some View {
        HStack {
            HStack(spacing: 5) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 10))
                Text(l10n.footerPrivacy)
                    .font(.system(size: 11))
            }
            .foregroundStyle(palette.muted)

            Spacer()

            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                Text(l10n.quit)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(palette.muted)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .hoverSurface(idle: .clear, hover: palette.surfaceHover, cornerRadius: 7)
            }
            .buttonStyle(SolidPressButtonStyle())
        }
        .padding(.horizontal, 16)
        .frame(height: 38)
        .background(palette.surface)
    }
}
