import Foundation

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

    public static func formatCostDeltaPercent(price: Double, costPrice: Double) -> String? {
        guard price.isFinite, costPrice.isFinite, costPrice > 0 else { return nil }
        let pct = ((price - costPrice) / costPrice) * 100.0
        guard pct.isFinite else { return nil }
        let sign = pct >= 0 ? "+" : ""
        return String(format: "%@%.1f%%", sign, pct)
    }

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
