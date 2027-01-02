import Foundation
import os

public struct MCPConnectionTestResult: Sendable, Equatable {
    public let latencyMs: Int
    public let sessions: [MarketSessionStatus]

    public init(latencyMs: Int, sessions: [MarketSessionStatus]) {
        self.latencyMs = latencyMs
        self.sessions = sessions
    }
}

public actor MCPClient {
    private let logger = Logger(subsystem: "dev.cashflow.app", category: "mcp")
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
        try await resolveIntradayWithFallback(symbol: symbol) { toolName, arguments in
            try await callTool(
                config: config,
                toolName: toolName,
                arguments: arguments,
                bearerToken: bearerToken
            )
        }
    }

    func resolveIntradayWithFallback(
        symbol: String,
        invoke: (String, [String: Any]) async throws -> Data
    ) async throws -> [IntradayPoint] {
        var lastError: Error?

        // Tier 1: Fast regular-session intraday (30-390 points)
        do {
            let data = try await invoke(
                "intraday",
                [
                    "symbol": symbol,
                    "trade_sessions": "intraday",
                ]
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
            let data = try await invoke(
                "intraday",
                [
                    "symbol": symbol,
                    "trade_sessions": "all",
                ]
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
            let data = try await invoke(
                "candlesticks",
                [
                    "symbol": symbol,
                    "period": "5m",
                    "count": 78,
                    "forward_adjust": true,
                    "trade_sessions": "all",
                ]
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

        return try await executeWithSingleSessionRetry(
            hadCachedSession: hadCached,
            toolName: toolName,
            primary: {
                let callReq = try makeToolCallRequest(id: nextRPCId(), toolName: toolName, arguments: arguments)
                let (callResp, _) = try await postHTTP(
                    url: url, body: callReq, sessionId: activeSession, bearerToken: bearerToken)
                return try unwrapToolResult(from: callResp)
            },
            retryWithFreshSession: {
                let freshId = try await ensureHTTPSession(url: url, bearerToken: bearerToken)
                let freshSession: String? = freshId.isEmpty ? nil : freshId
                let callReq = try makeToolCallRequest(id: nextRPCId(), toolName: toolName, arguments: arguments)
                let (callResp, _) = try await postHTTP(
                    url: url, body: callReq, sessionId: freshSession, bearerToken: bearerToken)
                return try unwrapToolResult(from: callResp)
            }
        )
    }

    func executeWithSingleSessionRetry<T>(
        hadCachedSession: Bool,
        toolName: String,
        primary: () async throws -> T,
        retryWithFreshSession: () async throws -> T
    ) async throws -> T {
        do {
            return try await primary()
        } catch MCPClientError.unauthorized {
            cachedHTTPSession = nil
            throw MCPClientError.unauthorized
        } catch {
            if hadCachedSession {
                logger.notice("Recovered cached HTTP session for tool \(toolName, privacy: .public)")
                cachedHTTPSession = nil
                return try await retryWithFreshSession()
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
