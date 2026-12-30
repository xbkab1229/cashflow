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
    @Environment(CashflowStore.self) private var store
    @Environment(\.colorScheme) private var systemScheme
    @ObservedObject var nav: PopoverNavigationState

    @State private var advancedMCPExpanded: Bool = false
    @State private var hoveredLogoID: String?
    @State private var logoSearchText: String = ""
    @State private var onboardingCompany: String = ""
    @State private var onboardingSalary: String = ""
    @State private var onboardingMonths: String = "12"
    @State private var heroHovering: Bool = false

    init(nav: PopoverNavigationState) {
        self.nav = nav
    }

    private var effectiveScheme: ColorScheme {
        switch store.salaryConfig.appearance {
        case .system: return systemScheme
        case .light: return .light
        case .dark: return .dark
        }
    }

    private var palette: GooglePalette {
        GooglePalette.resolve(for: effectiveScheme)
    }

    private var l10n: L10n {
        store.l10n
    }

    private var shouldShowOnboarding: Bool {
        !nav.showingSettings && nav.activeTab == .salary && store.salaryConfig.monthlySalary <= 0
    }

    private var cardHeight: CGFloat {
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

    // MARK: - Main Header (Fixed Geometry)

    private var headerBar: some View {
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

    private var tabBar: some View {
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

    // MARK: - Cold-Start Onboarding View

    private var onboardingView: some View {
        @Bindable var bindableStore = store
        let previewLogo = CompanyLogoLibrary.match(companyName: onboardingCompany)

        return VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 11) {
                CompanyLogoView(
                    logoItem: previewLogo,
                    customImage: store.customLogoImage,
                    companyName: onboardingCompany,
                    fallbackColorHex: previewLogo?.accentHex ?? "#1A73E8",
                    size: 40
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text(l10n.onboardingTitle)
                        .font(.system(size: 14.5, weight: .semibold))
                    Text(l10n.onboardingSubtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(palette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            VStack(spacing: 9) {
                TextField(l10n.companyPlaceholder, text: $onboardingCompany)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(palette.inputBg, in: RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(palette.border, lineWidth: 1))

                HStack(spacing: 8) {
                    Picker("", selection: $bindableStore.salaryConfig.currency) {
                        ForEach(CurrencyOption.allCases) { opt in
                            Text(opt.rawValue).tag(opt)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 88)

                    TextField(l10n.labelMonthlySalary(store.salaryConfig.currency.symbol), text: $onboardingSalary)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                        .monospacedDigit()
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(palette.inputBg, in: RoundedRectangle(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(palette.border, lineWidth: 1))
                }

                VStack(alignment: .leading, spacing: 5) {
                    Text(l10n.labelSalaryMonths)
                        .font(.system(size: 11))
                        .foregroundStyle(palette.muted)
                    HStack(spacing: 6) {
                        ForEach(["12", "14", "15", "16"], id: \.self) { m in
                            let active = onboardingMonths == m
                            Button {
                                withAnimation(CashflowMotion.micro) {
                                    onboardingMonths = m
                                }
                            } label: {
                                Text(m)
                                    .font(.system(size: 11.5, weight: .medium))
                                    .monospacedDigit()
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 28)
                                    .background(
                                        active ? palette.accentBg : palette.background,
                                        in: RoundedRectangle(cornerRadius: 7)
                                    )
                                    .foregroundStyle(active ? palette.accentText : palette.muted)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 7).strokeBorder(
                                            active ? palette.accent : palette.border, lineWidth: 0.75)
                                    )
                                    .contentShape(RoundedRectangle(cornerRadius: 7))
                            }
                            .buttonStyle(SolidPressButtonStyle())
                        }
                        TextField("12", text: $onboardingMonths)
                            .textFieldStyle(.plain)
                            .font(.system(size: 12))
                            .monospacedDigit()
                            .multilineTextAlignment(.center)
                            .frame(width: 52, height: 28)
                            .background(palette.inputBg, in: RoundedRectangle(cornerRadius: 7))
                            .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(palette.border, lineWidth: 1))
                    }
                }
            }
            .padding(11)
            .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))

            Button {
                let cleanedSalary =
                    Double(
                        onboardingSalary.replacingOccurrences(of: ",", with: "").trimmingCharacters(in: .whitespaces))
                    ?? 0
                let cleanedMonths = Double(onboardingMonths.trimmingCharacters(in: .whitespaces)) ?? 12
                withAnimation(CashflowMotion.contentFade) {
                    store.salaryConfig.companyName = onboardingCompany.trimmingCharacters(in: .whitespacesAndNewlines)
                    store.salaryConfig.salaryMonths = max(1, cleanedMonths)
                    store.salaryConfig.monthlySalary = max(0, cleanedSalary)
                    store.syncInputTextsFromConfig()
                }
            } label: {
                Text(l10n.onboardingCTA)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(palette.primaryButtonText)
                    .frame(maxWidth: .infinity)
                    .frame(height: 36)
                    .background(palette.primaryButtonBg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(SolidPressButtonStyle(pressedOpacity: 0.85))

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    // MARK: - Multi-Horizon Wealth & Salary View

    private var salaryView: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { context in
            let snap = store.snapshot(at: context.date)
            let config = store.salaryConfig
            let c = config.currency
            let masked = config.privacyMasked
            let period = config.selectedHeroPeriod
            let heroAmount = snap.amount(for: period)
            let parts = c.formatParts(heroAmount)
            let progress = snap.progress(for: period)
            let progressPct = progress * 100.0

            VStack(alignment: .leading, spacing: 11) {
                // 4-Way Horizon Switcher: Today / Month / YTD / Total
                SlidingSegmentedControl(
                    options: EarningsPeriod.allCases,
                    selection: period,
                    title: { l10n.periodTabName($0) },
                    palette: palette,
                    height: 26,
                    cornerRadius: 8,
                    fontSize: 11.5
                ) { nextPeriod in
                    store.selectHeroPeriod(nextPeriod)
                }

                // Hero Block
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(palette.green)
                                .frame(width: 7, height: 7)
                            Text(l10n.periodHeroLabel(period))
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(palette.muted)
                        }
                        Spacer()
                        Text(
                            period == .total
                                ? l10n.anchorCaption(config.startMode, customDate: config.customStartDate)
                                : l10n.periodProgressText(period, percent: progressPct)
                        )
                        .font(.system(size: 10.5))
                        .foregroundStyle(palette.subtle)
                        .monospacedDigit()
                    }

                    // Split-Typography Hero Amount (Click to Copy)
                    Button {
                        if !masked {
                            store.copyCurrentAmount()
                        }
                    } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 0) {
                            if masked {
                                Text(c.masked(dots: "•••,•••.••"))
                                    .font(.system(size: 34, weight: .semibold))
                                    .monospacedDigit()
                                    .tracking(-0.6)
                            } else {
                                Text(parts.symbol)
                                    .font(.system(size: 22, weight: .semibold))
                                    .foregroundStyle(palette.text.opacity(0.85))
                                    .padding(.trailing, 2)
                                Text(parts.integerPart)
                                    .font(.system(size: 34, weight: .semibold))
                                    .monospacedDigit()
                                    .tracking(-0.7)
                                    .contentTransition(.numericText(countsDown: false))
                                if !parts.fractionPart.isEmpty {
                                    Text(parts.fractionPart)
                                        .font(.system(size: 21, weight: .medium))
                                        .monospacedDigit()
                                        .foregroundStyle(palette.muted)
                                        .contentTransition(.numericText(countsDown: false))
                                }
                            }
                            Spacer(minLength: 6)
                            if !masked && heroHovering {
                                Image(systemName: "doc.on.doc")
                                    .font(.system(size: 12))
                                    .foregroundStyle(palette.muted)
                                    .transition(.opacity)
                            }
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(heroHovering && !masked ? palette.surface : Color.clear)
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(SolidPressButtonStyle(pressedOpacity: 0.80))
                    .animation(CashflowMotion.numeric, value: parts.combined)
                    .animation(CashflowMotion.micro, value: masked)
                    .help(l10n.clickToCopy)
                    .onHover { hovering in
                        withAnimation(CashflowMotion.micro) {
                            heroHovering = hovering
                        }
                    }
                    .padding(.horizontal, -6)

                    // Rate Pill + Context Breakdown
                    HStack(spacing: 6) {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 9.5, weight: .bold))
                            Text(
                                masked
                                    ? "+\(c.symbol) •••"
                                    : l10n.perSecondRate(
                                        c.format(snap.perSecond, overrideFractionDigits: c.rateFractionDigits))
                            )
                            .font(.system(size: 10.5, weight: .medium))
                            .monospacedDigit()
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2.5)
                        .background(palette.greenBg, in: Capsule())
                        .foregroundStyle(palette.green)

                        Spacer()

                        if period == .total {
                            Text(
                                masked
                                    ? l10n.totalBreakdown(initial: "\(c.symbol)••", added: "\(c.symbol)••")
                                    : l10n.totalBreakdown(
                                        initial: compactMoney(config.initialAmount, currency: c),
                                        added: compactMoney(snap.cumulativeNewEarned, currency: c)
                                    )
                            )
                            .font(.system(size: 10.5))
                            .foregroundStyle(palette.subtle)
                            .monospacedDigit()
                            .lineLimit(1)
                        } else {
                            Text(
                                masked
                                    ? "\(l10n.metricDay) \(c.symbol)•••"
                                    : "\(l10n.metricDay) \(c.format(snap.perDay, overrideFractionDigits: 0))"
                            )
                            .font(.system(size: 10.5))
                            .foregroundStyle(palette.subtle)
                            .monospacedDigit()
                        }
                    }
                }

                // Period Progress Micro-Bar
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(palette.progressTrack)
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [palette.progressStart, palette.progressEnd],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: max(4, geo.size.width * progress))
                            .animation(CashflowMotion.numeric, value: progress)
                    }
                }
                .frame(height: 4)

                // Interactive 3-Card Horizon Glance Strip (Today | Month | YTD)
                HStack(spacing: 8) {
                    horizonCard(
                        period: .today,
                        value: masked ? c.masked(dots: "•••") : compactMoney(snap.todayEarned, currency: c),
                        active: period == .today)
                    horizonCard(
                        period: .month,
                        value: masked ? c.masked(dots: "•••") : compactMoney(snap.monthEarned, currency: c),
                        active: period == .month)
                    horizonCard(
                        period: .year,
                        value: masked ? c.masked(dots: "•••") : compactMoney(snap.yearEarned, currency: c),
                        active: period == .year)
                }

                // Compact 4-Column Velocity Strip (Hourly | Daily | Monthly Avg | Annual)
                HStack(spacing: 0) {
                    velocityCell(title: l10n.metricHour, value: masked ? "••" : compactMoney(snap.perHour, currency: c))
                    Rectangle().fill(palette.divider).frame(width: 1, height: 24)
                    velocityCell(title: l10n.metricDay, value: masked ? "••" : compactMoney(snap.perDay, currency: c))
                    Rectangle().fill(palette.divider).frame(width: 1, height: 24)
                    velocityCell(
                        title: l10n.metricMonthAvg,
                        value: masked ? "••" : compactMoney(snap.perMonthAverage, currency: c))
                    Rectangle().fill(palette.divider).frame(width: 1, height: 24)
                    velocityCell(
                        title: l10n.metricAnnual(config.formattedMonths),
                        value: masked ? "••" : compactMoney(snap.annualTotal, currency: c))
                }
                .padding(.vertical, 9)
                .background(palette.surface, in: RoundedRectangle(cornerRadius: 11, style: .continuous))

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }

    private func horizonCard(period: EarningsPeriod, value: String, active: Bool) -> some View {
        Button {
            withAnimation(CashflowMotion.tabPill) {
                store.selectHeroPeriod(period)
            }
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(l10n.periodTabName(period))
                    .font(.system(size: 10.5, weight: active ? .semibold : .medium))
                    .foregroundStyle(active ? palette.accentText : palette.muted)
                    .lineLimit(1)
                Text(value)
                    .font(.system(size: 13.5, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(palette.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.70)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .background(
                active ? palette.accentBg.opacity(0.65) : palette.surface,
                in: RoundedRectangle(cornerRadius: 11, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(
                        active ? palette.accent.opacity(0.55) : palette.border.opacity(0.55),
                        lineWidth: active ? 1.2 : 0.75)
            )
            .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        }
        .buttonStyle(SolidPressButtonStyle(pressedOpacity: 0.78))
    }

    private func velocityCell(title: String, value: String) -> some View {
        VStack(spacing: 2) {
            Text(title)
                .font(.system(size: 10))
                .foregroundStyle(palette.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(value)
                .font(.system(size: 11.5, weight: .semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 2)
    }

    private func compactMoney(_ value: Double, currency: CurrencyOption) -> String {
        let absVal = abs(value)
        if absVal >= 1_000_000 {
            return String(format: "%@%.2fM", currency.symbol, value / 1_000_000)
        }
        if absVal >= 100_000 {
            return currency.format(value, overrideFractionDigits: 0)
        }
        return currency.format(value)
    }

    // MARK: - Longbridge Holdings View (Real Stock Positions Only)

    private var activeHoldingsCurrency: String? {
        if let selected = store.selectedHoldingsCurrency,
            store.holdingsSummaries.contains(where: { $0.currency == selected })
        {
            return selected
        }
        return store.holdingsSummaries.first?.currency
    }

    private var activeSummary: CurrencyHoldingsSummary? {
        guard let cur = activeHoldingsCurrency else { return store.holdingsSummaries.first }
        return store.holdingsSummaries.first(where: { $0.currency == cur }) ?? store.holdingsSummaries.first
    }

    private var displayedHoldings: [HoldingItem] {
        guard store.holdingsSummaries.count > 1, let cur = activeHoldingsCurrency else {
            return store.holdings
        }
        return store.holdings.filter { $0.currency == cur }
    }

    private var primarySessionForHoldings: MarketSessionStatus? {
        let heldMarkets = Set(displayedHoldings.map(\.market))
        if let match = store.sessions.first(where: { heldMarkets.contains($0.market) && $0.isActiveSession }) {
            return match
        }
        if let match = store.sessions.first(where: { heldMarkets.contains($0.market) }) {
            return match
        }
        return store.sessions.first
    }

    private var marketView: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                HStack(spacing: 6) {
                    Text(l10n.holdingsTitle)
                        .font(.system(size: 12, weight: .semibold))
                    if let session = primarySessionForHoldings {
                        HStack(spacing: 3.5) {
                            Circle()
                                .fill(session.isActiveSession ? palette.green : palette.subtle)
                                .frame(width: 5.5, height: 5.5)
                            Text(
                                store.isLivePolling && session.isActiveSession
                                    ? "\(session.market) · \(l10n.liveBadge)"
                                    : "\(session.market) · \(l10n.sessionStatus(session.tradeStatus))"
                            )
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(
                                store.isLivePolling && session.isActiveSession ? palette.green : palette.muted)
                        }
                        .padding(.horizontal, 6.5)
                        .padding(.vertical, 2)
                        .background(
                            store.isLivePolling && session.isActiveSession ? palette.greenBg : palette.surface,
                            in: Capsule())
                    }
                }
                Spacer()

                if let updatedAt = store.marketUpdatedAt {
                    Text(updatedAt.formatted(date: .omitted, time: .shortened))
                        .font(.system(size: 10))
                        .foregroundStyle(palette.subtle)
                        .monospacedDigit()
                }

                if store.isLoadingMarket {
                    ProgressView()
                        .controlSize(.small)
                        .frame(height: 22)
                } else if store.isOAuthConnected {
                    Button {
                        Task { await store.refreshHoldings() }
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 10.5))
                            Text(l10n.refresh)
                                .font(.system(size: 11, weight: .medium))
                        }
                        .foregroundStyle(palette.accent)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .hoverSurface(idle: .clear, hover: palette.accentBg, cornerRadius: 7)
                    }
                    .buttonStyle(SolidPressButtonStyle())
                }
            }

            if !store.holdings.isEmpty {
                if let summary = activeSummary {
                    holdingsSummaryCard(summary)
                }

                let rows = displayedHoldings
                if rows.count <= 3 {
                    VStack(spacing: 5) {
                        ForEach(rows) { h in
                            holdingRow(h)
                        }
                    }
                } else {
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 5) {
                            ForEach(rows) { h in
                                holdingRow(h)
                            }
                        }
                    }
                }
            } else if !store.isOAuthConnected {
                VStack(alignment: .leading, spacing: 11) {
                    HStack(spacing: 8) {
                        ZStack {
                            Circle().fill(palette.accentBg).frame(width: 32, height: 32)
                            Image(systemName: "chart.pie.fill")
                                .foregroundStyle(palette.accent)
                                .font(.system(size: 13.5))
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(l10n.providerLongbridge)
                                .font(.system(size: 13, weight: .semibold))
                            Text(l10n.providerSubtitleOAuth)
                                .font(.system(size: 10.5))
                                .foregroundStyle(palette.muted)
                        }
                        Spacer()
                    }

                    SlidingSegmentedControl(
                        options: LongbridgeRegion.allCases,
                        selection: store.marketConfig.longbridgeRegion,
                        title: { l10n.regionName($0) },
                        palette: palette,
                        height: 26,
                        cornerRadius: 8,
                        fontSize: 11.5
                    ) { region in
                        store.setLongbridgeRegion(region)
                    }

                    if store.isAuthorizingMCP {
                        HStack(spacing: 8) {
                            ProgressView().controlSize(.small)
                            Text(l10n.waitingForBrowser)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(palette.muted)
                            Spacer()
                            Button {
                                store.cancelOAuth()
                            } label: {
                                Text(l10n.cancelButton)
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(palette.red)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(palette.redBg, in: RoundedRectangle(cornerRadius: 7))
                                    .contentShape(RoundedRectangle(cornerRadius: 7))
                            }
                            .buttonStyle(SolidPressButtonStyle())
                        }
                        .padding(.vertical, 4)
                    } else {
                        Button {
                            store.connectWithOAuth(mode: .longbridgeOAuth)
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "arrow.up.right.square")
                                    .font(.system(size: 12.5, weight: .semibold))
                                Text(l10n.connectLongbridgeCTA)
                                    .font(.system(size: 12.5, weight: .semibold))
                            }
                            .foregroundStyle(palette.primaryButtonText)
                            .frame(maxWidth: .infinity)
                            .frame(height: 36)
                            .background(
                                palette.primaryButtonBg, in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                            )
                            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                        .buttonStyle(SolidPressButtonStyle(pressedOpacity: 0.85))
                    }

                    if let err = store.authError {
                        Text(err)
                            .font(.system(size: 10.5))
                            .foregroundStyle(palette.red)
                            .lineLimit(2)
                    }
                }
                .padding(13)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(palette.border.opacity(0.8), lineWidth: 0.75))
            } else if let error = store.marketError {
                VStack(alignment: .leading, spacing: 6) {
                    Text(error)
                        .font(.system(size: 11))
                        .foregroundStyle(palette.red)
                        .fixedSize(horizontal: false, vertical: true)
                    Button {
                        nav.settingsTab = .market
                        nav.setShowingSettings(true)
                    } label: {
                        Text(l10n.openMCPSettings)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(palette.accent)
                    }
                    .buttonStyle(SolidPressButtonStyle())
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(palette.redBg, in: RoundedRectangle(cornerRadius: 12))
            } else if store.marketUpdatedAt != nil && !store.isLoadingMarket {
                VStack(spacing: 5) {
                    Image(systemName: "tray")
                        .font(.system(size: 18))
                        .foregroundStyle(palette.subtle)
                    Text(l10n.holdingsEmptyTitle)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.text)
                    Text(l10n.holdingsEmptyDesc)
                        .font(.system(size: 10.5))
                        .foregroundStyle(palette.muted)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 28)
                .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))
            } else if !store.isLoadingMarket {
                Text(l10n.marketTapRefresh)
                    .font(.system(size: 11))
                    .foregroundStyle(palette.muted)
                    .padding(.vertical, 8)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.top, 9)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func holdingsSummaryCard(_ summary: CurrencyHoldingsSummary) -> some View {
        let masked = store.salaryConfig.privacyMasked
        let mvParts = splitMoneyWithCommas(summary.totalMarketValue, prefix: summary.currencyPrefix)
        let totalColor = summary.isPositionUp ? palette.green : palette.red
        let totalBg = summary.isPositionUp ? palette.greenBg : palette.redBg
        let todayColor = summary.isTodayUp ? palette.green : palette.red

        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Text(l10n.holdingsValueLabel)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(palette.muted)
                Text(l10n.holdingsCount(summary.count))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(palette.subtle)
                Spacer()
                if store.holdingsSummaries.count > 1 {
                    ForEach(store.holdingsSummaries) { item in
                        let selected = item.currency == summary.currency
                        Button {
                            withAnimation(CashflowMotion.micro) {
                                store.selectedHoldingsCurrency = item.currency
                            }
                        } label: {
                            Text(item.currency)
                                .font(.system(size: 10, weight: selected ? .semibold : .medium))
                                .foregroundStyle(selected ? palette.accentText : palette.muted)
                                .padding(.horizontal, 6.5)
                                .padding(.vertical, 2)
                                .background(selected ? palette.accentBg : palette.background, in: Capsule())
                                .contentShape(Capsule())
                        }
                        .buttonStyle(SolidPressButtonStyle())
                    }
                }
            }

            HStack(alignment: .firstTextBaseline, spacing: 0) {
                if masked {
                    Text("\(summary.currencyPrefix) ••••••")
                        .font(.system(size: 21, weight: .semibold))
                        .monospacedDigit()
                } else {
                    Text(mvParts.symbol)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(palette.text.opacity(0.85))
                        .padding(.trailing, 1)
                    Text(mvParts.integer)
                        .font(.system(size: 22, weight: .semibold))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text(mvParts.fraction)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(palette.muted)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                }
                Spacer()
            }

            HStack(spacing: 8) {
                HStack(spacing: 4) {
                    Text(l10n.holdingsTotalPnL)
                        .font(.system(size: 10))
                        .foregroundStyle(palette.muted)
                    if masked {
                        Text("••••")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(palette.subtle)
                    } else {
                        Text(
                            "\(formatSignedMoney(summary.totalUnrealizedPnL, prefix: summary.currencyPrefix)) (\(String(format: "%@%.1f%%", summary.isPositionUp ? "+" : "", summary.totalUnrealizedPnLRate)))"
                        )
                        .font(.system(size: 10, weight: .semibold))
                        .monospacedDigit()
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(totalBg, in: Capsule())
                        .foregroundStyle(totalColor)
                    }
                }
                Spacer(minLength: 2)
                HStack(spacing: 3) {
                    Text(l10n.holdingsTodayPnL)
                        .font(.system(size: 10))
                        .foregroundStyle(palette.muted)
                    Text(masked ? "••••" : formatSignedMoney(summary.totalTodayPnL, prefix: summary.currencyPrefix))
                        .font(.system(size: 10.5, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(masked ? palette.subtle : todayColor)
                }
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 9)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(
                palette.border.opacity(0.55), lineWidth: 0.75))
    }

    private func holdingRow(_ h: HoldingItem) -> some View {
        let masked = store.salaryConfig.privacyMasked
        let pnlColor = h.isPositionUp ? palette.green : palette.red
        let pnlBg = h.isPositionUp ? palette.greenBg : palette.redBg
        let tick = store.priceTickDirection[h.symbol] ?? 0
        let valueColor: Color = tick > 0 ? palette.green : (tick < 0 ? palette.red : palette.text)

        return Button {
            nav.openHoldingDetail(h.symbol)
        } label: {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 1.5) {
                    Text(h.localizedName(in: store.language))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.text)
                        .lineLimit(1)
                    Text("\(h.symbol) · \(l10n.sharesUnit(h.formattedQuantity(maxDecimals: 2)))")
                        .font(.system(size: 10))
                        .foregroundStyle(palette.muted)
                        .monospacedDigit()
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                VStack(alignment: .trailing, spacing: 1.5) {
                    Text(
                        masked
                            ? "\(h.currencyPrefix)••••" : formatMoneyWithCommas(h.marketValue, prefix: h.currencyPrefix)
                    )
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(masked ? palette.text : valueColor)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .animation(CashflowMotion.micro, value: tick)
                    Text(
                        masked
                            ? String(format: "%@%.1f%%", h.isPositionUp ? "+" : "", h.unrealizedPnLRate)
                            : "\(formatSignedMoney(h.unrealizedPnL, prefix: h.currencyPrefix)) (\(String(format: "%@%.1f%%", h.isPositionUp ? "+" : "", h.unrealizedPnLRate)))"
                    )
                    .font(.system(size: 9.5, weight: .medium))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(pnlBg, in: Capsule())
                    .foregroundStyle(pnlColor)
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(palette.subtle)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .hoverSurface(idle: palette.surface, hover: palette.surfaceHover, cornerRadius: 10)
        }
        .buttonStyle(SolidPressButtonStyle(pressedOpacity: 0.80))
    }

    // MARK: - In-Card Holding Detail Sheet (Pro Chart + Position Stats)

    private func holdingDetailSheet(holding h: HoldingItem) -> some View {
        let masked = store.salaryConfig.privacyMasked
        let parts = splitMoneyWithCommas(h.lastDone, prefix: h.currencyPrefix)
        let todayColor = h.isTodayUp ? palette.green : palette.red
        let todayBg = h.isTodayUp ? palette.greenBg : palette.redBg
        let posColor = h.isPositionUp ? palette.green : palette.red
        let tf = store.selectedChartTimeframe
        let points = store.intradayPoints[h.symbol] ?? []
        let bars = store.candleBars(for: h.symbol, timeframe: tf)

        return VStack(spacing: 0) {
            HStack(spacing: 8) {
                HoverCircleIconButton(
                    systemImage: "chevron.left",
                    palette: palette,
                    tooltip: l10n.backTooltip
                ) {
                    nav.closeHoldingDetail()
                }
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 5) {
                        Text(h.localizedName(in: store.language))
                            .font(.system(size: 13.5, weight: .semibold))
                            .lineLimit(1)
                        if store.isLivePolling && primarySessionForHoldings?.isActiveSession == true {
                            Circle()
                                .fill(palette.green)
                                .frame(width: 5.5, height: 5.5)
                        }
                    }
                    Text(h.symbol)
                        .font(.system(size: 10))
                        .foregroundStyle(palette.muted)
                        .monospacedDigit()
                }
                Spacer()
                if store.isLoadingIntraday {
                    ProgressView().controlSize(.small)
                }
            }
            .padding(.horizontal, 14)
            .frame(height: 48)

            Rectangle().fill(palette.divider).frame(height: 1)

            VStack(alignment: .leading, spacing: 9) {
                // Hero Price
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 0) {
                        if masked {
                            Text("\(h.currencyPrefix) ••••")
                                .font(.system(size: 28, weight: .semibold))
                                .monospacedDigit()
                        } else {
                            Text(parts.symbol)
                                .font(.system(size: 19, weight: .semibold))
                                .padding(.trailing, 2)
                            Text(parts.integer)
                                .font(.system(size: 29, weight: .semibold))
                                .monospacedDigit()
                                .contentTransition(.numericText())
                            Text(parts.fraction)
                                .font(.system(size: 18, weight: .medium))
                                .foregroundStyle(palette.muted)
                                .monospacedDigit()
                                .contentTransition(.numericText())
                        }
                    }

                    HStack(spacing: 6) {
                        Text(
                            String(
                                format: "%@%.2f (%@%.2f%%)",
                                h.isTodayUp ? "+" : "", h.changeValue,
                                h.isTodayUp ? "+" : "", h.changeRate
                            )
                        )
                        .font(.system(size: 10.5, weight: .semibold))
                        .monospacedDigit()
                        .padding(.horizontal, 7.5)
                        .padding(.vertical, 2)
                        .background(todayBg, in: Capsule())
                        .foregroundStyle(todayColor)

                        if let extLabel = h.extendedSessionLabel, let extPrice = h.extendedPrice {
                            Text(
                                masked
                                    ? "\(localizeExtended(extLabel)) ••••"
                                    : "\(localizeExtended(extLabel)) \(h.currencyPrefix)\(String(format: "%.2f", extPrice))"
                            )
                            .font(.system(size: 10))
                            .foregroundStyle(palette.muted)
                            .monospacedDigit()
                        }
                    }
                }

                // Pro Interactive Chart (1D VWAP / 5D / 日K / 周K / 月K + Cost Line + Volume + Crosshair)
                ProStockChartView(
                    holding: h,
                    timeframe: tf,
                    intradayPoints: points,
                    candleBars: bars,
                    masked: masked,
                    palette: palette,
                    l10n: l10n,
                    isLoading: store.isLoadingIntraday,
                    errorMessage: store.chartError,
                    onSelectTimeframe: { nextTF in
                        store.selectedChartTimeframe = nextTF
                    },
                    onRetry: {
                        Task { await store.loadChart(for: h.symbol, timeframe: tf, force: true) }
                    }
                )

                // 6-Cell Position Grid (2 rows x 3 cols)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 7), count: 3), spacing: 7) {
                    detailStatCell(
                        title: l10n.detailMarketValue,
                        value: masked ? "••" : formatMoneyWithCommas(h.marketValue, prefix: h.currencyPrefix)
                    )
                    detailStatCell(
                        title: l10n.detailShares,
                        value: masked ? "••" : h.formattedQuantity(maxDecimals: 4)
                    )
                    detailStatCell(
                        title: l10n.detailAvgCost,
                        value: masked ? "••" : "\(h.currencyPrefix)\(String(format: "%.2f", h.costPrice))"
                    )
                    detailStatCell(
                        title: l10n.detailTotalPnL,
                        value: masked ? "••" : formatSignedMoney(h.unrealizedPnL, prefix: h.currencyPrefix),
                        valueColor: masked ? palette.subtle : posColor
                    )
                    detailStatCell(
                        title: l10n.detailTodayPnL,
                        value: masked ? "••" : formatSignedMoney(h.todayPnL, prefix: h.currencyPrefix),
                        valueColor: masked ? palette.subtle : todayColor
                    )
                    detailStatCell(
                        title: l10n.detailYTD,
                        value: h.ytdChangeRate.map { String(format: "%@%.2f%%", $0 >= 0 ? "+" : "", $0) } ?? "—",
                        valueColor: h.ytdChangeRate.map { $0 >= 0 ? palette.green : palette.red }
                    )
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(palette.background)
        .task(id: "\(h.symbol):\(tf.rawValue)") {
            await store.loadChart(for: h.symbol, timeframe: tf)
        }
    }

    private func detailStatCell(title: String, value: String, valueColor: Color? = nil) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 10))
                .foregroundStyle(palette.muted)
            Text(value)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(valueColor ?? palette.text)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 9)
        .padding(.vertical, 8)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 9))
    }

    private func splitMoneyWithCommas(_ value: Double, prefix: String) -> (
        symbol: String, integer: String, fraction: String
    ) {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: "en_US")
        formatter.usesGroupingSeparator = true
        formatter.groupingSeparator = ","
        formatter.decimalSeparator = "."
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        let formatted =
            formatter.string(from: NSNumber(value: value.isFinite ? value : 0)) ?? String(format: "%.2f", value)
        if let dot = formatted.lastIndex(of: ".") {
            return (prefix, String(formatted[..<dot]), String(formatted[dot...]))
        }
        return (prefix, formatted, "")
    }

    private func formatMoneyWithCommas(_ value: Double, prefix: String) -> String {
        let parts = splitMoneyWithCommas(value, prefix: prefix)
        return "\(parts.symbol)\(parts.integer)\(parts.fraction)"
    }

    private func formatSignedMoney(_ value: Double, prefix: String) -> String {
        let sign = value >= 0 ? "+" : "-"
        let absFormatted = formatMoneyWithCommas(abs(value), prefix: prefix)
        return "\(sign)\(absFormatted)"
    }

    private func localizeExtended(_ raw: String) -> String {
        switch raw {
        case "盘前": return l10n.extendedSessionLabel("pre_market")
        case "盘后": return l10n.extendedSessionLabel("post_market")
        case "夜盘": return l10n.extendedSessionLabel("overnight")
        default: return raw
        }
    }

    // MARK: - In-Card Logo Picker Sheet (Zero Window Resizing)

    private var logoPickerSheet: some View {
        let filteredLogos: [CompanyLogoItem] = {
            let q = logoSearchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if q.isEmpty { return CompanyLogoLibrary.all }
            return CompanyLogoLibrary.all.filter { item in
                item.nameZH.lowercased().contains(q)
                    || item.nameEN.lowercased().contains(q)
                    || item.keywords.contains { $0.lowercased().contains(q) }
            }
        }()

        return VStack(spacing: 0) {
            // Sheet Header
            HStack(spacing: 8) {
                HoverCircleIconButton(
                    systemImage: "chevron.left",
                    palette: palette,
                    tooltip: l10n.backTooltip
                ) {
                    nav.setShowingLogoSheet(false)
                }

                Text(l10n.chooseLogoTitle)
                    .font(.system(size: 14, weight: .semibold))

                Spacer()

                Button {
                    nav.setShowingLogoSheet(false)
                } label: {
                    Text(l10n.done)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.accentText)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(palette.accentBg, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(SolidPressButtonStyle())
            }
            .padding(.horizontal, 14)
            .frame(height: 52)

            Rectangle().fill(palette.divider).frame(height: 1)

            VStack(spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12))
                        .foregroundStyle(palette.muted)
                    TextField(l10n.searchLogoPlaceholder, text: $logoSearchText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                    if !logoSearchText.isEmpty {
                        Button {
                            logoSearchText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(palette.subtle)
                        }
                        .buttonStyle(SolidPressButtonStyle())
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(palette.surface, in: RoundedRectangle(cornerRadius: 9))
                .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(palette.border, lineWidth: 0.75))

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 5), spacing: 8) {
                    ForEach(filteredLogos) { item in
                        let selected = store.customLogoImage == nil && store.resolvedLogo?.id == item.id
                        let hovered = hoveredLogoID == item.id
                        Button {
                            store.selectBuiltInLogo(item.id)
                            nav.setShowingLogoSheet(false)
                        } label: {
                            VStack(spacing: 3) {
                                CompanyLogoView(
                                    logoItem: item,
                                    customImage: nil,
                                    companyName: item.localizedName(in: store.language),
                                    fallbackColorHex: item.accentHex,
                                    size: 34
                                )
                                .padding(2)
                                .background(
                                    Circle()
                                        .strokeBorder(selected ? palette.accent : Color.clear, lineWidth: 2)
                                )
                                Text(item.localizedName(in: store.language))
                                    .font(.system(size: 10, weight: selected ? .semibold : .regular))
                                    .foregroundStyle(selected ? palette.accentText : palette.muted)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(
                                        selected
                                            ? palette.accentBg.opacity(0.45)
                                            : (hovered ? palette.surfaceHover : Color.clear))
                            )
                            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                        .buttonStyle(SolidPressButtonStyle())
                        .onHover { isHover in
                            withAnimation(CashflowMotion.micro) {
                                if isHover {
                                    hoveredLogoID = item.id
                                } else if hoveredLogoID == item.id {
                                    hoveredLogoID = nil
                                }
                            }
                        }
                    }
                }

                Spacer(minLength: 0)

                HStack(spacing: 8) {
                    Button {
                        store.importCustomLogoFromPanel()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "photo.badge.plus")
                                .font(.system(size: 11.5))
                            Text(l10n.importLogo)
                                .font(.system(size: 12, weight: .medium))
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 34)
                        .background(palette.surface, in: RoundedRectangle(cornerRadius: 9))
                        .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(palette.border, lineWidth: 0.75))
                        .contentShape(RoundedRectangle(cornerRadius: 9))
                    }
                    .buttonStyle(SolidPressButtonStyle())

                    if store.customLogoImage != nil || store.salaryConfig.selectedLogoID != nil {
                        Button {
                            store.salaryConfig.selectedLogoID = nil
                            store.clearCustomLogo()
                        } label: {
                            Text(l10n.resetLogo)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(palette.muted)
                                .padding(.horizontal, 14)
                                .frame(height: 34)
                                .background(palette.surface, in: RoundedRectangle(cornerRadius: 9))
                                .contentShape(RoundedRectangle(cornerRadius: 9))
                        }
                        .buttonStyle(SolidPressButtonStyle())
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(palette.background)
    }

    // MARK: - 3-Tab Fixed-Height Settings Header

    private var settingsHeader: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                HoverCircleIconButton(
                    systemImage: "chevron.left",
                    isActive: false,
                    palette: palette,
                    tooltip: l10n.backTooltip
                ) {
                    nav.setShowingSettings(false)
                }

                Text(l10n.settingsTitle)
                    .font(.system(size: 14, weight: .semibold))

                Spacer()

                Button {
                    nav.setShowingSettings(false)
                } label: {
                    Text(l10n.done)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.accentText)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(palette.accentBg, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(SolidPressButtonStyle())
            }

            SlidingSegmentedControl(
                options: SettingsTab.allCases,
                selection: nav.settingsTab,
                title: { $0.title(l10n) },
                palette: palette,
                height: 30,
                cornerRadius: 9,
                fontSize: 12
            ) { tab in
                nav.selectSettingsTab(tab)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(palette.background)
    }

    // MARK: - 3-Tab Fixed-Height Settings Content

    private var settingsContent: some View {
        ZStack(alignment: .top) {
            switch nav.settingsTab {
            case .salary:
                settingsSalaryTab
                    .transition(.opacity)
            case .display:
                settingsDisplayTab
                    .transition(.opacity)
            case .market:
                ScrollView(.vertical, showsIndicators: false) {
                    settingsMarketTab
                }
                .transition(.opacity)
            }
        }
        .animation(CashflowMotion.contentFade, value: nav.settingsTab)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(palette.background)
    }

    private var settingsSalaryTab: some View {
        @Bindable var bindableStore = store
        return VStack(alignment: .leading, spacing: 12) {
            // Compact Company & Logo Sheet Trigger
            HStack(spacing: 10) {
                CompanyLogoView(
                    logoItem: store.resolvedLogo,
                    customImage: store.customLogoImage,
                    companyName: store.salaryConfig.companyName,
                    fallbackColorHex: store.activeAccentHex,
                    size: 38
                )

                TextField(l10n.companyPlaceholder, text: $bindableStore.salaryConfig.companyName)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(palette.inputBg, in: RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(palette.border, lineWidth: 1))

                Button {
                    logoSearchText = ""
                    nav.setShowingLogoSheet(true)
                } label: {
                    Text(l10n.changeLogo)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(palette.accentText)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .background(palette.accentBg, in: RoundedRectangle(cornerRadius: 8))
                        .contentShape(RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(SolidPressButtonStyle())
            }

            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(l10n.labelCurrency)
                        .font(.system(size: 11))
                        .foregroundStyle(palette.muted)
                    Picker("", selection: $bindableStore.salaryConfig.currency) {
                        ForEach(CurrencyOption.allCases) { opt in
                            Text(opt.rawValue).tag(opt)
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: .infinity)
                }
                .frame(width: 96)

                VStack(alignment: .leading, spacing: 4) {
                    Text(l10n.labelMonthlySalary(store.salaryConfig.currency.symbol))
                        .font(.system(size: 11))
                        .foregroundStyle(palette.muted)
                    TextField(
                        "0",
                        text: Binding(
                            get: { store.monthlySalaryText },
                            set: { store.updateMonthlySalary(from: $0) }
                        )
                    )
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .monospacedDigit()
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(palette.inputBg, in: RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(palette.border, lineWidth: 1))
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                Text(l10n.labelSalaryMonths)
                    .font(.system(size: 11))
                    .foregroundStyle(palette.muted)
                HStack(spacing: 6) {
                    ForEach([12.0, 14.0, 15.0, 16.0], id: \.self) { m in
                        let active = abs(store.salaryConfig.salaryMonths - m) < 0.01
                        Button {
                            withAnimation(CashflowMotion.micro) {
                                store.setSalaryMonthsQuick(m)
                            }
                        } label: {
                            Text("\(Int(m))")
                                .font(.system(size: 11.5, weight: .medium))
                                .monospacedDigit()
                                .frame(maxWidth: .infinity)
                                .frame(height: 28)
                                .background(
                                    active ? palette.accentBg : palette.surface, in: RoundedRectangle(cornerRadius: 7)
                                )
                                .foregroundStyle(active ? palette.accentText : palette.muted)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 7).strokeBorder(
                                        active ? palette.accent : palette.border, lineWidth: 0.75)
                                )
                                .contentShape(RoundedRectangle(cornerRadius: 7))
                        }
                        .buttonStyle(SolidPressButtonStyle())
                    }
                    TextField(
                        "12",
                        text: Binding(
                            get: { store.salaryMonthsText },
                            set: { store.updateSalaryMonths(from: $0) }
                        )
                    )
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .monospacedDigit()
                    .multilineTextAlignment(.center)
                    .frame(width: 54, height: 28)
                    .background(palette.inputBg, in: RoundedRectangle(cornerRadius: 7))
                    .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(palette.border, lineWidth: 1))
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(l10n.labelInitialAmount)
                    .font(.system(size: 11))
                    .foregroundStyle(palette.muted)
                TextField(
                    "0",
                    text: Binding(
                        get: { store.initialAmountText },
                        set: { store.updateInitialAmount(from: $0) }
                    )
                )
                .textFieldStyle(.plain)
                .font(.system(size: 12))
                .monospacedDigit()
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(palette.inputBg, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(palette.border, lineWidth: 1))
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(l10n.labelStartAnchor)
                        .font(.system(size: 11))
                        .foregroundStyle(palette.muted)
                    Spacer()
                    Picker("", selection: $bindableStore.salaryConfig.startMode) {
                        ForEach(StartAnchorMode.allCases) { mode in
                            Text(l10n.anchorName(mode)).tag(mode)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 150)
                }

                if store.salaryConfig.startMode == .custom {
                    DatePicker(
                        l10n.labelCustomStart,
                        selection: $bindableStore.salaryConfig.customStartDate,
                        displayedComponents: [.date, .hourAndMinute]
                    )
                    .font(.system(size: 11))
                    .datePickerStyle(.compact)
                }

                HStack {
                    Button {
                        withAnimation(CashflowMotion.micro) {
                            store.resetCustomStartNow()
                        }
                    } label: {
                        Text(l10n.resetStartNow)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(palette.accent)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .hoverSurface(idle: .clear, hover: palette.accentBg, cornerRadius: 7)
                    }
                    .buttonStyle(SolidPressButtonStyle())
                    .padding(.horizontal, -8)
                    Spacer()
                }
            }

            Spacer(minLength: 0)
        }
    }

    private var settingsDisplayTab: some View {
        @Bindable var bindableStore = store
        return VStack(alignment: .leading, spacing: 12) {
            VStack(spacing: 10) {
                HStack {
                    Text(l10n.labelMenuBar)
                        .font(.system(size: 12))
                        .foregroundStyle(palette.text)
                    Spacer()
                    Picker(
                        "",
                        selection: Binding(
                            get: { store.salaryConfig.menuBarMode },
                            set: { store.setMenuBarMode($0) }
                        )
                    ) {
                        ForEach(MenuBarDisplayMode.allCases) { mode in
                            Text(l10n.menuBarModeName(mode)).tag(mode)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 185)
                }

                Divider().overlay(palette.divider)

                HStack {
                    Text(l10n.labelAppearance)
                        .font(.system(size: 12))
                        .foregroundStyle(palette.text)
                    Spacer()
                    Picker("", selection: $bindableStore.salaryConfig.appearance) {
                        ForEach(AppearancePreference.allCases) { pref in
                            Text(l10n.appearanceName(pref)).tag(pref)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 185)
                }

                Divider().overlay(palette.divider)

                HStack {
                    Text(l10n.labelLanguage)
                        .font(.system(size: 12))
                        .foregroundStyle(palette.text)
                    Spacer()
                    Picker("", selection: $bindableStore.salaryConfig.language) {
                        ForEach(LanguagePreference.allCases) { pref in
                            Text(l10n.languagePrefName(pref)).tag(pref)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 185)
                }

                Divider().overlay(palette.divider)

                HStack {
                    Text(l10n.labelLaunchAtLogin)
                        .font(.system(size: 12))
                        .foregroundStyle(palette.text)
                    Spacer()
                    Toggle(
                        "",
                        isOn: Binding(
                            get: { store.launchAtLogin },
                            set: { store.setLaunchAtLogin($0) }
                        )
                    )
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
                }
            }
            .padding(12)
            .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))

            VStack(alignment: .leading, spacing: 7) {
                Text(l10n.sectionShortcuts)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(palette.muted)

                shortcutRow(key: "P", desc: l10n.shortcutPrivacy)
                shortcutRow(key: "⌘,", desc: l10n.shortcutSettings)
                shortcutRow(key: "1 / 2", desc: l10n.shortcutTabs)
                shortcutRow(key: "Esc", desc: l10n.shortcutClose)
            }
            .padding(12)
            .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))

            Spacer(minLength: 0)
        }
    }

    private func shortcutRow(key: String, desc: String) -> some View {
        HStack {
            Text(desc)
                .font(.system(size: 11))
                .foregroundStyle(palette.text)
            Spacer()
            Text(key)
                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(palette.muted)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(palette.background, in: RoundedRectangle(cornerRadius: 5))
                .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(palette.border, lineWidth: 0.75))
        }
    }

    private var settingsMarketTab: some View {
        @Bindable var bindableStore = store
        let lbKey = store.marketConfig.longbridgeRegion.provider.providerKey
        let lbConnected = store.isProviderConnected(lbKey)

        return VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 8) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 12.5))
                    .foregroundStyle(palette.green)
                Text(l10n.mcpAllowlistNote)
                    .font(.system(size: 10.5))
                    .foregroundStyle(palette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(9)
            .background(palette.greenBg.opacity(0.65), in: RoundedRectangle(cornerRadius: 10))

            // Longbridge Connector Card (Primary & Focused)
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(l10n.providerLongbridge)
                                .font(.system(size: 12.5, weight: .semibold))
                            HStack(spacing: 3) {
                                Circle()
                                    .fill(lbConnected ? palette.green : palette.subtle)
                                    .frame(width: 6, height: 6)
                                Text(lbConnected ? l10n.statusConnected : l10n.statusNotConnected)
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundStyle(lbConnected ? palette.green : palette.muted)
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(lbConnected ? palette.greenBg : palette.background, in: Capsule())
                        }
                        Text(l10n.providerSubtitleOAuth)
                            .font(.system(size: 10.5))
                            .foregroundStyle(palette.muted)
                    }

                    Spacer()

                    if store.isAuthorizingMCP && store.marketConfig.connectionMode == .longbridgeOAuth {
                        Button {
                            store.cancelOAuth()
                        } label: {
                            HStack(spacing: 4) {
                                ProgressView().controlSize(.mini)
                                Text(l10n.cancelButton)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(palette.red)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(palette.redBg, in: RoundedRectangle(cornerRadius: 7))
                            .contentShape(RoundedRectangle(cornerRadius: 7))
                        }
                        .buttonStyle(SolidPressButtonStyle())
                    } else if lbConnected {
                        Button {
                            store.disconnectOAuth(providerKey: lbKey)
                        } label: {
                            Text(l10n.disconnectButton)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(palette.muted)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(palette.background, in: RoundedRectangle(cornerRadius: 7))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 7).strokeBorder(palette.border, lineWidth: 0.75)
                                )
                                .contentShape(RoundedRectangle(cornerRadius: 7))
                        }
                        .buttonStyle(SolidPressButtonStyle())
                    } else {
                        Button {
                            store.connectWithOAuth(mode: .longbridgeOAuth)
                        } label: {
                            Text(l10n.connectButton)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(palette.primaryButtonText)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 5)
                                .background(palette.primaryButtonBg, in: RoundedRectangle(cornerRadius: 7))
                                .contentShape(RoundedRectangle(cornerRadius: 7))
                        }
                        .buttonStyle(SolidPressButtonStyle(pressedOpacity: 0.85))
                    }
                }

                SlidingSegmentedControl(
                    options: LongbridgeRegion.allCases,
                    selection: store.marketConfig.longbridgeRegion,
                    title: { l10n.regionName($0) },
                    palette: palette,
                    height: 26,
                    cornerRadius: 7,
                    fontSize: 11.5
                ) { region in
                    store.setLongbridgeRegion(region)
                }
            }
            .padding(11)
            .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))

            if let err = store.authError {
                Text(err)
                    .font(.system(size: 10.5))
                    .foregroundStyle(palette.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // Collapsible Advanced Custom Local Server
            VStack(alignment: .leading, spacing: 8) {
                Button {
                    withAnimation(CashflowMotion.contentFade) {
                        advancedMCPExpanded.toggle()
                    }
                } label: {
                    HStack {
                        Text(l10n.advancedCustomMCP)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(palette.muted)
                        Spacer()
                        Image(systemName: advancedMCPExpanded ? "chevron.up" : "chevron.down")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(palette.subtle)
                    }
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(SolidPressButtonStyle())

                if advancedMCPExpanded {
                    VStack(alignment: .leading, spacing: 8) {
                        SlidingSegmentedControl(
                            options: MCPTransportType.allCases,
                            selection: store.marketConfig.transport,
                            title: { l10n.transportName($0) },
                            palette: palette,
                            height: 26,
                            cornerRadius: 8,
                            fontSize: 11.5
                        ) { t in
                            store.marketConfig.connectionMode = .custom
                            store.marketConfig.transport = t
                        }

                        if store.marketConfig.transport == .stdio {
                            TextField(l10n.mcpCommandPlaceholder, text: $bindableStore.marketConfig.command)
                                .textFieldStyle(.plain)
                                .font(.system(size: 11.5))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(palette.inputBg, in: RoundedRectangle(cornerRadius: 8))
                                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(palette.border, lineWidth: 1))
                        } else {
                            TextField(l10n.mcpURLPlaceholder, text: $bindableStore.marketConfig.endpointURL)
                                .textFieldStyle(.plain)
                                .font(.system(size: 11.5))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(palette.inputBg, in: RoundedRectangle(cornerRadius: 8))
                                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(palette.border, lineWidth: 1))
                        }

                        HStack(spacing: 10) {
                            Button {
                                store.marketConfig.connectionMode = .custom
                                Task { await store.testMCPConnection() }
                            } label: {
                                HStack(spacing: 5) {
                                    if store.isTestingConnection {
                                        ProgressView().controlSize(.mini)
                                    } else {
                                        Image(systemName: "bolt.horizontal.circle")
                                            .font(.system(size: 12))
                                    }
                                    Text(store.isTestingConnection ? l10n.testingConnection : l10n.testConnection)
                                        .font(.system(size: 11, weight: .semibold))
                                }
                                .foregroundStyle(palette.text)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .hoverSurface(idle: palette.surface, hover: palette.surfaceHover, cornerRadius: 8)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8).strokeBorder(palette.border, lineWidth: 0.75))
                            }
                            .buttonStyle(SolidPressButtonStyle())
                            .disabled(store.isTestingConnection)

                            if let ms = store.connectionTestLatencyMs {
                                HStack(spacing: 4) {
                                    Circle().fill(palette.green).frame(width: 6, height: 6)
                                    Text(l10n.connectedLatency(ms))
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundStyle(palette.green)
                                        .monospacedDigit()
                                }
                            } else if let err = store.connectionTestError {
                                Text(err)
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(palette.red)
                                    .lineLimit(2)
                            }
                            Spacer()
                        }
                    }
                }
            }
        }
    }

    // MARK: - Footer (Fixed Geometry)

    private var footerBar: some View {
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
