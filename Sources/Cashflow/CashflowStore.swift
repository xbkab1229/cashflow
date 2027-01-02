import AppKit
import CashflowCore
import Foundation
import Observation
import ServiceManagement
import UniformTypeIdentifiers
import os

@MainActor
@Observable
final class CashflowStore {
    private let chartLogger = Logger(subsystem: "dev.cashflow.app", category: "chart")
    private let defaults: UserDefaults
    private let salaryConfigKey = "dev.cashflow.salaryConfig.v1"
    private let marketConfigKey = "dev.cashflow.marketConfig.v1"
    private let celebratedGoalKeysKey = "dev.cashflow.celebratedGoalKeys.v1"
    private let mcpClient = MCPClient()
    private let oauthClient = MCPOAuthClient()

    var onStatusBarUpdate: (() -> Void)?
    var onWakeHoldingsRefresh: (() -> Void)?

    var salaryConfig: SalaryConfig {
        didSet {
            saveSalaryConfig()
            refreshMenuBarDisplay()
        }
    }

    var marketConfig: MarketConfig {
        didSet {
            saveMarketConfig()
        }
    }

    var customLogoImage: NSImage?
    var menuBarPrefix: String = ""
    var menuBarText: String = "¥0.00"
    var menuBarBadge: NSImage
    var menuBarHint: String?
    var newlyReachedGoalIDs: Set<UUID> = []

    // Live string-backed input fields for instant updates while typing
    var monthlySalaryText: String = "0"
    var salaryMonthsText: String = "12"
    var initialAmountText: String = "0"

    // Ephemeral toast feedback
    var copiedToastVisible: Bool = false
    private var toastTask: Task<Void, Never>?

    // Holdings tab state (Longbridge read-only)
    var holdings: [HoldingItem] = []
    var holdingsSummaries: [CurrencyHoldingsSummary] = []
    var selectedHoldingsCurrency: String? = nil
    var sessions: [MarketSessionStatus] = []
    var staticInfoCache: [String: StockStaticInfo] = [:]
    var selectedChartTimeframe: ChartTimeframe = .intraday
    var intradayPoints: [String: [IntradayPoint]] = [:]
    var candleBars: [String: [CandleBar]] = [:]
    private var chartFetchedAt: [String: Date] = [:]
    var isLoadingIntraday: Bool = false
    var chartError: String? = nil
    var isLoadingMarket: Bool = false
    var isLivePolling: Bool = false
    var priceTickDirection: [String: Int] = [:]
    var marketError: String?
    var marketUpdatedAt: Date?

    private var isHoldingsViewVisible: Bool = false
    private var activeDetailSymbol: String? = nil
    private var holdingsPollTask: Task<Void, Never>?
    private var tickClearTask: Task<Void, Never>?

    // OAuth 2.1 One-Click state
    var oauthTokenSet: MCPOAuthTokenSet?
    var isAuthorizingMCP: Bool = false
    var authError: String?
    private var authTask: Task<Void, Never>?
    private var activeCallbackServer: LoopbackCallbackServer?

    // MCP Connection Test state
    var isTestingConnection: Bool = false
    var connectionTestLatencyMs: Int?
    var connectionTestError: String?

    // Launch at login
    var launchAtLogin: Bool = false

    private var tickerTask: Task<Void, Never>?
    private var hintTask: Task<Void, Never>?
    nonisolated(unsafe) private var lifecycleObservers: [(NotificationCenter, NSObjectProtocol)] = []
    private var celebratedGoalKeys: Set<String> = []
    private let enablePersistence: Bool
    private let enableTicker: Bool
    private let accessesSystemServices: Bool

    convenience init(defaults: UserDefaults = .standard, enablePersistenceAndTicker: Bool = true) {
        self.init(
            defaults: defaults,
            enablePersistence: enablePersistenceAndTicker,
            enableTicker: enablePersistenceAndTicker,
            accessesSystemServices: enablePersistenceAndTicker
        )
    }

    init(
        defaults: UserDefaults,
        enablePersistence: Bool,
        enableTicker: Bool,
        accessesSystemServices: Bool,
        workspaceNotificationCenter: NotificationCenter? = nil,
        calendarNotificationCenter: NotificationCenter? = nil
    ) {
        self.defaults = defaults
        self.enablePersistence = enablePersistence
        self.enableTicker = enableTicker
        self.accessesSystemServices = accessesSystemServices

        let loadedSalary: SalaryConfig
        if enablePersistence,
            let data = defaults.data(forKey: salaryConfigKey),
            let decoded = try? JSONDecoder().decode(SalaryConfig.self, from: data)
        {
            loadedSalary = decoded
        } else {
            loadedSalary = SalaryConfig()
        }
        self.salaryConfig = loadedSalary

        let loadedMarket: MarketConfig
        if enablePersistence,
            let data = defaults.data(forKey: marketConfigKey),
            let decoded = try? JSONDecoder().decode(MarketConfig.self, from: data)
        {
            loadedMarket = decoded
        } else {
            loadedMarket = MarketConfig()
        }
        self.marketConfig = loadedMarket
        if enablePersistence, let stored = defaults.stringArray(forKey: celebratedGoalKeysKey) {
            self.celebratedGoalKeys = Set(stored)
        }

        self.customLogoImage = accessesSystemServices ? Self.loadCustomLogo() : nil
        self.launchAtLogin = accessesSystemServices ? (SMAppService.mainApp.status == .enabled) : false
        self.menuBarBadge = MenuBarBadgeRenderer.renderImage(
            customImage: nil,
            logoAssetName: nil,
            accentHex: loadedSalary.monogramColorHex
        )

        if accessesSystemServices {
            self.oauthTokenSet = MCPOAuthTokenStore.load(providerKey: loadedMarket.activeProviderKey)
        }

        syncInputTextsFromConfig()
        refreshMenuBarDisplay()
        startSystemLifecycleObservers(
            workspaceCenter: workspaceNotificationCenter,
            calendarCenter: calendarNotificationCenter
        )
        if enableTicker {
            startTicker()
        }
    }

    deinit {
        for (center, token) in lifecycleObservers {
            center.removeObserver(token)
        }
    }

    var language: AppLanguage {
        salaryConfig.language.resolved()
    }

    var l10n: L10n {
        L10n(language)
    }

    var isOAuthConnected: Bool {
        if marketConfig.connectionMode == .custom && marketConfig.effectiveTransport == .stdio {
            return marketConfig.isConfigured
        }
        if let token = oauthTokenSet, token.providerKey == marketConfig.activeProviderKey {
            return true
        }
        return false
    }

    func isProviderConnected(_ providerKey: String) -> Bool {
        if let token = oauthTokenSet, token.providerKey == providerKey {
            return true
        }
        if accessesSystemServices, MCPOAuthTokenStore.load(providerKey: providerKey) != nil {
            return true
        }
        return false
    }

    var resolvedLogo: CompanyLogoItem? {
        CompanyLogoLibrary.resolvedLogo(for: salaryConfig)
    }

    var activeAccentHex: String {
        resolvedLogo?.accentHex ?? salaryConfig.monogramColorHex
    }

    func snapshot(at date: Date = Date()) -> EarningsSnapshot {
        EarningsCalculator.calculate(config: salaryConfig, at: date)
    }

    func paydayCountdownDays(at date: Date = Date(), calendar: Calendar = .current) -> Int? {
        guard let day = PaydayCalculator.normalizedDay(salaryConfig.paydayDay) else { return nil }
        return PaydayCalculator.daysUntilPayday(day: day, now: date, calendar: calendar)
    }

    func combinedDayChange(at date: Date = Date()) -> CombinedDayChange? {
        let snap = snapshot(at: date)
        let loaded = marketUpdatedAt != nil && !holdingsSummaries.isEmpty
        return CombinedDayChangeCalculator.make(
            salaryToday: snap.todayEarned,
            salaryPerDay: snap.perDay,
            salaryCurrency: salaryConfig.currency,
            summaries: holdingsSummaries,
            holdingsLoaded: loaded
        )
    }

    func setPaydayDay(_ day: Int?) {
        salaryConfig.paydayDay = PaydayCalculator.normalizedDay(day)
    }

    func addGoal(name: String, amount: Double, horizon: GoalHorizon) {
        let goal = EarningsGoal(name: name, amount: amount, horizon: horizon)
        guard goal.isValid else { return }
        var goals = salaryConfig.goals
        guard goals.count < 3 else { return }
        goals.append(goal)
        salaryConfig.goals = goals
    }

    func removeGoal(_ id: UUID) {
        salaryConfig.goals.removeAll { $0.id == id }
        newlyReachedGoalIDs.remove(id)
    }

    func evaluateGoalMilestones(at now: Date = Date(), calendar: Calendar = .current) {
        let snap = snapshot(at: now)
        var reachedNow: Set<UUID> = []
        var freshHint: String?

        for goal in salaryConfig.goals where GoalProgress.isReached(goal, snapshot: snap) {
            reachedNow.insert(goal.id)
            let key = GoalProgress.celebrationKey(for: goal, now: now, calendar: calendar)
            if !celebratedGoalKeys.contains(key) {
                celebratedGoalKeys.insert(key)
                freshHint = l10n.goalReachedHint(goal.trimmedName)
            }
        }

        newlyReachedGoalIDs = reachedNow
        if enablePersistence {
            defaults.set(Array(celebratedGoalKeys).sorted(), forKey: celebratedGoalKeysKey)
        }

        if let freshHint {
            showMenuBarHint(freshHint)
        }
    }

    private func showMenuBarHint(_ text: String) {
        hintTask?.cancel()
        menuBarHint = text
        refreshMenuBarDisplay()
        hintTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(2500))
            guard !Task.isCancelled else { return }
            await MainActor.run {
                self?.menuBarHint = nil
                self?.refreshMenuBarDisplay()
            }
        }
    }

    func togglePrivacy() {
        salaryConfig.privacyMasked.toggle()
    }

    func resetCustomStartNow() {
        salaryConfig.startMode = .custom
        salaryConfig.customStartDate = Date()
        refreshMenuBarDisplay()
    }

    func selectHeroPeriod(_ period: EarningsPeriod) {
        salaryConfig.selectedHeroPeriod = period
        if salaryConfig.menuBarMode != .iconOnly {
            salaryConfig.menuBarMode = MenuBarDisplayMode(period: period)
        }
    }

    func setMenuBarMode(_ mode: MenuBarDisplayMode) {
        salaryConfig.menuBarMode = mode
        switch mode {
        case .today: salaryConfig.selectedHeroPeriod = .today
        case .month: salaryConfig.selectedHeroPeriod = .month
        case .year: salaryConfig.selectedHeroPeriod = .year
        case .total: salaryConfig.selectedHeroPeriod = .total
        case .iconOnly: break
        }
    }

    func copyCurrentAmount() {
        let snap = snapshot()
        let value = snap.amount(for: salaryConfig.selectedHeroPeriod)
        let formatted = salaryConfig.currency.format(value)
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(formatted, forType: .string)

        toastTask?.cancel()
        copiedToastVisible = true
        toastTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(1500))
            guard !Task.isCancelled else { return }
            await MainActor.run {
                self?.copiedToastVisible = false
            }
        }
    }

    func syncInputTextsFromConfig() {
        monthlySalaryText = salaryConfig.monthlySalary > 0 ? Self.cleanNumberText(salaryConfig.monthlySalary) : ""
        salaryMonthsText = Self.cleanNumberText(salaryConfig.salaryMonths)
        initialAmountText = Self.cleanNumberText(salaryConfig.initialAmount)
    }

    func updateMonthlySalary(from text: String) {
        monthlySalaryText = text
        let sanitized = text.replacingOccurrences(of: ",", with: "").trimmingCharacters(in: .whitespaces)
        if sanitized.isEmpty {
            salaryConfig.monthlySalary = 0
        } else if let value = Double(sanitized), value >= 0, value.isFinite {
            salaryConfig.monthlySalary = value
        }
    }

    func updateSalaryMonths(from text: String) {
        salaryMonthsText = text
        let sanitized = text.replacingOccurrences(of: ",", with: "").trimmingCharacters(in: .whitespaces)
        if sanitized.isEmpty {
            salaryConfig.salaryMonths = 0
        } else if let value = Double(sanitized), value >= 0, value <= 100, value.isFinite {
            salaryConfig.salaryMonths = value
        }
    }

    func setSalaryMonthsQuick(_ value: Double) {
        salaryConfig.salaryMonths = value
        salaryMonthsText = Self.cleanNumberText(value)
    }

    func updateInitialAmount(from text: String) {
        initialAmountText = text
        let sanitized = text.replacingOccurrences(of: ",", with: "").trimmingCharacters(in: .whitespaces)
        if sanitized.isEmpty {
            salaryConfig.initialAmount = 0
        } else if let value = Double(sanitized), value >= 0, value.isFinite {
            salaryConfig.initialAmount = value
        }
    }

    func setLongbridgeRegion(_ region: LongbridgeRegion) {
        marketConfig.connectionMode = .longbridgeOAuth
        marketConfig.longbridgeRegion = region
        if accessesSystemServices {
            oauthTokenSet = MCPOAuthTokenStore.load(providerKey: region.provider.providerKey)
        }
        authError = nil
        marketError = nil
    }

    func selectBuiltInLogo(_ id: String?) {
        salaryConfig.selectedLogoID = id
        if id != nil {
            clearCustomLogo()
        }
        refreshMenuBarDisplay()
    }

    func importCustomLogoFromPanel() {
        let panel = NSOpenPanel()
        panel.title = l10n.openPanelTitle
        panel.allowedContentTypes = [.png, .jpeg, .heic, .tiff, .webP]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false

        NSApp.activate(ignoringOtherApps: true)
        if panel.runModal() == .OK, let url = panel.url,
            let image = NSImage(contentsOf: url)
        {
            saveCustomLogo(image)
            salaryConfig.selectedLogoID = nil
            customLogoImage = image
            refreshMenuBarDisplay()
        }
    }

    func clearCustomLogo() {
        customLogoImage = nil
        if accessesSystemServices, let fileURL = Self.customLogoFileURL() {
            try? FileManager.default.removeItem(at: fileURL)
        }
        refreshMenuBarDisplay()
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        guard accessesSystemServices else { return }
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            launchAtLogin = SMAppService.mainApp.status == .enabled
        } catch {
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }

    // MARK: - One-Click OAuth 2.1 Lifecycle

    func connectWithOAuth(mode: MarketConnectionMode) {
        cancelOAuth()
        marketConfig.connectionMode = mode
        authError = nil
        marketError = nil

        let serverURLString = marketConfig.effectiveHTTPURL
        guard let serverURL = URL(string: serverURLString), serverURL.scheme?.hasPrefix("http") == true else {
            authError = l10n.marketNeedConfigError
            return
        }

        let providerKey = marketConfig.activeProviderKey
        let lang = language

        isAuthorizingMCP = true
        authTask = Task { @MainActor [weak self] in
            guard let self else { return }
            let server = LoopbackCallbackServer(language: lang)
            self.activeCallbackServer = server

            defer {
                server.stop()
                self.activeCallbackServer = nil
                self.isAuthorizingMCP = false
                self.authTask = nil
            }

            do {
                // 1. Discover OAuth metadata (RFC 9728 + RFC 8414)
                let discovery = try await MCPOAuthDiscovery.discover(serverURL: serverURL)
                try Task.checkCancellation()

                // 2. Start ephemeral 127.0.0.1 callback server
                try await server.start()
                try Task.checkCancellation()

                // 3. Dynamic Client Registration (RFC 7591)
                guard let regEndpoint = discovery.authMetadata.registrationEndpoint, !regEndpoint.isEmpty else {
                    throw MCPOAuthError.clientRegistrationUnavailable(self.l10n.reconnectNeeded)
                }
                let clientId = try await self.oauthClient.registerClient(
                    registrationEndpoint: regEndpoint,
                    redirectURI: server.redirectURI,
                    clientName: "Cashflow"
                )
                try Task.checkCancellation()

                // 4. Generate PKCE S256 + state and open browser login page
                let pkce = PKCEPair.generate()
                let state = PKCEPair.randomState()
                let authURL = try await self.oauthClient.buildAuthorizationURL(
                    authEndpoint: discovery.authMetadata.authorizationEndpoint,
                    clientId: clientId,
                    redirectURI: server.redirectURI,
                    state: state,
                    codeChallenge: pkce.challenge,
                    resourceURL: discovery.resourceURL,
                    scope: nil
                )
                NSWorkspace.shared.open(authURL)

                // 5. Wait for loopback callback code
                let code = try await server.waitForCode(expectedState: state, timeoutSeconds: 180)
                try Task.checkCancellation()

                // 6. Exchange authorization code for tokens
                let tokens = try await self.oauthClient.exchangeCode(
                    providerKey: providerKey,
                    discovery: discovery,
                    clientId: clientId,
                    code: code,
                    redirectURI: server.redirectURI,
                    codeVerifier: pkce.verifier
                )

                if accessesSystemServices {
                    MCPOAuthTokenStore.save(tokens)
                }
                self.oauthTokenSet = tokens
                self.marketConfig.enabled = true
                self.authError = nil
                self.marketError = nil

                await self.refreshMarket()
            } catch is CancellationError {
                self.authError = nil
            } catch let err as MCPOAuthError where err == .cancelled {
                self.authError = nil
            } catch {
                self.authError = error.localizedDescription
            }
        }
    }

    func cancelOAuth() {
        authTask?.cancel()
        authTask = nil
        activeCallbackServer?.stop()
        activeCallbackServer = nil
        isAuthorizingMCP = false
    }

    func disconnectOAuth(providerKey: String? = nil) {
        let key = providerKey ?? marketConfig.activeProviderKey
        let existing =
            (oauthTokenSet?.providerKey == key)
            ? oauthTokenSet
            : (accessesSystemServices ? MCPOAuthTokenStore.load(providerKey: key) : nil)

        if accessesSystemServices {
            MCPOAuthTokenStore.delete(providerKey: key)
        }
        if oauthTokenSet?.providerKey == key {
            oauthTokenSet = nil
        }
        cancelHoldingsPolling()
        holdings = []
        holdingsSummaries = []
        selectedHoldingsCurrency = nil
        sessions = []
        intradayPoints = [:]
        candleBars = [:]
        chartFetchedAt = [:]
        chartError = nil
        priceTickDirection = [:]
        isLivePolling = false
        marketUpdatedAt = nil
        marketError = nil
        authError = nil
        connectionTestLatencyMs = nil
        connectionTestError = nil

        if let existing {
            Task {
                await oauthClient.revoke(tokenSet: existing)
            }
        }
    }

    private func resolveValidBearerToken() async throws -> String? {
        if marketConfig.connectionMode == .custom && marketConfig.effectiveTransport == .stdio {
            return nil
        }
        let key = marketConfig.activeProviderKey
        guard
            var current =
                (oauthTokenSet?.providerKey == key
                    ? oauthTokenSet
                    : (accessesSystemServices ? MCPOAuthTokenStore.load(providerKey: key) : nil))
        else {
            return nil
        }
        if current.isExpired() {
            let refreshed = try await oauthClient.refresh(tokenSet: current)
            if accessesSystemServices {
                MCPOAuthTokenStore.save(refreshed)
            }
            current = refreshed
        }
        oauthTokenSet = current
        return current.accessToken
    }

    func testMCPConnection() async {
        connectionTestLatencyMs = nil
        connectionTestError = nil
        guard marketConfig.isConfigured else {
            connectionTestError = l10n.marketNeedConfigError
            return
        }
        isTestingConnection = true
        defer { isTestingConnection = false }

        do {
            let token = try await resolveValidBearerToken()
            let result = try await mcpClient.testConnection(config: marketConfig, bearerToken: token)
            connectionTestLatencyMs = result.latencyMs
            if !result.sessions.isEmpty {
                sessions = result.sessions
            }
        } catch MCPClientError.unauthorized {
            if let existing = oauthTokenSet {
                do {
                    let refreshed = try await oauthClient.refresh(tokenSet: existing)
                    if accessesSystemServices {
                        MCPOAuthTokenStore.save(refreshed)
                    }
                    oauthTokenSet = refreshed
                    let retry = try await mcpClient.testConnection(
                        config: marketConfig, bearerToken: refreshed.accessToken)
                    connectionTestLatencyMs = retry.latencyMs
                    if !retry.sessions.isEmpty {
                        sessions = retry.sessions
                    }
                    return
                } catch {
                    connectionTestError = l10n.reconnectNeeded
                    return
                }
            }
            connectionTestError = l10n.reconnectNeeded
        } catch {
            connectionTestError = error.localizedDescription
        }
    }

    func chartCacheKey(symbol: String, timeframe: ChartTimeframe) -> String {
        "\(symbol.uppercased()):\(timeframe.rawValue)"
    }

    func candleBars(for symbol: String, timeframe: ChartTimeframe) -> [CandleBar] {
        candleBars[chartCacheKey(symbol: symbol, timeframe: timeframe)] ?? []
    }

    func loadChart(for symbol: String, timeframe: ChartTimeframe, force: Bool = false, silent: Bool = false) async {
        guard marketConfig.isConfigured else { return }
        let cacheKey = chartCacheKey(symbol: symbol, timeframe: timeframe)
        if !force, let last = chartFetchedAt[cacheKey], Date().timeIntervalSince(last) < timeframe.cacheTTLSeconds {
            let hasCached =
                timeframe == .intraday
                ? !(intradayPoints[symbol]?.isEmpty ?? true)
                : !(candleBars[cacheKey]?.isEmpty ?? true)
            if hasCached { return }
        }

        if !silent {
            isLoadingIntraday = true
            chartError = nil
        }
        defer {
            if !silent {
                isLoadingIntraday = false
            }
        }

        do {
            let token = try await resolveValidBearerToken()
            if timeframe == .intraday {
                let pts = try await mcpClient.fetchIntraday(config: marketConfig, symbol: symbol, bearerToken: token)
                intradayPoints[symbol] = pts
            } else {
                let bars = try await mcpClient.fetchCandlesticks(
                    config: marketConfig, symbol: symbol, timeframe: timeframe, bearerToken: token)
                candleBars[cacheKey] = bars
            }
            chartFetchedAt[cacheKey] = Date()
            chartError = nil
        } catch MCPClientError.unauthorized {
            if let existing = oauthTokenSet,
                let refreshed = try? await oauthClient.refresh(tokenSet: existing)
            {
                if accessesSystemServices {
                    MCPOAuthTokenStore.save(refreshed)
                }
                oauthTokenSet = refreshed
                do {
                    if timeframe == .intraday {
                        let pts = try await mcpClient.fetchIntraday(
                            config: marketConfig, symbol: symbol, bearerToken: refreshed.accessToken)
                        intradayPoints[symbol] = pts
                    } else {
                        let bars = try await mcpClient.fetchCandlesticks(
                            config: marketConfig, symbol: symbol, timeframe: timeframe,
                            bearerToken: refreshed.accessToken)
                        candleBars[cacheKey] = bars
                    }
                    chartFetchedAt[cacheKey] = Date()
                    chartError = nil
                    return
                } catch {
                    chartLogger.error(
                        "loadChart retry failed for \(symbol, privacy: .public) [\(timeframe.rawValue, privacy: .public)]: \(error.localizedDescription, privacy: .public)"
                    )
                    if !silent { chartError = error.localizedDescription }
                    return
                }
            }
            chartLogger.warning(
                "loadChart unauthorized for \(symbol, privacy: .public) [\(timeframe.rawValue, privacy: .public)]")
            if !silent {
                chartError = l10n.reconnectNeeded
            }
        } catch {
            chartLogger.error(
                "loadChart failed for \(symbol, privacy: .public) [\(timeframe.rawValue, privacy: .public)]: \(error.localizedDescription, privacy: .public)"
            )
            if !silent {
                chartError = error.localizedDescription
            }
        }
    }

    func setHoldingsViewContext(visible: Bool, detailSymbol: String?) {
        let wasVisible = isHoldingsViewVisible
        isHoldingsViewVisible = visible
        activeDetailSymbol = detailSymbol

        guard visible && isOAuthConnected else {
            cancelHoldingsPolling()
            return
        }

        if !wasVisible || holdingsPollTask == nil {
            startHoldingsPollingLoop()
        }
    }

    private func cancelHoldingsPolling() {
        holdingsPollTask?.cancel()
        holdingsPollTask = nil
        isLivePolling = false
    }

    private func isAnyHeldMarketActive() -> Bool {
        let heldMarkets = Set(holdings.map(\.market))
        if sessions.isEmpty { return true }
        if heldMarkets.isEmpty {
            return sessions.contains(where: \.isActiveSession)
        }
        return sessions.contains { heldMarkets.contains($0.market) && $0.isActiveSession }
    }

    private func startHoldingsPollingLoop(immediateRefresh: Bool = false) {
        holdingsPollTask?.cancel()
        holdingsPollTask = Task { [weak self] in
            var tick = 0
            while !Task.isCancelled {
                guard let self, self.isHoldingsViewVisible, self.isOAuthConnected else {
                    break
                }
                let active = self.isAnyHeldMarketActive()
                self.isLivePolling = active

                if self.holdings.isEmpty || self.marketUpdatedAt == nil {
                    await self.refreshMarket(silent: false)
                } else if (tick == 0 && immediateRefresh) || (tick > 0 && tick % 20 == 0) {
                    await self.refreshMarket(silent: true)
                } else if tick > 0 {
                    await self.refreshLiveQuotesOnly()
                }

                if let sym = self.activeDetailSymbol,
                    self.selectedChartTimeframe == .intraday,
                    (tick == 0 && immediateRefresh) || (tick > 0 && tick % 5 == 0)
                {
                    await self.loadChart(for: sym, timeframe: .intraday, force: true, silent: true)
                }

                tick += 1
                let delaySeconds = active ? 3 : 20
                try? await Task.sleep(for: .seconds(delaySeconds))
            }
            await MainActor.run { [weak self] in
                self?.isLivePolling = false
            }
        }
    }

    private func refreshLiveQuotesOnly() async {
        guard !holdings.isEmpty, marketConfig.isConfigured else { return }
        do {
            let token = try await resolveValidBearerToken()
            let symbols = holdings.map(\.symbol)
            let freshQuotes = try await mcpClient.fetchLiveQuotes(
                config: marketConfig,
                symbols: symbols,
                bearerToken: token
            )
            guard !freshQuotes.isEmpty else { return }
            let result = LongbridgeResponseParser.applyLiveQuotes(to: holdings, quotes: freshQuotes)
            holdings = result.holdings
            holdingsSummaries = result.summaries
            marketUpdatedAt = Date()

            let changed = result.tickDirections.filter { $0.value != 0 }
            if !changed.isEmpty {
                priceTickDirection = changed
                tickClearTask?.cancel()
                tickClearTask = Task { [weak self] in
                    try? await Task.sleep(for: .milliseconds(900))
                    guard !Task.isCancelled else { return }
                    await MainActor.run {
                        self?.priceTickDirection = [:]
                    }
                }
            }
        } catch MCPClientError.unauthorized {
            if let existing = oauthTokenSet,
                let refreshed = try? await oauthClient.refresh(tokenSet: existing)
            {
                if accessesSystemServices {
                    MCPOAuthTokenStore.save(refreshed)
                }
                oauthTokenSet = refreshed
            }
        } catch {
            // Silently ignore transient live tick failures so UI never flickers
        }
    }

    func refreshHoldings() async {
        await refreshMarket(silent: false)
    }

    func refreshMarket(silent: Bool = false) async {
        guard marketConfig.isConfigured else {
            if !silent {
                marketError = l10n.marketNeedConfigError
            }
            return
        }
        if !silent {
            isLoadingMarket = true
            marketError = nil
        }
        defer {
            if !silent {
                isLoadingMarket = false
            }
        }

        do {
            let token = try await resolveValidBearerToken()
            let result = try await mcpClient.fetchHoldingsSnapshot(
                config: marketConfig,
                bearerToken: token,
                cachedStaticInfos: staticInfoCache
            )
            applySnapshot(result)
        } catch MCPClientError.unauthorized {
            if let existing = oauthTokenSet {
                do {
                    let refreshed = try await oauthClient.refresh(tokenSet: existing)
                    if accessesSystemServices {
                        MCPOAuthTokenStore.save(refreshed)
                    }
                    oauthTokenSet = refreshed
                    let retry = try await mcpClient.fetchHoldingsSnapshot(
                        config: marketConfig,
                        bearerToken: refreshed.accessToken,
                        cachedStaticInfos: staticInfoCache
                    )
                    applySnapshot(retry)
                    return
                } catch {
                    marketError = l10n.reconnectNeeded
                    return
                }
            }
            marketError = l10n.reconnectNeeded
        } catch {
            marketError = error.localizedDescription
        }
    }

    private func applySnapshot(_ result: HoldingsSnapshot) {
        holdings = result.holdings
        holdingsSummaries = result.summaries
        sessions = result.sessions
        staticInfoCache.merge(result.staticInfos) { _, new in new }
        if let current = selectedHoldingsCurrency,
            result.summaries.contains(where: { $0.currency == current })
        {
            // keep current selection
        } else {
            selectedHoldingsCurrency = result.summaries.first?.currency
        }
        marketUpdatedAt = result.fetchedAt
    }

    func refreshMenuBarDisplay(at now: Date = Date()) {
        let snap = EarningsCalculator.calculate(config: salaryConfig, at: now)
        let c = salaryConfig.currency

        menuBarPrefix = l10n.menuBarPrefix(for: salaryConfig.menuBarMode) ?? ""

        if let hint = menuBarHint, !hint.isEmpty {
            menuBarPrefix = ""
            menuBarText = hint
            menuBarBadge = MenuBarBadgeRenderer.renderImage(
                customImage: customLogoImage,
                logoAssetName: resolvedLogo?.assetName,
                accentHex: activeAccentHex,
                size: 15
            )
            onStatusBarUpdate?()
            return
        }

        switch salaryConfig.menuBarMode {
        case .iconOnly:
            menuBarText = salaryConfig.privacyMasked ? "••••" : ""
        case .today:
            menuBarText = salaryConfig.privacyMasked ? c.masked() : c.format(snap.todayEarned)
        case .month:
            menuBarText = salaryConfig.privacyMasked ? c.masked() : c.format(snap.monthEarned)
        case .year:
            menuBarText = salaryConfig.privacyMasked ? c.masked() : c.format(snap.yearEarned)
        case .total:
            menuBarText = salaryConfig.privacyMasked ? c.masked() : c.format(snap.totalEarned)
        }

        menuBarBadge = MenuBarBadgeRenderer.renderImage(
            customImage: customLogoImage,
            logoAssetName: resolvedLogo?.assetName,
            accentHex: activeAccentHex,
            size: 15
        )
        onStatusBarUpdate?()
    }

    func handleSystemWakeOrDayChange(at now: Date = Date(), calendar: Calendar = .current) {
        hintTask?.cancel()
        hintTask = nil
        menuBarHint = nil
        evaluateGoalMilestones(at: now, calendar: calendar)
        refreshMenuBarDisplay(at: now)
        guard isHoldingsViewVisible && isOAuthConnected else { return }
        if let onWakeHoldingsRefresh {
            onWakeHoldingsRefresh()
        } else {
            startHoldingsPollingLoop(immediateRefresh: true)
        }
    }

    private func startSystemLifecycleObservers(
        workspaceCenter: NotificationCenter?,
        calendarCenter: NotificationCenter?
    ) {
        let effectiveWorkspace =
            workspaceCenter ?? (accessesSystemServices ? NSWorkspace.shared.notificationCenter : nil)
        let effectiveCalendar = calendarCenter ?? (accessesSystemServices ? NotificationCenter.default : nil)

        if let effectiveWorkspace {
            let token = effectiveWorkspace.addObserver(
                forName: NSWorkspace.didWakeNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.handleSystemWakeOrDayChange()
                }
            }
            lifecycleObservers.append((effectiveWorkspace, token))
        }

        if let effectiveCalendar {
            let token = effectiveCalendar.addObserver(
                forName: .NSCalendarDayChanged,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.handleSystemWakeOrDayChange()
                }
            }
            lifecycleObservers.append((effectiveCalendar, token))
        }
    }

    private func startTicker() {
        tickerTask?.cancel()
        tickerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                await MainActor.run {
                    self?.evaluateGoalMilestones()
                    self?.refreshMenuBarDisplay()
                }
            }
        }
    }

    private func saveSalaryConfig() {
        guard enablePersistence else { return }
        if let data = try? JSONEncoder().encode(salaryConfig) {
            defaults.set(data, forKey: salaryConfigKey)
        }
    }

    private func saveMarketConfig() {
        guard enablePersistence else { return }
        if let data = try? JSONEncoder().encode(marketConfig) {
            defaults.set(data, forKey: marketConfigKey)
        }
    }

    private static func cleanNumberText(_ value: Double) -> String {
        if abs(value.rounded() - value) < 0.0001 {
            return String(Int64(value.rounded()))
        }
        return String(format: "%.2f", value)
            .replacingOccurrences(of: #"0+$"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"\.$"#, with: "", options: .regularExpression)
    }

    private static func customLogoFileURL() -> URL? {
        guard let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        else {
            return nil
        }
        let dir = appSupport.appendingPathComponent("Cashflow", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("custom-logo.png")
    }

    private func saveCustomLogo(_ image: NSImage) {
        guard accessesSystemServices,
            let fileURL = Self.customLogoFileURL(),
            let tiff = image.tiffRepresentation,
            let rep = NSBitmapImageRep(data: tiff),
            let png = rep.representation(using: .png, properties: [:])
        else {
            return
        }
        try? png.write(to: fileURL, options: .atomic)
    }

    private static func loadCustomLogo() -> NSImage? {
        guard let fileURL = customLogoFileURL(),
            FileManager.default.fileExists(atPath: fileURL.path)
        else {
            return nil
        }
        return NSImage(contentsOf: fileURL)
    }
}
