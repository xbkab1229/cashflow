---
name: cashflow-autonomous-loop
description: Run Cashflow's autonomous loop deeply wired into @poteto's pstack (poteto-mode, autonomous-run, show-me-your-work, reflect, unslop) plus Cashflow's feature discovery and interactive UI smoke harness.
---

# Cashflow autonomous loop

End-to-end loop that connects Cashflow's scripts and skills directly to the bundled `pstack` skills in `.agents/skills/` (`.agents/skills/poteto-mode/SKILL.md` and `playbooks/autonomous-run.md`).

## Cursor to Cashflow and Antigravity adapter

`poteto-mode` and `pstack` originate in Cursor. Map Cursor-only names to their local equivalents before starting a run:

| Upstream `pstack` reference | Cashflow / Antigravity equivalent |
| :--- | :--- |
| `/loop` | User-invoked `/goal` or `/schedule`, or a bounded manual loop |
| `control-ui` / `control-cli` | `./scripts/verify-cashflow.sh --ui-smoke` and `--full` offscreen 2x previews |
| `deslop` | `unslop` plus a critical `git diff` pass for dead code and scope creep |
| `babysit` | `gh pr checks` plus skeptical review of every PR comment (fix, dismiss with reason, or ask) |
| `poteto-agent` / `Task` | `invoke_subagent` (`research` for read-only exploration, `self` for isolated work) |
| `create-skill` | Edit `.agents/skills/<name>/SKILL.md` per `poteto-mode/playbooks/authoring-a-skill.md`, then run `--doctor` |

Always obey `AGENTS.md` safety rules over any bundled upstream skill. Never merge a PR unless CI is green, never force-push `main`, never touch live `UserDefaults` (`dev.cashflow.app`) or macOS Keychain, and never commit secrets or Apple signing credentials.

## Principles discipline

Read the leaf skill in `.agents/skills/principle-*/SKILL.md` for every principle that applies before acting:
- `principle-experience-first` for UX, copy, and feature-scope tradeoffs.
- `principle-prove-it-works` before claiming done or reporting UI behavior.
- `principle-build-the-lever` when adding repeatable checks instead of manual steps.
- `principle-laziness-protocol` to size diffs small and delete rather than layer.
- `principle-sequence-verifiable-units` to split edits into checks that pass one by one.
- `principle-encode-lessons-in-structure` when a gotcha repeats; put it in `verify-cashflow.sh` or tests instead of only prose.

In the PR body and final reply, cite **only** principles that changed a concrete decision, and name the exact choice each one changed.

## Stages

### 1. Orient and state the exit predicate
- Read `AGENTS.md` and `.agents/brain/index.md` (`lessons.md` and `decisions.md`).
- Run `./scripts/verify-cashflow.sh --doctor`.
- Write a single checkable **exit predicate** before iteration 1 (for example: `CF-006 tests green, verify-cashflow.sh --full passes including UISmoke, PR opened`). Never relax the predicate to declare victory.
- Start a local decision trail via `show-me-your-work` (`.audit/` is gitignored):
  ```bash
  .agents/skills/show-me-your-work/scripts/log.sh .audit/<task-slug>.tsv orient "stated exit predicate" "autonomous-run rule" "AGENTS.md" "open"
  ```

### 2. Find work (or discover features)
- Follow `cashflow-find-work` strictly top-down:
  1. Failing CI or PR review feedback.
  2. Open GitHub issues.
  3. Top unchecked item in `.agents/backlog/todos.md`.
  4. `cashflow-discover-features` sweep when tiers 1 to 3 are clear.
- Lock **one narrow PR**. Do not mix refactoring with behavior changes.

### 3. Isolate and design
- Sync `main` and create an isolated branch (or worktree when running parallel work):
  - Standard branch: `git pull --ff-only origin main && git checkout -b <type>/<slug>`
  - Optional worktree (noodle-style): `git worktree add ../Cashflow-wt-<slug> -b <type>/<slug> main`
- Route nontrivial design choices through the matching `pstack` skill before coding:
  - Unknown flow or placement question: `how`.
  - Changes crossing module boundaries: `architect`.
  - Contested tradeoff or risky security boundary: `interrogate`.
  - Empirical UI or layout fork you can observe instead of asking: `poteto-mode/playbooks/prototype.md`.
- Name the data shape first before writing Swift code.

### 4. Build in verifiable units
- Follow `AGENTS.md` invariants (Swift 6 `Sendable` and `@MainActor`, fixed `PanelMetrics`, plain bilingual `L10n`, 7-tool `MCPReadOnlyPolicy`).
- Add or update unit tests alongside behavior changes (`tdd` when fixing a bug with a clean seam).
- Run `./scripts/verify-cashflow.sh --quick` after each cohesive unit.
- **Revert rule (`autonomous-run.md`).** If a change fails to advance the exit predicate, revert it immediately instead of leaving "might help" code behind. Log the revert in `.audit/<task-slug>.tsv`.

### 5. Self-verify, unslop, and review
- Run the proof bar required by `cashflow-verify` (`--full` including `--ui-smoke` and visual inspection of affected preview PNGs for any UI, layout, copy, navigation, or chart change).
- Inspect `git diff` critically for dead code, scope creep, jargon in `L10n.swift`, or leaked user data.
- Run `unslop` on all new prose, comments, copy, and the PR description.
- Keep one row per decision/iteration in `.audit/<task-slug>.tsv` and audit it against what actually ran.

### 6. Ship and reflect
- Move closed backlog items to `Done` in `.agents/backlog/todos.md` in the same PR.
- Commit with `Co-authored-by: Antigravity <antigravity@google.com>`.
- Push separately using `git -c http.version=HTTP/1.1 -c http.postBuffer=524288000 push -u origin <branch>`.
- Open a PR via `gh pr create` (separate shell command from `git`) with the `Verification Evidence` block from `verify-cashflow.sh`.
- Check `gh pr checks`. Never merge until CI is green; leave the PR open for human review unless explicitly authorized.
- Close with `reflect`: append one crisp durable note to `.agents/brain/lessons.md` or `.agents/brain/decisions.md` if a real gotcha or tradeoff surfaced, or promote a repeatable check into `scripts/verify-cashflow.sh`.

## Circuit breaker

- Stop after **2 consecutive iterations** with no progress on the exit predicate (or 2 failed fix attempts on the same issue).
- Surface the exact command output, hypotheses, and reverted attempts instead of spinning.
