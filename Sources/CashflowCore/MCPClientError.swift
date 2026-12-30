import Foundation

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
