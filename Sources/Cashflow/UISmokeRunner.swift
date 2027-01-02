import AppKit
import CashflowCore
import Foundation

@MainActor
enum UISmokeRunner {
    static func run() -> Int32 {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)

        let suiteName = "dev.cashflow.ui-smoke.\(UUID().uuidString)"
        guard let ephemeralDefaults = UserDefaults(suiteName: suiteName) else {
            fputs("  FAIL: Unable to create ephemeral UserDefaults suite\n", stderr)
            return 1
        }
        defer { UserDefaults.standard.removePersistentDomain(forName: suiteName) }

        let store = CashflowStore(
            defaults: ephemeralDefaults,
            enablePersistence: false,
            enableTicker: false,
            accessesSystemServices: false
        )
        seedSyntheticData(into: store)

        let controller = StatusBarController(store: store)
        controller.presentOffscreenForTesting = true
        defer { NSStatusBar.system.removeStatusItem(controller.statusItem) }

        var failed = 0
        func check(_ name: String, _ condition: Bool, _ detail: String = "") {
            if condition {
                print("  OK: \(name)")
            } else {
                let suffix = detail.isEmpty ? "" : " (\(detail))"
                fputs("  FAIL: \(name)\(suffix)\n", stderr)
                failed += 1
            }
        }

        // 1. Open panel & verify fixed geometry + status bar text
        controller.showPanel()
        let opened = waitUntil { controller.panel.isVisible && controller.panel.alphaValue > 0.9 }
        let titleText = controller.statusItem.button?.attributedTitle.string ?? ""
        check(
            "open panel and geometry",
            opened
                && abs(controller.panel.frame.width - PanelMetrics.width) < 1
                && abs(controller.panel.frame.height - PanelMetrics.mainHeight) < 1
                && titleText.contains("¥"),
            "visible=\(controller.panel.isVisible) alpha=\(controller.panel.alphaValue) frame=\(controller.panel.frame) title='\(titleText)'"
        )

        // 2. Horizon switching across Today / Month / Year / Total
        var allHorizonsOK = true
        var horizonDetail = ""
        for period in [EarningsPeriod.today, .month, .year, .total] {
            store.selectHeroPeriod(period)
            pumpRunLoop(seconds: 0.04)
            let t = controller.statusItem.button?.attributedTitle.string.trimmingCharacters(in: .whitespaces) ?? ""
            if store.salaryConfig.selectedHeroPeriod != period || t.isEmpty {
                allHorizonsOK = false
                horizonDetail = "period=\(period.rawValue) title='\(t)'"
                break
            }
        }
        check("horizon switching", allHorizonsOK, horizonDetail)

        // 3. Privacy mask toggle via 'p' shortcut
        controller.panel.makeFirstResponder(nil)
        let winNum = controller.panel.windowNumber
        let maskOnHandled =
            keyEvent(chars: "p", keyCode: 35, windowNumber: winNum).map { controller.handleKeyDown($0) } ?? false
        pumpRunLoop(seconds: 0.04)
        let maskedTitle = controller.statusItem.button?.attributedTitle.string ?? ""
        let expectedMask = store.salaryConfig.currency.masked()
        let maskOffHandled =
            keyEvent(chars: "p", keyCode: 35, windowNumber: winNum).map { controller.handleKeyDown($0) } ?? false
        pumpRunLoop(seconds: 0.04)
        check(
            "privacy mask shortcut (p)",
            maskOnHandled && maskOffHandled && !store.salaryConfig.privacyMasked && maskedTitle.contains(expectedMask),
            "on=\(maskOnHandled) off=\(maskOffHandled) maskedTitle='\(maskedTitle)' expected='\(expectedMask)'"
        )

        // 4. Switch to Holdings via '2' shortcut
        let toMarketHandled =
            keyEvent(chars: "2", keyCode: 19, windowNumber: winNum).map { controller.handleKeyDown($0) } ?? false
        pumpRunLoop(seconds: 0.05)
        check(
            "switch to Holdings shortcut (2)",
            toMarketHandled && controller.nav.activeTab == .market && store.holdings.count == 3,
            "handled=\(toMarketHandled) tab=\(controller.nav.activeTab) count=\(store.holdings.count)"
        )

        // 5. Holding detail, chart timeframe keyboard stepping ([ / ]) & Esc back to Holdings list
        store.selectedChartTimeframe = .intraday
        controller.nav.openHoldingDetail("AAPL.US")
        pumpRunLoop(seconds: 0.05)
        let fwd1 = keyEvent(chars: "]", keyCode: 30, windowNumber: winNum).map { controller.handleKeyDown($0) } ?? false
        let afterFwd1 = store.selectedChartTimeframe == .fiveDay
        let fwd2 = keyEvent(chars: "]", keyCode: 30, windowNumber: winNum).map { controller.handleKeyDown($0) } ?? false
        let afterFwd2 = store.selectedChartTimeframe == .day
        let back1 =
            keyEvent(chars: "[", keyCode: 33, windowNumber: winNum).map { controller.handleKeyDown($0) } ?? false
        let afterBack1 = store.selectedChartTimeframe == .fiveDay
        let detailOpen =
            controller.nav.selectedHoldingSymbol == "AAPL.US" && fwd1 && afterFwd1 && fwd2 && afterFwd2 && back1
            && afterBack1
        let escDetailHandled =
            keyEvent(chars: "\u{1b}", keyCode: 53, windowNumber: winNum).map { controller.handleKeyDown($0) } ?? false
        pumpRunLoop(seconds: 0.05)
        check(
            "holding detail, chart timeframe keyboard nav ([/]), and Esc",
            detailOpen && escDetailHandled && controller.nav.selectedHoldingSymbol == nil
                && controller.nav.activeTab == .market,
            "detailOpen=\(detailOpen) tf=\(store.selectedChartTimeframe) escHandled=\(escDetailHandled) symbol=\(String(describing: controller.nav.selectedHoldingSymbol))"
        )

        // 6. Settings open (⌘,), resize to 478pt, tab cycle, logo sheet, Esc unwind stack
        let openSettingsHandled =
            keyEvent(chars: ",", keyCode: 43, modifiers: .command, windowNumber: winNum).map {
                controller.handleKeyDown($0)
            } ?? false
        let settingsSized = waitUntil {
            controller.nav.showingSettings && abs(controller.panel.frame.height - PanelMetrics.settingsHeight) < 1
        }
        controller.nav.selectSettingsTab(.display)
        pumpRunLoop(seconds: 0.03)
        controller.nav.selectSettingsTab(.market)
        pumpRunLoop(seconds: 0.03)
        controller.nav.selectSettingsTab(.salary)
        pumpRunLoop(seconds: 0.03)
        controller.nav.setShowingLogoSheet(true)
        pumpRunLoop(seconds: 0.04)
        let escSheetHandled =
            keyEvent(chars: "\u{1b}", keyCode: 53, windowNumber: winNum).map { controller.handleKeyDown($0) } ?? false
        pumpRunLoop(seconds: 0.04)
        let afterSheetEsc = !controller.nav.showingLogoSheet && controller.nav.showingSettings
        let escSettingsHandled =
            keyEvent(chars: "\u{1b}", keyCode: 53, windowNumber: winNum).map { controller.handleKeyDown($0) } ?? false
        let returnedMainSize = waitUntil {
            !controller.nav.showingSettings && abs(controller.panel.frame.height - PanelMetrics.mainHeight) < 1
        }
        check(
            "settings open, resize, tabs, logo sheet, and Esc stack",
            openSettingsHandled && settingsSized && escSheetHandled && afterSheetEsc && escSettingsHandled
                && returnedMainSize,
            "open=\(openSettingsHandled) sized=\(settingsSized) sheetEsc=\(afterSheetEsc) settingsEsc=\(returnedMainSize) h=\(controller.panel.frame.height)"
        )

        // 7. Return to Salary via '1' shortcut
        let toSalaryHandled =
            keyEvent(chars: "1", keyCode: 18, windowNumber: winNum).map { controller.handleKeyDown($0) } ?? false
        pumpRunLoop(seconds: 0.04)
        check(
            "return to Salary shortcut (1)",
            toSalaryHandled && controller.nav.activeTab == .salary,
            "handled=\(toSalaryHandled) tab=\(controller.nav.activeTab)"
        )

        // 8. Hide panel via Esc
        let escHideHandled =
            keyEvent(chars: "\u{1b}", keyCode: 53, windowNumber: winNum).map { controller.handleKeyDown($0) } ?? false
        let hidden = waitUntil { !controller.panel.isVisible }
        check(
            "hide panel via Esc",
            escHideHandled && hidden,
            "handled=\(escHideHandled) visible=\(controller.panel.isVisible)"
        )

        return failed == 0 ? 0 : 1
    }

    private static func seedSyntheticData(into store: CashflowStore) {
        store.salaryConfig = SalaryConfig(
            companyName: "字节跳动",
            monthlySalary: 32_000,
            salaryMonths: 15,
            initialAmount: 0,
            currency: .cny,
            startMode: .year,
            selectedHeroPeriod: .today,
            appearance: .light,
            language: .zhHans,
            paydayDay: 5,
            goals: [
                EarningsGoal(name: "一杯咖啡", amount: 50, horizon: .today),
                EarningsGoal(name: "房租", amount: 5_000, horizon: .month),
            ]
        )
        store.syncInputTextsFromConfig()

        store.marketConfig = MarketConfig(
            enabled: true,
            connectionMode: .custom,
            transport: .stdio,
            command: "mock"
        )
        store.sessions = [
            MarketSessionStatus(market: "US", tradeStatus: "Normal")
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
                ytdChangeRate: 18.5),
            MarketQuote(
                symbol: "MSFT.US", lastDone: 422.80, prevClose: 425.60, changeValue: -2.80, changeRate: -0.66,
                ytdChangeRate: 12.2),
            MarketQuote(
                symbol: "NVDA.US", lastDone: 141.25, prevClose: 137.90, changeValue: 3.35, changeRate: 2.43,
                ytdChangeRate: 36.4),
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
            positions: demoPositions,
            quotes: demoQuotes,
            staticInfos: demoStatic
        )
        store.holdings = built.holdings
        store.holdingsSummaries = built.summaries
        store.selectedHoldingsCurrency = "USD"
        store.intradayPoints["AAPL.US"] = [
            IntradayPoint(price: 225.10, timestamp: "2026-12-30T09:30:00-05:00", avgPrice: 225.10, volume: 12_000),
            IntradayPoint(price: 228.40, timestamp: "2026-12-30T10:25:00-05:00", avgPrice: 226.75, volume: 33_000),
        ]
        store.candleBars[store.chartCacheKey(symbol: "AAPL.US", timeframe: .day)] = [
            CandleBar(timestamp: "2026-12-29", open: 224.8, high: 226.9, low: 224.1, close: 225.1, volume: 21.7e6),
            CandleBar(timestamp: "2026-12-30", open: 225.4, high: 229.1, low: 225.0, close: 228.4, volume: 28.5e6),
        ]
        store.marketUpdatedAt = Date()
    }

    private static func keyEvent(
        chars: String,
        keyCode: UInt16,
        modifiers: NSEvent.ModifierFlags = [],
        windowNumber: Int
    ) -> NSEvent? {
        NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: modifiers,
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: windowNumber,
            context: nil,
            characters: chars,
            charactersIgnoringModifiers: chars,
            isARepeat: false,
            keyCode: keyCode
        )
    }

    private static func pumpRunLoop(seconds: TimeInterval) {
        RunLoop.current.run(until: Date().addingTimeInterval(seconds))
    }

    private static func waitUntil(timeout: TimeInterval = 0.6, _ predicate: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if predicate() { return true }
            pumpRunLoop(seconds: 0.02)
        }
        return predicate()
    }
}
