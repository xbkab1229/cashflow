# Cashflow Project Brain

Concise, durable memory shared across agents and sessions (adapted from `@poteto`'s `brainmaxxing`). Keep entries grounded in observed facts and link directly to the source of truth—never duplicate code or copy user data here.

## Map
- [`lessons.md`](./lessons.md) — Empirical gotchas, macOS/SwiftUI quirks, and environment traps already hit and solved.
- [`decisions.md`](./decisions.md) — Settled product and architecture decisions (ADRs) so agents do not re-litigate them.
- [`../backlog/todos.md`](../backlog/todos.md) — Prioritized work queue (`P0` → `P2` → `Done`) with **Done when** criteria.
- [`../skills/cashflow-verify/references/features/README.md`](../skills/cashflow-verify/references/features/README.md) — Behavior-level verification map across Cashflow features.

## Maintenance Loop
After shipping a non-trivial fix or PR, append **one concise entry** to `lessons.md` (if a real gotcha surprised you) or `decisions.md` (if a durable tradeoff was settled), and mark the closed item in `../backlog/todos.md`. Keep each file scannable in under one screen.
