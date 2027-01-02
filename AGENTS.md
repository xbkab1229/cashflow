# AGENTS.md — Cashflow

Canonical engineering & product guide for AI coding agents (Codex, Claude Code, Gemini CLI, Antigravity).

## Safety rules
Every agent must follow these rules, including bundled autonomous skills such as `poteto-mode` in `.agents/skills`:
- Never merge a PR unless CI is green.
- Never force-push to `main`, and never delete branches, tags, releases, or files of user data.
- Never change repo visibility or settings.
- Never commit secrets or tokens.
- Never add Apple signing or notarization credentials. Ad-hoc signing (`codesign --sign -`) is the only allowed signing path.

## Product Philosophy
- **Local-first, zero telemetry**: All preferences stay in `UserDefaults` (`dev.cashflow.app`), custom logos in `~/Library/Application Support/Cashflow/custom-logo.png`, Longbridge OAuth tokens in macOS Keychain (`dev.cashflow.app.mcp-oauth`). Never add analytics, cloud sync, or external relays.
- **Plain, human-readable bilingual copy**: Keep Chinese (`zh-Hans`) and English (`en`) natural and jargon-free in `Sources/CashflowCore/L10n.swift`. Avoid raw technical terms (`MCP`, `OAuth`, `Allowlist`, `PE (TTM)`, `YTD`) in user-facing labels.
- **No hardcoded salary presets**: Users enter their own pay, bonus months, and company name. Only 20 normalized company logo PNGs are bundled.
- **Fixed-geometry macOS menu bar UI**: Keep `PanelMetrics` fixed (`372 × 438pt` main, `372 × 478pt` settings). Left-clicking the native `NSStatusBarButton` always toggles the panel; horizon switching (`Today / Month / Year / Total`) lives inside the panel and Settings → Display.

## Repository Layout
```text
Cashflow/
├── AGENTS.md                        # Single source of truth for AI agents
├── CLAUDE.md / GEMINI.md            # Thin pointers to AGENTS.md + skills
├── .agents/
│   ├── backlog/todos.md             # Ordered P0–P2 work queue (noodle-style)
│   ├── brain/                       # Durable lessons, decisions & index
│   └── skills/                      # Canonical project & engineering skills
├── .gemini/skills -> ../.agents/skills
├── .claude/skills -> ../.agents/skills
├── .codex/skills  -> ../.agents/skills
├── Package.swift                    # Swift 6.0 package (macOS 14+)
├── Sources/
│   ├── CashflowCore/                # Pure Swift domain library (unit-tested)
│   └── Cashflow/                    # AppKit/SwiftUI macOS menu bar app
├── Tests/CashflowCoreTests/         # XCTest suite for CashflowCore
├── Tests/CashflowTests/             # XCTest suite for CashflowStore
├── scripts/
│   ├── build-app.sh                 # Builds & ad-hoc signs build/Cashflow.app
│   └── verify-cashflow.sh           # Unified doctor/lint/test/build/preview harness
└── docs/assets/                     # Rendered 2x Retina preview PNGs
```

## Architecture Invariants
1. **Strict Read-Only Allowlist (`MCPReadOnlyPolicy`)**: In `Sources/CashflowCore/MCPReadOnlyPolicy.swift`, only 7 Longbridge tools are allowed before transport:
   `stock_positions`, `quote`, `calc_indexes`, `static_info`, `market_status`, `intraday`, `candlesticks`.
   All trading, order, cash/balance, bank, deposit, withdrawal, transfer, fund, IPO, margin, and watchlist tools are hard-blocked.
2. **Adaptive Real-Time Polling**: `MCPClient` reuses a persistent HTTP MCP session (`cachedHTTPSession`). `CashflowStore` polls lightweight `quote` every `3s` during active trading (`20s` when closed, full position sync every ~60s) **only when the Holdings tab is visible** — zero background polling when closed or on Salary tab.
3. **Swift 6 Strict Concurrency**: Keep domain structs `Sendable` and isolate mutable network/session state inside actors (`MCPClient`) or `@MainActor` (`CashflowStore`, `StatusBarController`).
4. **Menu Bar & Opaque Panel**: Always use AppKit `NSStatusItem` + opaque `KeyablePanel: NSPanel` (never `MenuBarExtra(.window)` which causes bleed-through).
5. **Privacy Hygiene**:
   - **Never** wipe or overwrite the user's live `UserDefaults` (`dev.cashflow.app`) or macOS Keychain tokens.
   - **Never** hardcode real user holdings, quantities, or balances in tests, previews, or docs. Use synthetic demo data only.
6. **Preview rendering**: `--render-previews` snapshots through an offscreen `NSHostingView` so AppKit-backed controls such as `TextField` appear. `ImageRenderer` still blanks `ScrollView` and draws a yellow placeholder for those controls. Keep preview fixtures at `<= 3` rows while using `ScrollView` for larger live lists.

## Build, Test & Verify Commands
Run the unified harness before pushing (runs the same checks CI runs, plus preview checks):
```bash
# Full proof bar: doctor + strict lint + tests + build + codesign + offscreen previews + UI smoke
./scripts/verify-cashflow.sh --full

# Fast dev loop: doctor + strict lint + unit tests
./scripts/verify-cashflow.sh --quick

# Interactive offscreen UI smoke checks (open, resize, shortcuts, tabs, Esc stack)
./scripts/verify-cashflow.sh --ui-smoke

# Environment, branch, symlink, brain/backlog & bundle health check
./scripts/verify-cashflow.sh --doctor

# Individual commands
xcrun swift-format lint --strict --configuration .swift-format --recursive Sources Tests Package.swift
xcrun swift-format format --in-place --configuration .swift-format --recursive Sources Tests Package.swift
swift test
./scripts/build-app.sh
build/Cashflow.app/Contents/MacOS/Cashflow --render-previews docs/assets

# Safe live restart (preserves UserDefaults & Keychain)
(pkill -x Cashflow || true) && sleep 0.4 && open build/Cashflow.app
```

GitHub Actions runs those lint, test, and build commands on `macos-26-intel` with Xcode 26.6 for every pull request and for pushes to `main`. Do not merge until that workflow is green.

## Autonomous Workflow
Cashflow integrates `@poteto`'s **Find Work → Build → Self-Verify → Reflect** loop (wired directly to the bundled `pstack` skills `poteto-mode`, `autonomous-run`, `show-me-your-work`, `reflect`, and `unslop`, plus `noodle`, `verification-skill-example`, and `brainmaxxing` concepts):
1. Start at `.agents/brain/index.md` (`lessons.md` and `decisions.md`), run `./scripts/verify-cashflow.sh --doctor`, state an exit predicate, and log decisions locally in `.audit/<task-slug>.tsv` via `show-me-your-work` (gitignored).
2. Select **one narrow task** with `cashflow-find-work` (CI/PR feedback → open issues → top unchecked item in `.agents/backlog/todos.md` → `cashflow-discover-features` sweep with anti-bloat guardrails).
3. Branch off `main` (or use `git worktree`), implement in small verifiable units, follow `cashflow-verify` (`./scripts/verify-cashflow.sh --full` including `--ui-smoke` + visual inspection for UI/chart changes), and revert changes that fail to advance the predicate.
4. Record durable lessons/decisions in `.agents/brain/`, close completed items in `.agents/backlog/todos.md`, and run `reflect`. Stop after 2 consecutive no-progress iterations.

## Skills
All skills live in `.agents/skills/` (symlinked into `.gemini/skills`, `.claude/skills`, `.codex/skills`):

### Project Skills
- `cashflow-autonomous-loop`: End-to-end loop wired to `poteto-mode`, `autonomous-run`, `show-me-your-work`, `reflect`, and `unslop` (includes Cursor → Cashflow/Antigravity adapter).
- `cashflow-discover-features`: 6-lens autonomous product discovery sweep with hard anti-bloat guardrails and 5-point pitch gate.
- `cashflow-find-work`: Prioritized scheduler (CI/PRs → issues → `.agents/backlog/todos.md` → feature discovery).
- `cashflow-verify`: Unified proof bar (including `--ui-smoke`) & behavior-level feature map under `references/features/`.
- `cashflow-build-and-verify`: Test, build, render previews, visually check PNGs, safely restart app.
- `cashflow-add-company-logo`: Normalize and register a new built-in company logo PNG.
- `cashflow-longbridge-mcp`: Extend or debug Longbridge read-only MCP parsing, polling, or OAuth.

### Engineering Skills (`pstack` by `@poteto`, MIT — see `.agents/skills/PSTACK-LICENSE`)
- Core workflows: `poteto-mode`, `how`, `why`, `architect`, `interrogate`, `tdd`, `reflect`, `unslop`, `arena`, `figure-it-out`, `show-me-your-work`, `automate-me`, `setup-pstack`.
- 20 engineering `principle-*` skills referenced by `poteto-mode` (`typescript-best-practices` omitted because this repository is pure Swift).
