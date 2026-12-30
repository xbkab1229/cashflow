import AppKit
import CashflowCore
import SwiftUI

extension PopoverContentView {
    // MARK: - Longbridge Holdings View (Real Stock Positions Only)

    var activeHoldingsCurrency: String? {
        if let selected = store.selectedHoldingsCurrency,
            store.holdingsSummaries.contains(where: { $0.currency == selected })
        {
            return selected
        }
        return store.holdingsSummaries.first?.currency
    }

    var activeSummary: CurrencyHoldingsSummary? {
        guard let cur = activeHoldingsCurrency else { return store.holdingsSummaries.first }
        return store.holdingsSummaries.first(where: { $0.currency == cur }) ?? store.holdingsSummaries.first
    }

    var displayedHoldings: [HoldingItem] {
        guard store.holdingsSummaries.count > 1, let cur = activeHoldingsCurrency else {
            return store.holdings
        }
        return store.holdings.filter { $0.currency == cur }
    }

    var primarySessionForHoldings: MarketSessionStatus? {
        let heldMarkets = Set(displayedHoldings.map(\.market))
        if let match = store.sessions.first(where: { heldMarkets.contains($0.market) && $0.isActiveSession }) {
            return match
        }
        if let match = store.sessions.first(where: { heldMarkets.contains($0.market) }) {
            return match
        }
        return store.sessions.first
    }

    var marketView: some View {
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

    func holdingsSummaryCard(_ summary: CurrencyHoldingsSummary) -> some View {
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

    func holdingRow(_ h: HoldingItem) -> some View {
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

    func holdingDetailSheet(holding h: HoldingItem) -> some View {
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

    func detailStatCell(title: String, value: String, valueColor: Color? = nil) -> some View {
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

    func splitMoneyWithCommas(_ value: Double, prefix: String) -> (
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

    func formatMoneyWithCommas(_ value: Double, prefix: String) -> String {
        let parts = splitMoneyWithCommas(value, prefix: prefix)
        return "\(parts.symbol)\(parts.integer)\(parts.fraction)"
    }

    func formatSignedMoney(_ value: Double, prefix: String) -> String {
        let sign = value >= 0 ? "+" : "-"
        let absFormatted = formatMoneyWithCommas(abs(value), prefix: prefix)
        return "\(sign)\(absFormatted)"
    }

    func localizeExtended(_ raw: String) -> String {
        switch raw {
        case "盘前": return l10n.extendedSessionLabel("pre_market")
        case "盘后": return l10n.extendedSessionLabel("post_market")
        case "夜盘": return l10n.extendedSessionLabel("overnight")
        default: return raw
        }
    }
}
