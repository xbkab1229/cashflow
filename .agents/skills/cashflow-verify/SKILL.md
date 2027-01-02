---
name: cashflow-verify
description: Verify Cashflow changes rigorously with the unified doctor/lint/test/build/preview/ui-smoke harness and behavior-level feature map before claiming done or opening a PR.
---

# Verify Cashflow

Prove every change works against Cashflow's real entry points, tests, rendered previews, and interactive panel behavior. Never report success from compilation alone.

## Quick commands

```bash
# Environment, branch, symlinks, brain/backlog, app signature
./scripts/verify-cashflow.sh --doctor

# Fast loop: doctor + swift-format lint --strict + swift test
./scripts/verify-cashflow.sh --quick

# Interactive offscreen UI smoke checks (open, resize, shortcuts, tabs, Esc stack)
./scripts/verify-cashflow.sh --ui-smoke

# Full proof bar (matches CI + ad-hoc codesign + offscreen 2x previews + --ui-smoke)
./scripts/verify-cashflow.sh --full

# Keep or update preview PNGs for visual inspection
./scripts/verify-cashflow.sh --full --keep-previews /tmp/cashflow-previews
./scripts/verify-cashflow.sh --full --update-previews docs/assets
```

## Proof bar by change type

| Change scope | Minimum required proof |
| :--- | :--- |
| Docs, skills, or backlog only | `./scripts/verify-cashflow.sh --doctor` and verify referenced file paths exist |
| `CashflowCore` or `CashflowStore` logic | `./scripts/verify-cashflow.sh --quick` plus targeted unit test for the changed behavior |
| SwiftUI, AppKit, layout, navigation, `L10n`, or charts | `./scripts/verify-cashflow.sh --full` (includes `--ui-smoke`) plus visual inspection of affected PNGs via `read_file` |
| `scripts/build-app.sh`, CI, or packaging | `./scripts/verify-cashflow.sh --full` and `codesign --verify --deep --strict build/Cashflow.app` |
| Live local update or release | Above plus safe restart `(pkill -x Cashflow || true) && sleep 0.4 && open build/Cashflow.app && sleep 1 && pgrep -fl Cashflow` |

## Behavior-level feature map

Before verifying a subsystem, read the matching guide under [`references/features/`](./references/features/README.md):
- [`menu-bar-and-panel.md`](./references/features/menu-bar-and-panel.md) owns `NSStatusItem`, `KeyablePanel`, shortcuts, privacy mask, and safe live restart.
- [`salary-payday-goals.md`](./references/features/salary-payday-goals.md) owns the 24h counter, 4 horizons, payday countdown, small goals, and combined today total.
- [`holdings-and-charts.md`](./references/features/holdings-and-charts.md) owns the Longbridge read-only allowlist, adaptive polling, `ProStockChartView`, and 3-tier `1D` fallback.
- [`settings-and-logos.md`](./references/features/settings-and-logos.md) owns Settings tabs, `zh-Hans`/`en` copy, 20 built-in logos, and custom logo import.

## Hard verification rules

- Never wipe or overwrite `UserDefaults` (`dev.cashflow.app`) or macOS Keychain (`dev.cashflow.app.mcp-oauth`).
- Never put real user holdings, quantities, or balances into tests, previews, PR bodies, or screenshots.
- `--ui-smoke` runs offscreen with an ephemeral `UserDefaults` suite and `.prohibited` activation policy so it never steals focus or mutates live user state.
- Always include the `Verification Evidence` block emitted by `./scripts/verify-cashflow.sh` in the PR description.
- Visually inspect rendered PNGs whenever UI, copy, theme, or chart code changes. Pixel dimensions alone do not catch clipping or overlaps.
