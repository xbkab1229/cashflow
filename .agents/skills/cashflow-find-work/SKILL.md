---
name: cashflow-find-work
description: Select the single highest-value next task for Cashflow using CI status, open GitHub issues/PR feedback, the ordered backlog, and a disciplined self-audit sweep (noodle-style scheduler).
---

# Find Work (Cashflow Scheduler)

Pick **one narrow, verifiable unit of work** before writing any code. Do not stack unrelated refactors into one PR.

## Priority Queue

Check sources in strict order and stop at the first non-empty tier:

1. **Broken CI or PR review feedback**
   - Inspect open PRs and CI status with `gh pr list` / `gh pr checks` (never chain `gh` and `git` on one shell line).
   - Unresolved failures on `main` or active PRs always outrank new features.
2. **Open GitHub issues**
   - Inspect `gh issue list --state open --limit 20 --json number,title,labels,updatedAt`.
   - Prefer reproducible bugs with a concrete user-visible impact over open-ended feature wishes.
3. **Top unchecked item in `.agents/backlog/todos.md`**
   - Work `P0` → `P1` → `P2` strictly top-down.
   - Verify the item's **Done when** criteria are still objective, narrow, and compatible with `AGENTS.md` and `.agents/brain/decisions.md`.
4. **Self-audit sweep** (only when tiers 1–3 are empty)
   - Run `./scripts/verify-cashflow.sh --doctor` and inspect `.agents/brain/lessons.md`.
   - Look for: untested core branches, bilingual copy gaps/jargon in `Sources/CashflowCore/L10n.swift`, preview clipping across `docs/assets/*.png`, or dead code/stale doc paths.
   - Record concrete findings as a new item in `.agents/backlog/todos.md` **before** fixing.

## Anti-Slop Filter

Reject or defer a candidate task if it:
- Violates any rule in `AGENTS.md` or `.agents/brain/decisions.md` (salary presets, manual watchlist, telemetry, Apple signing creds, tools outside the 7-tool `MCPReadOnlyPolicy`).
- Has no objective **Done when** verification path.
- Mixes refactoring with behavior changes in the same PR.
- Touches files outside the single chosen problem just because they are nearby.

## Output of Find Work

Before starting implementation, write down three short lines:
- **Selected item**: ID/issue/PR + one-sentence goal.
- **Files expected to change**: explicit minimal list.
- **Done when**: exact test/lint/build/visual command that will prove completion.
