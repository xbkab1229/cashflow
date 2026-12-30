import Foundation

public enum MCPReadOnlyPolicy {
    /// Strictly hardcoded read-only tools (Longbridge verified).
    /// Reads stock holdings and public quotes only — never orders, cash, or transfers.
    public static let allowedTools: Set<String> = [
        "stock_positions",
        "quote",
        "calc_indexes",
        "static_info",
        "market_status",
        "intraday",
        "candlesticks",
    ]

    /// Defense-in-depth denylist for trading, cash, and sensitive operations.
    private static let blockedKeywords: [String] = [
        "account", "balance", "order", "watchlist",
        "deposit", "withdraw", "bank", "trade", "transfer",
        "alert", "fund", "ipo", "margin",
        "statement", "coupon", "edda", "cash_flow", "profit",
        "submit", "cancel", "replace", "short", "dca", "grid",
    ]

    public static func isAllowed(toolName: String) -> Bool {
        let normalized = toolName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard allowedTools.contains(normalized) else {
            return false
        }
        return !blockedKeywords.contains { normalized.contains($0) }
    }
}

public enum MCPClientError: Error, LocalizedError, Sendable, Equatable {
    case blockedNonPublicTool(String)
    case notConfigured(String)
    case invalidEndpoint(String)
    case processLaunchFailed(String)
    case transportError(String)
    case unauthorized
    case protocolError(String)
    case invalidResponse(String)
    case timeout

    public var errorDescription: String? {
        switch self {
        case .blockedNonPublicTool(let name):
            return "已拦截不允许的操作：\(name)"
        case .notConfigured(let msg):
            return msg
        case .invalidEndpoint(let url):
            return "无效的服务地址：\(url)"
        case .processLaunchFailed(let msg):
            return "无法启动本地服务：\(msg)"
        case .transportError(let msg):
            return "连接失败：\(msg)"
        case .unauthorized:
            return "登录已过期，请重新登录长桥"
        case .protocolError(let msg):
            return "服务返回错误：\(msg)"
        case .invalidResponse(let msg):
            return "数据格式无法识别：\(msg)"
        case .timeout:
            return "网络请求超时"
        }
    }
}

public struct StockStaticInfo: Sendable, Equatable {
    public let symbol: String
    public let nameCN: String?
    public let nameEN: String?
    public let exchange: String?
    public let currency: String?

    public init(
        symbol: String,
        nameCN: String? = nil,
        nameEN: String? = nil,
        exchange: String? = nil,
        currency: String? = nil
    ) {
        self.symbol = symbol
        self.nameCN = nameCN
        self.nameEN = nameEN
        self.exchange = exchange
        self.currency = currency
    }

    public func localizedName(in lang: AppLanguage) -> String {
        if lang == .zhHans, let cn = nameCN, !cn.isEmpty {
            return cn
        }
        if let en = nameEN, !en.isEmpty {
            return en
        }
        return nameCN ?? symbol
    }
}

public enum ChartTimeframe: String, CaseIterable, Identifiable, Sendable, Hashable {
    case intraday
    case fiveDay
    case day
    case week
    case month

    public var id: String { rawValue }

    public var isCandlestick: Bool {
        switch self {
        case .day, .week, .month: return true
        case .intraday, .fiveDay: return false
        }
    }

    public var candlePeriod: String {
        switch self {
        case .intraday: return "1m"
        case .fiveDay: return "30m"
        case .day: return "day"
        case .week: return "week"
        case .month: return "month"
        }
    }

    public var candleCount: Int {
        switch self {
        case .intraday: return 1
        case .fiveDay: return 65
        case .day: return 36
        case .week: return 26
        case .month: return 18
        }
    }

    public var cacheTTLSeconds: TimeInterval {
        switch self {
        case .intraday: return 15
        case .fiveDay: return 60
        case .day, .week, .month: return 300
        }
    }
}

public struct IntradayPoint: Sendable, Equatable {
    public let price: Double
    public let timestamp: String?
    public let avgPrice: Double?
    public let volume: Double?

    public init(
        price: Double,
        timestamp: String? = nil,
        avgPrice: Double? = nil,
        volume: Double? = nil
    ) {
        self.price = price
        self.timestamp = timestamp
        self.avgPrice = avgPrice
        self.volume = volume
    }
}

public struct CandleBar: Sendable, Equatable {
    public let timestamp: String?
    public let open: Double
    public let high: Double
    public let low: Double
    public let close: Double
    public let volume: Double

    public init(
        timestamp: String? = nil,
        open: Double,
        high: Double,
        low: Double,
        close: Double,
        volume: Double = 0
    ) {
        self.timestamp = timestamp
        self.open = open
        self.high = high
        self.low = low
        self.close = close
        self.volume = volume
    }

    public var isUp: Bool { close >= open }
    public var changeRateFromOpen: Double {
        open > 0 ? ((close - open) / open) * 100.0 : 0
    }
}

public struct MarketQuote: Identifiable, Sendable, Equatable {
    public var id: String { symbol }
    public let symbol: String
    public let lastDone: Double
    public let prevClose: Double
    public let changeValue: Double
    public let changeRate: Double
    public let openPrice: Double?
    public let highPrice: Double?
    public let lowPrice: Double?
    public let ytdChangeRate: Double?
    public let nameCN: String?
    public let nameEN: String?
    public let exchange: String?
    public let extendedSessionLabel: String?
    public let extendedPrice: Double?
    public let timestamp: String?

    public init(
        symbol: String,
        lastDone: Double,
        prevClose: Double,
        changeValue: Double,
        changeRate: Double,
        openPrice: Double? = nil,
        highPrice: Double? = nil,
        lowPrice: Double? = nil,
        ytdChangeRate: Double? = nil,
        nameCN: String? = nil,
        nameEN: String? = nil,
        exchange: String? = nil,
        extendedSessionLabel: String? = nil,
        extendedPrice: Double? = nil,
        timestamp: String? = nil
    ) {
        self.symbol = symbol
        self.lastDone = lastDone
        self.prevClose = prevClose
        self.changeValue = changeValue
        self.changeRate = changeRate
        self.openPrice = openPrice
        self.highPrice = highPrice
        self.lowPrice = lowPrice
        self.ytdChangeRate = ytdChangeRate
        self.nameCN = nameCN
        self.nameEN = nameEN
        self.exchange = exchange
        self.extendedSessionLabel = extendedSessionLabel
        self.extendedPrice = extendedPrice
        self.timestamp = timestamp
    }

    public var isUp: Bool { changeRate >= 0 }

    public var currencyPrefix: String {
        if symbol.hasSuffix(".HK") { return "HK$" }
        if symbol.hasSuffix(".SG") { return "S$" }
        if symbol.hasSuffix(".SH") || symbol.hasSuffix(".SZ") { return "¥" }
        return "$"
    }

    public func localizedName(in lang: AppLanguage) -> String {
        if lang == .zhHans, let cn = nameCN, !cn.isEmpty {
            return cn
        }
        if let en = nameEN, !en.isEmpty {
            return en
        }
        return nameCN ?? symbol
    }
}

public struct StockPosition: Identifiable, Sendable, Equatable {
    public var id: String { symbol }
    public let symbol: String
    public let symbolName: String?
    public let quantity: Double
    public let availableQuantity: Double?
    public let costPrice: Double
    public let currency: String
    public let market: String

    public init(
        symbol: String,
        symbolName: String? = nil,
        quantity: Double,
        availableQuantity: Double? = nil,
        costPrice: Double,
        currency: String,
        market: String
    ) {
        self.symbol = symbol
        self.symbolName = symbolName
        self.quantity = quantity
        self.availableQuantity = availableQuantity
        self.costPrice = costPrice
        self.currency = currency
        self.market = market
    }
}

public struct HoldingItem: Identifiable, Sendable, Equatable {
    public var id: String { symbol }
    public let symbol: String
    public let nameCN: String?
    public let nameEN: String?
    public let fallbackName: String?
    public let exchange: String?
    public let currency: String
    public let market: String
    public let quantity: Double
    public let costPrice: Double
    public let lastDone: Double
    public let prevClose: Double
    public let changeValue: Double
    public let changeRate: Double
    public let openPrice: Double?
    public let highPrice: Double?
    public let lowPrice: Double?
    public let ytdChangeRate: Double?
    public let extendedSessionLabel: String?
    public let extendedPrice: Double?

    public init(
        symbol: String,
        nameCN: String? = nil,
        nameEN: String? = nil,
        fallbackName: String? = nil,
        exchange: String? = nil,
        currency: String,
        market: String,
        quantity: Double,
        costPrice: Double,
        lastDone: Double,
        prevClose: Double,
        changeValue: Double,
        changeRate: Double,
        openPrice: Double? = nil,
        highPrice: Double? = nil,
        lowPrice: Double? = nil,
        ytdChangeRate: Double? = nil,
        extendedSessionLabel: String? = nil,
        extendedPrice: Double? = nil
    ) {
        self.symbol = symbol
        self.nameCN = nameCN
        self.nameEN = nameEN
        self.fallbackName = fallbackName
        self.exchange = exchange
        self.currency = currency
        self.market = market
        self.quantity = quantity
        self.costPrice = costPrice
        self.lastDone = lastDone
        self.prevClose = prevClose
        self.changeValue = changeValue
        self.changeRate = changeRate
        self.openPrice = openPrice
        self.highPrice = highPrice
        self.lowPrice = lowPrice
        self.ytdChangeRate = ytdChangeRate
        self.extendedSessionLabel = extendedSessionLabel
        self.extendedPrice = extendedPrice
    }

    public var marketValue: Double { quantity * lastDone }
    public var costBasis: Double { quantity * costPrice }
    public var unrealizedPnL: Double { marketValue - costBasis }
    public var unrealizedPnLRate: Double {
        costBasis > 0 ? (unrealizedPnL / costBasis) * 100.0 : 0
    }
    public var todayPnL: Double { quantity * (lastDone - prevClose) }
    public var isPositionUp: Bool { unrealizedPnL >= 0 }
    public var isTodayUp: Bool { changeRate >= 0 }

    public var currencyPrefix: String {
        Self.prefix(forCurrency: currency, symbol: symbol)
    }

    public static func prefix(forCurrency currency: String, symbol: String = "") -> String {
        switch currency.uppercased() {
        case "USD": return "$"
        case "HKD": return "HK$"
        case "CNY", "RMB": return "¥"
        case "SGD": return "S$"
        case "EUR": return "€"
        case "GBP": return "£"
        case "JPY": return "¥"
        default:
            if symbol.hasSuffix(".HK") { return "HK$" }
            if symbol.hasSuffix(".SG") { return "S$" }
            if symbol.hasSuffix(".SH") || symbol.hasSuffix(".SZ") { return "¥" }
            return "$"
        }
    }

    public func localizedName(in lang: AppLanguage) -> String {
        if lang == .zhHans, let cn = nameCN, !cn.isEmpty {
            return cn
        }
        if let en = nameEN, !en.isEmpty {
            return en
        }
        if let cn = nameCN, !cn.isEmpty {
            return cn
        }
        if let fb = fallbackName, !fb.isEmpty {
            return fb
        }
        return symbol
    }

    public func formattedQuantity(maxDecimals: Int = 2) -> String {
        if abs(quantity.rounded() - quantity) < 0.0001 {
            return String(Int64(quantity.rounded()))
        }
        let formatted = String(format: "%.*f", maxDecimals, quantity)
        return
            formatted
            .replacingOccurrences(of: #"0+$"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"\.$"#, with: "", options: .regularExpression)
    }
}

public struct CurrencyHoldingsSummary: Identifiable, Sendable, Equatable {
    public var id: String { currency }
    public let currency: String
    public let currencyPrefix: String
    public let totalMarketValue: Double
    public let totalCostBasis: Double
    public let totalUnrealizedPnL: Double
    public let totalUnrealizedPnLRate: Double
    public let totalTodayPnL: Double
    public let count: Int

    public init(
        currency: String,
        currencyPrefix: String,
        totalMarketValue: Double,
        totalCostBasis: Double,
        totalUnrealizedPnL: Double,
        totalUnrealizedPnLRate: Double,
        totalTodayPnL: Double,
        count: Int
    ) {
        self.currency = currency
        self.currencyPrefix = currencyPrefix
        self.totalMarketValue = totalMarketValue
        self.totalCostBasis = totalCostBasis
        self.totalUnrealizedPnL = totalUnrealizedPnL
        self.totalUnrealizedPnLRate = totalUnrealizedPnLRate
        self.totalTodayPnL = totalTodayPnL
        self.count = count
    }

    public var isPositionUp: Bool { totalUnrealizedPnL >= 0 }
    public var isTodayUp: Bool { totalTodayPnL >= 0 }
}

public struct HoldingsSnapshot: Sendable, Equatable {
    public let holdings: [HoldingItem]
    public let summaries: [CurrencyHoldingsSummary]
    public let sessions: [MarketSessionStatus]
    public let staticInfos: [String: StockStaticInfo]
    public let fetchedAt: Date

    public init(
        holdings: [HoldingItem],
        summaries: [CurrencyHoldingsSummary],
        sessions: [MarketSessionStatus],
        staticInfos: [String: StockStaticInfo] = [:],
        fetchedAt: Date = Date()
    ) {
        self.holdings = holdings
        self.summaries = summaries
        self.sessions = sessions
        self.staticInfos = staticInfos
        self.fetchedAt = fetchedAt
    }
}

public struct MarketSessionStatus: Identifiable, Sendable, Equatable {
    public var id: String { market }
    public let market: String
    public let tradeStatus: String
    public let timestamp: String?

    public init(market: String, tradeStatus: String, timestamp: String? = nil) {
        self.market = market
        self.tradeStatus = tradeStatus
        self.timestamp = timestamp
    }

    public var shortStatusLabel: String {
        switch tradeStatus {
        case "Trading": return "交易中"
        case "Pre-Market": return "盘前"
        case "Post-Market": return "盘后"
        case "Overnight": return "夜盘"
        case "Mid-Day Break": return "午休"
        default: return "休市"
        }
    }

    public var isActiveSession: Bool {
        tradeStatus == "Trading" || tradeStatus == "Pre-Market" || tradeStatus == "Post-Market"
            || tradeStatus == "Overnight"
    }
}

public enum LongbridgeResponseParser {
    private static func parseDouble(_ any: Any?) -> Double? {
        if let d = any as? Double { return d }
        if let i = any as? Int { return Double(i) }
        if let n = any as? NSNumber { return n.doubleValue }
        if let s = any as? String { return Double(s) }
        return nil
    }

    private static func parseInt(_ any: Any?) -> Int? {
        if let i = any as? Int { return i }
        if let d = any as? Double { return Int(d.rounded()) }
        if let n = any as? NSNumber { return Int(n.doubleValue.rounded()) }
        if let s = any as? String, let d = Double(s) { return Int(d.rounded()) }
        return nil
    }

    private static func extractExtended(from dict: [String: Any]) -> (String?, Double?) {
        let candidates: [(key: String, label: String)] = [
            ("pre_market", "盘前"),
            ("post_market", "盘后"),
            ("overnight", "夜盘"),
        ]
        var best: (ts: String, label: String, price: Double)?
        for candidate in candidates {
            guard let sub = dict[candidate.key] as? [String: Any],
                let price = parseDouble(sub["last_done"])
            else {
                continue
            }
            let ts = (sub["timestamp"] as? String) ?? ""
            if let current = best {
                if ts > current.ts {
                    best = (ts, candidate.label, price)
                }
            } else {
                best = (ts, candidate.label, price)
            }
        }
        return (best?.label, best?.price)
    }

    public static func parseStaticInfo(json: Data) throws -> [String: StockStaticInfo] {
        guard let array = try JSONSerialization.jsonObject(with: json) as? [[String: Any]] else {
            throw MCPClientError.invalidResponse("static_info 返回结构不是数组")
        }
        var map: [String: StockStaticInfo] = [:]
        for row in array {
            guard let symbol = row["symbol"] as? String else { continue }
            map[symbol] = StockStaticInfo(
                symbol: symbol,
                nameCN: row["name_cn"] as? String,
                nameEN: row["name_en"] as? String,
                exchange: row["exchange"] as? String,
                currency: row["currency"] as? String
            )
        }
        return map
    }

    private static func checkLongbridgeErrorEnvelope(in dict: [String: Any]) throws {
        if dict["error_code"] != nil || dict["error_reason"] != nil {
            let reason =
                (dict["error_reason"] as? String)
                ?? (dict["message"] as? String)
                ?? "\(dict["error_code"] ?? "unknown")"
            let recoverable = (dict["recoverable"] as? String)?.lowercased() ?? ""
            let lowerReason = reason.lowercased()
            if recoverable == "reauth" || lowerReason.contains("scope") || lowerReason.contains("auth") {
                throw MCPClientError.unauthorized
            }
            throw MCPClientError.protocolError(reason)
        }
    }

    private static func extractRowArray(from json: Data, wrapperKeys: [String], context: String) throws -> [[String:
        Any]]
    {
        let obj = try JSONSerialization.jsonObject(with: json)
        if let array = obj as? [[String: Any]] {
            return array
        }
        if let dict = obj as? [String: Any] {
            try checkLongbridgeErrorEnvelope(in: dict)
            for key in wrapperKeys {
                if let array = dict[key] as? [[String: Any]] {
                    return array
                }
            }
        }
        throw MCPClientError.invalidResponse("\(context) 返回结构不是数组")
    }

    public static func parseIntraday(json: Data) throws -> [IntradayPoint] {
        let array = try extractRowArray(
            from: json, wrapperKeys: ["lines", "intraday", "data", "list"], context: "intraday")
        return array.compactMap { row in
            guard let price = parseDouble(row["price"]) else { return nil }
            return IntradayPoint(
                price: price,
                timestamp: row["timestamp"] as? String,
                avgPrice: parseDouble(row["avg_price"]),
                volume: parseDouble(row["volume"])
            )
        }
    }

    public static func parseCandlesticks(json: Data) throws -> [CandleBar] {
        let array = try extractRowArray(
            from: json, wrapperKeys: ["candlesticks", "bars", "data", "list"], context: "candlesticks")
        return array.compactMap { row in
            guard let open = parseDouble(row["open"]),
                let high = parseDouble(row["high"]),
                let low = parseDouble(row["low"]),
                let close = parseDouble(row["close"])
            else {
                return nil
            }
            let vol = parseDouble(row["volume"]) ?? 0
            return CandleBar(
                timestamp: row["timestamp"] as? String,
                open: open,
                high: high,
                low: low,
                close: close,
                volume: vol
            )
        }
    }

    public static func intradayPoints(from bars: [CandleBar]) -> [IntradayPoint] {
        var cumulativePV = 0.0
        var cumulativeVol = 0.0
        return bars.map { bar in
            let vol = max(0, bar.volume)
            let typical = (bar.high + bar.low + bar.close) / 3.0
            cumulativePV += typical * vol
            cumulativeVol += vol
            let vwap = cumulativeVol > 0 ? (cumulativePV / cumulativeVol) : bar.close
            return IntradayPoint(
                price: bar.close,
                timestamp: bar.timestamp,
                avgPrice: vwap,
                volume: vol
            )
        }
    }

    public static func applyLiveQuotes(
        to existingHoldings: [HoldingItem],
        quotes: [MarketQuote]
    ) -> (holdings: [HoldingItem], summaries: [CurrencyHoldingsSummary], tickDirections: [String: Int]) {
        var quoteMap: [String: MarketQuote] = [:]
        for q in quotes {
            quoteMap[q.symbol.uppercased()] = q
        }

        var ticks: [String: Int] = [:]
        let updated: [HoldingItem] = existingHoldings.map { h in
            guard let q = quoteMap[h.symbol.uppercased()] else { return h }
            if q.lastDone > h.lastDone + 0.0001 {
                ticks[h.symbol] = 1
            } else if q.lastDone < h.lastDone - 0.0001 {
                ticks[h.symbol] = -1
            } else {
                ticks[h.symbol] = 0
            }
            let prevClose = q.prevClose > 0 ? q.prevClose : h.prevClose
            let changeValue = q.lastDone - prevClose
            let changeRate = prevClose > 0 ? (changeValue / prevClose) * 100.0 : h.changeRate
            return HoldingItem(
                symbol: h.symbol,
                nameCN: h.nameCN,
                nameEN: h.nameEN,
                fallbackName: h.fallbackName,
                exchange: h.exchange,
                currency: h.currency,
                market: h.market,
                quantity: h.quantity,
                costPrice: h.costPrice,
                lastDone: q.lastDone,
                prevClose: prevClose,
                changeValue: changeValue,
                changeRate: changeRate,
                openPrice: q.openPrice ?? h.openPrice,
                highPrice: q.highPrice ?? h.highPrice,
                lowPrice: q.lowPrice ?? h.lowPrice,
                ytdChangeRate: h.ytdChangeRate,
                extendedSessionLabel: q.extendedSessionLabel ?? h.extendedSessionLabel,
                extendedPrice: q.extendedPrice ?? h.extendedPrice
            )
        }
        .sorted { $0.marketValue > $1.marketValue }

        var grouped: [String: [HoldingItem]] = [:]
        for item in updated {
            grouped[item.currency, default: []].append(item)
        }
        let summaries: [CurrencyHoldingsSummary] = grouped.map { currency, list in
            let totalMV = list.reduce(0) { $0 + $1.marketValue }
            let totalCost = list.reduce(0) { $0 + $1.costBasis }
            let totalPnL = totalMV - totalCost
            let pnlRate = totalCost > 0 ? (totalPnL / totalCost) * 100.0 : 0
            let todayPnL = list.reduce(0) { $0 + $1.todayPnL }
            return CurrencyHoldingsSummary(
                currency: currency,
                currencyPrefix: HoldingItem.prefix(forCurrency: currency),
                totalMarketValue: totalMV,
                totalCostBasis: totalCost,
                totalUnrealizedPnL: totalPnL,
                totalUnrealizedPnLRate: pnlRate,
                totalTodayPnL: todayPnL,
                count: list.count
            )
        }
        .sorted { $0.totalMarketValue > $1.totalMarketValue }

        return (updated, summaries, ticks)
    }

    public static func parseQuotes(
        quoteJSON: Data,
        calcIndexesJSON: Data? = nil,
        staticInfos: [String: StockStaticInfo] = [:]
    ) throws -> [MarketQuote] {
        guard let quoteArray = try JSONSerialization.jsonObject(with: quoteJSON) as? [[String: Any]] else {
            throw MCPClientError.invalidResponse("quote 返回结构不是数组")
        }

        struct IndexRow {
            let changeValue: Double?
            let changeRate: Double?
            let ytdChangeRate: Double?
        }

        var indexMap: [String: IndexRow] = [:]
        if let calcIndexesJSON,
            let calcArray = try? JSONSerialization.jsonObject(with: calcIndexesJSON) as? [[String: Any]]
        {
            for row in calcArray {
                guard let sym = row["symbol"] as? String else { continue }
                indexMap[sym] = IndexRow(
                    changeValue: parseDouble(row["change_value"]),
                    changeRate: parseDouble(row["change_rate"]),
                    ytdChangeRate: parseDouble(row["ytd_change_rate"])
                )
            }
        }

        return quoteArray.compactMap { row in
            guard let symbol = row["symbol"] as? String,
                let lastDone = parseDouble(row["last_done"])
            else {
                return nil
            }
            let prevClose = parseDouble(row["prev_close"]) ?? lastDone
            let derivedValue = lastDone - prevClose
            let derivedRate = prevClose > 0 ? (derivedValue / prevClose) * 100.0 : 0

            let indexed = indexMap[symbol]
            let info = staticInfos[symbol]
            let (extLabel, extPrice) = extractExtended(from: row)

            return MarketQuote(
                symbol: symbol,
                lastDone: lastDone,
                prevClose: prevClose,
                changeValue: indexed?.changeValue ?? derivedValue,
                changeRate: indexed?.changeRate ?? derivedRate,
                openPrice: parseDouble(row["open"]),
                highPrice: parseDouble(row["high"]),
                lowPrice: parseDouble(row["low"]),
                ytdChangeRate: indexed?.ytdChangeRate,
                nameCN: info?.nameCN,
                nameEN: info?.nameEN,
                exchange: info?.exchange,
                extendedSessionLabel: extLabel,
                extendedPrice: extPrice,
                timestamp: row["timestamp"] as? String
            )
        }
    }

    public static func parseStockPositions(json: Data) throws -> [StockPosition] {
        let obj = try JSONSerialization.jsonObject(with: json)
        var rawRows: [[String: Any]] = []

        if let dict = obj as? [String: Any] {
            if let list = dict["list"] as? [[String: Any]] {
                for channel in list {
                    if let stockInfo = channel["stock_info"] as? [[String: Any]] {
                        rawRows.append(contentsOf: stockInfo)
                    }
                }
            } else if let stockInfo = dict["stock_info"] as? [[String: Any]] {
                rawRows.append(contentsOf: stockInfo)
            } else {
                throw MCPClientError.invalidResponse("持仓数据格式异常")
            }
        } else if let array = obj as? [[String: Any]] {
            rawRows = array
        } else {
            throw MCPClientError.invalidResponse("持仓数据格式异常")
        }

        // Merge duplicate symbols across channels with quantity-weighted cost basis
        struct Accum {
            var symbol: String
            var symbolName: String?
            var quantity: Double
            var availableQuantity: Double?
            var weightedCostSum: Double
            var currency: String
            var market: String
        }

        var merged: [String: Accum] = [:]
        var order: [String] = []

        for row in rawRows {
            guard let rawSymbol = row["symbol"] as? String else { continue }
            let symbol = rawSymbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            guard !symbol.isEmpty, let qty = parseDouble(row["quantity"]), qty > 0 else { continue }
            let avail = parseDouble(row["available_quantity"])
            let cost = parseDouble(row["cost_price"]) ?? 0
            let name = row["symbol_name"] as? String
            let currency = ((row["currency"] as? String) ?? inferredCurrency(for: symbol)).uppercased()
            let market = ((row["market"] as? String) ?? inferredMarket(for: symbol)).uppercased()

            if var existing = merged[symbol] {
                existing.quantity += qty
                existing.weightedCostSum += cost * qty
                if let avail {
                    existing.availableQuantity = (existing.availableQuantity ?? 0) + avail
                }
                if existing.symbolName == nil { existing.symbolName = name }
                merged[symbol] = existing
            } else {
                merged[symbol] = Accum(
                    symbol: symbol,
                    symbolName: name,
                    quantity: qty,
                    availableQuantity: avail,
                    weightedCostSum: cost * qty,
                    currency: currency,
                    market: market
                )
                order.append(symbol)
            }
        }

        return order.compactMap { sym in
            guard let a = merged[sym], a.quantity > 0 else { return nil }
            return StockPosition(
                symbol: a.symbol,
                symbolName: a.symbolName,
                quantity: a.quantity,
                availableQuantity: a.availableQuantity,
                costPrice: a.weightedCostSum / a.quantity,
                currency: a.currency,
                market: a.market
            )
        }
    }

    private static func inferredCurrency(for symbol: String) -> String {
        if symbol.hasSuffix(".HK") { return "HKD" }
        if symbol.hasSuffix(".SG") { return "SGD" }
        if symbol.hasSuffix(".SH") || symbol.hasSuffix(".SZ") { return "CNY" }
        return "USD"
    }

    private static func inferredMarket(for symbol: String) -> String {
        if symbol.hasSuffix(".HK") { return "HK" }
        if symbol.hasSuffix(".SG") { return "SG" }
        if symbol.hasSuffix(".SH") || symbol.hasSuffix(".SZ") { return "CN" }
        return "US"
    }

    public static func buildHoldings(
        positions: [StockPosition],
        quotes: [MarketQuote],
        staticInfos: [String: StockStaticInfo] = [:]
    ) -> (holdings: [HoldingItem], summaries: [CurrencyHoldingsSummary]) {
        var quoteMap: [String: MarketQuote] = [:]
        for q in quotes {
            quoteMap[q.symbol.uppercased()] = q
        }

        let items: [HoldingItem] = positions.map { pos in
            let sym = pos.symbol.uppercased()
            let q = quoteMap[sym]
            let info = staticInfos[sym] ?? staticInfos[pos.symbol]
            let lastDone = q?.lastDone ?? pos.costPrice
            let prevClose = q?.prevClose ?? lastDone
            let changeValue = q?.changeValue ?? (lastDone - prevClose)
            let changeRate = q?.changeRate ?? (prevClose > 0 ? ((lastDone - prevClose) / prevClose) * 100.0 : 0)

            return HoldingItem(
                symbol: pos.symbol,
                nameCN: info?.nameCN ?? q?.nameCN,
                nameEN: info?.nameEN ?? q?.nameEN,
                fallbackName: pos.symbolName,
                exchange: info?.exchange ?? q?.exchange,
                currency: pos.currency,
                market: pos.market,
                quantity: pos.quantity,
                costPrice: pos.costPrice,
                lastDone: lastDone,
                prevClose: prevClose,
                changeValue: changeValue,
                changeRate: changeRate,
                openPrice: q?.openPrice,
                highPrice: q?.highPrice,
                lowPrice: q?.lowPrice,
                ytdChangeRate: q?.ytdChangeRate,
                extendedSessionLabel: q?.extendedSessionLabel,
                extendedPrice: q?.extendedPrice
            )
        }
        .sorted { $0.marketValue > $1.marketValue }

        var grouped: [String: [HoldingItem]] = [:]
        for item in items {
            grouped[item.currency, default: []].append(item)
        }

        let summaries: [CurrencyHoldingsSummary] = grouped.map { currency, list in
            let totalMV = list.reduce(0) { $0 + $1.marketValue }
            let totalCost = list.reduce(0) { $0 + $1.costBasis }
            let totalPnL = totalMV - totalCost
            let pnlRate = totalCost > 0 ? (totalPnL / totalCost) * 100.0 : 0
            let todayPnL = list.reduce(0) { $0 + $1.todayPnL }
            return CurrencyHoldingsSummary(
                currency: currency,
                currencyPrefix: HoldingItem.prefix(forCurrency: currency),
                totalMarketValue: totalMV,
                totalCostBasis: totalCost,
                totalUnrealizedPnL: totalPnL,
                totalUnrealizedPnLRate: pnlRate,
                totalTodayPnL: todayPnL,
                count: list.count
            )
        }
        .sorted { $0.totalMarketValue > $1.totalMarketValue }

        return (items, summaries)
    }

    public static func parseMarketStatus(json: Data) throws -> [MarketSessionStatus] {
        guard let root = try JSONSerialization.jsonObject(with: json) as? [String: Any],
            let list = root["market_time"] as? [[String: Any]]
        else {
            throw MCPClientError.invalidResponse("market_status 缺少 market_time 数组")
        }
        return list.compactMap { row in
            guard let market = row["market"] as? String,
                let status = row["trade_status"] as? String
            else {
                return nil
            }
            return MarketSessionStatus(
                market: market,
                tradeStatus: status,
                timestamp: row["timestamp"] as? String
            )
        }
    }
}

public struct MCPConnectionTestResult: Sendable, Equatable {
    public let latencyMs: Int
    public let sessions: [MarketSessionStatus]

    public init(latencyMs: Int, sessions: [MarketSessionStatus]) {
        self.latencyMs = latencyMs
        self.sessions = sessions
    }
}

public actor MCPClient {
    private let session: URLSession
    private var cachedHTTPSession: (endpoint: String, tokenHash: Int, sessionId: String)?
    private var rpcSequence: Int = 10

    public init(session: URLSession = .shared) {
        self.session = session
    }

    private func nextRPCId() -> Int {
        rpcSequence += 1
        return rpcSequence
    }

    public func fetchLiveQuotes(
        config: MarketConfig,
        symbols: [String],
        bearerToken: String? = nil
    ) async throws -> [MarketQuote] {
        let cleaned =
            symbols
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() }
            .filter { !$0.isEmpty }
        guard !cleaned.isEmpty else { return [] }
        let quoteData = try await callTool(
            config: config,
            toolName: "quote",
            arguments: ["symbols": cleaned],
            bearerToken: bearerToken
        )
        return try LongbridgeResponseParser.parseQuotes(quoteJSON: quoteData)
    }

    public func fetchIntraday(
        config: MarketConfig,
        symbol: String,
        bearerToken: String? = nil
    ) async throws -> [IntradayPoint] {
        var lastError: Error?

        // Tier 1: Fast regular-session intraday (30-390 points)
        do {
            let data = try await callTool(
                config: config,
                toolName: "intraday",
                arguments: [
                    "symbol": symbol,
                    "trade_sessions": "intraday",
                ],
                bearerToken: bearerToken
            )
            let parsed = try LongbridgeResponseParser.parseIntraday(json: data)
            if parsed.count >= 2 {
                return parsed
            }
        } catch MCPClientError.unauthorized {
            throw MCPClientError.unauthorized
        } catch {
            lastError = error
        }

        // Tier 2: Extended sessions (pre-market / post-market / overnight)
        do {
            let data = try await callTool(
                config: config,
                toolName: "intraday",
                arguments: [
                    "symbol": symbol,
                    "trade_sessions": "all",
                ],
                bearerToken: bearerToken
            )
            let parsed = try LongbridgeResponseParser.parseIntraday(json: data)
            if parsed.count >= 2 {
                return parsed
            }
        } catch MCPClientError.unauthorized {
            throw MCPClientError.unauthorized
        } catch {
            lastError = error
        }

        // Tier 3: 5-minute candlesticks converted to intraday line with VWAP
        do {
            let data = try await callTool(
                config: config,
                toolName: "candlesticks",
                arguments: [
                    "symbol": symbol,
                    "period": "5m",
                    "count": 78,
                    "forward_adjust": true,
                    "trade_sessions": "all",
                ],
                bearerToken: bearerToken
            )
            let bars = try LongbridgeResponseParser.parseCandlesticks(json: data)
            let points = LongbridgeResponseParser.intradayPoints(from: bars)
            if points.count >= 2 {
                return points
            }
        } catch MCPClientError.unauthorized {
            throw MCPClientError.unauthorized
        } catch {
            lastError = error
        }

        if let lastError {
            throw lastError
        }
        return []
    }

    public func fetchCandlesticks(
        config: MarketConfig,
        symbol: String,
        timeframe: ChartTimeframe,
        bearerToken: String? = nil
    ) async throws -> [CandleBar] {
        let data = try await callTool(
            config: config,
            toolName: "candlesticks",
            arguments: [
                "symbol": symbol,
                "period": timeframe.candlePeriod,
                "count": timeframe.candleCount,
                "forward_adjust": true,
                "trade_sessions": "intraday",
            ],
            bearerToken: bearerToken
        )
        let bars = try LongbridgeResponseParser.parseCandlesticks(json: data)
        if bars.count < 2 && timeframe == .fiveDay {
            let fallbackData = try await callTool(
                config: config,
                toolName: "candlesticks",
                arguments: [
                    "symbol": symbol,
                    "period": timeframe.candlePeriod,
                    "count": timeframe.candleCount,
                    "forward_adjust": true,
                    "trade_sessions": "all",
                ],
                bearerToken: bearerToken
            )
            return try LongbridgeResponseParser.parseCandlesticks(json: fallbackData)
        }
        return bars
    }

    public func fetchHoldingsSnapshot(
        config: MarketConfig,
        bearerToken: String? = nil,
        cachedStaticInfos: [String: StockStaticInfo] = [:]
    ) async throws -> HoldingsSnapshot {
        guard config.isConfigured else {
            throw MCPClientError.notConfigured("请先登录长桥证券")
        }

        let indexFields = ["LastDone", "ChangeValue", "ChangeRate", "YtdChangeRate"]

        if config.effectiveTransport == .http {
            return try await fetchHoldingsSnapshotHTTP(
                config: config,
                indexFields: indexFields,
                cachedStaticInfos: cachedStaticInfos,
                bearerToken: bearerToken
            )
        }

        let posData = try await callTool(
            config: config,
            toolName: "stock_positions",
            arguments: [:],
            bearerToken: bearerToken
        )
        let positions = try LongbridgeResponseParser.parseStockPositions(json: posData)
        let statusData = try? await callTool(
            config: config,
            toolName: "market_status",
            arguments: [:],
            bearerToken: bearerToken
        )
        let sessions = (try? statusData.map { try LongbridgeResponseParser.parseMarketStatus(json: $0) }) ?? []

        guard !positions.isEmpty else {
            return HoldingsSnapshot(
                holdings: [], summaries: [], sessions: sessions, staticInfos: cachedStaticInfos, fetchedAt: Date())
        }

        let symbols = positions.map(\.symbol)
        let quoteData = try await callTool(
            config: config,
            toolName: "quote",
            arguments: ["symbols": symbols],
            bearerToken: bearerToken
        )
        let calcData = try? await callTool(
            config: config,
            toolName: "calc_indexes",
            arguments: ["symbols": symbols, "indexes": indexFields],
            bearerToken: bearerToken
        )

        var mergedStatic = cachedStaticInfos
        let missingStatic = symbols.filter { mergedStatic[$0] == nil }
        if !missingStatic.isEmpty,
            let staticData = try? await callTool(
                config: config, toolName: "static_info", arguments: ["symbols": missingStatic], bearerToken: bearerToken
            ),
            let parsedStatic = try? LongbridgeResponseParser.parseStaticInfo(json: staticData)
        {
            mergedStatic.merge(parsedStatic) { _, new in new }
        }

        let quotes = try LongbridgeResponseParser.parseQuotes(
            quoteJSON: quoteData, calcIndexesJSON: calcData, staticInfos: mergedStatic)
        let (holdings, summaries) = LongbridgeResponseParser.buildHoldings(
            positions: positions, quotes: quotes, staticInfos: mergedStatic)
        return HoldingsSnapshot(
            holdings: holdings, summaries: summaries, sessions: sessions, staticInfos: mergedStatic, fetchedAt: Date())
    }

    private func fetchHoldingsSnapshotHTTP(
        config: MarketConfig,
        indexFields: [String],
        cachedStaticInfos: [String: StockStaticInfo],
        bearerToken: String?
    ) async throws -> HoldingsSnapshot {
        let endpoint = config.effectiveHTTPURL
        guard let url = URL(string: endpoint), let scheme = url.scheme, scheme.hasPrefix("http") else {
            throw MCPClientError.invalidEndpoint(endpoint)
        }

        // Reuse one initialized session across all read-only holdings calls
        let initReq = try makeInitializeRequest(id: 1)
        let (_, sessionId) = try await postHTTP(url: url, body: initReq, sessionId: nil, bearerToken: bearerToken)
        let notif = try makeInitializedNotification()
        _ = try? await postHTTP(url: url, body: notif, sessionId: sessionId, bearerToken: bearerToken)

        var nextId = 2
        func invokeReadOnly(id: Int, tool: String, args: [String: Any]) async throws -> Data {
            guard MCPReadOnlyPolicy.isAllowed(toolName: tool) else {
                throw MCPClientError.blockedNonPublicTool(tool)
            }
            let body = try makeToolCallRequest(id: id, toolName: tool, arguments: args)
            let (resp, _) = try await postHTTP(url: url, body: body, sessionId: sessionId, bearerToken: bearerToken)
            return try unwrapToolResult(from: resp)
        }

        let posId = nextId
        nextId += 1
        let posData = try await invokeReadOnly(id: posId, tool: "stock_positions", args: [:])
        let positions = try LongbridgeResponseParser.parseStockPositions(json: posData)

        let statusId = nextId
        nextId += 1
        let statusData = try? await invokeReadOnly(id: statusId, tool: "market_status", args: [:])
        let sessions = (try? statusData.map { try LongbridgeResponseParser.parseMarketStatus(json: $0) }) ?? []

        guard !positions.isEmpty else {
            return HoldingsSnapshot(
                holdings: [], summaries: [], sessions: sessions, staticInfos: cachedStaticInfos, fetchedAt: Date())
        }

        let symbols = positions.map(\.symbol)
        let quoteId = nextId
        nextId += 1
        let quoteData = try await invokeReadOnly(id: quoteId, tool: "quote", args: ["symbols": symbols])
        let calcId = nextId
        nextId += 1
        let calcData = try? await invokeReadOnly(
            id: calcId, tool: "calc_indexes", args: ["symbols": symbols, "indexes": indexFields])

        var mergedStatic = cachedStaticInfos
        let missingStatic = symbols.filter { mergedStatic[$0] == nil }
        if !missingStatic.isEmpty {
            let staticId = nextId
            nextId += 1
            if let staticData = try? await invokeReadOnly(
                id: staticId, tool: "static_info", args: ["symbols": missingStatic]),
                let parsedStatic = try? LongbridgeResponseParser.parseStaticInfo(json: staticData)
            {
                mergedStatic.merge(parsedStatic) { _, new in new }
            }
        }

        let quotes = try LongbridgeResponseParser.parseQuotes(
            quoteJSON: quoteData, calcIndexesJSON: calcData, staticInfos: mergedStatic)
        let (holdings, summaries) = LongbridgeResponseParser.buildHoldings(
            positions: positions, quotes: quotes, staticInfos: mergedStatic)
        return HoldingsSnapshot(
            holdings: holdings, summaries: summaries, sessions: sessions, staticInfos: mergedStatic, fetchedAt: Date())
    }

    public func callTool(
        config: MarketConfig,
        toolName: String,
        arguments: [String: Any],
        bearerToken: String? = nil
    ) async throws -> Data {
        guard MCPReadOnlyPolicy.isAllowed(toolName: toolName) else {
            throw MCPClientError.blockedNonPublicTool(toolName)
        }

        switch config.effectiveTransport {
        case .stdio:
            return try await callViaStdio(config: config, toolName: toolName, arguments: arguments)
        case .http:
            return try await callViaHTTP(
                config: config, toolName: toolName, arguments: arguments, bearerToken: bearerToken)
        }
    }

    private func makeInitializeRequest(id: Int) throws -> Data {
        let payload: [String: Any] = [
            "jsonrpc": "2.0",
            "id": id,
            "method": "initialize",
            "params": [
                "protocolVersion": "2024-11-05",
                "capabilities": [:],
                "clientInfo": [
                    "name": "Cashflow",
                    "version": "1.0.0",
                ],
            ],
        ]
        return try JSONSerialization.data(withJSONObject: payload)
    }

    private func makeInitializedNotification() throws -> Data {
        let payload: [String: Any] = [
            "jsonrpc": "2.0",
            "method": "notifications/initialized",
        ]
        return try JSONSerialization.data(withJSONObject: payload)
    }

    private func makeToolCallRequest(id: Int, toolName: String, arguments: [String: Any]) throws -> Data {
        let payload: [String: Any] = [
            "jsonrpc": "2.0",
            "id": id,
            "method": "tools/call",
            "params": [
                "name": toolName,
                "arguments": arguments,
            ],
        ]
        return try JSONSerialization.data(withJSONObject: payload)
    }

    private func unwrapToolResult(from responseData: Data) throws -> Data {
        guard let root = try JSONSerialization.jsonObject(with: responseData) as? [String: Any] else {
            throw MCPClientError.invalidResponse("非 JSON 对象响应")
        }
        if let err = root["error"] as? [String: Any] {
            let message = (err["message"] as? String) ?? "未知错误"
            throw MCPClientError.protocolError(message)
        }
        guard let result = root["result"] as? [String: Any] else {
            throw MCPClientError.invalidResponse("缺少 result 字段")
        }
        if let isError = result["isError"] as? Bool, isError {
            let text = extractTextContent(from: result) ?? "工具返回错误"
            throw MCPClientError.protocolError(text)
        }
        if let text = extractTextContent(from: result), let data = text.data(using: .utf8) {
            return data
        }
        if let structured = result["structuredContent"] {
            return try JSONSerialization.data(withJSONObject: structured)
        }
        return try JSONSerialization.data(withJSONObject: result)
    }

    private func extractTextContent(from result: [String: Any]) -> String? {
        guard let contents = result["content"] as? [[String: Any]] else { return nil }
        let texts = contents.compactMap { $0["text"] as? String }
        guard let first = texts.first else { return nil }
        if texts.count > 1,
            let firstData = first.data(using: .utf8),
            (try? JSONSerialization.jsonObject(with: firstData)) == nil
        {
            return texts.joined()
        }
        return first
    }

    private func postHTTP(
        url: URL,
        body: Data,
        sessionId: String?,
        bearerToken: String?
    ) async throws -> (Data, String?) {
        var request = URLRequest(url: url, timeoutInterval: 25)
        request.httpMethod = "POST"
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json, text/event-stream", forHTTPHeaderField: "Accept")
        if let bearerToken, !bearerToken.isEmpty {
            request.setValue("Bearer \(bearerToken)", forHTTPHeaderField: "Authorization")
        }
        if let sessionId {
            request.setValue(sessionId, forHTTPHeaderField: "Mcp-Session-Id")
        }
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw MCPClientError.transportError("非 HTTP 响应")
        }
        if http.statusCode == 401 {
            throw MCPClientError.unauthorized
        }
        guard (200...299).contains(http.statusCode) else {
            throw MCPClientError.transportError("HTTP \(http.statusCode)")
        }
        let nextSession = http.value(forHTTPHeaderField: "Mcp-Session-Id") ?? sessionId
        return (extractJSONFromPossibleSSE(data), nextSession)
    }

    public func testConnection(
        config: MarketConfig,
        bearerToken: String? = nil
    ) async throws -> MCPConnectionTestResult {
        guard config.isConfigured else {
            throw MCPClientError.notConfigured("请先登录长桥证券")
        }
        let started = ContinuousClock.now
        let statusData = try await callTool(
            config: config,
            toolName: "market_status",
            arguments: [:],
            bearerToken: bearerToken
        )
        let elapsed = ContinuousClock.now - started
        let ms = Int((Double(elapsed.components.seconds) * 1000.0) + (Double(elapsed.components.attoseconds) / 1e15))
        let sessions = (try? LongbridgeResponseParser.parseMarketStatus(json: statusData)) ?? []
        return MCPConnectionTestResult(latencyMs: max(1, ms), sessions: sessions)
    }

    private func ensureHTTPSession(url: URL, bearerToken: String?) async throws -> String {
        let endpoint = url.absoluteString
        let tokenHash = bearerToken?.hashValue ?? 0
        if let cached = cachedHTTPSession,
            cached.endpoint == endpoint,
            cached.tokenHash == tokenHash
        {
            return cached.sessionId
        }
        let initReq = try makeInitializeRequest(id: nextRPCId())
        let (_, sessionId) = try await postHTTP(url: url, body: initReq, sessionId: nil, bearerToken: bearerToken)
        let notif = try makeInitializedNotification()
        _ = try? await postHTTP(url: url, body: notif, sessionId: sessionId, bearerToken: bearerToken)
        let resolved = sessionId ?? ""
        cachedHTTPSession = (endpoint: endpoint, tokenHash: tokenHash, sessionId: resolved)
        return resolved
    }

    private func callViaHTTP(
        config: MarketConfig,
        toolName: String,
        arguments: [String: Any],
        bearerToken: String?
    ) async throws -> Data {
        let trimmed = config.effectiveHTTPURL
        guard let url = URL(string: trimmed), let scheme = url.scheme, scheme.hasPrefix("http") else {
            throw MCPClientError.invalidEndpoint(trimmed)
        }

        let hadCached = cachedHTTPSession != nil
        let sessionId = try await ensureHTTPSession(url: url, bearerToken: bearerToken)
        let activeSession: String? = sessionId.isEmpty ? nil : sessionId

        do {
            let callReq = try makeToolCallRequest(id: nextRPCId(), toolName: toolName, arguments: arguments)
            let (callResp, _) = try await postHTTP(
                url: url, body: callReq, sessionId: activeSession, bearerToken: bearerToken)
            return try unwrapToolResult(from: callResp)
        } catch MCPClientError.unauthorized {
            cachedHTTPSession = nil
            throw MCPClientError.unauthorized
        } catch {
            if hadCached {
                // Retry once with a fresh initialized session
                cachedHTTPSession = nil
                let freshId = try await ensureHTTPSession(url: url, bearerToken: bearerToken)
                let freshSession: String? = freshId.isEmpty ? nil : freshId
                let callReq = try makeToolCallRequest(id: nextRPCId(), toolName: toolName, arguments: arguments)
                let (callResp, _) = try await postHTTP(
                    url: url, body: callReq, sessionId: freshSession, bearerToken: bearerToken)
                return try unwrapToolResult(from: callResp)
            }
            throw error
        }
    }

    private func extractJSONFromPossibleSSE(_ data: Data) -> Data {
        guard let raw = String(data: data, encoding: .utf8), raw.contains("data:") else {
            return data
        }
        let lines = raw.components(separatedBy: .newlines)
        for line in lines.reversed() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("data:") {
                let jsonStr = trimmed.dropFirst(5).trimmingCharacters(in: .whitespaces)
                if jsonStr.hasPrefix("{"), let jsonData = jsonStr.data(using: .utf8) {
                    return jsonData
                }
            }
        }
        return data
    }

    private func callViaStdio(
        config: MarketConfig,
        toolName: String,
        arguments: [String: Any]
    ) async throws -> Data {
        let cmd = config.command.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cmd.isEmpty else {
            throw MCPClientError.notConfigured("MCP 命令为空")
        }

        let initLine = try makeInitializeRequest(id: 1)
        let notifLine = try makeInitializedNotification()
        let callLine = try makeToolCallRequest(id: 2, toolName: toolName, arguments: arguments)

        let args = config.arguments
        return try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let process = Process()
                if cmd.contains("/") {
                    process.executableURL = URL(fileURLWithPath: cmd)
                    process.arguments = args
                } else {
                    process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
                    process.arguments = [cmd] + args
                }

                let stdinPipe = Pipe()
                let stdoutPipe = Pipe()
                let stderrPipe = Pipe()
                process.standardInput = stdinPipe
                process.standardOutput = stdoutPipe
                process.standardError = stderrPipe

                do {
                    try process.run()
                } catch {
                    continuation.resume(throwing: MCPClientError.processLaunchFailed(error.localizedDescription))
                    return
                }

                let writeHandle = stdinPipe.fileHandleForWriting
                let newline = Data([0x0A])
                writeHandle.write(initLine + newline)
                writeHandle.write(notifLine + newline)
                writeHandle.write(callLine + newline)
                try? writeHandle.close()

                let outputData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
                let errorData = stderrPipe.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()

                guard let text = String(data: outputData, encoding: .utf8) else {
                    continuation.resume(throwing: MCPClientError.invalidResponse("输出不是有效 UTF-8"))
                    return
                }

                let lines = text.components(separatedBy: .newlines)
                for line in lines {
                    let trimmed = line.trimmingCharacters(in: .whitespaces)
                    guard trimmed.hasPrefix("{"),
                        let lineData = trimmed.data(using: .utf8),
                        let obj = try? JSONSerialization.jsonObject(with: lineData) as? [String: Any],
                        let id = obj["id"] as? Int, id == 2
                    else {
                        continue
                    }
                    do {
                        let unwrapped = try self.unwrapSync(lineData)
                        continuation.resume(returning: unwrapped)
                    } catch {
                        continuation.resume(throwing: error)
                    }
                    return
                }

                let stderrText =
                    String(data: errorData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                let msg = stderrText.isEmpty ? "未收到 id=2 的 JSON-RPC 响应" : stderrText
                continuation.resume(throwing: MCPClientError.transportError(msg))
            }
        }
    }

    nonisolated private func unwrapSync(_ responseData: Data) throws -> Data {
        guard let root = try JSONSerialization.jsonObject(with: responseData) as? [String: Any] else {
            throw MCPClientError.invalidResponse("非 JSON 对象响应")
        }
        if let err = root["error"] as? [String: Any] {
            let message = (err["message"] as? String) ?? "未知错误"
            throw MCPClientError.protocolError(message)
        }
        guard let result = root["result"] as? [String: Any] else {
            throw MCPClientError.invalidResponse("缺少 result 字段")
        }
        if let isError = result["isError"] as? Bool, isError {
            if let contents = result["content"] as? [[String: Any]],
                let text = contents.first?["text"] as? String
            {
                throw MCPClientError.protocolError(text)
            }
            throw MCPClientError.protocolError("工具返回错误")
        }
        if let contents = result["content"] as? [[String: Any]],
            let text = contents.first?["text"] as? String,
            let data = text.data(using: .utf8)
        {
            return data
        }
        return try JSONSerialization.data(withJSONObject: result)
    }
}
