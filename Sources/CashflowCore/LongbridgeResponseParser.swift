import Foundation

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
