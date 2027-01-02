# Cashflow backlog

Single ordered queue for autonomous and human-led development (adapted from `@poteto`'s `noodle` scheduling model).

Rules:
- Pick **one** narrow item per PR, strictly top-down unless a failing CI run or open GitHub issue takes priority.
- Every item must carry objective, checkable **Done when** criteria before starting work.
- Move completed items to **Done** with the PR number in the same PR that closes them.
- Do not add speculative rewrites, telemetry, presets, or trading/balance tools.

## P0 — Correctness & Reliability

- [ ] **CF-001** (`core`): Add unit tests for `LongbridgeResponseParser` 3-tier `1D` intraday fallback and MCP error envelope extraction (`error_code` / `error_reason` / `recoverable`).
  - **Done when**: Tests in `Tests/CashflowCoreTests/` cover regular intraday, extended `all` session fallback, `5m` candlestick-to-intraday VWAP conversion, and structured error extraction; `./scripts/verify-cashflow.sh --quick` passes.

- [ ] **CF-002** (`charts`): Render explicit error + Retry state cleanly in `ProStockChartView` preview fixtures and verify zero clipping in ZH and EN.
  - **Done when**: Synthetic preview coverage exercises the chart error + Retry button state without real user data, right price-axis never collides with text/candles, and `./scripts/verify-cashflow.sh --full` passes with screenshots visually inspected.

- [ ] **CF-006** (`core`): Observe `NSWorkspace.didWakeNotification` and calendar day changes in `CashflowStore` so earnings, payday countdown, goals, and visible Holdings quotes refresh immediately after Mac sleep or midnight rollover.
  - **Discovered via**: `cashflow-discover-features` Lens 3 (Time, calendar, and sleep edge cases). Audit confirmed zero wake/day-change observers in `Sources/Cashflow/CashflowStore.swift`.
  - **Done when**: Unit test verifies rollover/wake refresh handler updates menu bar text, goal milestones, and triggers holdings refresh only when Holdings tab is visible; `./scripts/verify-cashflow.sh --full` passes.

## P1 — Product Polish & Maintainability

- [ ] **CF-003** (`ui`): Audit `README.zh-CN.md` badges and English/Chinese screenshots after `v1.1.0` so both READMEs stay aligned (including CI status badge and any newly shipped controls).
  - **Done when**: Both `README.md` and `README.zh-CN.md` carry matching CI status badge, accurate file layout paths, and matching preview references verified visually.

- [ ] **CF-004** (`core`): Derive default `VERSION` in `scripts/build-app.sh` from the latest git tag when `VERSION` is unset (falling back to `1.1.0` / `0.0.0-dev` without failing shallow clones).
  - **Done when**: Running `./scripts/build-app.sh` locally stamps the matching tag version in `build/Cashflow.app/Contents/Info.plist`, explicit `VERSION=x.y.z` still overrides it, and `./scripts/verify-cashflow.sh --full` passes.

- [ ] **CF-007** (`charts`): Show `% vs cost` delta inside `ProStockChartView`'s hover scrub HUD when `holding.costPrice > 0`, using already-local position data with zero extra network calls.
  - **Discovered via**: `cashflow-discover-features` Lens 2 (Core-loop synergy). Needs user nod on HUD layout before shipping if it shifts spacing.
  - **Done when**: Hover scrub HUD displays signed percentage relative to `costPrice` in plain format inside fixed `20pt` header height without jump or clipping, ZH/EN previews verified, and `./scripts/verify-cashflow.sh --full` passes.

- [ ] **CF-008** (`ui`): Add keyboard navigation inside Holding detail (`[` / `]` to step `1D / 5D / 1M / 6M / 1Y` timeframes and `R` to refresh Holdings) via `StatusBarController.handleKeyDown`.
  - **Discovered via**: `cashflow-discover-features` Lens 4 (Power-user quiet ergonomics). No new visible UI controls.
  - **Done when**: `handleKeyDown` handles `[`, `]`, and `R` only when not editing text and on Holdings/detail view, `--ui-smoke` verifies timeframe stepping via keyboard, and `./scripts/verify-cashflow.sh --full` passes.

## P2 — Future Enhancements

- [ ] **CF-005** (`mcp`): Surface a concise, plain-language status note when a cached Longbridge HTTP session is transparently recovered after a stale-session transport error.
  - **Done when**: `MCPClient` logs recovery via `os.Logger` without exposing tokens/URLs, unit test verifies single-retry recovery behavior, and user-facing copy stays free of jargon (`MCP`, `OAuth`, `session ID`).

## Rejected ideas (anti-bloat log)

- **Manual watchlist, market news, or analyst consensus tabs**: Rejected per ADR-002 and ADR-005. Cashflow shows only stocks the user actually owns and blocks all non-allowlisted Longbridge tools.
- **Payday or goal push notifications and sound effects**: Rejected per `principle-experience-first` and v1.1.0 design. Goal hits stay as a quiet, brief menu bar text hint with zero permission prompts.
- **Cloud/iCloud sync or remote analytics**: Rejected per ADR-007. Local-first with zero telemetry is a core guarantee.

## Done

<!-- Move completed items here as: - [x] **CF-XXX** (`area`): Summary (#PR) -->
