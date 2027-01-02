---
name: cashflow-discover-features
description: Proactively discover high-value, restrained product iterations for Cashflow from code audits, user flows, edge cases, and reliability gaps while rejecting feature bloat.
---

# Discover features (Cashflow product sweep)

Find small, high-leverage improvements that sharpen Cashflow's quiet daily loop. Saying no to bloat matters as much as pitching good ideas (`principle-experience-first`).

## Hard product guardrails

Reject an idea immediately if it does any of these:
- Adds telemetry, cloud sync, accounts, or remote backends.
- Adds hardcoded salary presets or fake demo defaults for live users.
- Adds manual watchlists, news feeds, consensus feeds, trading, cash/balance, bank, deposit, withdrawal, transfer, fund, IPO, margin, DCA, or grid tools (outside `MCPReadOnlyPolicy`'s 7 read-only tools).
- Adds notification permissions, sounds, or noisy popups.
- Leaks technical jargon (`MCP`, `OAuth`, `Allowlist`, `PE (TTM)`, `YTD`, `Session ID`) into `L10n.swift`.
- Expands fixed panel geometry (`372×438pt` main, `372×478pt` settings) without explicit user approval.

## Six discovery lenses

Walk the real code and rendered UI using these lenses, stopping once you have concrete evidence:

1. **End-to-end friction audit.** Trace onboarding, Salary, Holdings, chart detail, and Settings in both `zh-Hans` and `en`. Inspect `docs/assets/*.png` for truncation, tight spacing, awkward labels, or dead clicks.
2. **Core-loop synergy.** Combine data Cashflow already holds locally (pay rate, payday, goals, held cost basis, session status) to answer one real user question with zero extra network calls.
3. **Time, calendar, and sleep edge cases.** Check Mac sleep/wake (`NSWorkspace.didWakeNotification`), midnight rollover, month-end paydays (29/30/31), leap years, DST, and market open/close transitions.
4. **Power-user quiet ergonomics.** Check keyboard reachability (`StatusBarController.handleKeyDown`), hover scrub clarity, click-to-copy feedback, and flicker-free transitions.
5. **External signal and restraint.** Check open GitHub issues/PRs and best-in-class quiet macOS menu bar tools. Borrow clarity and restraint, never feature checklists.
6. **Reliability as a feature.** Check swallowed errors, missing Retry states, stale-session recovery, and gaps in `swift test` or `--ui-smoke`.

## Five-point "earn its place" pitch gate

Every surviving pitch must answer all five lines concretely:
1. **Exact user moment.** When does someone hit this?
2. **Core-loop fit.** How does it serve earning awareness or read-only holdings visibility?
3. **Zero-bloat fit.** How does it fit cleanly inside `372×438pt` / `372×478pt` and the 7-tool boundary?
4. **Evidence.** File path, screenshot, test gap, or reproducible edge case observed in the repo.
5. **Done when.** Objective checkable test, lint, preview, or `--ui-smoke` command.

## Output contract

Each sweep produces:
- **At most 3 ranked pitches** passing all five gate lines.
- **At least 2 explicitly rejected ideas** with the guardrail or ADR reason (proof that anti-bloat filtering actually ran).

## Routing

- **Pure reliability, edge-case, keyboard, or test fixes** that add no new visible controls can be appended directly to `.agents/backlog/todos.md` as queued items.
- **New visible UI, controls, copy surfaces, or layout changes** must be presented to the user as concise pitches (with tradeoff and recommendation) before implementing.
