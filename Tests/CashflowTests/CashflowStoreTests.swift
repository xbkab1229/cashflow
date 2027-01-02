import XCTest

@testable import Cashflow
@testable import CashflowCore

final class CashflowStoreTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "cashflow.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    @MainActor
    private func makeStore(
        persist: Bool = true
    ) -> CashflowStore {
        CashflowStore(
            defaults: defaults,
            enablePersistence: persist,
            enableTicker: false,
            accessesSystemServices: false
        )
    }

    @MainActor
    func testFreshStoreUsesDefaultSalaryConfigWithoutReadingLiveDefaults() {
        let store = makeStore()
        XCTAssertEqual(store.salaryConfig.monthlySalary, 0)
        XCTAssertEqual(store.salaryConfig.currency, .cny)
        XCTAssertEqual(store.salaryConfig.selectedHeroPeriod, .today)
        XCTAssertFalse(store.salaryConfig.privacyMasked)
        XCTAssertNil(defaults.data(forKey: "dev.cashflow.salaryConfig.v1"))
    }

    @MainActor
    func testSalarySettingsPersistToInjectedSuiteAndReload() {
        let store = makeStore()
        store.salaryConfig.companyName = "示例公司"
        store.salaryConfig.monthlySalary = 28_000
        store.salaryConfig.salaryMonths = 14
        store.salaryConfig.currency = .usd
        store.salaryConfig.privacyMasked = true

        XCTAssertNotNil(defaults.data(forKey: "dev.cashflow.salaryConfig.v1"))

        let reloaded = makeStore()
        XCTAssertEqual(reloaded.salaryConfig.companyName, "示例公司")
        XCTAssertEqual(reloaded.salaryConfig.monthlySalary, 28_000, accuracy: 0.001)
        XCTAssertEqual(reloaded.salaryConfig.salaryMonths, 14, accuracy: 0.001)
        XCTAssertEqual(reloaded.salaryConfig.currency, .usd)
        XCTAssertTrue(reloaded.salaryConfig.privacyMasked)
        XCTAssertEqual(reloaded.monthlySalaryText, "28000")
    }

    @MainActor
    func testPersistenceDisabledDoesNotWriteInjectedSuite() {
        let store = makeStore(persist: false)
        store.salaryConfig.monthlySalary = 12_000
        XCTAssertNil(defaults.data(forKey: "dev.cashflow.salaryConfig.v1"))
    }

    @MainActor
    func testMarketConfigPersistsIndependentlyOfSalaryConfig() {
        let store = makeStore()
        store.marketConfig.enabled = true
        store.marketConfig.connectionMode = .custom
        store.marketConfig.command = "mock-mcp"

        let reloaded = makeStore()
        XCTAssertTrue(reloaded.marketConfig.enabled)
        XCTAssertEqual(reloaded.marketConfig.connectionMode, .custom)
        XCTAssertEqual(reloaded.marketConfig.command, "mock-mcp")
        XCTAssertEqual(reloaded.salaryConfig.monthlySalary, 0)
    }

    @MainActor
    func testUpdateMonthlySalaryParsesCommaSeparatedInput() {
        let store = makeStore()
        store.updateMonthlySalary(from: "32,000")
        XCTAssertEqual(store.salaryConfig.monthlySalary, 32_000, accuracy: 0.001)
        XCTAssertEqual(store.monthlySalaryText, "32,000")

        store.updateMonthlySalary(from: "not-a-number")
        XCTAssertEqual(store.salaryConfig.monthlySalary, 32_000, accuracy: 0.001)

        store.updateMonthlySalary(from: "")
        XCTAssertEqual(store.salaryConfig.monthlySalary, 0)
    }

    @MainActor
    func testSalaryMonthsQuickPickAndManualEdit() {
        let store = makeStore()
        store.setSalaryMonthsQuick(15)
        XCTAssertEqual(store.salaryConfig.salaryMonths, 15, accuracy: 0.001)
        XCTAssertEqual(store.salaryMonthsText, "15")

        store.updateSalaryMonths(from: "14.5")
        XCTAssertEqual(store.salaryConfig.salaryMonths, 14.5, accuracy: 0.001)

        store.updateSalaryMonths(from: "120")
        XCTAssertEqual(store.salaryConfig.salaryMonths, 14.5, accuracy: 0.001)
    }

    @MainActor
    func testSnapshotUsesCurrentSalaryConfig() {
        let store = makeStore()
        store.salaryConfig.monthlySalary = 30_000
        store.salaryConfig.salaryMonths = 12
        store.salaryConfig.startMode = .year
        store.salaryConfig.initialAmount = 1_000

        let snap = store.snapshot(at: Date())
        XCTAssertEqual(snap.annualTotal, 360_000, accuracy: 0.001)
        XCTAssertGreaterThanOrEqual(snap.yearEarned, 0)
        XCTAssertEqual(snap.totalEarned, snap.yearEarned + 1_000, accuracy: 0.01)
    }

    @MainActor
    func testSelectHeroPeriodUpdatesMenuBarModeUnlessIconOnly() {
        let store = makeStore()
        store.salaryConfig.monthlySalary = 24_000
        store.salaryConfig.menuBarMode = .total

        store.selectHeroPeriod(.month)
        XCTAssertEqual(store.salaryConfig.selectedHeroPeriod, .month)
        XCTAssertEqual(store.salaryConfig.menuBarMode, .month)

        store.salaryConfig.menuBarMode = .iconOnly
        store.selectHeroPeriod(.year)
        XCTAssertEqual(store.salaryConfig.selectedHeroPeriod, .year)
        XCTAssertEqual(store.salaryConfig.menuBarMode, .iconOnly)
    }

    @MainActor
    func testSetMenuBarModeSyncsHeroPeriod() {
        let store = makeStore()
        store.setMenuBarMode(.today)
        XCTAssertEqual(store.salaryConfig.selectedHeroPeriod, .today)
        XCTAssertEqual(store.salaryConfig.menuBarMode, .today)

        store.setMenuBarMode(.iconOnly)
        XCTAssertEqual(store.salaryConfig.selectedHeroPeriod, .today)
        XCTAssertEqual(store.salaryConfig.menuBarMode, .iconOnly)
    }

    @MainActor
    func testCurrencySwitchChangesMenuBarFormatting() {
        let store = makeStore()
        store.salaryConfig.monthlySalary = 12_000
        store.salaryConfig.salaryMonths = 12
        store.salaryConfig.startMode = .year
        store.setMenuBarMode(.year)

        store.salaryConfig.currency = .cny
        store.refreshMenuBarDisplay()
        XCTAssertTrue(store.menuBarText.hasPrefix("¥"), store.menuBarText)

        store.salaryConfig.currency = .usd
        store.refreshMenuBarDisplay()
        XCTAssertTrue(store.menuBarText.hasPrefix("$"), store.menuBarText)
    }

    @MainActor
    func testPrivacyMaskHidesMenuBarAmountAndTogglesBack() {
        let store = makeStore()
        store.salaryConfig.monthlySalary = 18_000
        store.salaryConfig.currency = .cny
        store.setMenuBarMode(.year)
        store.refreshMenuBarDisplay()
        let visible = store.menuBarText
        XCTAssertFalse(visible.contains("•"))

        store.togglePrivacy()
        XCTAssertTrue(store.salaryConfig.privacyMasked)
        XCTAssertEqual(store.menuBarText, CurrencyOption.cny.masked())

        store.setMenuBarMode(.iconOnly)
        XCTAssertEqual(store.menuBarText, "••••")

        store.togglePrivacy()
        XCTAssertFalse(store.salaryConfig.privacyMasked)
        store.setMenuBarMode(.year)
        XCTAssertEqual(store.menuBarText, visible)
    }

    @MainActor
    func testSelectBuiltInLogoUpdatesResolvedLogoWithoutTouchingAppSupport() {
        let store = makeStore()
        store.selectBuiltInLogo("apple")
        XCTAssertEqual(store.salaryConfig.selectedLogoID, "apple")
        XCTAssertEqual(store.resolvedLogo?.id, "apple")
        XCTAssertNil(store.customLogoImage)
    }

    @MainActor
    func testPaydayAndGoalsPersistToInjectedSuite() {
        let store = makeStore()
        store.setPaydayDay(31)
        store.addGoal(name: "一杯咖啡", amount: 30, horizon: .today)
        store.addGoal(name: "房租", amount: 3_000, horizon: .month)

        let reloaded = makeStore()
        XCTAssertEqual(reloaded.salaryConfig.paydayDay, 31)
        XCTAssertEqual(reloaded.salaryConfig.goals.count, 2)
        XCTAssertEqual(reloaded.salaryConfig.goals.first?.name, "一杯咖啡")
        XCTAssertEqual(reloaded.salaryConfig.goals.last?.horizon, .month)

        reloaded.setPaydayDay(nil)
        XCTAssertNil(makeStore().salaryConfig.paydayDay)
    }

    @MainActor
    func testGoalMilestoneHintIsOneTimeAndHonorsPrivacyOnMenuBarAmounts() {
        let store = makeStore()
        store.salaryConfig.monthlySalary = 36_500
        store.salaryConfig.salaryMonths = 12
        store.salaryConfig.language = .zhHans
        store.addGoal(name: "咖啡", amount: 0.01, horizon: .today)

        store.evaluateGoalMilestones()
        XCTAssertEqual(store.menuBarHint, "✓ 咖啡")
        XCTAssertTrue(store.newlyReachedGoalIDs.contains(store.salaryConfig.goals[0].id))

        store.menuBarHint = nil
        store.evaluateGoalMilestones()
        XCTAssertNil(store.menuBarHint)

        store.togglePrivacy()
        store.refreshMenuBarDisplay()
        XCTAssertTrue(store.menuBarText.contains("•"))
    }

    @MainActor
    func testCombinedDayChangeUsesLoadedHoldingsOnly() {
        let store = makeStore()
        store.salaryConfig.monthlySalary = 30_000
        store.salaryConfig.currency = .cny
        XCTAssertNil(store.combinedDayChange())

        store.holdingsSummaries = [
            CurrencyHoldingsSummary(
                currency: "USD",
                currencyPrefix: "$",
                totalMarketValue: 100,
                totalCostBasis: 90,
                totalUnrealizedPnL: 10,
                totalUnrealizedPnLRate: 11,
                totalTodayPnL: 4,
                count: 1
            )
        ]
        XCTAssertNil(store.combinedDayChange())

        store.marketUpdatedAt = Date()
        let separate = store.combinedDayChange()
        XCTAssertEqual(separate?.mode, .separate)
        XCTAssertEqual(separate?.unmatchedHoldings.first?.currency, "USD")
    }

    @MainActor
    func testPopoverNavigationStateTransitionsAndCallbacks() {
        let nav = PopoverNavigationState()
        var settingsEvents: [Bool] = []
        var navChangeCount = 0
        nav.onSettingsVisibilityChange = { settingsEvents.append($0) }
        nav.onNavigationChange = { navChangeCount += 1 }

        nav.selectTab(.market)
        XCTAssertEqual(nav.activeTab, .market)
        XCTAssertEqual(navChangeCount, 1)

        nav.openHoldingDetail("AAPL.US")
        XCTAssertEqual(nav.selectedHoldingSymbol, "AAPL.US")
        XCTAssertEqual(navChangeCount, 2)

        nav.closeHoldingDetail()
        XCTAssertNil(nav.selectedHoldingSymbol)
        XCTAssertEqual(navChangeCount, 3)

        nav.openHoldingDetail("MSFT.US")
        nav.setShowingLogoSheet(true)
        nav.setShowingSettings(true)
        XCTAssertTrue(nav.showingSettings)
        XCTAssertFalse(nav.showingLogoSheet)
        XCTAssertNil(nav.selectedHoldingSymbol)
        XCTAssertEqual(settingsEvents, [true])

        nav.selectSettingsTab(.display)
        XCTAssertEqual(nav.settingsTab, .display)
        nav.selectSettingsTab(.market)
        XCTAssertEqual(nav.settingsTab, .market)

        nav.setShowingLogoSheet(true)
        nav.setShowingSettings(false)
        XCTAssertFalse(nav.showingSettings)
        XCTAssertFalse(nav.showingLogoSheet)
        XCTAssertEqual(settingsEvents, [true, false])
    }

    @MainActor
    func testWakeAndDayChangeRefreshMenuBarAndResetTodayGoals() {
        let cal = Calendar.current
        let lateDay = cal.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 23, minute: 55, second: 0))!
        let nextDay = cal.date(from: DateComponents(year: 2026, month: 6, day: 16, hour: 0, minute: 1, second: 0))!

        let store = makeStore(persist: false)
        store.salaryConfig.monthlySalary = 36_500
        store.salaryConfig.salaryMonths = 12
        store.salaryConfig.currency = .cny
        store.salaryConfig.menuBarMode = .today
        store.addGoal(name: "午夜目标", amount: 500, horizon: .today)

        store.evaluateGoalMilestones(at: lateDay, calendar: cal)
        store.refreshMenuBarDisplay(at: lateDay)
        XCTAssertEqual(store.newlyReachedGoalIDs.count, 1)
        let lateText = store.menuBarText

        var updates = 0
        store.onStatusBarUpdate = { updates += 1 }
        store.handleSystemWakeOrDayChange(at: nextDay, calendar: cal)

        XCTAssertGreaterThan(updates, 0)
        XCTAssertNil(store.menuBarHint)
        XCTAssertTrue(store.newlyReachedGoalIDs.isEmpty)
        XCTAssertNotEqual(store.menuBarText, lateText)
        let expectedEarly = store.salaryConfig.currency.format(
            EarningsCalculator.calculate(config: store.salaryConfig, at: nextDay).todayEarned
        )
        XCTAssertEqual(store.menuBarText, expectedEarly)
    }

    @MainActor
    func testWakeAndCalendarNotificationsRefreshHoldingsOnlyWhenVisibleAndConnected() {
        let workspaceCenter = NotificationCenter()
        let calendarCenter = NotificationCenter()
        let store = CashflowStore(
            defaults: defaults,
            enablePersistence: false,
            enableTicker: false,
            accessesSystemServices: false,
            workspaceNotificationCenter: workspaceCenter,
            calendarNotificationCenter: calendarCenter
        )
        defer { store.setHoldingsViewContext(visible: false, detailSymbol: nil) }

        var wakeRefreshCount = 0
        store.onWakeHoldingsRefresh = { wakeRefreshCount += 1 }

        workspaceCenter.post(name: NSWorkspace.didWakeNotification, object: nil)
        calendarCenter.post(name: .NSCalendarDayChanged, object: nil)
        RunLoop.current.run(until: Date().addingTimeInterval(0.05))
        XCTAssertEqual(wakeRefreshCount, 0)

        store.oauthTokenSet = MCPOAuthTokenSet(
            providerKey: store.marketConfig.activeProviderKey,
            resourceURL: "https://example.invalid",
            clientId: "test-client",
            tokenEndpoint: "https://example.invalid/token",
            revocationEndpoint: nil,
            accessToken: "test-token",
            refreshToken: nil,
            expiresAt: Date().addingTimeInterval(3600)
        )
        store.holdings = [
            HoldingItem(
                symbol: "AAPL.US",
                nameCN: "苹果",
                nameEN: "Apple",
                currency: "USD",
                market: "US",
                quantity: 1,
                costPrice: 100,
                lastDone: 110,
                prevClose: 108,
                changeValue: 2,
                changeRate: 1.85
            )
        ]
        store.marketUpdatedAt = Date()
        store.setHoldingsViewContext(visible: true, detailSymbol: nil)

        workspaceCenter.post(name: NSWorkspace.didWakeNotification, object: nil)
        calendarCenter.post(name: .NSCalendarDayChanged, object: nil)
        RunLoop.current.run(until: Date().addingTimeInterval(0.05))
        XCTAssertEqual(wakeRefreshCount, 2)

        store.setHoldingsViewContext(visible: false, detailSymbol: nil)
        workspaceCenter.post(name: NSWorkspace.didWakeNotification, object: nil)
        RunLoop.current.run(until: Date().addingTimeInterval(0.05))
        XCTAssertEqual(wakeRefreshCount, 2)
    }
}
