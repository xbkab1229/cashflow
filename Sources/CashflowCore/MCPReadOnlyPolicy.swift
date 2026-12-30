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
