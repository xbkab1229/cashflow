import AppKit
import CashflowCore
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var store: CashflowStore?
    private var statusBarController: StatusBarController?
    private let openPanelOnLaunch: Bool

    init(openPanelOnLaunch: Bool = false) {
        self.openPanelOnLaunch = openPanelOnLaunch
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        let store = CashflowStore()
        self.store = store
        let controller = StatusBarController(store: store)
        self.statusBarController = controller
        if openPanelOnLaunch {
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(350))
                controller.showPanel()
            }
        }
    }
}

@main
enum CashflowEntry {
    @MainActor
    static func main() {
        let args = CommandLine.arguments
        if let idx = args.firstIndex(of: "--render-previews"), idx + 1 < args.count {
            let outputDir = args[idx + 1]
            renderPreviews(to: outputDir)
            exit(0)
        }

        if args.contains("--ui-smoke") {
            exit(UISmokeRunner.run())
        }

        let shouldOpenPanel = args.contains("--open-panel")
        let app = NSApplication.shared
        let delegate = AppDelegate(openPanelOnLaunch: shouldOpenPanel)
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }

    @MainActor
    private static func renderPreviews(to outputDir: String) {
        // ImageRenderer substitutes a yellow placeholder for AppKit-backed
        // controls such as TextField. Host the same SwiftUI tree in a window
        // so preview PNGs match the live panel.
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)

        let outURL = URL(fileURLWithPath: outputDir, isDirectory: true)
        try? FileManager.default.createDirectory(at: outURL, withIntermediateDirectories: true)

        func snapshot<V: View>(_ view: V, name: String) {
            let wrapped =
                view
                .padding(18)
                .background(Color.clear)

            guard let png = hostingPreviewPNG(wrapped, scale: 2.0) else { return }
            let target = outURL.appendingPathComponent(name)
            try? png.write(to: target)
            if let rep = NSBitmapImageRep(data: png) {
                print("Rendered \(target.path) (\(rep.pixelsWide)x\(rep.pixelsHigh))")
            } else {
                print("Rendered \(target.path)")
            }
        }

        // 1. Salary YTD (今年) ZH Light
        let sYear = CashflowStore(enablePersistenceAndTicker: false)
        sYear.salaryConfig = SalaryConfig(
            companyName: "字节跳动",
            monthlySalary: 32000,
            salaryMonths: 15,
            initialAmount: 0,
            currency: .cny,
            startMode: .year,
            selectedHeroPeriod: .year,
            appearance: .light,
            language: .zhHans
        )
        sYear.syncInputTextsFromConfig()
        snapshot(PopoverContentView(nav: PopoverNavigationState()).environment(sYear), name: "salary-year-zh-light.png")

        // 2. Salary Total (一共) ZH Light with initial savings
        let sTotal = CashflowStore(enablePersistenceAndTicker: false)
        sTotal.salaryConfig = SalaryConfig(
            companyName: "字节跳动",
            monthlySalary: 32000,
            salaryMonths: 15,
            initialAmount: 500000,
            currency: .cny,
            startMode: .year,
            selectedHeroPeriod: .total,
            appearance: .light,
            language: .zhHans
        )
        sTotal.syncInputTextsFromConfig()
        snapshot(
            PopoverContentView(nav: PopoverNavigationState()).environment(sTotal), name: "salary-total-zh-light.png")

        // 3. Salary EN Dark (Google 12mo USD, YTD)
        let sEN = CashflowStore(enablePersistenceAndTicker: false)
        sEN.salaryConfig = SalaryConfig(
            companyName: "Google",
            monthlySalary: 14000,
            salaryMonths: 12,
            initialAmount: 25000,
            currency: .usd,
            startMode: .year,
            selectedHeroPeriod: .year,
            appearance: .dark,
            language: .en
        )
        sEN.syncInputTextsFromConfig()
        snapshot(PopoverContentView(nav: PopoverNavigationState()).environment(sEN), name: "salary-en-dark.png")

        // 3b. Salary extras: payday, goals, combined day change. Demo data only.
        let sExtras = CashflowStore(enablePersistenceAndTicker: false)
        sExtras.salaryConfig = SalaryConfig(
            companyName: "字节跳动",
            monthlySalary: 32000,
            salaryMonths: 15,
            initialAmount: 0,
            currency: .usd,
            startMode: .year,
            selectedHeroPeriod: .today,
            appearance: .light,
            language: .zhHans,
            paydayDay: 5,
            goals: [
                EarningsGoal(name: "一杯咖啡", amount: 1200, horizon: .today),
                EarningsGoal(name: "房租", amount: 50_000, horizon: .month),
            ]
        )
        sExtras.syncInputTextsFromConfig()
        let extrasSnap = sExtras.snapshot()
        sExtras.holdingsSummaries = [
            CurrencyHoldingsSummary(
                currency: "USD",
                currencyPrefix: "$",
                totalMarketValue: 12_400,
                totalCostBasis: 11_200,
                totalUnrealizedPnL: 1_200,
                totalUnrealizedPnLRate: 10.7,
                totalTodayPnL: extrasSnap.perDay * 2.3,
                count: 3
            )
        ]
        sExtras.marketUpdatedAt = Date()
        snapshot(
            PopoverContentView(nav: PopoverNavigationState()).environment(sExtras), name: "salary-extras-zh-light.png")

        let nSalarySettings = PopoverNavigationState()
        nSalarySettings.showingSettings = true
        nSalarySettings.settingsTab = .salary
        snapshot(
            PopoverContentView(nav: nSalarySettings).environment(sExtras), name: "settings-salary-zh.png")

        // 4. Holdings Tab Connect ZH Light
        let nConnect = PopoverNavigationState()
        nConnect.activeTab = .market
        snapshot(PopoverContentView(nav: nConnect).environment(sYear), name: "holdings-connect-zh.png")

        // 5. Holdings Tab Real-Schema Synthetic Demo Data ZH Light
        let sHoldings = CashflowStore(enablePersistenceAndTicker: false)
        sHoldings.salaryConfig = sYear.salaryConfig
        sHoldings.marketConfig = MarketConfig(
            enabled: true, connectionMode: .custom, transport: .stdio, command: "mock")
        sHoldings.sessions = [
            MarketSessionStatus(market: "US", tradeStatus: "Pre-Market"),
            MarketSessionStatus(market: "HK", tradeStatus: "Closed"),
        ]
        let demoPositions = [
            StockPosition(
                symbol: "AAPL.US", symbolName: "Apple", quantity: 10, costPrice: 195.0, currency: "USD", market: "US"),
            StockPosition(
                symbol: "MSFT.US", symbolName: "Microsoft", quantity: 5, costPrice: 380.0, currency: "USD", market: "US"
            ),
            StockPosition(
                symbol: "NVDA.US", symbolName: "NVIDIA", quantity: 12, costPrice: 118.5, currency: "USD", market: "US"),
        ]
        let demoQuotes = [
            MarketQuote(
                symbol: "AAPL.US", lastDone: 228.40, prevClose: 225.10, changeValue: 3.30, changeRate: 1.47,
                ytdChangeRate: 18.5, extendedSessionLabel: "盘前", extendedPrice: 229.10),
            MarketQuote(
                symbol: "MSFT.US", lastDone: 422.80, prevClose: 425.60, changeValue: -2.80, changeRate: -0.66,
                ytdChangeRate: 12.2),
            MarketQuote(
                symbol: "NVDA.US", lastDone: 141.25, prevClose: 137.90, changeValue: 3.35, changeRate: 2.43,
                ytdChangeRate: 36.4, extendedSessionLabel: "盘前", extendedPrice: 142.00),
        ]
        let demoStatic: [String: StockStaticInfo] = [
            "AAPL.US": StockStaticInfo(
                symbol: "AAPL.US", nameCN: "苹果", nameEN: "Apple", exchange: "NASD", currency: "USD"),
            "MSFT.US": StockStaticInfo(
                symbol: "MSFT.US", nameCN: "微软", nameEN: "Microsoft", exchange: "NASD", currency: "USD"),
            "NVDA.US": StockStaticInfo(
                symbol: "NVDA.US", nameCN: "英伟达", nameEN: "NVIDIA", exchange: "NASD", currency: "USD"),
        ]
        let built = LongbridgeResponseParser.buildHoldings(
            positions: demoPositions, quotes: demoQuotes, staticInfos: demoStatic)
        sHoldings.holdings = built.holdings
        sHoldings.holdingsSummaries = built.summaries
        sHoldings.selectedHoldingsCurrency = "USD"
        sHoldings.isLivePolling = true
        sHoldings.intradayPoints["AAPL.US"] = [
            (225.10, 225.10, 12000.0, "2026-12-30T09:30:00-05:00"),
            (225.80, 225.45, 18500.0, "2026-12-30T09:35:00-05:00"),
            (226.40, 225.82, 24000.0, "2026-12-30T09:40:00-05:00"),
            (227.10, 226.15, 31000.0, "2026-12-30T09:45:00-05:00"),
            (226.60, 226.25, 16000.0, "2026-12-30T09:50:00-05:00"),
            (226.90, 226.38, 19500.0, "2026-12-30T09:55:00-05:00"),
            (227.50, 226.62, 28000.0, "2026-12-30T10:00:00-05:00"),
            (227.20, 226.74, 15000.0, "2026-12-30T10:05:00-05:00"),
            (227.95, 226.96, 26000.0, "2026-12-30T10:10:00-05:00"),
            (228.15, 227.15, 22000.0, "2026-12-30T10:15:00-05:00"),
            (227.80, 227.24, 14500.0, "2026-12-30T10:20:00-05:00"),
            (228.40, 227.42, 33000.0, "2026-12-30T10:25:00-05:00"),
        ].map { IntradayPoint(price: $0.0, timestamp: $0.3, avgPrice: $0.1, volume: $0.2) }
        sHoldings.candleBars[sHoldings.chartCacheKey(symbol: "AAPL.US", timeframe: .day)] = [
            (204.2, 206.5, 202.8, 205.6, 18.2e6, "2026-11-25"),
            (205.8, 208.1, 205.1, 207.4, 20.1e6, "2026-11-26"),
            (207.2, 209.0, 204.9, 205.5, 22.4e6, "2026-11-27"),
            (205.6, 207.8, 204.5, 207.1, 16.9e6, "2026-11-30"),
            (207.4, 210.2, 206.9, 209.6, 24.0e6, "2026-12-01"),
            (209.5, 212.0, 208.8, 211.2, 21.5e6, "2026-12-02"),
            (211.0, 211.9, 207.6, 208.4, 25.3e6, "2026-12-03"),
            (208.6, 210.5, 207.2, 209.8, 17.8e6, "2026-12-04"),
            (210.1, 213.4, 209.6, 212.9, 26.2e6, "2026-12-07"),
            (212.8, 215.2, 211.9, 214.5, 23.1e6, "2026-12-08"),
            (214.2, 216.0, 212.3, 212.8, 19.8e6, "2026-12-09"),
            (213.0, 216.8, 212.6, 216.2, 24.6e6, "2026-12-10"),
            (216.4, 218.5, 214.9, 217.8, 22.9e6, "2026-12-11"),
            (217.5, 219.2, 215.4, 216.0, 20.5e6, "2026-12-14"),
            (216.2, 219.8, 215.8, 219.4, 23.8e6, "2026-12-15"),
            (219.5, 221.4, 218.0, 220.6, 21.2e6, "2026-12-16"),
            (220.2, 222.8, 219.1, 222.1, 24.9e6, "2026-12-17"),
            (221.8, 223.2, 218.6, 219.5, 27.4e6, "2026-12-18"),
            (219.8, 222.5, 219.2, 221.9, 18.6e6, "2026-12-21"),
            (222.1, 224.8, 221.4, 224.2, 20.9e6, "2026-12-22"),
            (224.0, 226.1, 223.2, 225.4, 19.3e6, "2026-12-23"),
            (225.2, 226.8, 223.9, 224.6, 17.5e6, "2026-12-24"),
            (224.8, 226.9, 224.1, 225.1, 21.7e6, "2026-12-29"),
            (225.4, 229.1, 225.0, 228.4, 28.5e6, "2026-12-30"),
        ].map { CandleBar(timestamp: $0.5, open: $0.0, high: $0.1, low: $0.2, close: $0.3, volume: $0.4) }
        sHoldings.marketUpdatedAt = Date()
        let nHoldings = PopoverNavigationState()
        nHoldings.activeTab = .market
        snapshot(PopoverContentView(nav: nHoldings).environment(sHoldings), name: "holdings-zh-light.png")

        // 5b. Holding Detail Sheet ZH Light (Intraday VWAP + Cost Line + Volume)
        let nDetail = PopoverNavigationState()
        nDetail.activeTab = .market
        nDetail.selectedHoldingSymbol = "AAPL.US"
        sHoldings.selectedChartTimeframe = .intraday
        snapshot(PopoverContentView(nav: nDetail).environment(sHoldings), name: "holding-detail-zh.png")

        // 5c. Holding Detail Sheet ZH Light (Daily Candlesticks + MA5/MA10 + Cost Line + Volume)
        sHoldings.selectedChartTimeframe = .day
        snapshot(PopoverContentView(nav: nDetail).environment(sHoldings), name: "holding-kline-zh.png")

        // 5d. Holding Chart Error + Retry States (ZH & EN)
        let savedIntraday = sHoldings.intradayPoints["AAPL.US"]
        let savedMarketConfig = sHoldings.marketConfig
        sHoldings.marketConfig.enabled = false
        sHoldings.marketConfig.command = ""
        sHoldings.intradayPoints["AAPL.US"] = []
        sHoldings.selectedChartTimeframe = .intraday
        sHoldings.isLoadingIntraday = false
        sHoldings.chartError = "行情连接超时，请稍后重试"
        sHoldings.salaryConfig.language = .zhHans
        snapshot(PopoverContentView(nav: nDetail).environment(sHoldings), name: "holding-chart-error-zh.png")

        sHoldings.chartError = "Market data timed out. Please retry."
        sHoldings.salaryConfig.language = .en
        snapshot(PopoverContentView(nav: nDetail).environment(sHoldings), name: "holding-chart-error-en.png")

        sHoldings.marketConfig = savedMarketConfig
        sHoldings.chartError = nil
        sHoldings.intradayPoints["AAPL.US"] = savedIntraday
        sHoldings.salaryConfig.language = .zhHans

        // 6. Settings In-Card Logo Picker Sheet ZH Light
        let nLogo = PopoverNavigationState()
        nLogo.showingSettings = true
        nLogo.settingsTab = .salary
        nLogo.showingLogoSheet = true
        snapshot(PopoverContentView(nav: nLogo).environment(sYear), name: "settings-logo-sheet-zh.png")
    }

    @MainActor
    private static func hostingPreviewPNG<V: View>(_ view: V, scale: CGFloat) -> Data? {
        let hosting = NSHostingView(rootView: view)
        let fitting = hosting.fittingSize
        let size = NSSize(width: max(ceil(fitting.width), 1), height: max(ceil(fitting.height), 1))
        hosting.frame = NSRect(origin: .zero, size: size)

        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.backgroundColor = .clear
        window.isOpaque = false
        window.hasShadow = false
        window.contentView = hosting
        window.setFrameOrigin(NSPoint(x: -10_000, y: -10_000))
        window.orderFrontRegardless()
        hosting.layoutSubtreeIfNeeded()
        window.displayIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.05))

        let pixelsWide = Int(size.width * scale)
        let pixelsHigh = Int(size.height * scale)
        guard
            let rep = NSBitmapImageRep(
                bitmapDataPlanes: nil,
                pixelsWide: pixelsWide,
                pixelsHigh: pixelsHigh,
                bitsPerSample: 8,
                samplesPerPixel: 4,
                hasAlpha: true,
                isPlanar: false,
                colorSpaceName: .deviceRGB,
                bytesPerRow: 0,
                bitsPerPixel: 0
            )
        else {
            window.close()
            return nil
        }
        rep.size = size
        hosting.cacheDisplay(in: hosting.bounds, to: rep)
        window.close()
        return rep.representation(using: .png, properties: [:])
    }
}
