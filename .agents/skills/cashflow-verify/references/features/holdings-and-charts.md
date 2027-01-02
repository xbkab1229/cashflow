# Holdings & Interactive Charts

## What exists
- Optional Longbridge read-only connection via OAuth 2.1 + PKCE S256 + RFC 7591 DCR and POSIX `127.0.0.1:0` loopback callback (`MCPOAuth.swift`).
- Hardcoded 7-tool allowlist enforced before transport (`MCPReadOnlyPolicy.swift`): `stock_positions`, `quote`, `calc_indexes`, `static_info`, `market_status`, `intraday`, `candlesticks`.
- Holdings-only list sorted by market value with per-currency summaries (`Total Value`, `Total P&L`, `Today P&L`).
- Persistent HTTP session reuse (`MCPClient.cachedHTTPSession`) and adaptive foreground-only polling (`3s` active / `20s` closed / `0` hidden or on Salary tab).
- In-card `ProStockChartView`: 5 timeframes (`1D`, `5D`, `1M`, `6M`, `1Y`), OHLC candlesticks, `MA5`/`MA10`, VWAP, volume histogram, dedicated `44pt` right price-axis column, dashed cost-basis line, hover crosshair scrubbing, 3-tier `1D` fallback, real error + Retry button.

## How it is reached
- `Holdings` tab (`PopoverTab.market`, shortcut `2`).
- Click any holding row to open the in-card detail/chart view (`nav.openHoldingDetail(symbol)`).
- Connection setup lives in the Holdings empty state or `Settings` → `Market` tab (`SettingsTab.market`).

## How to drive / verify
- Run `./scripts/verify-cashflow.sh --quick` to verify `MCPReadOnlyPolicy`, `LongbridgeResponseParser`, and `CashflowStore` tests with synthetic fixtures.
- Run `./scripts/verify-cashflow.sh --full --keep-previews <dir>` and visually inspect:
  - `holdings-connect-zh.png`
  - `holdings-zh-light.png`
  - `holding-detail-zh.png` (intraday VWAP + cost line + volume)
  - `holding-kline-zh.png` (daily candles + MA5/MA10 + cost line + volume)

## What usually lies
- **Empty `catch {}` hiding `1D` errors**: A swallowed error previously rendered `"Chart appears during market hours"`. Always verify real errors surface with a Retry button.
- **Right-axis label overlap**: Check the top-right price label against the last candle and verify hover scrubbing uses `geo.size.width - (masked ? 0 : 44)`.
- **Privacy leaks**: Previews and tests must use synthetic stocks/quantities only—never live user holdings or Keychain tokens.
- **Allowlist drift**: Every new Longbridge tool request must pass `MCPReadOnlyPolicy` review; never add trading, balance, bank, transfer, fund, IPO, margin, or watchlist tools.
