import AppKit
import CashflowCore
import SwiftUI

enum PopoverTab: String, CaseIterable, Hashable {
    case salary
    case market

    func title(_ l10n: L10n) -> String {
        switch self {
        case .salary: return l10n.tabSalary
        case .market: return l10n.tabMarket
        }
    }
}

enum SettingsTab: String, CaseIterable, Hashable {
    case salary
    case display
    case market

    func title(_ l10n: L10n) -> String {
        switch self {
        case .salary: return l10n.settingsTabSalary
        case .display: return l10n.settingsTabDisplay
        case .market: return l10n.settingsTabMarket
        }
    }
}

struct PopoverContentView: View {
    @Environment(CashflowStore.self) var store
    @Environment(\.colorScheme) var systemScheme
    @ObservedObject var nav: PopoverNavigationState

    @State var advancedMCPExpanded: Bool = false
    @State var hoveredLogoID: String?
    @State var logoSearchText: String = ""
    @State var onboardingCompany: String = ""
    @State var onboardingSalary: String = ""
    @State var onboardingMonths: String = "12"
    @State var heroHovering: Bool = false
    @State var goalNameDraft: String = ""
    @State var goalAmountDraft: String = ""
    @State var goalHorizonDraft: GoalHorizon = .today

    init(nav: PopoverNavigationState) {
        self.nav = nav
    }

    var effectiveScheme: ColorScheme {
        switch store.salaryConfig.appearance {
        case .system: return systemScheme
        case .light: return .light
        case .dark: return .dark
        }
    }

    var palette: GooglePalette {
        GooglePalette.resolve(for: effectiveScheme)
    }

    var l10n: L10n {
        store.l10n
    }

    var shouldShowOnboarding: Bool {
        !nav.showingSettings && nav.activeTab == .salary && store.salaryConfig.monthlySalary <= 0
    }

    var cardHeight: CGFloat {
        nav.showingSettings ? PanelMetrics.settingsHeight : PanelMetrics.mainHeight
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        ZStack {
            VStack(spacing: 0) {
                if nav.showingSettings {
                    settingsHeader
                    Rectangle().fill(palette.divider).frame(height: 1)
                    settingsContent
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                } else {
                    headerBar
                    Rectangle().fill(palette.divider).frame(height: 1)
                    tabBar
                    ZStack(alignment: .top) {
                        if shouldShowOnboarding {
                            onboardingView
                                .transition(.opacity)
                        } else if nav.activeTab == .salary {
                            salaryView
                                .transition(.opacity)
                        } else {
                            marketView
                                .transition(.opacity)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                }

                Rectangle().fill(palette.divider).frame(height: 1)
                footerBar
            }
            .animation(CashflowMotion.contentFade, value: nav.showingSettings)
            .animation(CashflowMotion.contentFade, value: nav.activeTab)

            // In-card Logo Picker Overlay Sheet (zero window resizing!)
            if nav.showingLogoSheet {
                logoPickerSheet
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                    .zIndex(10)
            }

            // In-card Longbridge Holding Detail Sheet (zero window resizing!)
            if let symbol = nav.selectedHoldingSymbol,
                let holding = store.holdings.first(where: { $0.symbol == symbol })
            {
                holdingDetailSheet(holding: holding)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                    .zIndex(12)
            }
        }
        .frame(width: PanelMetrics.width, height: cardHeight)
        .background(shape.fill(palette.background))
        .clipShape(shape)
        .overlay(shape.strokeBorder(palette.border, lineWidth: 1))
        .foregroundStyle(palette.text)
        .preferredColorScheme(effectiveScheme)
        .overlay(alignment: .bottom) {
            if store.copiedToastVisible {
                HStack(spacing: 5) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 11))
                    Text(l10n.copiedToast)
                        .font(.system(size: 11.5, weight: .medium))
                }
                .foregroundStyle(palette.primaryButtonText)
                .padding(.horizontal, 13)
                .padding(.vertical, 6)
                .background(palette.primaryButtonBg, in: Capsule())
                .shadow(color: .black.opacity(0.18), radius: 8, y: 3)
                .padding(.bottom, 48)
                .transition(.opacity)
            }
        }
        .animation(CashflowMotion.contentFade, value: store.copiedToastVisible)
        .onAppear {
            onboardingCompany = store.salaryConfig.companyName
            onboardingMonths = store.salaryMonthsText.isEmpty ? "12" : store.salaryMonthsText
        }
    }
}
