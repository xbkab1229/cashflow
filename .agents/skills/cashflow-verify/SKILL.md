---
name: cashflow-verify
description: Verify Cashflow changes rigorously with the unified doctor/lint/test/build/preview harness and behavior-level feature map before claiming done or opening a PR.
---

# Verify Cashflow

Prove every change works end-to-end against Cashflow's real entry points, tests, and rendered UI. Never report success from compilation alone.

## Quick Commands

```bash
# Environment, branch, symlinks, brain/backlog, app signature
./scripts/verify-cashflow.sh --doctor

# Fast loop: doctor + swift-format lint --strict + swift test
./scripts/verify-cashflow.sh --quick

# Full proof bar (matches CI + ad-hoc codesign + offscreen 2x Retina previews)
./scripts/verify-cashflow.sh --full

# Keep or update preview PNGs for visual inspection
./scripts/verify-cashflow.sh --full --keep-previews /tmp/cashflow-previews
./scripts/verify-cashflow.sh --full --update-previews docs/assets
```

## Proof Bar by Change Type

| Change Scope | Minimum Required Proof |
| :--- | :--- |
| Docs / skills / backlog only | `./scripts/verify-cashflow.sh --doctor` + verify referenced file paths exist |
| `CashflowCore` / `CashflowStore` logic | `./scripts/verify-cashflow.sh --quick` + targeted unit test covering the new/fixed behavior |
| SwiftUI / AppKit / layout / `L10n` / charts | `./scripts/verify-cashflow.sh --full` + visually inspect affected PNG(s) with `read_file` |
| `scripts/build-app.sh` / CI / packaging | `./scripts/verify-cashflow.sh --full` + confirm `codesign --verify --deep --strict build/Cashflow.app` |
| Live user-facing release/local update | Above + safe restart `(pkill -x Cashflow || true) && sleep 0.4 && open build/Cashflow.app && sleep 1 && pgrep -fl Cashflow` |

## Behavior-Level Feature Map

Before verifying a specific subsystem, read the matching feature guide under [`references/features/`](./references/features/README.md):
- [`menu-bar-and-panel.md`](./references/features/menu-bar-and-panel.md) — `NSStatusItem`, `KeyablePanel`, shortcuts, privacy mask, safe live restart.
- [`salary-payday-goals.md`](./references/features/salary-payday-goals.md) — 24h counter, 4 horizons, payday countdown, small goals, combined today total.
- [`holdings-and-charts.md`](./references/features/holdings-and-charts.md) — Longbridge read-only allowlist, adaptive polling, `ProStockChartView`, 3-tier `1D` fallback.
- [`settings-and-logos.md`](./references/features/settings-and-logos.md) — Settings tabs, `zh-Hans`/`en` copy, 20 built-in logos, custom logo import.

## Hard Verification Rules

- **Never** wipe or overwrite `UserDefaults` (`dev.cashflow.app`) or macOS Keychain (`dev.cashflow.app.mcp-oauth`).
- **Never** put real user holdings, quantities, or balances into tests, previews, PR bodies, or screenshots.
- Always include the `Verification Evidence` block emitted by `./scripts/verify-cashflow.sh` in the PR description.
- Visually inspect rendered PNGs whenever UI, copy, theme, or chart code changes—pixel dimensions alone do not catch clipping or overlaps.
