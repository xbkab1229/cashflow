# Architecture & Product Decisions

Concise ADR log. Change an entry only when the user explicitly requests reversing the tradeoff.

## Product Scope
- **ADR-001 — No hardcoded salary presets**: Users enter their own salary, bonus months, and company name. Only 20 normalized `128×128` company logos are bundled for matching/display.
- **ADR-002 — Holdings only (no manual watchlist)**: Longbridge integration displays only stocks the user actually holds, sorted by market value. Do not re-add watchlist or discovery feeds.
- **ADR-003 — Plain, human bilingual copy**: User-facing strings in `Sources/CashflowCore/L10n.swift` avoid jargon (`MCP`, `OAuth`, `Allowlist`, `PE (TTM)`, `YTD`). Both `zh-Hans` and `en` ship at parity.
- **ADR-004 — Fixed panel geometry & left-click toggle**: `PanelMetrics` stays `372×438pt` (main) and `372×478pt` (settings). Left-clicking the native `NSStatusBarButton` always toggles the panel; horizon switching (`Today / Month / Year / Total`) lives inside the panel and Settings → Display.

## Security & Architecture
- **ADR-005 — Strict 7-tool read-only allowlist**: `MCPReadOnlyPolicy` (`Sources/CashflowCore/MCPReadOnlyPolicy.swift`) allows only `stock_positions`, `quote`, `calc_indexes`, `static_info`, `market_status`, `intraday`, `candlesticks` before transport. All order, balance, cash, bank, transfer, fund, IPO, margin, DCA, grid, and watchlist tools are hard-blocked.
- **ADR-006 — Adaptive foreground-only polling**: Poll `quote` every `3s` during active trading (`20s` when closed, full snapshot ~`60s`) only while the Holdings tab is visible. Zero network requests when hidden or on Salary tab.
- **ADR-007 — Pure Swift, local-first, ad-hoc signing only**: Zero external runtime dependencies, zero telemetry/backend, `codesign --sign -` only. Never introduce Apple signing/notarization credentials.
- **ADR-008 — Synthetic fixtures only**: Tests, previews, commits, and docs must never contain real user holdings, quantities, or balances.

## Delivery Governance
- **ADR-009 — Protected `main`, PRs, and green CI**: `main` requires pull requests with no force pushes. Never merge a PR unless `.github/workflows/ci.yml` (`swift-format lint --strict`, `swift test`, `./scripts/build-app.sh`) is green.
- **ADR-010 — Separate modules after PR #2**: Keep views split across `SalaryPanelViews`, `HoldingsPanelViews`, `SettingsPanelViews`, `LogoPickerSheet`, `PopoverChromeViews`, and MCP logic split across `MCPClient`, `MCPReadOnlyPolicy`, `MCPClientError`, `MarketModels`, and `LongbridgeResponseParser`.
