---
name: cashflow-longbridge-mcp
description: Maintain or extend Longbridge read-only MCP integration, OAuth 2.1 + PKCE flow, session reuse, holdings aggregation, and candlestick/intraday charts.
---

# Longbridge Read-Only MCP Rules

1. **Hardcoded Allowlist**: `MCPReadOnlyPolicy.allowedTools` in `Sources/CashflowCore/MCPReadOnlyPolicy.swift` allows only:
   `stock_positions`, `quote`, `calc_indexes`, `static_info`, `market_status`, `intraday`, `candlesticks`.
   Never add order placement, cancellation, balance/cash, bank card, deposit, withdrawal, transfer, fund, IPO, margin, or watchlist tools.
2. **Persistent HTTP Session Reuse**: Keep `MCPClient.cachedHTTPSession` active so rapid `quote` polls and chart fetches take a single HTTP POST. Always recover once if a stale session returns a transport/protocol error.
3. **Adaptive Polling**: Poll holdings only when the Holdings tab is visible (`3s` active market / `20s` closed / `0` when panel closed or on Salary tab). Use `applyLiveQuotes` for lightweight tick updates and full `fetchHoldingsSnapshot` periodically.
4. **OAuth 2.1 & Keychain**: Uses `https://mcp.longbridge.com` (`.cn` optional), RFC 7591 DCR, PKCE S256, and a POSIX `127.0.0.1:0` loopback callback (`MCPOAuth.swift`). Never clear saved Keychain tokens during debugging.
5. **No Real User Data**: Never copy live account holdings, quantities, or balances into tests, previews, commits, or docs. Always use synthetic demo fixtures.
