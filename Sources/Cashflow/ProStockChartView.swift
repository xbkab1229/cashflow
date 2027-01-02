import CashflowCore
import SwiftUI

struct ProStockChartView: View {
    let holding: HoldingItem
    let timeframe: ChartTimeframe
    let intradayPoints: [IntradayPoint]
    let candleBars: [CandleBar]
    let masked: Bool
    let palette: GooglePalette
    let l10n: L10n
    let isLoading: Bool
    var errorMessage: String? = nil
    var previewHoverIndex: Int? = nil
    let onSelectTimeframe: (ChartTimeframe) -> Void
    var onRetry: (() -> Void)? = nil

    @State private var hoverIndex: Int? = nil

    private var activeHoverIndex: Int? {
        hoverIndex ?? previewHoverIndex
    }

    private var accentColor: Color {
        holding.isTodayUp ? palette.green : palette.red
    }

    private var ma5Color: Color { Color(hex: "#1A73E8") }
    private var ma10Color: Color { Color(hex: "#E37400") }
    private var vwapColor: Color { Color(hex: "#E37400") }

    private var itemCount: Int {
        timeframe == .intraday ? intradayPoints.count : candleBars.count
    }

    private var hasEnoughData: Bool {
        itemCount >= 2
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Top bar: Timeframe switcher + Legend / Hover Scrub HUD (fixed height, zero jump)
            HStack(spacing: 4) {
                if let idx = activeHoverIndex, hasEnoughData {
                    scrubHUD(index: idx)
                } else {
                    timeframeBar
                    Spacer(minLength: 4)
                    chartLegend
                }
            }
            .frame(height: 20)

            // Main Chart Canvas (Price / Candlesticks + Cost Line + MA/VWAP + Volume Histogram)
            ZStack {
                if hasEnoughData {
                    GeometryReader { geo in
                        let plotW = max(1, geo.size.width - (masked ? 0 : 44))
                        chartCanvas(size: geo.size)
                            .onContinuousHover { phase in
                                switch phase {
                                case .active(let pt):
                                    guard plotW > 0, itemCount >= 2 else { return }
                                    let ratio = max(0, min(1, pt.x / plotW))
                                    let idx = Int((ratio * CGFloat(itemCount - 1)).rounded())
                                    if hoverIndex != idx {
                                        hoverIndex = max(0, min(itemCount - 1, idx))
                                    }
                                case .ended:
                                    hoverIndex = nil
                                }
                            }
                    }
                    .frame(height: 112)
                } else if isLoading {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(palette.background.opacity(0.6))
                        .frame(height: 112)
                        .overlay(ProgressView().controlSize(.small))
                } else {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(palette.background.opacity(0.6))
                        .frame(height: 112)
                        .overlay(
                            VStack(spacing: 6) {
                                Text(
                                    errorMessage
                                        ?? (timeframe == .intraday ? l10n.detailNoIntraday : l10n.detailNoChart)
                                )
                                .font(.system(size: 10.5))
                                .foregroundStyle(errorMessage != nil ? palette.red : palette.subtle)
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                                .padding(.horizontal, 12)
                                if let onRetry {
                                    Button {
                                        onRetry()
                                    } label: {
                                        Text(l10n.retryButton)
                                            .font(.system(size: 10.5, weight: .semibold))
                                            .foregroundStyle(palette.accentText)
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 3)
                                            .background(palette.accentBg, in: Capsule())
                                            .contentShape(Capsule())
                                    }
                                    .buttonStyle(SolidPressButtonStyle())
                                }
                            }
                        )
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .onChange(of: timeframe) { _, _ in
            hoverIndex = nil
        }
        .onChange(of: holding.symbol) { _, _ in
            hoverIndex = nil
        }
    }

    // MARK: - Top Controls & Scrub HUD

    private var timeframeBar: some View {
        HStack(spacing: 2) {
            ForEach(ChartTimeframe.allCases) { tf in
                let active = tf == timeframe
                Button {
                    guard tf != timeframe else { return }
                    withAnimation(CashflowMotion.micro) {
                        onSelectTimeframe(tf)
                    }
                } label: {
                    Text(l10n.chartTimeframeName(tf))
                        .font(.system(size: 10, weight: active ? .semibold : .medium))
                        .foregroundStyle(active ? palette.accentText : palette.muted)
                        .padding(.horizontal, 6.5)
                        .padding(.vertical, 2.5)
                        .background(active ? palette.accentBg : Color.clear, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(SolidPressButtonStyle())
            }
        }
    }

    private var chartLegend: some View {
        HStack(spacing: 6) {
            if isLoading {
                ProgressView().controlSize(.mini)
            } else if timeframe == .intraday {
                if intradayPoints.contains(where: { ($0.avgPrice ?? 0) > 0 }) {
                    legendDot(color: vwapColor, text: l10n.chartLegendAvg)
                }
            } else if timeframe.isCandlestick {
                legendDot(color: ma5Color, text: "MA5")
                legendDot(color: ma10Color, text: "MA10")
            } else if candleBars.count >= 5 {
                legendDot(color: ma5Color, text: "MA5")
            }
        }
    }

    private func legendDot(color: Color, text: String) -> some View {
        HStack(spacing: 3) {
            Circle().fill(color).frame(width: 5, height: 5)
            Text(text)
                .font(.system(size: 9.5, weight: .medium))
                .foregroundStyle(palette.subtle)
        }
    }

    @ViewBuilder
    private func scrubHUD(index: Int) -> some View {
        if timeframe == .intraday, index < intradayPoints.count {
            let pt = intradayPoints[index]
            let ts = shortTimestamp(pt.timestamp, includeDate: false)
            let costDelta = HoldingItem.formatCostDeltaPercent(price: pt.price, costPrice: holding.costPrice)
            let costDeltaColor = pt.price >= holding.costPrice ? palette.green : palette.red
            HStack(spacing: 6) {
                Text(ts)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(palette.muted)
                    .monospacedDigit()
                Text(masked ? "••••" : "\(holding.currencyPrefix)\(String(format: "%.2f", pt.price))")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(palette.text)
                    .monospacedDigit()
                if !masked, let costDelta {
                    Text(costDelta)
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(costDeltaColor)
                        .monospacedDigit()
                        .lineLimit(1)
                }
                if !masked, let avg = pt.avgPrice, avg > 0 {
                    Text("\(l10n.chartLegendAvg) \(String(format: "%.2f", avg))")
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundStyle(vwapColor)
                        .monospacedDigit()
                }
                Spacer(minLength: 2)
                if !masked, let vol = pt.volume, vol > 0 {
                    Text("\(l10n.chartVolShort) \(formatVolume(vol))")
                        .font(.system(size: 9.5))
                        .foregroundStyle(palette.subtle)
                        .monospacedDigit()
                        .lineLimit(1)
                }
            }
        } else if index < candleBars.count {
            let bar = candleBars[index]
            let ts = shortTimestamp(bar.timestamp, includeDate: true)
            let barColor = bar.isUp ? palette.green : palette.red
            let costDelta = HoldingItem.formatCostDeltaPercent(price: bar.close, costPrice: holding.costPrice)
            let costDeltaColor = bar.close >= holding.costPrice ? palette.green : palette.red
            HStack(spacing: 4) {
                Text(ts)
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(palette.muted)
                    .monospacedDigit()
                if !masked {
                    if timeframe.isCandlestick {
                        Text("\(l10n.chartOpenShort)\(String(format: "%.2f", bar.open))")
                            .font(.system(size: 9)).foregroundStyle(palette.muted).monospacedDigit()
                        Text("\(l10n.chartHighShort)\(String(format: "%.2f", bar.high))")
                            .font(.system(size: 9)).foregroundStyle(palette.muted).monospacedDigit()
                        Text("\(l10n.chartLowShort)\(String(format: "%.2f", bar.low))")
                            .font(.system(size: 9)).foregroundStyle(palette.muted).monospacedDigit()
                        Text("\(l10n.chartCloseShort)\(String(format: "%.2f", bar.close))")
                            .font(.system(size: 9, weight: .semibold)).foregroundStyle(barColor).monospacedDigit()
                        if let costDelta {
                            Text(costDelta)
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundStyle(costDeltaColor)
                                .monospacedDigit()
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                    } else {
                        Text("\(holding.currencyPrefix)\(String(format: "%.2f", bar.close))")
                            .font(.system(size: 10.5, weight: .semibold)).foregroundStyle(palette.text)
                            .monospacedDigit()
                        if let costDelta {
                            Text(costDelta)
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(costDeltaColor)
                                .monospacedDigit()
                                .lineLimit(1)
                        }
                    }
                } else {
                    Text("••••").font(.system(size: 10)).foregroundStyle(palette.muted)
                }
                Spacer(minLength: 2)
                if !masked && bar.volume > 0 {
                    Text("\(l10n.chartVolShort) \(formatVolume(bar.volume))")
                        .font(.system(size: 9))
                        .foregroundStyle(palette.subtle)
                        .monospacedDigit()
                        .lineLimit(1)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.78)
        }
    }

    // MARK: - Canvas Rendering

    private func chartCanvas(size: CGSize) -> some View {
        Canvas { ctx, sz in
            let plotW = max(1, sz.width - (masked ? 0 : 44))
            let priceH = sz.height * 0.75
            let volTop = sz.height * 0.80
            let volH = sz.height - volTop
            let padTop: CGFloat = 6
            let padBottom: CGFloat = 4
            let plotH = max(1, priceH - padTop - padBottom)

            if timeframe == .intraday {
                drawIntraday(
                    ctx: &ctx, fullW: sz.width, plotW: plotW, totalH: sz.height, padTop: padTop, plotH: plotH,
                    priceH: priceH, volTop: volTop, volH: volH)
            } else if timeframe.isCandlestick {
                drawCandlesticks(
                    ctx: &ctx, fullW: sz.width, plotW: plotW, totalH: sz.height, padTop: padTop, plotH: plotH,
                    priceH: priceH, volTop: volTop, volH: volH)
            } else {
                drawLineFromBars(
                    ctx: &ctx, fullW: sz.width, plotW: plotW, totalH: sz.height, padTop: padTop, plotH: plotH,
                    priceH: priceH, volTop: volTop, volH: volH)
            }
        }
    }

    private func drawGridAndAxis(
        ctx: inout GraphicsContext,
        fullW: CGFloat,
        plotW: CGFloat,
        padTop: CGFloat,
        plotH: CGFloat,
        priceH: CGFloat,
        minP: Double,
        maxP: Double
    ) {
        let gridColor = palette.border.opacity(0.45)
        var topLine = Path()
        topLine.move(to: CGPoint(x: 0, y: padTop))
        topLine.addLine(to: CGPoint(x: plotW, y: padTop))
        ctx.stroke(topLine, with: .color(gridColor), lineWidth: 0.5)

        var botLine = Path()
        botLine.move(to: CGPoint(x: 0, y: priceH))
        botLine.addLine(to: CGPoint(x: plotW, y: priceH))
        ctx.stroke(botLine, with: .color(gridColor), lineWidth: 0.5)

        guard !masked else { return }
        let labelFont = Font.system(size: 8.5, weight: .medium).monospacedDigit()
        let maxText = Text("\(holding.currencyPrefix)\(String(format: "%.2f", maxP))")
            .font(labelFont)
            .foregroundStyle(palette.subtle.opacity(0.95))
        let minText = Text("\(holding.currencyPrefix)\(String(format: "%.2f", minP))")
            .font(labelFont)
            .foregroundStyle(palette.subtle.opacity(0.95))
        ctx.draw(maxText, at: CGPoint(x: fullW, y: padTop + 1), anchor: .topTrailing)
        ctx.draw(minText, at: CGPoint(x: fullW, y: priceH - 1), anchor: .bottomTrailing)
    }

    private func drawCostLine(
        ctx: inout GraphicsContext,
        plotW: CGFloat,
        minP: Double,
        maxP: Double,
        yFor: (Double) -> CGFloat
    ) {
        guard !masked, holding.costPrice > 0, holding.costPrice >= minP, holding.costPrice <= maxP else { return }
        let y = yFor(holding.costPrice)
        var costPath = Path()
        costPath.move(to: CGPoint(x: 0, y: y))
        costPath.addLine(to: CGPoint(x: plotW, y: y))
        ctx.stroke(
            costPath,
            with: .color(palette.accent.opacity(0.70)),
            style: StrokeStyle(lineWidth: 1, dash: [3, 3])
        )
        let label = Text(l10n.chartLegendCost)
            .font(.system(size: 8, weight: .semibold))
            .foregroundStyle(palette.accent)
        let pillRect = CGRect(x: 2, y: max(0, y - 12), width: l10n.lang == .zhHans ? 22 : 24, height: 11)
        ctx.fill(Path(roundedRect: pillRect, cornerRadius: 3), with: .color(palette.accentBg.opacity(0.92)))
        ctx.draw(label, at: CGPoint(x: pillRect.midX, y: pillRect.midY), anchor: .center)
    }

    private func drawCrosshair(
        ctx: inout GraphicsContext,
        totalH: CGFloat,
        x: CGFloat,
        y: CGFloat,
        dotColor: Color
    ) {
        var vLine = Path()
        vLine.move(to: CGPoint(x: x, y: 0))
        vLine.addLine(to: CGPoint(x: x, y: totalH))
        ctx.stroke(
            vLine,
            with: .color(palette.muted.opacity(0.55)),
            style: StrokeStyle(lineWidth: 0.9, dash: [3, 2])
        )

        let dotRect = CGRect(x: x - 3.5, y: y - 3.5, width: 7, height: 7)
        ctx.fill(Path(ellipseIn: dotRect), with: .color(dotColor))
        ctx.stroke(Path(ellipseIn: dotRect), with: .color(.white), lineWidth: 1.5)
    }

    private func drawIntraday(
        ctx: inout GraphicsContext,
        fullW: CGFloat,
        plotW: CGFloat,
        totalH: CGFloat,
        padTop: CGFloat,
        plotH: CGFloat,
        priceH: CGFloat,
        volTop: CGFloat,
        volH: CGFloat
    ) {
        var values = intradayPoints.map(\.price) + [holding.prevClose]
        values.append(contentsOf: intradayPoints.compactMap { $0.avgPrice }.filter { $0 > 0 })
        guard let rawMin = values.min(), let rawMax = values.max() else { return }
        let pad = max(0.01, (rawMax - rawMin) * 0.08)
        let minP = rawMin - pad
        let maxP = rawMax + pad
        let span = max(0.01, maxP - minP)

        func yFor(_ price: Double) -> CGFloat {
            padTop + (1.0 - CGFloat((price - minP) / span)) * plotH
        }

        drawGridAndAxis(
            ctx: &ctx, fullW: fullW, plotW: plotW, padTop: padTop, plotH: plotH, priceH: priceH, minP: minP, maxP: maxP)

        // Prev close dashed baseline
        let prevY = yFor(holding.prevClose)
        var refLine = Path()
        refLine.move(to: CGPoint(x: 0, y: prevY))
        refLine.addLine(to: CGPoint(x: plotW, y: prevY))
        ctx.stroke(
            refLine, with: .color(palette.subtle.opacity(0.55)), style: StrokeStyle(lineWidth: 0.9, dash: [4, 3]))

        let stepX = plotW / CGFloat(max(1, intradayPoints.count - 1))

        // Main price line & gradient fill
        var line = Path()
        for (i, pt) in intradayPoints.enumerated() {
            let p = CGPoint(x: CGFloat(i) * stepX, y: yFor(pt.price))
            if i == 0 { line.move(to: p) } else { line.addLine(to: p) }
        }
        var fill = line
        fill.addLine(to: CGPoint(x: CGFloat(intradayPoints.count - 1) * stepX, y: priceH))
        fill.addLine(to: CGPoint(x: 0, y: priceH))
        fill.closeSubpath()
        ctx.fill(
            fill,
            with: .linearGradient(
                Gradient(colors: [accentColor.opacity(0.20), accentColor.opacity(0.0)]),
                startPoint: CGPoint(x: 0, y: padTop),
                endPoint: CGPoint(x: 0, y: priceH)
            )
        )
        ctx.stroke(
            line, with: .color(accentColor), style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))

        // VWAP avg price curve
        var avgPath = Path()
        var startedAvg = false
        for (i, pt) in intradayPoints.enumerated() {
            guard let avg = pt.avgPrice, avg > 0 else { continue }
            let p = CGPoint(x: CGFloat(i) * stepX, y: yFor(avg))
            if !startedAvg {
                avgPath.move(to: p)
                startedAvg = true
            } else {
                avgPath.addLine(to: p)
            }
        }
        if startedAvg {
            ctx.stroke(
                avgPath, with: .color(vwapColor.opacity(0.85)), style: StrokeStyle(lineWidth: 1.0, dash: [2.5, 2]))
        }

        drawCostLine(ctx: &ctx, plotW: plotW, minP: minP, maxP: maxP, yFor: yFor)

        // Volume histogram
        let maxVol = intradayPoints.compactMap(\.volume).max() ?? 0
        if maxVol > 0 {
            let barW = max(1.2, min(4.0, stepX * 0.72))
            for (i, pt) in intradayPoints.enumerated() {
                guard let v = pt.volume, v > 0 else { continue }
                let h = max(1.0, CGFloat(v / maxVol) * volH)
                let x = CGFloat(i) * stepX - barW / 2
                let prev = i > 0 ? intradayPoints[i - 1].price : holding.prevClose
                let c = (pt.price >= prev ? palette.green : palette.red)
                    .opacity(activeHoverIndex == i ? 0.85 : 0.34)
                ctx.fill(Path(CGRect(x: x, y: totalH - h, width: barW, height: h)), with: .color(c))
            }
        }

        if let hi = activeHoverIndex, hi < intradayPoints.count {
            let pt = intradayPoints[hi]
            drawCrosshair(ctx: &ctx, totalH: totalH, x: CGFloat(hi) * stepX, y: yFor(pt.price), dotColor: accentColor)
        }
    }

    private func drawLineFromBars(
        ctx: inout GraphicsContext,
        fullW: CGFloat,
        plotW: CGFloat,
        totalH: CGFloat,
        padTop: CGFloat,
        plotH: CGFloat,
        priceH: CGFloat,
        volTop: CGFloat,
        volH: CGFloat
    ) {
        let closes = candleBars.map(\.close)
        guard let rawMin = closes.min(), let rawMax = closes.max() else { return }
        let pad = max(0.01, (rawMax - rawMin) * 0.08)
        let minP = rawMin - pad
        let maxP = rawMax + pad
        let span = max(0.01, maxP - minP)

        func yFor(_ price: Double) -> CGFloat {
            padTop + (1.0 - CGFloat((price - minP) / span)) * plotH
        }

        drawGridAndAxis(
            ctx: &ctx, fullW: fullW, plotW: plotW, padTop: padTop, plotH: plotH, priceH: priceH, minP: minP, maxP: maxP)

        let stepX = plotW / CGFloat(max(1, candleBars.count - 1))
        let isUpRange = (candleBars.last?.close ?? 0) >= (candleBars.first?.open ?? 0)
        let lineColor = isUpRange ? palette.green : palette.red

        var line = Path()
        for (i, bar) in candleBars.enumerated() {
            let p = CGPoint(x: CGFloat(i) * stepX, y: yFor(bar.close))
            if i == 0 { line.move(to: p) } else { line.addLine(to: p) }
        }
        var fill = line
        fill.addLine(to: CGPoint(x: CGFloat(candleBars.count - 1) * stepX, y: priceH))
        fill.addLine(to: CGPoint(x: 0, y: priceH))
        fill.closeSubpath()
        ctx.fill(
            fill,
            with: .linearGradient(
                Gradient(colors: [lineColor.opacity(0.20), lineColor.opacity(0.0)]),
                startPoint: CGPoint(x: 0, y: padTop),
                endPoint: CGPoint(x: 0, y: priceH)
            )
        )
        ctx.stroke(line, with: .color(lineColor), style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))

        drawMovingAverage(ctx: &ctx, bars: candleBars, period: 5, color: ma5Color, stepX: stepX, xOffset: 0, yFor: yFor)
        drawCostLine(ctx: &ctx, plotW: plotW, minP: minP, maxP: maxP, yFor: yFor)
        drawVolumeBars(ctx: &ctx, totalH: totalH, bars: candleBars, volH: volH, stepX: stepX, xOffset: 0)

        if let hi = activeHoverIndex, hi < candleBars.count {
            let bar = candleBars[hi]
            drawCrosshair(ctx: &ctx, totalH: totalH, x: CGFloat(hi) * stepX, y: yFor(bar.close), dotColor: lineColor)
        }
    }

    private func drawCandlesticks(
        ctx: inout GraphicsContext,
        fullW: CGFloat,
        plotW: CGFloat,
        totalH: CGFloat,
        padTop: CGFloat,
        plotH: CGFloat,
        priceH: CGFloat,
        volTop: CGFloat,
        volH: CGFloat
    ) {
        let lows = candleBars.map(\.low)
        let highs = candleBars.map(\.high)
        guard let rawMin = lows.min(), let rawMax = highs.max() else { return }
        let pad = max(0.01, (rawMax - rawMin) * 0.08)
        let minP = rawMin - pad
        let maxP = rawMax + pad
        let span = max(0.01, maxP - minP)

        func yFor(_ price: Double) -> CGFloat {
            padTop + (1.0 - CGFloat((price - minP) / span)) * plotH
        }

        drawGridAndAxis(
            ctx: &ctx, fullW: fullW, plotW: plotW, padTop: padTop, plotH: plotH, priceH: priceH, minP: minP, maxP: maxP)

        let count = candleBars.count
        let slotW = plotW / CGFloat(max(1, count))
        let bodyW = max(2.2, min(8.5, slotW * 0.62))

        for (i, bar) in candleBars.enumerated() {
            let cx = slotW * (CGFloat(i) + 0.5)
            let color = (bar.isUp ? palette.green : palette.red)
                .opacity(activeHoverIndex == nil || activeHoverIndex == i ? 1.0 : 0.62)

            // High-Low Wick
            var wick = Path()
            wick.move(to: CGPoint(x: cx, y: yFor(bar.high)))
            wick.addLine(to: CGPoint(x: cx, y: yFor(bar.low)))
            ctx.stroke(wick, with: .color(color), lineWidth: 1.0)

            // Open-Close Body
            let yOpen = yFor(bar.open)
            let yClose = yFor(bar.close)
            let top = min(yOpen, yClose)
            let height = max(1.5, abs(yClose - yOpen))
            let rect = CGRect(x: cx - bodyW / 2, y: top, width: bodyW, height: height)
            ctx.fill(Path(roundedRect: rect, cornerRadius: 0.75), with: .color(color))
        }

        drawMovingAverage(
            ctx: &ctx, bars: candleBars, period: 5, color: ma5Color, stepX: slotW, xOffset: slotW * 0.5, yFor: yFor)
        drawMovingAverage(
            ctx: &ctx, bars: candleBars, period: 10, color: ma10Color, stepX: slotW, xOffset: slotW * 0.5, yFor: yFor)
        drawCostLine(ctx: &ctx, plotW: plotW, minP: minP, maxP: maxP, yFor: yFor)
        drawVolumeBars(ctx: &ctx, totalH: totalH, bars: candleBars, volH: volH, stepX: slotW, xOffset: slotW * 0.5)

        if let hi = activeHoverIndex, hi < candleBars.count {
            let bar = candleBars[hi]
            let cx = slotW * (CGFloat(hi) + 0.5)
            drawCrosshair(
                ctx: &ctx, totalH: totalH, x: cx, y: yFor(bar.close), dotColor: bar.isUp ? palette.green : palette.red)
        }
    }

    private func drawMovingAverage(
        ctx: inout GraphicsContext,
        bars: [CandleBar],
        period: Int,
        color: Color,
        stepX: CGFloat,
        xOffset: CGFloat,
        yFor: (Double) -> CGFloat
    ) {
        guard bars.count >= period else { return }
        var path = Path()
        var started = false
        for i in (period - 1)..<bars.count {
            let slice = bars[(i - period + 1)...i]
            let avg = slice.reduce(0.0) { $0 + $1.close } / Double(period)
            let p = CGPoint(x: xOffset + CGFloat(i) * stepX, y: yFor(avg))
            if !started {
                path.move(to: p)
                started = true
            } else {
                path.addLine(to: p)
            }
        }
        ctx.stroke(
            path, with: .color(color.opacity(0.9)),
            style: StrokeStyle(lineWidth: 1.15, lineCap: .round, lineJoin: .round))
    }

    private func drawVolumeBars(
        ctx: inout GraphicsContext,
        totalH: CGFloat,
        bars: [CandleBar],
        volH: CGFloat,
        stepX: CGFloat,
        xOffset: CGFloat
    ) {
        let maxVol = bars.map(\.volume).max() ?? 0
        guard maxVol > 0 else { return }
        let barW = max(1.5, min(7.0, stepX * 0.58))
        for (i, bar) in bars.enumerated() where bar.volume > 0 {
            let h = max(1.0, CGFloat(bar.volume / maxVol) * volH)
            let cx = xOffset + CGFloat(i) * stepX
            let color = (bar.isUp ? palette.green : palette.red)
                .opacity(activeHoverIndex == i ? 0.85 : 0.34)
            ctx.fill(Path(CGRect(x: cx - barW / 2, y: totalH - h, width: barW, height: h)), with: .color(color))
        }
    }

    // MARK: - Formatting Helpers

    private func shortTimestamp(_ raw: String?, includeDate: Bool) -> String {
        guard let raw, !raw.isEmpty else { return "" }
        // Expected ISO8601 e.g. "2026-12-30T09:35:00-05:00"
        let parts = raw.split(separator: "T")
        if includeDate {
            if let datePart = parts.first {
                let d = datePart.split(separator: "-")
                if d.count == 3 {
                    let md = "\(d[1])/\(d[2])"
                    if timeframe == .fiveDay, parts.count > 1 {
                        return "\(md) \(parts[1].prefix(5))"
                    }
                    return md
                }
            }
        } else if parts.count > 1 {
            return String(parts[1].prefix(5))
        }
        return String(raw.prefix(10))
    }

    private func formatVolume(_ vol: Double) -> String {
        if vol >= 1_000_000_000 { return String(format: "%.1fB", vol / 1_000_000_000) }
        if vol >= 1_000_000 { return String(format: "%.1fM", vol / 1_000_000) }
        if vol >= 1_000 { return String(format: "%.1fK", vol / 1_000) }
        return "\(Int(vol))"
    }
}
