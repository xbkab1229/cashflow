---
name: cashflow-find-work
description: Select the single highest-value next task for Cashflow using CI status, open GitHub issues/PR feedback, the ordered backlog, and cashflow-discover-features (noodle-style scheduler).
---

# Find work (Cashflow scheduler)

Pick **one narrow, verifiable unit of work** before writing any code. Do not stack unrelated refactors into one PR.

## Priority queue

Check sources in strict order and stop at the first non-empty tier:

1. **Broken CI or PR review feedback**
   - Inspect open PRs and CI status with `gh pr list` and `gh pr checks` (never chain `gh` and `git` on one shell line).
   - Unresolved failures on `main` or active PRs always outrank new features.
2. **Open GitHub issues**
   - Inspect `gh issue list --state open --limit 20 --json number,title,labels,updatedAt`.
   - Prefer reproducible bugs with concrete user-visible impact over open-ended wishes.
3. **Top unchecked item in `.agents/backlog/todos.md`**
   - Work `P0` → `P1` → `P2` strictly top-down.
   - Confirm the item's **Done when** criteria remain objective, narrow, and compatible with `AGENTS.md` and `.agents/brain/decisions.md`.
4. **Feature discovery sweep** (when tiers 1 to 3 are clear)
   - Run `./scripts/verify-cashflow.sh --doctor` and inspect `.agents/brain/lessons.md`.
   - Invoke `cashflow-discover-features` (at most 3 ranked pitches plus at least 2 explicitly rejected ideas).
   - Record surviving pitches and rejected ideas in `.agents/backlog/todos.md` before building. Ask the user first for new visible UI/controls; queue pure reliability, edge-case, and test improvements directly.

## Anti-slop filter

Reject or defer a candidate task if it:
- Violates any rule in `AGENTS.md` or `.agents/brain/decisions.md` (salary presets, manual watchlist, telemetry, Apple signing creds, tools outside the 7-tool `MCPReadOnlyPolicy`).
- Has no objective **Done when** verification path.
- Mixes refactoring with behavior changes in the same PR.
- Touches files outside the single chosen problem just because they are nearby.

## Output of find work

Before editing code, write three short lines:
- **Selected item**: ID, issue, or PR plus a one-sentence goal.
- **Files expected to change**: explicit minimal list.
- **Done when**: exact test, lint, build, preview, or `--ui-smoke` command that proves completion.
