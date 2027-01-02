import XCTest

@testable import CashflowCore

final class CashflowCoreTests: XCTestCase {
    private func makeUTCDate(
        _ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0, _ second: Int = 0
    ) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        return cal.date(
            from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute, second: second))!
    }

    func testContinuousEarnings15Months() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!

        let config = SalaryConfig(
            monthlySalary: 30_000,
            salaryMonths: 15,
            initialAmount: 1_000,
            currency: .cny,
            startMode: .today
        )

        let now = makeUTCDate(2026, 12, 30, 12, 0, 0)
        let snap = EarningsCalculator.calculate(config: config, at: now, calendar: cal)

        XCTAssertEqual(snap.annualTotal, 450_000, accuracy: 0.001)
        let expectedPerDay = 450_000.0 / 365.0
        XCTAssertEqual(snap.todayEarned, expectedPerDay / 2.0, accuracy: 0.01)
        XCTAssertEqual(snap.totalEarned, 1_000.0 + expectedPerDay / 2.0, accuracy: 0.01)
        XCTAssertEqual(snap.perHour, expectedPerDay / 24.0, accuracy: 0.001)
    }

    func testDecimalMonthsAndCustomStart() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!

        let start = makeUTCDate(2026, 12, 30, 0, 0, 0)
        let now = makeUTCDate(2026, 12, 30, 1, 0, 0)
        let config = SalaryConfig(
            monthlySalary: 20_000,
            salaryMonths: 14.5,
            initialAmount: 0,
            startMode: .custom,
            customStartDate: start
        )

        let snap = EarningsCalculator.calculate(config: config, at: now, calendar: cal)
        XCTAssertEqual(snap.annualTotal, 290_000, accuracy: 0.001)
        XCTAssertEqual(snap.totalEarned, snap.perHour, accuracy: 0.001)
        XCTAssertEqual(config.formattedMonths, "14.5")
    }

    func testNegativeAndZeroSafety() {
        let config = SalaryConfig(monthlySalary: -5_000, salaryMonths: 12, initialAmount: -100)
        let snap = EarningsCalculator.calculate(config: config)
        XCTAssertEqual(snap.annualTotal, 0)
        XCTAssertEqual(snap.totalEarned, 0)
        XCTAssertEqual(snap.perSecond, 0)
    }

    func testCurrencyFormattingAndMasking() {
        XCTAssertEqual(CurrencyOption.cny.format(12345.67), "¥12,345.67")
        XCTAssertEqual(CurrencyOption.usd.format(99.5), "$99.50")
        XCTAssertEqual(CurrencyOption.hkd.format(421.6), "HK$421.60")
        XCTAssertEqual(CurrencyOption.jpy.format(12345.8), "¥12,346")
        XCTAssertEqual(CurrencyOption.cny.masked(), "¥ ••••")
    }

    func testBackwardCompatibleSalaryConfigDecode() throws {
        let legacyJSON = """
            {
              "companyName": "字节跳动",
              "monthlySalary": 30000,
              "salaryMonths": 15,
              "initialAmount": 0,
              "currency": "CNY",
              "startMode": "month",
              "customStartDate": 757296000,
              "menuBarMode": "total",
              "appearance": "system",
              "privacyMasked": false
            }
            """.data(using: .utf8)!

        let decoded = try JSONDecoder().decode(SalaryConfig.self, from: legacyJSON)
        XCTAssertEqual(decoded.companyName, "字节跳动")
        XCTAssertEqual(decoded.monthlySalary, 30000)
        XCTAssertEqual(decoded.language, .system)
        XCTAssertNil(decoded.paydayDay)
        XCTAssertTrue(decoded.goals.isEmpty)
    }

    func testLocalizationZHAndEN() {
        XCTAssertEqual(LanguagePreference.zhHans.resolved(preferredLanguages: ["en-US"]), .zhHans)
        XCTAssertEqual(LanguagePreference.en.resolved(preferredLanguages: ["zh-Hans-CN"]), .en)
        XCTAssertEqual(LanguagePreference.system.resolved(preferredLanguages: ["zh-Hans-CN"]), .zhHans)
        XCTAssertEqual(LanguagePreference.system.resolved(preferredLanguages: ["en-US"]), .en)

        let zh = L10n(.zhHans)
        let en = L10n(.en)
        XCTAssertEqual(zh.tabSalary, "薪资")
        XCTAssertEqual(en.tabSalary, "Salary")
        XCTAssertEqual(zh.tabMarket, "持仓")
        XCTAssertEqual(en.tabMarket, "Holdings")
        XCTAssertEqual(zh.monthsPill("15"), "15 薪")
        XCTAssertEqual(en.monthsPill("15"), "15 mo")
        XCTAssertEqual(zh.sessionStatus("Pre-Market"), "盘前")
        XCTAssertEqual(en.sessionStatus("Pre-Market"), "Pre")
        XCTAssertEqual(zh.onboardingCTA, "开始计时")
        XCTAssertEqual(en.onboardingCTA, "Start Tracking")
        XCTAssertEqual(zh.connectedLatency(142), "已连接 · 142ms")
        XCTAssertEqual(en.connectedLatency(142), "Connected · 142ms")

        XCTAssertEqual(zh.periodTabName(.total), "总计")
        XCTAssertEqual(en.periodTabName(.total), "Total")
        XCTAssertEqual(zh.menuBarPrefix(for: .today), "今日")
        XCTAssertEqual(zh.menuBarPrefix(for: .month), "本月")
        XCTAssertEqual(zh.menuBarPrefix(for: .year), "今年")
        XCTAssertEqual(zh.menuBarPrefix(for: .total), "总计")
        XCTAssertNil(zh.menuBarPrefix(for: .iconOnly))
        XCTAssertEqual(en.menuBarPrefix(for: .today), "Today")
        XCTAssertEqual(en.menuBarPrefix(for: .month), "Month")
        XCTAssertEqual(en.menuBarPrefix(for: .year), "Year")
        XCTAssertEqual(en.menuBarPrefix(for: .total), "Total")
        XCTAssertNil(en.menuBarPrefix(for: .iconOnly))
        XCTAssertEqual(zh.menuBarModeName(.today), "今日")
        XCTAssertEqual(en.menuBarModeName(.iconOnly), "Icon Only")
    }

    func testFormatPartsAndTodayProgressAndSymbolTags() {
        let cnyParts = CurrencyOption.cny.formatParts(39346.26)
        XCTAssertEqual(cnyParts.symbol, "¥")
        XCTAssertEqual(cnyParts.integerPart, "39,346")
        XCTAssertEqual(cnyParts.fractionPart, ".26")

        let jpyParts = CurrencyOption.jpy.formatParts(12345.7)
        XCTAssertEqual(jpyParts.symbol, "¥")
        XCTAssertEqual(jpyParts.integerPart, "12,346")
        XCTAssertEqual(jpyParts.fractionPart, "")

        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let noon = makeUTCDate(2026, 12, 30, 12, 0, 0)
        let snap = EarningsCalculator.calculate(
            config: SalaryConfig(monthlySalary: 30_000, salaryMonths: 15, startMode: .today),
            at: noon,
            calendar: cal
        )
        XCTAssertEqual(snap.todayProgress, 0.5, accuracy: 0.0001)
    }

    func testCompanyLogoLibraryHas20CompaniesAndMatchingWorks() {
        XCTAssertEqual(CompanyLogoLibrary.all.count, 20)
        XCTAssertEqual(CompanyLogoLibrary.match(companyName: "字节跳动")?.id, "bytedance")
        XCTAssertEqual(CompanyLogoLibrary.match(companyName: "ByteDance Inc")?.id, "bytedance")
        XCTAssertEqual(CompanyLogoLibrary.match(companyName: "阿里云")?.id, "alibaba")
        XCTAssertEqual(CompanyLogoLibrary.match(companyName: "哔哩哔哩")?.id, "bilibili")
        XCTAssertEqual(CompanyLogoLibrary.match(companyName: "B站")?.id, "bilibili")
        XCTAssertEqual(CompanyLogoLibrary.match(companyName: "小红书")?.id, "xiaohongshu")
        XCTAssertEqual(CompanyLogoLibrary.match(companyName: "Google")?.id, "google")
        XCTAssertEqual(CompanyLogoLibrary.match(companyName: "Apple")?.id, "apple")
        XCTAssertNil(CompanyLogoLibrary.match(companyName: "我自己的独立工作室"))
    }

    func testMCPReadOnlyPolicyAllowsOnlyPublicTools() {
        let allowed = [
            "stock_positions",
            "quote",
            "calc_indexes",
            "market_status",
            "static_info",
            "intraday",
            "candlesticks",
        ]
        for tool in allowed {
            XCTAssertTrue(MCPReadOnlyPolicy.isAllowed(toolName: tool), "Must allow \(tool)")
        }

        let forbidden = [
            "account_balance",
            "submit_order",
            "cancel_order",
            "watchlist",
            "bank_cards",
            "deposits",
            "withdrawals",
            "cash_flow",
            "fund_positions",
        ]
        for tool in forbidden {
            XCTAssertFalse(MCPReadOnlyPolicy.isAllowed(toolName: tool), "Must block \(tool)")
        }
    }

    func testLongbridgeStockPositionsAndHoldingsAggregation() throws {
        let posJSON = """
            {
              "list": [
                {
                  "account_channel": null,
                  "stock_info": [
                    {"symbol":"AAPL.US","symbol_name":"Apple","quantity":"10","available_quantity":"10","currency":"USD","cost_price":"190.00","market":"US"},
                    {"symbol":"SPY.US","symbol_name":"SPDR S&P 500","quantity":"2.5","available_quantity":"2.5","currency":"USD","cost_price":"500.00","market":"US"},
                    {"symbol":"700.HK","symbol_name":"Tencent","quantity":"100","available_quantity":"100","currency":"HKD","cost_price":"300.00","market":"HK"},
                    {"symbol":"CLOSED.US","symbol_name":"Closed","quantity":"0","available_quantity":"0","currency":"USD","cost_price":"10.00","market":"US"}
                  ]
                }
              ]
            }
            """.data(using: .utf8)!

        let positions = try LongbridgeResponseParser.parseStockPositions(json: posJSON)
        XCTAssertEqual(positions.count, 3)  // zero-quantity CLOSED.US filtered out

        let quotes = [
            MarketQuote(symbol: "AAPL.US", lastDone: 210.0, prevClose: 205.0, changeValue: 5.0, changeRate: 2.44),
            MarketQuote(symbol: "SPY.US", lastDone: 520.0, prevClose: 522.0, changeValue: -2.0, changeRate: -0.38),
            MarketQuote(symbol: "700.HK", lastDone: 350.0, prevClose: 340.0, changeValue: 10.0, changeRate: 2.94),
        ]
        let staticInfos: [String: StockStaticInfo] = [
            "AAPL.US": StockStaticInfo(
                symbol: "AAPL.US", nameCN: "苹果", nameEN: "Apple", exchange: "NASD", currency: "USD"),
            "700.HK": StockStaticInfo(
                symbol: "700.HK", nameCN: "腾讯控股", nameEN: "Tencent", exchange: "SEHK", currency: "HKD"),
        ]

        let (holdings, summaries) = LongbridgeResponseParser.buildHoldings(
            positions: positions,
            quotes: quotes,
            staticInfos: staticInfos
        )

        // Sorted descending by marketValue: 700.HK (35,000) > AAPL.US (2,100) > SPY.US (1,300)
        XCTAssertEqual(holdings.map(\.symbol), ["700.HK", "AAPL.US", "SPY.US"])
        XCTAssertEqual(holdings[1].localizedName(in: .zhHans), "苹果")
        XCTAssertEqual(holdings[1].marketValue, 2100.0, accuracy: 0.01)
        XCTAssertEqual(holdings[1].costBasis, 1900.0, accuracy: 0.01)
        XCTAssertEqual(holdings[1].unrealizedPnL, 200.0, accuracy: 0.01)
        XCTAssertEqual(holdings[1].todayPnL, 50.0, accuracy: 0.01)
        XCTAssertEqual(holdings[2].formattedQuantity(maxDecimals: 2), "2.5")
        XCTAssertEqual(holdings[1].formattedQuantity(maxDecimals: 2), "10")

        XCTAssertEqual(summaries.count, 2)
        let hkd = summaries.first { $0.currency == "HKD" }!
        let usd = summaries.first { $0.currency == "USD" }!
        XCTAssertEqual(hkd.totalMarketValue, 35000.0, accuracy: 0.01)
        XCTAssertEqual(hkd.count, 1)
        XCTAssertEqual(usd.totalMarketValue, 3400.0, accuracy: 0.01)
        XCTAssertEqual(usd.totalCostBasis, 3150.0, accuracy: 0.01)
        XCTAssertEqual(usd.totalUnrealizedPnL, 250.0, accuracy: 0.01)
        XCTAssertEqual(usd.totalTodayPnL, 45.0, accuracy: 0.01)  // +50 - 5
        XCTAssertEqual(usd.count, 2)
    }

    func testMCPClientRejectsForbiddenToolBeforeTransport() async {
        let client = MCPClient()
        let config = MarketConfig(enabled: true, transport: .http, endpointURL: "http://127.0.0.1:9999/mcp")
        do {
            _ = try await client.callTool(config: config, toolName: "account_balance", arguments: [:])
            XCTFail("Expected blockedNonPublicTool error")
        } catch let error as MCPClientError {
            XCTAssertEqual(error, .blockedNonPublicTool("account_balance"))
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testLongbridgeResponseParserMatchesLiveSchema() throws {
        let quoteJSON = """
            [
              {
                "symbol": "QQQ.US",
                "last_done": "676",
                "prev_close": "678.67",
                "timestamp": "2026-12-30T03:59:59-05:00",
                "pre_market": {
                  "last_done": "677.75",
                  "timestamp": "2026-12-30T08:55:00-05:00"
                },
                "post_market": {
                  "last_done": "675.381",
                  "timestamp": "2026-12-29T19:59:59-05:00"
                }
              },
              {
                "symbol": "700.HK",
                "last_done": "352.8",
                "prev_close": "348.2",
                "timestamp": "2026-12-30T16:08:47+08:00"
              }
            ]
            """.data(using: .utf8)!

        let calcJSON = """
            [
              {"symbol": "QQQ.US", "last_done": "676.000", "change_rate": "-0.39", "change_value": "-2.6700"},
              {"symbol": "700.HK", "last_done": "352.800", "change_rate": "1.32", "change_value": "4.600"}
            ]
            """.data(using: .utf8)!

        let quotes = try LongbridgeResponseParser.parseQuotes(quoteJSON: quoteJSON, calcIndexesJSON: calcJSON)
        XCTAssertEqual(quotes.count, 2)

        XCTAssertEqual(quotes[0].symbol, "QQQ.US")
        XCTAssertEqual(quotes[0].lastDone, 676.0, accuracy: 0.001)
        XCTAssertEqual(quotes[0].changeRate, -0.39, accuracy: 0.001)
        XCTAssertEqual(quotes[0].extendedSessionLabel, "盘前")
        XCTAssertEqual(quotes[0].extendedPrice ?? 0, 677.75, accuracy: 0.001)
        XCTAssertFalse(quotes[0].isUp)

        XCTAssertEqual(quotes[1].symbol, "700.HK")
        XCTAssertEqual(quotes[1].currencyPrefix, "HK$")
        XCTAssertEqual(quotes[1].changeRate, 1.32, accuracy: 0.001)
        XCTAssertTrue(quotes[1].isUp)

        let statusJSON = """
            {
              "market_time": [
                {"market": "US", "trade_status": "Pre-Market", "timestamp": "2026-12-30T08:55:02-05:00"},
                {"market": "HK", "trade_status": "Closed", "timestamp": "2026-12-30T21:55:02+08:00"}
              ]
            }
            """.data(using: .utf8)!

        let sessions = try LongbridgeResponseParser.parseMarketStatus(json: statusJSON)
        XCTAssertEqual(sessions.count, 2)
        XCTAssertEqual(sessions[0].shortStatusLabel, "盘前")
        XCTAssertTrue(sessions[0].isActiveSession)
        XCTAssertEqual(sessions[1].shortStatusLabel, "休市")
        XCTAssertFalse(sessions[1].isActiveSession)
    }

    func testPKCES256MatchesRFC7636Vector() {
        // RFC 7636 Appendix B official test vector
        let verifier = "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk"
        let expectedChallenge = "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM"
        XCTAssertEqual(PKCEPair.challenge(for: verifier), expectedChallenge)
    }

    func testParseLongbridgeOAuthDiscoveryMetadata() throws {
        let header = #"Bearer resource_metadata="https://mcp.longbridge.com/.well-known/oauth-protected-resource""#
        XCTAssertEqual(
            MCPOAuthDiscovery.parseResourceMetadataURL(from: header)?.absoluteString,
            "https://mcp.longbridge.com/.well-known/oauth-protected-resource"
        )

        let asJSON = """
            {
              "issuer": "https://mcp.longbridge.com",
              "authorization_endpoint": "https://mcp.longbridge.com/oauth2/authorize",
              "token_endpoint": "https://mcp.longbridge.com/oauth2/token",
              "revocation_endpoint": "https://mcp.longbridge.com/oauth2/revoke",
              "registration_endpoint": "https://openapi.longbridge.com/oauth2/register",
              "scopes_supported": ["4","6","10","11"],
              "code_challenge_methods_supported": ["S256","plain"]
            }
            """.data(using: .utf8)!

        let meta = try JSONDecoder().decode(MCPAuthorizationServerMetadata.self, from: asJSON)
        XCTAssertEqual(meta.issuer, "https://mcp.longbridge.com")
        XCTAssertEqual(meta.authorizationEndpoint, "https://mcp.longbridge.com/oauth2/authorize")
        XCTAssertEqual(meta.registrationEndpoint, "https://openapi.longbridge.com/oauth2/register")
    }

    func testMarketConfigBackwardCompatibleDecode() throws {
        let legacyJSON = """
            {
              "enabled": true,
              "connectionMode": "ibkrOAuth",
              "transport": "http",
              "command": "",
              "arguments": [],
              "endpointURL": "http://127.0.0.1:8787/mcp",
              "providerKind": "longbridge",
              "symbols": ["QQQ.US"]
            }
            """.data(using: .utf8)!

        let decoded = try JSONDecoder().decode(MarketConfig.self, from: legacyJSON)
        XCTAssertEqual(decoded.connectionMode, .longbridgeOAuth)
        XCTAssertEqual(decoded.longbridgeRegion, .global)
        XCTAssertEqual(decoded.effectiveHTTPURL, "https://mcp.longbridge.com")
        XCTAssertEqual(decoded.symbols, ["QQQ.US"])
    }

    func testLoopbackCallbackServerReceivesCode() async throws {
        let server = LoopbackCallbackServer(language: .en)
        try await server.start()
        let port = server.port
        XCTAssertGreaterThan(port, 0)

        let waitTask = Task {
            try await server.waitForCode(expectedState: "state-123", timeoutSeconds: 5)
        }

        try await Task.sleep(for: .milliseconds(80))
        let callbackURL = URL(string: "http://127.0.0.1:\(port)/callback?code=auth-xyz&state=state-123")!
        let (data, resp) = try await URLSession.shared.data(from: callbackURL)
        let http = resp as? HTTPURLResponse
        XCTAssertEqual(http?.statusCode, 200)
        XCTAssertTrue(String(data: data, encoding: .utf8)?.contains("Cashflow Connected") == true)

        let code = try await waitTask.value
        XCTAssertEqual(code, "auth-xyz")
    }

    func testLoopbackCallbackServerRejectsBadState() async throws {
        let server = LoopbackCallbackServer(language: .zhHans)
        try await server.start()
        let port = server.port

        let waitTask = Task {
            try await server.waitForCode(expectedState: "expected-state", timeoutSeconds: 5)
        }

        try await Task.sleep(for: .milliseconds(80))
        let badURL = URL(string: "http://127.0.0.1:\(port)/callback?code=auth-xyz&state=wrong-state")!
        _ = try? await URLSession.shared.data(from: badURL)

        do {
            _ = try await waitTask.value
            XCTFail("Expected callbackInvalidState")
        } catch let err as MCPOAuthError {
            XCTAssertEqual(err, .callbackInvalidState)
        }
    }

    func testYearAndTotalHorizonsAndLeapYearProgress() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!

        // 2026 (non-leap, 365 days), mid-year July 2, 12:00 UTC -> 182.5 days elapsed
        let mid2026 = makeUTCDate(2026, 7, 2, 12, 0, 0)
        let config2026 = SalaryConfig(
            monthlySalary: 30_000,
            salaryMonths: 12,
            initialAmount: 500_000,
            currency: .cny,
            startMode: .year
        )
        let snap2026 = EarningsCalculator.calculate(config: config2026, at: mid2026, calendar: cal)
        XCTAssertEqual(snap2026.yearProgress, 0.5, accuracy: 0.0005)
        XCTAssertEqual(snap2026.yearEarned, 180_000, accuracy: 1.0)
        XCTAssertEqual(snap2026.cumulativeNewEarned, 180_000, accuracy: 1.0)
        XCTAssertEqual(snap2026.totalEarned, 680_000, accuracy: 1.0)
        XCTAssertEqual(snap2026.perMonthAverage, 30_000, accuracy: 0.01)
        XCTAssertEqual(snap2026.amount(for: .year), snap2026.yearEarned, accuracy: 0.001)
        XCTAssertEqual(snap2026.amount(for: .total), snap2026.totalEarned, accuracy: 0.001)
        XCTAssertEqual(snap2026.progress(for: .total), 180_000.0 / 680_000.0, accuracy: 0.001)

        // 2024 (leap year, 366 days), Jan 1 00:00 -> July 2 00:00 = 183 days = exactly 50%
        let mid2024 = makeUTCDate(2024, 7, 2, 0, 0, 0)
        let snap2024 = EarningsCalculator.calculate(config: config2026, at: mid2024, calendar: cal)
        XCTAssertEqual(snap2024.yearProgress, 0.5, accuracy: 0.0005)

        // Verify monthProgress on Dec 16 12:00 UTC (15.5 / 31 = 0.5)
        let midDec = makeUTCDate(2026, 12, 16, 12, 0, 0)
        let snapDec = EarningsCalculator.calculate(config: config2026, at: midDec, calendar: cal)
        XCTAssertEqual(snapDec.monthProgress, 0.5, accuracy: 0.0005)

        // All 5 menu bar modes exist
        XCTAssertEqual(MenuBarDisplayMode.allCases.count, 5)
    }

    func testLongbridgeStaticInfoAndIntradayParsers() throws {
        let staticJSON = """
            [{"symbol":"AAPL.US","name_cn":"苹果","name_en":"Apple","exchange":"NASD","currency":"USD"}]
            """.data(using: .utf8)!
        let infos = try LongbridgeResponseParser.parseStaticInfo(json: staticJSON)
        XCTAssertEqual(infos["AAPL.US"]?.nameCN, "苹果")
        XCTAssertEqual(infos["AAPL.US"]?.exchange, "NASD")

        let quoteJSON = """
            [{"symbol":"AAPL.US","last_done":"341.41","prev_close":"343.40","open":"344.31","high":"345.18","low":"341.41"}]
            """.data(using: .utf8)!
        let calcJSON = """
            [{"symbol":"AAPL.US","last_done":"341.410","change_rate":"-0.58","ytd_change_rate":"26.02","change_value":"-1.9900"}]
            """.data(using: .utf8)!
        let enriched = try LongbridgeResponseParser.parseQuotes(
            quoteJSON: quoteJSON, calcIndexesJSON: calcJSON, staticInfos: infos)
        XCTAssertEqual(enriched.first?.nameCN, "苹果")
        XCTAssertEqual(enriched.first?.exchange, "NASD")
        XCTAssertEqual(enriched.first?.ytdChangeRate ?? 0, 26.02, accuracy: 0.01)
        XCTAssertEqual(enriched.first?.openPrice ?? 0, 344.31, accuracy: 0.01)

        let intradayJSON = """
            [{"price":"677.26","avg_price":"677.05","volume":"1200","timestamp":"2026-12-30T09:30:00-05:00"},{"price":"678.10","avg_price":"677.45","volume":"2400","timestamp":"2026-12-30T09:31:00-05:00"}]
            """.data(using: .utf8)!
        let pts = try LongbridgeResponseParser.parseIntraday(json: intradayJSON)
        XCTAssertEqual(pts.count, 2)
        XCTAssertEqual(pts[1].price, 678.10, accuracy: 0.001)
        XCTAssertEqual(pts[1].avgPrice ?? 0, 677.45, accuracy: 0.001)
        XCTAssertEqual(pts[1].volume ?? 0, 2400, accuracy: 0.1)
    }

    func testCandlesticksAndLiveQuoteUpdates() throws {
        let candleJSON = """
            [
              {"timestamp":"2026-12-29T00:00:00-05:00","open":"220.0","high":"225.5","low":"219.2","close":"224.8","volume":"1500000"},
              {"timestamp":"2026-12-30T00:00:00-05:00","open":"225.0","high":"226.1","low":"222.0","close":"223.4","volume":"1100000"}
            ]
            """.data(using: .utf8)!
        let bars = try LongbridgeResponseParser.parseCandlesticks(json: candleJSON)
        XCTAssertEqual(bars.count, 2)
        XCTAssertTrue(bars[0].isUp)
        XCTAssertFalse(bars[1].isUp)
        XCTAssertEqual(bars[0].high, 225.5, accuracy: 0.001)
        XCTAssertEqual(bars[1].volume, 1_100_000, accuracy: 1.0)

        let existing = [
            HoldingItem(
                symbol: "AAPL.US", nameCN: "苹果", nameEN: "Apple",
                currency: "USD", market: "US", quantity: 10, costPrice: 200.0,
                lastDone: 220.0, prevClose: 218.0, changeValue: 2.0, changeRate: 0.92,
                ytdChangeRate: 18.0
            ),
            HoldingItem(
                symbol: "MSFT.US", nameCN: "微软", nameEN: "Microsoft",
                currency: "USD", market: "US", quantity: 5, costPrice: 400.0,
                lastDone: 420.0, prevClose: 421.0, changeValue: -1.0, changeRate: -0.24
            ),
        ]
        let liveQuotes = [
            MarketQuote(symbol: "AAPL.US", lastDone: 225.0, prevClose: 218.0, changeValue: 7.0, changeRate: 3.21),
            MarketQuote(symbol: "MSFT.US", lastDone: 418.0, prevClose: 421.0, changeValue: -3.0, changeRate: -0.71),
        ]
        let res = LongbridgeResponseParser.applyLiveQuotes(to: existing, quotes: liveQuotes)
        XCTAssertEqual(res.tickDirections["AAPL.US"], 1)
        XCTAssertEqual(res.tickDirections["MSFT.US"], -1)
        let aapl = res.holdings.first { $0.symbol == "AAPL.US" }!
        XCTAssertEqual(aapl.nameCN, "苹果")  // preserves static name
        XCTAssertEqual(aapl.ytdChangeRate ?? 0, 18.0, accuracy: 0.01)  // preserves YTD
        XCTAssertEqual(aapl.marketValue, 2250.0, accuracy: 0.01)
        XCTAssertEqual(aapl.unrealizedPnL, 250.0, accuracy: 0.01)
        XCTAssertEqual(res.summaries.first?.totalMarketValue ?? 0, 4340.0, accuracy: 0.01)
    }

    func testChartEnvelopesErrorHandlingAndBarToIntradayFallback() throws {
        // Wrapped intraday envelope
        let wrappedIntraday = """
            {"lines":[{"price":"460.0","avg_price":"460.0","volume":"100","timestamp":"2026-12-30T09:30:00-05:00"},{"price":"462.0","avg_price":"461.2","volume":"200","timestamp":"2026-12-30T09:31:00-05:00"}]}
            """.data(using: .utf8)!
        let parsedIntraday = try LongbridgeResponseParser.parseIntraday(json: wrappedIntraday)
        XCTAssertEqual(parsedIntraday.count, 2)
        XCTAssertEqual(parsedIntraday[1].price, 462.0, accuracy: 0.001)

        // Wrapped candlesticks envelope
        let wrappedCandles = """
            {"candlesticks":[{"open":"460","high":"463","low":"459","close":"462","volume":"300","timestamp":"2026-12-30T09:30:00-05:00"}]}
            """.data(using: .utf8)!
        let parsedBars = try LongbridgeResponseParser.parseCandlesticks(json: wrappedCandles)
        XCTAssertEqual(parsedBars.count, 1)
        XCTAssertEqual(parsedBars[0].close, 462.0, accuracy: 0.001)

        // Longbridge reauth error envelope -> unauthorized
        let reauthJSON = """
            {"error_code":1001,"error_reason":"scope_missing","recoverable":"reauth"}
            """.data(using: .utf8)!
        XCTAssertThrowsError(try LongbridgeResponseParser.parseIntraday(json: reauthJSON)) { error in
            XCTAssertEqual(error as? MCPClientError, .unauthorized)
        }

        // Longbridge non-auth error envelope -> protocolError
        let noDataJSON = """
            {"error_code":2001,"error_reason":"no_data","recoverable":"none"}
            """.data(using: .utf8)!
        XCTAssertThrowsError(try LongbridgeResponseParser.parseCandlesticks(json: noDataJSON)) { error in
            XCTAssertEqual(error as? MCPClientError, .protocolError("no_data"))
        }

        // 5m bars -> intraday VWAP fallback conversion
        let bars = [
            // typical = 101
            CandleBar(timestamp: "2026-12-30T09:30:00-05:00", open: 100, high: 103, low: 99, close: 101, volume: 100),
            // typical = 103
            CandleBar(timestamp: "2026-12-30T09:35:00-05:00", open: 101, high: 105, low: 101, close: 103, volume: 300),
        ]
        let fallbackPts = LongbridgeResponseParser.intradayPoints(from: bars)
        XCTAssertEqual(fallbackPts.count, 2)
        XCTAssertEqual(fallbackPts[0].avgPrice ?? 0, 101.0, accuracy: 0.001)
        XCTAssertEqual(fallbackPts[1].avgPrice ?? 0, 102.5, accuracy: 0.001)  // (101*100 + 103*300)/400
    }

    func testMCPClientRejectsInvalidHTTPEndpointBeforeNetwork() async {
        let client = MCPClient()
        let config = MarketConfig(
            enabled: true, connectionMode: .custom, transport: .http, endpointURL: "not-a-url")
        do {
            _ = try await client.callTool(config: config, toolName: "quote", arguments: ["symbols": ["AAPL.US"]])
            XCTFail("Expected invalidEndpoint")
        } catch let error as MCPClientError {
            XCTAssertEqual(error, .invalidEndpoint("not-a-url"))
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testMCPClientRejectsEmptyStdioCommandBeforeLaunch() async {
        let client = MCPClient()
        let config = MarketConfig(
            enabled: true, connectionMode: .custom, transport: .stdio, command: "   ")
        do {
            _ = try await client.callTool(config: config, toolName: "quote", arguments: [:])
            XCTFail("Expected notConfigured")
        } catch let error as MCPClientError {
            XCTAssertEqual(error, .notConfigured("MCP 命令为空"))
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testFetchLiveQuotesReturnsEmptyWithoutNetworkWhenNoSymbols() async throws {
        let client = MCPClient()
        let config = MarketConfig(enabled: true, transport: .http, endpointURL: "http://127.0.0.1:9/mcp")
        let quotes = try await client.fetchLiveQuotes(config: config, symbols: ["  ", ""])
        XCTAssertTrue(quotes.isEmpty)
    }

    func testChartTimeframeCacheAndCandleMetadata() {
        XCTAssertFalse(ChartTimeframe.intraday.isCandlestick)
        XCTAssertTrue(ChartTimeframe.day.isCandlestick)
        XCTAssertEqual(ChartTimeframe.week.candlePeriod, "week")
        XCTAssertEqual(ChartTimeframe.fiveDay.candleCount, 65)
        XCTAssertEqual(ChartTimeframe.intraday.cacheTTLSeconds, 15)
        XCTAssertEqual(ChartTimeframe.month.cacheTTLSeconds, 300)
    }

    func testFormatCostDeltaPercent() {
        XCTAssertEqual(HoldingItem.formatCostDeltaPercent(price: 228.40, costPrice: 195.0), "+17.1%")
        XCTAssertEqual(HoldingItem.formatCostDeltaPercent(price: 90.0, costPrice: 100.0), "-10.0%")
        XCTAssertEqual(HoldingItem.formatCostDeltaPercent(price: 100.0, costPrice: 100.0), "+0.0%")
        XCTAssertNil(HoldingItem.formatCostDeltaPercent(price: 100.0, costPrice: 0))
        XCTAssertNil(HoldingItem.formatCostDeltaPercent(price: 100.0, costPrice: -5))
        XCTAssertNil(HoldingItem.formatCostDeltaPercent(price: .nan, costPrice: 100))
        XCTAssertNil(HoldingItem.formatCostDeltaPercent(price: .infinity, costPrice: 100))
    }

    func testMCPReadOnlyPolicyBlocksAllowlistedNameThatContainsBlockedKeyword() {
        XCTAssertFalse(MCPReadOnlyPolicy.isAllowed(toolName: "quote_order"))
        XCTAssertTrue(MCPReadOnlyPolicy.isAllowed(toolName: "QUOTE"))
        XCTAssertTrue(MCPReadOnlyPolicy.isAllowed(toolName: " Quote "))
    }

    func testFetchIntradayTier1SucceedsWithoutFallback() async throws {
        actor CallLog {
            var entries: [(tool: String, session: String?)] = []
            func record(tool: String, session: String?) { entries.append((tool, session)) }
        }
        let log = CallLog()
        let client = MCPClient()
        let tier1 = """
            {"lines":[
              {"price":"200.0","avg_price":"200.0","volume":"100","timestamp":"2026-12-30T09:30:00-05:00"},
              {"price":"201.5","avg_price":"200.9","volume":"150","timestamp":"2026-12-30T09:31:00-05:00"}
            ]}
            """.data(using: .utf8)!

        let points = try await client.resolveIntradayWithFallback(symbol: "AAPL.US") { tool, args in
            await log.record(tool: tool, session: args["trade_sessions"] as? String)
            return tier1
        }
        let entries = await log.entries
        XCTAssertEqual(points.count, 2)
        XCTAssertEqual(points[1].price, 201.5, accuracy: 0.001)
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries[0].tool, "intraday")
        XCTAssertEqual(entries[0].session, "intraday")
    }

    func testFetchIntradayFallsBackToExtendedSessionThenFiveMinuteCandles() async throws {
        actor CallLog {
            var entries: [(tool: String, session: String?, period: String?, count: Int?)] = []
            func record(tool: String, session: String?, period: String?, count: Int?) {
                entries.append((tool, session, period, count))
            }
        }

        // Case A: Tier 1 has only 1 point -> falls back to Tier 2 ("all")
        let logA = CallLog()
        let clientA = MCPClient()
        let singlePoint = """
            {"lines":[{"price":"200.0","avg_price":"200.0","volume":"10","timestamp":"2026-12-30T09:30:00-05:00"}]}
            """.data(using: .utf8)!
        let extendedPoints = """
            {"lines":[
              {"price":"198.0","avg_price":"198.0","volume":"50","timestamp":"2026-12-30T08:00:00-05:00"},
              {"price":"199.5","avg_price":"198.8","volume":"80","timestamp":"2026-12-30T08:05:00-05:00"}
            ]}
            """.data(using: .utf8)!

        let resA = try await clientA.resolveIntradayWithFallback(symbol: "AAPL.US") { tool, args in
            let session = args["trade_sessions"] as? String
            await logA.record(
                tool: tool, session: session, period: args["period"] as? String, count: args["count"] as? Int)
            return session == "intraday" ? singlePoint : extendedPoints
        }
        let entriesA = await logA.entries
        XCTAssertEqual(resA.count, 2)
        XCTAssertEqual(resA[0].price, 198.0, accuracy: 0.001)
        XCTAssertEqual(entriesA.count, 2)
        XCTAssertEqual(entriesA[1].tool, "intraday")
        XCTAssertEqual(entriesA[1].session, "all")

        // Case B: Tier 1 throws, Tier 2 empty -> falls back to Tier 3 (5m candles with VWAP)
        let logB = CallLog()
        let clientB = MCPClient()
        let emptyIntraday = "{\"lines\":[]}".data(using: .utf8)!
        let candles5m = """
            {"candlesticks":[
              {"open":"100","high":"103","low":"99","close":"101","volume":"100","timestamp":"2026-12-30T09:30:00-05:00"},
              {"open":"101","high":"105","low":"101","close":"103","volume":"300","timestamp":"2026-12-30T09:35:00-05:00"}
            ]}
            """.data(using: .utf8)!

        let resB = try await clientB.resolveIntradayWithFallback(symbol: "MSFT.US") { tool, args in
            let session = args["trade_sessions"] as? String
            await logB.record(
                tool: tool, session: session, period: args["period"] as? String, count: args["count"] as? Int)
            if tool == "intraday" && session == "intraday" {
                throw MCPClientError.protocolError("no_data")
            }
            if tool == "intraday" && session == "all" {
                return emptyIntraday
            }
            return candles5m
        }
        let entriesB = await logB.entries
        XCTAssertEqual(entriesB.count, 3)
        XCTAssertEqual(entriesB[2].tool, "candlesticks")
        XCTAssertEqual(entriesB[2].period, "5m")
        XCTAssertEqual(entriesB[2].count, 78)
        XCTAssertEqual(resB.count, 2)
        XCTAssertEqual(resB[0].avgPrice ?? 0, 101.0, accuracy: 0.001)
        XCTAssertEqual(resB[1].avgPrice ?? 0, 102.5, accuracy: 0.001)
    }

    func testFetchIntradayShortCircuitsUnauthorizedAndPropagatesErrorWhenAllTiersFail() async {
        actor Counter {
            var count = 0
            func inc() { count += 1 }
        }

        // Case A: reauth error on Tier 1 must throw .unauthorized after exactly 1 call
        let counterA = Counter()
        let clientA = MCPClient()
        let reauthEnvelope = """
            {"error_code":1001,"error_reason":"scope_missing","recoverable":"reauth"}
            """.data(using: .utf8)!
        do {
            _ = try await clientA.resolveIntradayWithFallback(symbol: "AAPL.US") { _, _ in
                await counterA.inc()
                return reauthEnvelope
            }
            XCTFail("Expected unauthorized")
        } catch let error as MCPClientError {
            XCTAssertEqual(error, .unauthorized)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
        let callsA = await counterA.count
        XCTAssertEqual(callsA, 1)

        // Case B: all 3 tiers fail -> throws last tier's protocolError after 3 calls
        let counterB = Counter()
        let clientB = MCPClient()
        do {
            _ = try await clientB.resolveIntradayWithFallback(symbol: "NVDA.US") { tool, _ in
                await counterB.inc()
                throw MCPClientError.protocolError(tool == "candlesticks" ? "candles_failed" : "intraday_failed")
            }
            XCTFail("Expected protocolError")
        } catch let error as MCPClientError {
            XCTAssertEqual(error, .protocolError("candles_failed"))
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
        let callsB = await counterB.count
        XCTAssertEqual(callsB, 3)
    }

    func testSessionRetryRecoversCachedSessionOnce() async throws {
        actor Counter {
            var count = 0
            func inc() { count += 1 }
        }
        let counter = Counter()
        let client = MCPClient()

        let result: String = try await client.executeWithSingleSessionRetry(
            hadCachedSession: true,
            toolName: "quote",
            primary: { () async throws -> String in
                await counter.inc()
                throw MCPClientError.transportError("stale session")
            },
            retryWithFreshSession: {
                await counter.inc()
                return "ok"
            }
        )
        let attempts = await counter.count
        XCTAssertEqual(result, "ok")
        XCTAssertEqual(attempts, 2)
    }

    func testSessionRetrySkipsRetryWhenUncached() async {
        actor Counter {
            var count = 0
            func inc() { count += 1 }
        }
        let counter = Counter()
        let client = MCPClient()

        do {
            let _: String = try await client.executeWithSingleSessionRetry(
                hadCachedSession: false,
                toolName: "quote",
                primary: { () async throws -> String in
                    await counter.inc()
                    throw MCPClientError.transportError("network down")
                },
                retryWithFreshSession: {
                    await counter.inc()
                    return "unexpected"
                }
            )
            XCTFail("Expected transportError")
        } catch let error as MCPClientError {
            XCTAssertEqual(error, .transportError("network down"))
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
        let attempts = await counter.count
        XCTAssertEqual(attempts, 1)
    }

    func testSessionRetrySkipsRetryOnUnauthorized() async {
        actor Counter {
            var count = 0
            func inc() { count += 1 }
        }
        let counter = Counter()
        let client = MCPClient()

        do {
            let _: String = try await client.executeWithSingleSessionRetry(
                hadCachedSession: true,
                toolName: "quote",
                primary: { () async throws -> String in
                    await counter.inc()
                    throw MCPClientError.unauthorized
                },
                retryWithFreshSession: {
                    await counter.inc()
                    return "unexpected"
                }
            )
            XCTFail("Expected unauthorized")
        } catch let error as MCPClientError {
            XCTAssertEqual(error, .unauthorized)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
        let attempts = await counter.count
        XCTAssertEqual(attempts, 1)
    }
}
