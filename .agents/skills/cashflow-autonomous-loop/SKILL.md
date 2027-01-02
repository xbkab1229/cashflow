---
name: cashflow-autonomous-loop
description: Run Cashflow's end-to-end autonomous development loop inspired by @poteto (noodle + verification-skill + brainmaxxing + poteto-mode): orient, find one narrow task, build in verifiable units, self-verify, open a PR, and reflect.
---

# Cashflow Autonomous Loop

End-to-end workflow combining `@poteto`'s **Find Work (`noodle`) → Build (`pstack`) → Self-Verify (`verification-skill`) → Reflect (`brainmaxxing`)** cycle with Cashflow's protected `main` governance.

## 6 Stages

### 1. Orient
- Read `AGENTS.md` and `.agents/brain/index.md` (and skim `lessons.md` / `decisions.md` for the area you expect to touch).
- Run `./scripts/verify-cashflow.sh --doctor` to confirm toolchain, branch, skill symlinks, and bundle state.

### 2. Find Work
- Follow `cashflow-find-work`:
  1. Failing CI or PR review feedback.
  2. Open GitHub issues.
  3. Top unchecked item in `.agents/backlog/todos.md`.
  4. Self-audit sweep (only when 1–3 are empty).
- Lock **one narrow PR** with explicit **Done when** criteria. Do not bundle unrelated work.

### 3. Isolate & Plan
- Sync `main` and branch off it (`git pull --ff-only origin main && git checkout -b <type>/<slug>`). Never commit directly to `main`.
- List the exact files you expect to edit and the minimal verification command(s).

### 4. Build in Verifiable Units
- Make small, surgical edits following `AGENTS.md` invariants (Swift 6 `Sendable`/`@MainActor`, fixed `PanelMetrics`, plain bilingual `L10n`, 7-tool `MCPReadOnlyPolicy`).
- Write or update unit tests alongside behavior changes (follow `tdd` when fixing a bug with a clean unit seam).
- After each cohesive change, run `./scripts/verify-cashflow.sh --quick`.

### 5. Self-Verify & Self-Review
- Run the proof bar required by `cashflow-verify` (`--full` for UI/layout/chart/packaging changes, visually inspecting rendered PNGs via `read_file`).
- Review your own `git diff` critically: check for dead code, scope creep, jargon in `L10n.swift`, leaked user data, or broken doc links.
- Apply `unslop` if comments/docs/copy feel verbose or robotic.

### 6. Ship & Reflect
- Update `.agents/backlog/todos.md` (move closed item to **Done** once PR opens/merges) and append **at most one crisp note** to `.agents/brain/lessons.md` or `.agents/brain/decisions.md` if you discovered a durable gotcha or settled a tradeoff.
- Commit with `Co-authored-by: Antigravity <antigravity@google.com>`.
- Push the feature branch separately (`git -c http.version=HTTP/1.1 -c http.postBuffer=524288000 push -u origin <branch>`).
- Open a PR via `gh pr create --base main --head <branch> ...` (separate shell command from `git`) including the `Verification Evidence` block.
- Check `gh pr checks`. **Never merge a PR unless CI is green**, and stop for user review unless the user explicitly authorized auto-merge.

## Circuit Breaker

- Allow **at most 2 fix iterations** on the same failing lint/test/build/preview issue.
- On the 2nd failure (or if an assumption in the plan/backlog proves false), stop, report exact evidence and hypotheses, and ask the user or re-plan instead of guessing a 3rd workaround.
