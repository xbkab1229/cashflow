# Cashflow Backlog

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

## P1 — Product Polish & Maintainability

- [ ] **CF-003** (`ui`): Audit `README.zh-CN.md` badges and English/Chinese screenshots after `v1.1.0` so both READMEs stay aligned (including CI status badge and any newly shipped controls).
  - **Done when**: Both `README.md` and `README.zh-CN.md` carry matching CI status badge, accurate file layout paths, and matching preview references verified visually.

- [ ] **CF-004** (`core`): Derive default `VERSION` in `scripts/build-app.sh` from the latest git tag when `VERSION` is unset (falling back to `1.1.0` / `0.0.0-dev` without failing shallow clones).
  - **Done when**: Running `./scripts/build-app.sh` locally stamps the matching tag version in `build/Cashflow.app/Contents/Info.plist`, explicit `VERSION=x.y.z` still overrides it, and `./scripts/verify-cashflow.sh --full` passes.

## P2 — Future Enhancements

- [ ] **CF-005** (`mcp`): Surface a concise, plain-language status note when a cached Longbridge HTTP session is transparently recovered after a stale-session transport error.
  - **Done when**: `MCPClient` logs recovery via `os.Logger` without exposing tokens/URLs, unit test verifies single-retry recovery behavior, and user-facing copy stays free of jargon (`MCP`, `OAuth`, `session ID`).

## Done

<!-- Move completed items here as: - [x] **CF-XXX** (`area`): Summary (#PR) -->
