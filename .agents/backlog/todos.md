# Cashflow backlog

Single ordered queue for autonomous and human-led development (adapted from `@poteto`'s `noodle` scheduling model).

Rules:
- Pick **one** narrow item per PR, strictly top-down unless a failing CI run or open GitHub issue takes priority.
- Every item must carry objective, checkable **Done when** criteria before starting work.
- Move completed items to **Done** with the PR number in the same PR that closes them (or in the closure PR when running stacked PRs in parallel).
- Do not add speculative rewrites, telemetry, presets, or trading/balance tools.

## P0 — Correctness & Reliability

<!-- Empty: run cashflow-discover-features for the next sweep -->

## P1 — Product Polish & Maintainability

<!-- Empty: run cashflow-discover-features for the next sweep -->

## P2 — Future Enhancements

<!-- Empty: run cashflow-discover-features for the next sweep -->

## Rejected ideas (anti-bloat log)

- **Manual watchlist, market news, or analyst consensus tabs**: Rejected per ADR-002 and ADR-005. Cashflow shows only stocks the user actually owns and blocks all non-allowlisted Longbridge tools.
- **Payday or goal push notifications and sound effects**: Rejected per `principle-experience-first` and v1.1.0 design. Goal hits stay as a quiet, brief menu bar text hint with zero permission prompts.
- **Cloud/iCloud sync or remote analytics**: Rejected per ADR-007. Local-first with zero telemetry is a core guarantee.

## Done

- [x] **CF-001** (`core`): Extract `MCPClient.resolveIntradayWithFallback` and add unit tests covering Tier 1 → Tier 2 → Tier 3 `1D` fallback, VWAP math, unauthorized short-circuit, and error propagation (#8).
- [x] **CF-002** (`charts`): Add ZH and EN chart error + Retry preview states (`holding-chart-error-zh.png`, `holding-chart-error-en.png`) with `.task` spinner guard verified visually (#12).
- [x] **CF-003** (`ui`): Align `README.zh-CN.md` CI badge and architecture trees in both READMEs with current source files (#14).
- [x] **CF-004** (`core`): Derive default `VERSION` in `scripts/build-app.sh` from latest git tag with `1.1.0` shallow-clone fallback and explicit override support (#10).
- [x] **CF-005** (`mcp`): Log single cached HTTP session recovery via `os.Logger` (tool name only, never tokens/URLs) with 3 unit tests (#11).
- [x] **CF-006** (`core`): Observe Mac wake (`NSWorkspace.didWakeNotification`) and calendar day change (`.NSCalendarDayChanged`) in `CashflowStore`, clearing stale `menuBarHint` and refreshing visible Holdings only (#7).
- [x] **CF-007** (`charts`): Show signed `% vs cost` delta in `ProStockChartView` hover scrub HUD using local position data with zero extra requests (#13).
- [x] **CF-008** (`ui`): Add `[` / `]` chart timeframe stepping and `R` Holdings refresh shortcuts with real keystroke coverage in `--ui-smoke` (#9).

<!-- Move completed items here as: - [x] **CF-XXX** (`area`): Summary (#PR) -->
