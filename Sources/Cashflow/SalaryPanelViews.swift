import AppKit
import CashflowCore
import SwiftUI

extension PopoverContentView {
    // MARK: - Cold-Start Onboarding View

    var onboardingView: some View {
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

    var salaryView: some View {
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
            let hasExtras =
                store.paydayCountdownDays(at: context.date) != nil
                || store.combinedDayChange(at: context.date) != nil
                || !store.salaryConfig.goals.isEmpty

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: hasExtras ? 7 : 11) {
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
                    if !hasExtras {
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
                    }

                    // Compact 4-Column Velocity Strip (Hourly | Daily | Monthly Avg | Annual)
                    HStack(spacing: 0) {
                        velocityCell(
                            title: l10n.metricHour, value: masked ? "••" : compactMoney(snap.perHour, currency: c))
                        Rectangle().fill(palette.divider).frame(width: 1, height: 24)
                        velocityCell(
                            title: l10n.metricDay, value: masked ? "••" : compactMoney(snap.perDay, currency: c))
                        Rectangle().fill(palette.divider).frame(width: 1, height: 24)
                        velocityCell(
                            title: l10n.metricMonthAvg,
                            value: masked ? "••" : compactMoney(snap.perMonthAverage, currency: c))
                        Rectangle().fill(palette.divider).frame(width: 1, height: 24)
                        velocityCell(
                            title: l10n.metricAnnual(config.formattedMonths),
                            value: masked ? "••" : compactMoney(snap.annualTotal, currency: c))
                    }
                    .padding(.vertical, hasExtras ? 4 : 9)
                    .background(palette.surface, in: RoundedRectangle(cornerRadius: 11, style: .continuous))

                    salaryExtras(snap: snap, now: context.date, masked: masked, currency: c)
                        .padding(.bottom, hasExtras ? 4 : 0)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, hasExtras ? 6 : 12)
                .frame(maxWidth: .infinity, alignment: .top)
            }
        }
    }

    @ViewBuilder
    func salaryExtras(snap: EarningsSnapshot, now: Date, masked: Bool, currency: CurrencyOption) -> some View {
        let paydayDays = store.paydayCountdownDays(at: now)
        let combined = store.combinedDayChange(at: now)
        let goals = Array(store.salaryConfig.goals.prefix(2))
        if paydayDays != nil || combined != nil || !goals.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                if let paydayDays {
                    Text(l10n.paydayCountdown(days: paydayDays))
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(paydayDays == 0 ? palette.green : palette.muted)
                        .lineLimit(1)
                }

                if let combined {
                    combinedDayChangeLines(combined, masked: masked)
                }

                ForEach(goals) { goal in
                    goalProgressRow(goal, snap: snap, masked: masked, currency: currency)
                }
            }
        }
    }

    @ViewBuilder
    func combinedDayChangeLines(_ combined: CombinedDayChange, masked: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            if combined.mode == .combined, let total = combined.combinedTotal, let pnl = combined.matchedTodayPnL {
                Text(combinedTotalLine(salary: combined.salaryToday, pnl: pnl, total: total, masked: masked))
                    .font(.system(size: 10.5))
                    .foregroundStyle(palette.muted)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                if let days = combined.salaryDaysEquivalent {
                    Text(l10n.todayPnLDaysOfPay(formatDays(days), loss: days < 0))
                        .font(.system(size: 10.5))
                        .foregroundStyle(palette.subtle)
                        .lineLimit(1)
                } else {
                    Text(l10n.todayPnLDaysUnavailable)
                        .font(.system(size: 10.5))
                        .foregroundStyle(palette.subtle)
                        .lineLimit(1)
                }
            } else {
                Text(separateSalaryLine(combined, masked: masked))
                    .font(.system(size: 10.5))
                    .foregroundStyle(palette.muted)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            if combined.mode == .combined {
                ForEach(combined.unmatchedHoldings, id: \.currency) { part in
                    Text(separatePnLLine(part, masked: masked))
                        .font(.system(size: 10.5))
                        .foregroundStyle(palette.subtle)
                        .monospacedDigit()
                        .lineLimit(1)
                }
            } else {
                ForEach(combined.unmatchedHoldings, id: \.currency) { part in
                    Text(separatePnLLine(part, masked: masked))
                        .font(.system(size: 10.5))
                        .foregroundStyle(palette.subtle)
                        .monospacedDigit()
                        .lineLimit(1)
                }
            }
        }
    }

    func combinedTotalLine(salary: Double, pnl: Double, total: Double, masked: Bool) -> String {
        let c = store.salaryConfig.currency
        if masked {
            return
                "\(l10n.combinedTodaySalary) \(c.masked(dots: "••")) + \(l10n.combinedTodayPnL) \(c.masked(dots: "••")) = \(l10n.combinedTodayTotal) \(c.masked(dots: "••"))"
        }
        return
            "\(l10n.combinedTodaySalary) \(c.format(salary)) + \(l10n.combinedTodayPnL) \(signedMoney(pnl, currency: c)) = \(l10n.combinedTodayTotal) \(c.format(total))"
    }

    func separateSalaryLine(_ combined: CombinedDayChange, masked: Bool) -> String {
        let c = combined.salaryCurrency
        let amount = masked ? c.masked(dots: "••") : c.format(combined.salaryToday)
        return "\(l10n.combinedTodaySalary) \(amount)"
    }

    func separatePnLLine(_ part: HoldingsDayPnLPart, masked: Bool) -> String {
        if masked {
            return "\(l10n.combinedTodayPnL) \(part.prefix) ••"
        }
        let sign = part.todayPnL > 0 ? "+" : ""
        return "\(l10n.combinedTodayPnL) \(sign)\(part.prefix)\(formatBare(part.todayPnL))"
    }

    func goalProgressRow(
        _ goal: EarningsGoal, snap: EarningsSnapshot, masked: Bool, currency: CurrencyOption
    ) -> some View {
        let earned = GoalProgress.earned(for: goal, snapshot: snap)
        let reached = GoalProgress.isReached(goal, snapshot: snap)
        let fraction = GoalProgress.fraction(for: goal, snapshot: snap)
        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Text(goal.trimmedName)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(palette.text)
                    .lineLimit(1)
                if reached {
                    Text(l10n.goalReachedMark)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(palette.green)
                }
                Spacer(minLength: 4)
                Text(goalAmountText(earned: earned, target: goal.amount, masked: masked, currency: currency))
                    .font(.system(size: 10.5))
                    .foregroundStyle(palette.muted)
                    .monospacedDigit()
                    .lineLimit(1)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(palette.progressTrack)
                    Capsule()
                        .fill(reached ? palette.green : palette.accent)
                        .frame(width: max(3, geo.size.width * fraction))
                }
            }
            .frame(height: 2.5)
        }
    }

    func goalAmountText(earned: Double, target: Double, masked: Bool, currency: CurrencyOption) -> String {
        if masked {
            return "\(currency.masked(dots: "••")) / \(currency.masked(dots: "••"))"
        }
        return "\(currency.format(earned)) / \(currency.format(target))"
    }

    func signedMoney(_ value: Double, currency: CurrencyOption, forceSign: Bool = true) -> String {
        if forceSign {
            let sign = value > 0 ? "+" : ""
            return "\(sign)\(currency.format(value))"
        }
        return currency.format(value)
    }

    func formatDays(_ days: Double) -> String {
        let value = abs(days)
        if value < 0.1 {
            return l10n.todayPnLDaysUnderTenth
        }
        return String(format: "%.1f", value)
    }

    func formatBare(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: "en_US")
        formatter.usesGroupingSeparator = true
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        return formatter.string(from: NSNumber(value: value.isFinite ? value : 0)) ?? "0.00"
    }

    func horizonCard(period: EarningsPeriod, value: String, active: Bool) -> some View {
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

    func velocityCell(title: String, value: String) -> some View {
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

    func compactMoney(_ value: Double, currency: CurrencyOption) -> String {
        let absVal = abs(value)
        if absVal >= 1_000_000 {
            return String(format: "%@%.2fM", currency.symbol, value / 1_000_000)
        }
        if absVal >= 100_000 {
            return currency.format(value, overrideFractionDigits: 0)
        }
        return currency.format(value)
    }
}
