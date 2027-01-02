# Salary, Payday & Goals

## What exists
- Continuous 24/7 earnings calculator across four horizons: `Today`, `Month`, `Year`, `Total` (initial amount + earnings since start mode/date).
- 10 supported currencies (`CNY`, `USD`, `HKD`, `EUR`, `JPY`, `GBP`, `SGD`, `TWD`, `AUD`, `CAD`) with tabular monospaced rolling digits and click-to-copy.
- Optional payday countdown (`PaydayCalculator`: clamped to month length 1–31, shows days until payday or payday today).
- Up to 3 named small goals (`EarningsGoal`, `GoalProgress`) for `today` or `month`, with brief menu bar celebration text when reached (no notification permission, no sound).
- Optional combined today total (`CombinedDayChangeCalculator`): adds today's salary and today's holdings P&L when currencies match (and shows pay-day equivalent); keeps mismatched currencies separate without inventing FX rates.

## How it is reached
- Default `Salary` tab (`PopoverTab.salary`, shortcut `1`).
- Configuration lives in `Settings` → `Salary` tab (`SettingsTab.salary`).

## How to drive / verify
- Run unit tests covering `EarningsCalculator`, `PaydayCalculator`, `GoalProgress`, `CombinedDayChangeCalculator`, and `CashflowStore`:
  `./scripts/verify-cashflow.sh --quick`
- Render and visually inspect `salary-year-zh-light.png`, `salary-total-zh-light.png`, `salary-en-dark.png`, and `salary-extras-zh-light.png` via `./scripts/verify-cashflow.sh --full --keep-previews <dir>`.

## What usually lies
- **End-of-month payday dates**: Day `29`/`30`/`31` must clamp cleanly in February and 30-day months (`PaydayCalculator.paydayDate`).
- **Mixed-currency math**: Never add `USD` holdings P&L to `CNY` salary—verify `mode == .separate` when currencies differ.
- **No salary presets**: Never re-introduce hardcoded salary templates or demo defaults into the live initial state.
- **Preview height overflow**: Remember `PanelMetrics.mainHeight` is fixed at `438pt`; check `salary-extras-zh-light.png` for bottom clipping when adding rows.
