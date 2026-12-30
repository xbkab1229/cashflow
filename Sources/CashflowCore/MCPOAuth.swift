import CryptoKit
import Darwin
import Foundation
import Security

public enum MCPBuiltinProvider: String, Sendable, Equatable, CaseIterable {
    case longbridgeGlobal
    case longbridgeCN

    public var serverURL: URL {
        switch self {
        case .longbridgeGlobal:
            return URL(string: "https://mcp.longbridge.com")!
        case .longbridgeCN:
            return URL(string: "https://mcp.longbridge.cn")!
        }
    }

    public var providerKey: String { rawValue }
}

public enum MCPOAuthError: Error, LocalizedError, Sendable, Equatable {
    case discoveryFailed(String)
    case clientRegistrationUnavailable(String)
    case clientRegistrationFailed(String)
    case callbackServerFailed(String)
    case callbackTimedOut
    case callbackInvalidState
    case authorizationDenied(String)
    case tokenExchangeFailed(String)
    case tokenRefreshFailed(String)
    case cancelled

    public var errorDescription: String? {
        switch self {
        case .discoveryFailed(let msg):
            return "OAuth 元数据发现失败：\(msg)"
        case .clientRegistrationUnavailable(let msg):
            return msg
        case .clientRegistrationFailed(let msg):
            return "客户端动态注册失败：\(msg)"
        case .callbackServerFailed(let msg):
            return "本机回调服务启动失败：\(msg)"
        case .callbackTimedOut:
            return "等待浏览器登录超时，请重试"
        case .callbackInvalidState:
            return "授权状态校验失败（state 不匹配），已拒绝"
        case .authorizationDenied(let msg):
            return "未完成授权：\(msg)"
        case .tokenExchangeFailed(let msg):
            return "换取访问令牌失败：\(msg)"
        case .tokenRefreshFailed(let msg):
            return "刷新访问令牌失败，请重新登录：\(msg)"
        case .cancelled:
            return "已取消授权"
        }
    }
}

public struct PKCEPair: Sendable, Equatable {
    public let verifier: String
    public let challenge: String

    public init(verifier: String, challenge: String) {
        self.verifier = verifier
        self.challenge = challenge
    }

    public static func base64URLEncode(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    public static func challenge(for verifier: String) -> String {
        let digest = SHA256.hash(data: Data(verifier.utf8))
        return base64URLEncode(Data(digest))
    }

    public static func generate() -> PKCEPair {
        var bytes = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        let verifier = base64URLEncode(Data(bytes))
        return PKCEPair(verifier: verifier, challenge: challenge(for: verifier))
    }

    public static func randomState() -> String {
        var bytes = [UInt8](repeating: 0, count: 24)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return base64URLEncode(Data(bytes))
    }
}

public struct MCPProtectedResourceMetadata: Codable, Sendable, Equatable {
    public let resource: String?
    public let authorizationServers: [String]?
    public let scopesSupported: [String]?

    enum CodingKeys: String, CodingKey {
        case resource
        case authorizationServers = "authorization_servers"
        case scopesSupported = "scopes_supported"
    }
}

public struct MCPAuthorizationServerMetadata: Codable, Sendable, Equatable {
    public let issuer: String?
    public let authorizationEndpoint: String
    public let tokenEndpoint: String
    public let revocationEndpoint: String?
    public let registrationEndpoint: String?
    public let scopesSupported: [String]?
    public let codeChallengeMethodsSupported: [String]?

    enum CodingKeys: String, CodingKey {
        case issuer
        case authorizationEndpoint = "authorization_endpoint"
        case tokenEndpoint = "token_endpoint"
        case revocationEndpoint = "revocation_endpoint"
        case registrationEndpoint = "registration_endpoint"
        case scopesSupported = "scopes_supported"
        case codeChallengeMethodsSupported = "code_challenge_methods_supported"
    }
}

public struct MCPOAuthTokenSet: Codable, Sendable, Equatable {
    public let providerKey: String
    public let resourceURL: String
    public let clientId: String
    public let tokenEndpoint: String
    public let revocationEndpoint: String?
    public let accessToken: String
    public let refreshToken: String?
    public let tokenType: String
    public let expiresAt: Date?

    public init(
        providerKey: String,
        resourceURL: String,
        clientId: String,
        tokenEndpoint: String,
        revocationEndpoint: String?,
        accessToken: String,
        refreshToken: String?,
        tokenType: String = "Bearer",
        expiresAt: Date?
    ) {
        self.providerKey = providerKey
        self.resourceURL = resourceURL
        self.clientId = clientId
        self.tokenEndpoint = tokenEndpoint
        self.revocationEndpoint = revocationEndpoint
        self.accessToken = accessToken
        self.refreshToken = refreshToken
        self.tokenType = tokenType
        self.expiresAt = expiresAt
    }

    public func isExpired(leewaySeconds: TimeInterval = 60, now: Date = Date()) -> Bool {
        guard let expiresAt else { return false }
        return now.addingTimeInterval(leewaySeconds) >= expiresAt
    }
}

public struct MCPOAuthDiscoveryResult: Sendable, Equatable {
    public let resourceURL: String
    public let resourceMetadata: MCPProtectedResourceMetadata?
    public let authMetadata: MCPAuthorizationServerMetadata
}

public enum MCPOAuthDiscovery {
    public static func parseResourceMetadataURL(from wwwAuthenticate: String?) -> URL? {
        guard let header = wwwAuthenticate, !header.isEmpty else { return nil }
        let pattern = #"resource_metadata="([^"]+)""#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
            let match = regex.firstMatch(in: header, range: NSRange(header.startIndex..., in: header)),
            let range = Range(match.range(at: 1), in: header)
        else {
            return nil
        }
        return URL(string: String(header[range]))
    }

    public static func discover(
        serverURL: URL,
        session: URLSession = .shared
    ) async throws -> MCPOAuthDiscoveryResult {
        var resourceMeta: MCPProtectedResourceMetadata?

        // 1. Try RFC 9728 protected resource metadata directly at <serverURL>/.well-known/oauth-protected-resource
        let directPRM = serverURL.appendingPathComponent(".well-known/oauth-protected-resource")
        if let (data, resp) = try? await session.data(from: directPRM),
            let http = resp as? HTTPURLResponse,
            (200...299).contains(http.statusCode),
            let decoded = try? JSONDecoder().decode(MCPProtectedResourceMetadata.self, from: data)
        {
            resourceMeta = decoded
        }

        // 2. If not found, probe the MCP server URL for WWW-Authenticate: Bearer resource_metadata="..."
        if resourceMeta == nil {
            var probe = URLRequest(url: serverURL, timeoutInterval: 10)
            probe.httpMethod = "GET"
            if let (_, resp) = try? await session.data(for: probe),
                let http = resp as? HTTPURLResponse,
                let prmURL = parseResourceMetadataURL(from: http.value(forHTTPHeaderField: "WWW-Authenticate")),
                let (prmData, prmResp) = try? await session.data(from: prmURL),
                let prmHTTP = prmResp as? HTTPURLResponse,
                (200...299).contains(prmHTTP.statusCode),
                let decoded = try? JSONDecoder().decode(MCPProtectedResourceMetadata.self, from: prmData)
            {
                resourceMeta = decoded
            }
        }

        // 3. Resolve Authorization Server origin
        let authBaseString =
            resourceMeta?.authorizationServers?.first
            ?? originString(of: serverURL)
        guard let authBaseURL = URL(string: authBaseString) else {
            throw MCPOAuthError.discoveryFailed("无效的授权服务器地址：\(authBaseString)")
        }

        let asWellKnown = authBaseURL.appendingPathComponent(".well-known/oauth-authorization-server")
        let (asData, asResp) = try await session.data(from: asWellKnown)
        guard let asHTTP = asResp as? HTTPURLResponse, (200...299).contains(asHTTP.statusCode) else {
            throw MCPOAuthError.discoveryFailed("无法读取授权服务器配置（\(asWellKnown.absoluteString)）")
        }

        let decoder = JSONDecoder()
        guard let authMeta = try? decoder.decode(MCPAuthorizationServerMetadata.self, from: asData) else {
            throw MCPOAuthError.discoveryFailed("授权服务器元数据格式异常")
        }

        return MCPOAuthDiscoveryResult(
            resourceURL: resourceMeta?.resource ?? serverURL.absoluteString,
            resourceMetadata: resourceMeta,
            authMetadata: authMeta
        )
    }

    private static func originString(of url: URL) -> String {
        var comps = URLComponents()
        comps.scheme = url.scheme ?? "https"
        comps.host = url.host
        comps.port = url.port
        return comps.string ?? url.absoluteString
    }
}

public final class LoopbackCallbackServer: @unchecked Sendable {
    private let queue = DispatchQueue(label: "dev.cashflow.oauth.loopback")
    private let stateLock = NSLock()
    private var serverFD: Int32 = -1
    private var stopped: Bool = false
    private let language: AppLanguage

    public private(set) var port: UInt16 = 0

    public var redirectURI: String {
        "http://127.0.0.1:\(port)/callback"
    }

    public init(language: AppLanguage = .zhHans) {
        self.language = language
    }

    deinit {
        stop()
    }

    public func start() async throws {
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else {
            throw MCPOAuthError.callbackServerFailed("socket() errno=\(errno)")
        }

        var reuse: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &reuse, socklen_t(MemoryLayout<Int32>.size))

        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = 0  // ephemeral free port
        addr.sin_addr = in_addr(s_addr: inet_addr("127.0.0.1"))

        let bindResult = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                bind(fd, sockPtr, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard bindResult == 0 else {
            let err = errno
            close(fd)
            throw MCPOAuthError.callbackServerFailed("bind() errno=\(err)")
        }

        guard listen(fd, 4) == 0 else {
            let err = errno
            close(fd)
            throw MCPOAuthError.callbackServerFailed("listen() errno=\(err)")
        }

        var assigned = sockaddr_in()
        var len = socklen_t(MemoryLayout<sockaddr_in>.size)
        let nameResult = withUnsafeMutablePointer(to: &assigned) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                getsockname(fd, sockPtr, &len)
            }
        }
        guard nameResult == 0 else {
            let err = errno
            close(fd)
            throw MCPOAuthError.callbackServerFailed("getsockname() errno=\(err)")
        }

        stateLock.withLock {
            self.serverFD = fd
            self.stopped = false
        }

        self.port = UInt16(bigEndian: assigned.sin_port)
    }

    public func waitForCode(expectedState: String, timeoutSeconds: TimeInterval = 180) async throws -> String {
        let fd = stateLock.withLock { self.serverFD }
        guard fd >= 0 else {
            throw MCPOAuthError.callbackServerFailed("回调服务尚未启动")
        }

        let lang = self.language
        let deadline = Date().addingTimeInterval(timeoutSeconds)

        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                queue.async { [weak self] in
                    guard let self else {
                        continuation.resume(throwing: MCPOAuthError.cancelled)
                        return
                    }

                    while true {
                        if self.isStopped {
                            continuation.resume(throwing: MCPOAuthError.cancelled)
                            return
                        }
                        let remaining = deadline.timeIntervalSinceNow
                        if remaining <= 0 {
                            self.stop()
                            continuation.resume(throwing: MCPOAuthError.callbackTimedOut)
                            return
                        }

                        var pfd = pollfd(fd: fd, events: Int16(POLLIN), revents: 0)
                        let pollMs = Int32(min(500.0, max(50.0, remaining * 1000.0)))
                        let pr = poll(&pfd, 1, pollMs)
                        if pr < 0 {
                            if errno == EINTR { continue }
                            if self.isStopped {
                                continuation.resume(throwing: MCPOAuthError.cancelled)
                            } else {
                                continuation.resume(
                                    throwing: MCPOAuthError.callbackServerFailed("poll() errno=\(errno)"))
                            }
                            return
                        }
                        if pr == 0 { continue }

                        var clientAddr = sockaddr_in()
                        var clientLen = socklen_t(MemoryLayout<sockaddr_in>.size)
                        let clientFD = withUnsafeMutablePointer(to: &clientAddr) { ptr in
                            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                                accept(fd, sockPtr, &clientLen)
                            }
                        }
                        guard clientFD >= 0 else { continue }

                        var buf = [UInt8](repeating: 0, count: 8192)
                        let n = recv(clientFD, &buf, buf.count, 0)
                        guard n > 0, let raw = String(bytes: buf[0..<n], encoding: .utf8) else {
                            close(clientFD)
                            continue
                        }

                        guard let parsed = Self.parseHTTPRequestTarget(raw) else {
                            Self.sendHTTP(fd: clientFD, status: "400 Bad Request", html: "<h3>Bad Request</h3>")
                            continue
                        }
                        if parsed.path != "/callback" {
                            Self.sendHTTP(fd: clientFD, status: "404 Not Found", html: "<h3>Not Found</h3>")
                            continue
                        }

                        if let errDesc = parsed.query["error_description"] ?? parsed.query["error"] {
                            Self.sendHTTP(
                                fd: clientFD, status: "200 OK",
                                html: Self.resultHTML(success: false, lang: lang, detail: errDesc))
                            self.stop()
                            continuation.resume(throwing: MCPOAuthError.authorizationDenied(errDesc))
                            return
                        }

                        guard let state = parsed.query["state"], state == expectedState else {
                            Self.sendHTTP(
                                fd: clientFD, status: "400 Bad Request",
                                html: Self.resultHTML(success: false, lang: lang, detail: "Invalid state"))
                            self.stop()
                            continuation.resume(throwing: MCPOAuthError.callbackInvalidState)
                            return
                        }

                        guard let code = parsed.query["code"], !code.isEmpty else {
                            Self.sendHTTP(
                                fd: clientFD, status: "400 Bad Request",
                                html: Self.resultHTML(success: false, lang: lang, detail: "Missing authorization code"))
                            self.stop()
                            continuation.resume(throwing: MCPOAuthError.authorizationDenied("缺少授权码"))
                            return
                        }

                        Self.sendHTTP(
                            fd: clientFD, status: "200 OK",
                            html: Self.resultHTML(success: true, lang: lang, detail: nil))
                        self.stop()
                        continuation.resume(returning: code)
                        return
                    }
                }
            }
        } onCancel: {
            self.stop()
        }
    }

    private var isStopped: Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        return stopped || serverFD < 0
    }

    public func stop() {
        stateLock.lock()
        stopped = true
        let fd = serverFD
        serverFD = -1
        stateLock.unlock()
        if fd >= 0 {
            close(fd)
        }
    }

    private static func parseHTTPRequestTarget(_ raw: String) -> (path: String, query: [String: String])? {
        guard let firstLine = raw.components(separatedBy: "\r\n").first else { return nil }
        let parts = firstLine.split(separator: " ")
        guard parts.count >= 2 else { return nil }
        let target = String(parts[1])
        guard let comps = URLComponents(string: "http://127.0.0.1\(target)") else { return nil }
        var dict: [String: String] = [:]
        for item in comps.queryItems ?? [] {
            dict[item.name] = item.value ?? ""
        }
        return (comps.path, dict)
    }

    private static func sendHTTP(fd: Int32, status: String, html: String) {
        let body = Data(html.utf8)
        let header =
            "HTTP/1.1 \(status)\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: \(body.count)\r\nConnection: close\r\n\r\n"
        var response = Data(header.utf8)
        response.append(body)
        response.withUnsafeBytes { rawBuf in
            guard let base = rawBuf.baseAddress else { return }
            var sent = 0
            while sent < rawBuf.count {
                let n = send(fd, base.advanced(by: sent), rawBuf.count - sent, 0)
                if n <= 0 { break }
                sent += n
            }
        }
        close(fd)
    }

    private static func resultHTML(success: Bool, lang: AppLanguage, detail: String?) -> String {
        let isZH = lang == .zhHans
        let title =
            success
            ? (isZH ? "Cashflow 授权成功" : "Cashflow Connected")
            : (isZH ? "授权未完成" : "Authorization Incomplete")
        let subtitle: String
        if success {
            subtitle =
                isZH
                ? "你可以关闭此浏览器标签页，返回 macOS 顶栏查看实时只读行情。"
                : "You can close this browser tab and return to Cashflow in your menu bar."
        } else {
            subtitle = detail ?? (isZH ? "请返回 Cashflow 重试。" : "Please return to Cashflow and try again.")
        }
        let accent = success ? "#137333" : "#C5221F"
        let bg = success ? "#E6F4EA" : "#FCE8E6"
        let icon = success ? "✓" : "!"
        return """
            <!DOCTYPE html>
            <html lang="\(isZH ? "zh-CN" : "en")">
            <head><meta charset="utf-8"><title>\(title)</title></head>
            <body style="margin:0;height:100vh;display:flex;align-items:center;justify-content:center;background:#F8F9FA;font-family:-apple-system,BlinkMacSystemFont,'SF Pro Text',sans-serif;color:#202124;">
              <div style="background:#FFF;border:1px solid #E0E2E0;border-radius:16px;padding:36px 40px;max-width:380px;text-align:center;box-shadow:0 8px 28px rgba(32,33,36,0.08);">
                <div style="width:48px;height:48px;border-radius:24px;background:\(bg);color:\(accent);font-size:24px;font-weight:700;line-height:48px;margin:0 auto 16px;">\(icon)</div>
                <h1 style="font-size:18px;margin:0 0 8px;">\(title)</h1>
                <p style="font-size:13px;color:#5F6368;line-height:1.5;margin:0;">\(subtitle)</p>
              </div>
            </body>
            </html>
            """
    }
}

public actor MCPOAuthClient {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func registerClient(
        registrationEndpoint: String,
        redirectURI: String,
        clientName: String = "Cashflow"
    ) async throws -> String {
        guard let url = URL(string: registrationEndpoint) else {
            throw MCPOAuthError.clientRegistrationFailed("无效的注册地址")
        }
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let payload: [String: Any] = [
            "client_name": clientName,
            "redirect_uris": [redirectURI],
            "grant_types": ["authorization_code", "refresh_token"],
            "response_types": ["code"],
            "token_endpoint_auth_method": "none",
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? ""
            throw MCPOAuthError.clientRegistrationFailed(body.isEmpty ? "HTTP 注册失败" : body)
        }
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let clientId = obj["client_id"] as? String, !clientId.isEmpty
        else {
            throw MCPOAuthError.clientRegistrationFailed("响应中缺少 client_id")
        }
        return clientId
    }

    public func buildAuthorizationURL(
        authEndpoint: String,
        clientId: String,
        redirectURI: String,
        state: String,
        codeChallenge: String,
        resourceURL: String?,
        scope: String?
    ) throws -> URL {
        guard var comps = URLComponents(string: authEndpoint) else {
            throw MCPOAuthError.discoveryFailed("无效的授权地址")
        }
        var items = [
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "client_id", value: clientId),
            URLQueryItem(name: "redirect_uri", value: redirectURI),
            URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "code_challenge", value: codeChallenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
        ]
        if let scope, !scope.isEmpty {
            items.append(URLQueryItem(name: "scope", value: scope))
        }
        if let resourceURL, !resourceURL.isEmpty {
            items.append(URLQueryItem(name: "resource", value: resourceURL))
        }
        comps.queryItems = items
        guard let url = comps.url else {
            throw MCPOAuthError.discoveryFailed("无法构造授权链接")
        }
        return url
    }

    public func exchangeCode(
        providerKey: String,
        discovery: MCPOAuthDiscoveryResult,
        clientId: String,
        code: String,
        redirectURI: String,
        codeVerifier: String
    ) async throws -> MCPOAuthTokenSet {
        guard let url = URL(string: discovery.authMetadata.tokenEndpoint) else {
            throw MCPOAuthError.tokenExchangeFailed("无效的 token_endpoint")
        }
        var form: [(String, String)] = [
            ("grant_type", "authorization_code"),
            ("code", code),
            ("redirect_uri", redirectURI),
            ("client_id", clientId),
            ("code_verifier", codeVerifier),
        ]
        if !discovery.resourceURL.isEmpty {
            form.append(("resource", discovery.resourceURL))
        }
        return try await postTokenRequest(
            url: url,
            form: form,
            providerKey: providerKey,
            resourceURL: discovery.resourceURL,
            clientId: clientId,
            revocationEndpoint: discovery.authMetadata.revocationEndpoint,
            existingRefreshToken: nil,
            isRefresh: false
        )
    }

    public func refresh(tokenSet: MCPOAuthTokenSet) async throws -> MCPOAuthTokenSet {
        guard let refreshToken = tokenSet.refreshToken, !refreshToken.isEmpty else {
            throw MCPOAuthError.tokenRefreshFailed("缺少 refresh_token")
        }
        guard let url = URL(string: tokenSet.tokenEndpoint) else {
            throw MCPOAuthError.tokenRefreshFailed("无效的 token_endpoint")
        }
        var form: [(String, String)] = [
            ("grant_type", "refresh_token"),
            ("refresh_token", refreshToken),
            ("client_id", tokenSet.clientId),
        ]
        if !tokenSet.resourceURL.isEmpty {
            form.append(("resource", tokenSet.resourceURL))
        }
        return try await postTokenRequest(
            url: url,
            form: form,
            providerKey: tokenSet.providerKey,
            resourceURL: tokenSet.resourceURL,
            clientId: tokenSet.clientId,
            revocationEndpoint: tokenSet.revocationEndpoint,
            existingRefreshToken: refreshToken,
            isRefresh: true
        )
    }

    public func revoke(tokenSet: MCPOAuthTokenSet) async {
        guard let revURLStr = tokenSet.revocationEndpoint, let url = URL(string: revURLStr) else {
            return
        }
        var request = URLRequest(url: url, timeoutInterval: 8)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Self.formEncode([
            ("token", tokenSet.accessToken),
            ("client_id", tokenSet.clientId),
        ])
        _ = try? await session.data(for: request)
    }

    private func postTokenRequest(
        url: URL,
        form: [(String, String)],
        providerKey: String,
        resourceURL: String,
        clientId: String,
        revocationEndpoint: String?,
        existingRefreshToken: String?,
        isRefresh: Bool
    ) async throws -> MCPOAuthTokenSet {
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = Self.formEncode(form)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let msg = String(data: data, encoding: .utf8) ?? "HTTP error"
            throw isRefresh ? MCPOAuthError.tokenRefreshFailed(msg) : MCPOAuthError.tokenExchangeFailed(msg)
        }
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let accessToken = obj["access_token"] as? String, !accessToken.isEmpty
        else {
            throw isRefresh
                ? MCPOAuthError.tokenRefreshFailed("响应缺少 access_token")
                : MCPOAuthError.tokenExchangeFailed("响应缺少 access_token")
        }

        let newRefresh = (obj["refresh_token"] as? String) ?? existingRefreshToken
        let tokenType = (obj["token_type"] as? String) ?? "Bearer"
        let expiresIn: TimeInterval?
        if let d = obj["expires_in"] as? Double {
            expiresIn = d
        } else if let i = obj["expires_in"] as? Int {
            expiresIn = Double(i)
        } else {
            expiresIn = nil
        }

        return MCPOAuthTokenSet(
            providerKey: providerKey,
            resourceURL: resourceURL,
            clientId: clientId,
            tokenEndpoint: url.absoluteString,
            revocationEndpoint: revocationEndpoint,
            accessToken: accessToken,
            refreshToken: newRefresh,
            tokenType: tokenType,
            expiresAt: expiresIn.map { Date().addingTimeInterval($0) }
        )
    }

    private static func formEncode(_ pairs: [(String, String)]) -> Data {
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "&+=?")
        let body = pairs.map { key, val in
            let k = key.addingPercentEncoding(withAllowedCharacters: allowed) ?? key
            let v = val.addingPercentEncoding(withAllowedCharacters: allowed) ?? val
            return "\(k)=\(v)"
        }.joined(separator: "&")
        return Data(body.utf8)
    }
}

public enum MCPOAuthTokenStore {
    private static let service = "dev.cashflow.app.mcp-oauth"

    public static func save(_ tokenSet: MCPOAuthTokenSet) {
        guard let data = try? JSONEncoder().encode(tokenSet) else { return }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: tokenSet.providerKey,
        ]
        SecItemDelete(query as CFDictionary)
        var addQuery = query
        addQuery[kSecValueData as String] = data
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        let status = SecItemAdd(addQuery as CFDictionary, nil)
        if status != errSecSuccess {
            saveToFallbackFile(data: data, providerKey: tokenSet.providerKey)
        }
    }

    public static func load(providerKey: String) -> MCPOAuthTokenSet? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: providerKey,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecSuccess, let data = result as? Data,
            let decoded = try? JSONDecoder().decode(MCPOAuthTokenSet.self, from: data)
        {
            return decoded
        }
        return loadFromFallbackFile(providerKey: providerKey)
    }

    public static func delete(providerKey: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: providerKey,
        ]
        SecItemDelete(query as CFDictionary)
        if let url = fallbackURL(providerKey: providerKey) {
            try? FileManager.default.removeItem(at: url)
        }
    }

    private static func fallbackURL(providerKey: String) -> URL? {
        guard let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        else {
            return nil
        }
        let dir = appSupport.appendingPathComponent("Cashflow", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let safeKey = providerKey.replacingOccurrences(of: #"[^a-zA-Z0-9_-]"#, with: "_", options: .regularExpression)
        return dir.appendingPathComponent(".mcp-oauth-\(safeKey).json")
    }

    private static func saveToFallbackFile(data: Data, providerKey: String) {
        guard let url = fallbackURL(providerKey: providerKey) else { return }
        try? data.write(to: url, options: .atomic)
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }

    private static func loadFromFallbackFile(providerKey: String) -> MCPOAuthTokenSet? {
        guard let url = fallbackURL(providerKey: providerKey),
            let data = try? Data(contentsOf: url)
        else {
            return nil
        }
        return try? JSONDecoder().decode(MCPOAuthTokenSet.self, from: data)
    }
}
