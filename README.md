<div align="center">

# Cashflow

**A quiet, local-first macOS menu bar earnings tracker & read-only Longbridge holdings monitor built with pure Swift.**

<p>
  <a href="./README.md">English</a> · <a href="./README.zh-CN.md">简体中文</a>
</p>

<p>
  <img alt="macOS 14+" src="https://img.shields.io/badge/macOS-14%2B-111111?style=flat-square&logo=apple&logoColor=white" />
  <img alt="Swift 6.0" src="https://img.shields.io/badge/Swift-6.0-F05138?style=flat-square&logo=swift&logoColor=white" />
  <img alt="Native AppKit + SwiftUI" src="https://img.shields.io/badge/UI-Native%20AppKit%20%2B%20SwiftUI-1A73E8?style=flat-square" />
  <img alt="Zero Telemetry" src="https://img.shields.io/badge/Telemetry-None-137333?style=flat-square" />
  <img alt="MIT License" src="https://img.shields.io/badge/License-MIT-5F6368?style=flat-square" />
  <a href="https://github.com/xbkab1229/cashflow/actions/workflows/ci.yml"><img alt="CI" src="https://github.com/xbkab1229/cashflow/actions/workflows/ci.yml/badge.svg" /></a>
</p>

<br />

<table>
  <tr>
    <td align="center" width="25%">
      <img src="./docs/assets/salary-extras-zh-light.png" width="210" alt="Salary panel with payday, goals, and today total" /><br />
      <sub><b>Salary · Payday & Goals</b></sub>
    </td>
    <td align="center" width="25%">
      <img src="./docs/assets/salary-en-dark.png" width="210" alt="Earnings Dark Mode" /><br />
      <sub><b>Salary · Dark (EN)</b></sub>
    </td>
    <td align="center" width="25%">
      <img src="./docs/assets/holdings-zh-light.png" width="210" alt="Live Longbridge Holdings" /><br />
      <sub><b>Live Holdings</b></sub>
    </td>
    <td align="center" width="25%">
      <img src="./docs/assets/holding-kline-zh.png" width="210" alt="Interactive Candlestick Chart" /><br />
      <sub><b>Interactive K-Line</b></sub>
    </td>
  </tr>
</table>

</div>

---

## Why Cashflow?

Most menu bar finance widgets are either Electron apps eating hundreds of megabytes of RAM, cluttered dashboards packed with jargon, or opaque cloud services asking for your API keys. **Cashflow** takes a quieter path:

| Principle | What it means |
| :--- | :--- |
| **Pure Native Swift** | AppKit `NSStatusItem` + opaque fixed-geometry `NSPanel` (`372pt`). Instant open, crisp Retina digits, zero window bleed-through or bounce. |
| **Local-First & Zero Telemetry** | No analytics, no crash SDKs, no remote backend, no sync server. Preferences stay in `UserDefaults`; tokens live in macOS Keychain. |
| **Auditable Read-Only Boundary** | Hardcoded 7-tool allowlist checked before transport. Trading, cash balances, transfers, and watchlists are blocked in code. |
| **Plain, Human Copy** | Full **English / 简体中文** localization designed to be understood at a glance—no unnecessary finance or protocol jargon. |

---

## Highlights

### 1. Continuous 24/7 Earnings Tracker
- **Four Horizons** — Switch seamlessly between **`Today` / `Month` / `Year` / `Total`**, where *Total* combines your starting amount with live earnings accrued since your chosen start date.
- **Google Finance–Inspired Typography** — Oversized integer + muted decimal hierarchy, tabular monospaced digits, native `.numericText()` rolling animation, and click-to-copy feedback.
- **20 Built-In Company Logos + Local Import** — Auto-matches Chinese & English names (`ByteDance`, `Alibaba`, `Tencent`, `Google`, `Apple`, `Microsoft`, `NVIDIA`, `OpenAI`, `Tesla`, `Bilibili`, `Xiaohongshu`, and more) or import any local image. **Zero hardcoded salary presets**—you type what you earn.
- **One-Click Privacy Mask** — Press `P` (`⌘⇧P`) or click the eye icon to mask every figure across the menu bar and panel.
- **Optional Payday Countdown** — Set a day of month in Settings. The salary panel then shows a quiet line such as `5 days until payday`, or `Payday today`. Pay still accrues 24 hours a day.
- **Small Goals** — Add up to three named amounts for today or this month. Progress stays on the salary panel. When a goal is reached, the menu bar text changes briefly. No notification permission and no sound.

### 2. Real-Time Longbridge Holdings (Optional)
- **Zero-Config Browser Sign-In** — Pure-Swift OAuth 2.1 + PKCE S256 + RFC 7591 Dynamic Client Registration using an ephemeral `127.0.0.1` loopback callback. Supports both **Global (`.com`)** and **China (`.cn`)**.
- **Shows Only What You Own** — Displays your actual held stocks sorted by market value with multi-currency summaries (`Total Value`, `Total P&L`, `Today P&L`). No manual watchlist clutter.
- **Today Pay + Today P&L** — After holdings have loaded, the salary panel can add today's pay and today's P&L when both use the same currency, and express that P&L as days of pay. Mixed currencies stay on separate lines. No invented exchange rates.
- **Smart Adaptive Polling** — Reuses a persistent HTTP session so each tick is a single lightweight `quote` POST:
  - **Holdings tab visible & market open**: refreshes every `3s` with subtle tick color flashes.
  - **Holdings tab visible & market closed**: slows down to every `20s`.
  - **Panel closed or on Salary tab**: **0 network requests**.

### 3. Interactive K-Line & Intraday Charts
Click any held stock to open an in-card chart view featuring:
- **5 Timeframes**: `1D` (intraday) · `5D` · `1M` (daily candles) · `6M` (weekly) · `1Y` (monthly).
- **Real OHLC Candlesticks** with `MA5 / MA10` moving averages, bottom **volume histogram**, and a dedicated right-side price axis that never collides with candles.
- **3-Tier `1D` Resilience**: regular intraday → extended sessions (`all`) → `5m` bars converted to an intraday curve with computed **VWAP average line**, plus clear error surfacing and a one-click **Retry** button.
- **Your Cost Basis Line**: draws a dashed reference line when your average cost lies within the visible range.
- **Mouse-Hover Crosshair Scrubbing**: inspect exact timestamps, Price/OHLC, VWAP, and volume smoothly without layout jump.

### 4. Built for Everyday macOS Use
- **10 Currencies**: `CNY`, `USD`, `HKD`, `EUR`, `JPY`, `GBP`, `SGD`, `TWD`, `AUD`, `CAD`.
- **Tight Native Menu Bar Layout**: click anywhere on the status bar item to toggle the panel; change `Today / Month / Year / Total / Icon Only` right inside the panel or **Settings → Display**.
- **Launch at Login** via `SMAppService`.

---

## Security & Privacy Model

Cashflow enforces minimal privilege in [`MCPReadOnlyPolicy`](./Sources/CashflowCore/MCPReadOnlyPolicy.swift) **before any request leaves your Mac**:

| Status | Tools |
| :--- | :--- |
| ✅ **Allowed (7 tools)** | `stock_positions`, `quote`, `calc_indexes`, `static_info`, `market_status`, `intraday`, `candlesticks` |
| 🚫 **Hard-Blocked** | `account_balance`, `submit_order`, `cancel_order`, `replace_order`, `watchlist`, `bank_cards`, `deposits`, `withdrawals`, `transfer`, `fund_positions`, `ipo`, `margin`, `dca`, `grid`, and anything outside the allowlist |

| Local Data | Location |
| :--- | :--- |
| App preferences | `UserDefaults` (`dev.cashflow.app`) |
| Custom imported logo | `~/Library/Application Support/Cashflow/custom-logo.png` |
| Longbridge OAuth tokens | macOS Keychain (`dev.cashflow.app.mcp-oauth`) |

---

## Architecture

```mermaid
flowchart LR
  Bar["NSStatusItem"] --> Panel["KeyablePanel (372pt)"]
  Panel --> Views["SwiftUI Views + ProStockChartView"]
  Views --> Store["CashflowStore (@MainActor)"]
  Store --> Core["CashflowCore (Pure Swift)"]
  Core --> Policy["MCPReadOnlyPolicy (7-tool allowlist)"]
  Policy --> LB["Longbridge MCP (HTTPS + OAuth 2.1)"]
```

This repository is also **AI-Friendly**: [`AGENTS.md`](./AGENTS.md) is the single source of truth, with thin pointers in [`CLAUDE.md`](./CLAUDE.md) and [`GEMINI.md`](./GEMINI.md). `.agents/skills/` bundles Cashflow's 7 project skills alongside 33 upstream engineering skills from [`poteto/plugins` (`pstack`)](https://github.com/poteto/plugins/tree/main/pstack) (MIT License, by `@poteto`), symlinked into `.gemini/skills`, `.claude/skills`, and `.codex/skills`.

It also includes a `@poteto`-aligned **Find Work → Build → Self-Verify → Reflect** workflow wired into `pstack` (`poteto-mode`, `autonomous-run`, `show-me-your-work`, `reflect`, `unslop`): a prioritized backlog (`.agents/backlog/todos.md`), autonomous anti-bloat feature discovery (`cashflow-discover-features`), durable project memory (`.agents/brain/`), behavior-level verification guides (`.agents/skills/cashflow-verify/references/features/`), and a unified local harness (`./scripts/verify-cashflow.sh --doctor|--quick|--ui-smoke|--full`) including offscreen interactive UI smoke checks.

```text
Cashflow/
├── AGENTS.md                        # Canonical guide for AI coding agents
├── CLAUDE.md / GEMINI.md            # Thin pointers to AGENTS.md + skills
├── .agents/
│   ├── backlog/todos.md             # Ordered P0–P2 autonomous work queue
│   ├── brain/                       # Lessons, ADRs & index
│   └── skills/                      # Canonical project & engineering workflows
├── .gemini/skills -> ../.agents/skills
├── .claude/skills -> ../.agents/skills
├── .codex/skills  -> ../.agents/skills
├── Package.swift                    # Swift 6.0 package (macOS 14+)
├── Sources/
│   ├── CashflowCore/                # Tested pure Swift domain library
│   │   ├── Models.swift
│   │   ├── EarningsCalculator.swift
│   │   ├── PaydayCalculator.swift
│   │   ├── EarningsGoal.swift
│   │   ├── CombinedDayChange.swift
│   │   ├── CompanyLogoLibrary.swift
│   │   ├── L10n.swift
│   │   ├── MarketModels.swift       # Quotes, positions, charts, sessions
│   │   ├── MCPOAuth.swift           # OAuth 2.1 + PKCE + loopback server
│   │   ├── MCPReadOnlyPolicy.swift  # 7-tool read-only allowlist
│   │   ├── MCPClientError.swift
│   │   ├── LongbridgeResponseParser.swift
│   │   └── MCPClient.swift          # HTTP/stdio session reuse
│   └── Cashflow/                    # macOS menu bar application
│       ├── CashflowApp.swift
│       ├── StatusBarController.swift
│       ├── CashflowStore.swift
│       ├── UISmokeRunner.swift      # Offscreen interactive UI smoke runner
│       ├── PopoverContentView.swift # Panel composition root
│       ├── PopoverChromeViews.swift
│       ├── SalaryPanelViews.swift
│       ├── HoldingsPanelViews.swift
│       ├── LogoPickerSheet.swift
│       ├── SettingsPanelViews.swift
│       ├── ProStockChartView.swift
│       ├── CompanyLogoView.swift
│       ├── GoogleTheme.swift
│       └── Resources/Logos/         # 20 normalized 128×128 company logos
├── Tests/
│   ├── CashflowCoreTests/           # XCTest suite for CashflowCore
│   └── CashflowTests/               # XCTest suite for CashflowStore
├── scripts/
│   ├── build-app.sh                 # Packages & ad-hoc signs build/Cashflow.app
│   └── verify-cashflow.sh           # Doctor, lint, tests, build, previews & UI smoke
└── docs/assets/                     # 2x Retina README previews
```

---

## Download

Ready-made builds are on the [GitHub Releases](https://github.com/xbkab1229/cashflow/releases) page. You do not need Xcode for this path.

<p>
  <img src="./docs/assets/download-first-open.png" width="520" alt="First-open steps for the unsigned Cashflow download" />
</p>

1. Open the latest release and download `Cashflow-<version>-macos.zip`.
2. If you want to check the file, download `Cashflow-<version>-macos.zip.sha256` as well and compare it with `shasum -a 256 Cashflow-<version>-macos.zip`.
3. Double-click the zip to unzip it. You should see `Cashflow.app`.
4. Drag `Cashflow.app` into the Applications folder.
5. Do not double-click the app yet. This build is ad-hoc signed and not notarized, because the project does not use a paid Apple Developer account. macOS will block a normal first launch.
6. Right-click `Cashflow.app` (or Control-click), choose **Open**, then click **Open** again in the dialog.
7. If macOS still blocks it, open **System Settings → Privacy & Security**, scroll to the Cashflow message, and choose **Open Anyway**. Confirm once more.
8. After that first allow, Cashflow stays in the menu bar. Later launches can use a normal click.

The release zip is a universal app for Apple silicon and Intel Macs running macOS 14 or later.

You can also build from source, as below.

---

## Quick Start

**Requirements:** macOS 14.0+ · Xcode / Swift 6.0+

```bash
git clone https://github.com/xbkab1229/cashflow.git
cd cashflow

# 1. Run unit tests
swift test

# 2. Build & ad-hoc sign Cashflow.app
chmod +x scripts/build-app.sh
./scripts/build-app.sh

# 3. Launch into your menu bar
open build/Cashflow.app
```

> Prefer Xcode? Open `Package.swift` directly and run the `Cashflow` scheme.

---

## Keyboard Shortcuts

When the popover panel is open:

| Shortcut | Action |
| :--- | :--- |
| `P` / `⌘⇧P` | Hide / show all amounts |
| `⌘,` | Open / close Settings |
| `1` / `2` | Switch between Salary and Holdings |
| `[` / `]` | Step chart timeframes (`1D / 5D / 1M / 6M / 1Y`) in Holding detail |
| `R` | Refresh Holdings |
| `Esc` | Go back or close panel |
| Click main amount | Copy current amount to clipboard |
| Right-click menu bar item | Quick menu (Open, Hide/Show, Settings, Quit) |

---

## Disclaimer & License

Bundled company logos are used strictly for personal visual identification inside the user's local menu bar and remain trademarks of their respective owners. Holdings and market quotes come from the user's own authorized Longbridge session; Cashflow does not provide financial advice.

Released under the [MIT License](./LICENSE).
