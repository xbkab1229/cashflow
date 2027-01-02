# Settings, Localization & Company Logos

## What exists
- In-panel Settings (`372×478pt`) with three tabs: `Salary`, `Display`, `Market` (`SettingsTab`).
- Complete bilingual `zh-Hans` / `en` plain copy in `Sources/CashflowCore/L10n.swift`.
- 20 normalized `128×128` RGBA company logo PNGs in `Sources/Cashflow/Resources/Logos/`, matched by Chinese/English keywords in `CompanyLogoLibrary.swift`.
- Local custom logo import saved to `~/Library/Application Support/Cashflow/custom-logo.png`.
- Display settings: horizon shown in menu bar (`Today / Month / Year / Total / Icon Only`), appearance (`System / Light / Dark`), language, privacy mask, Launch at Login (`SMAppService`).

## How it is reached
- Click the gear icon inside the main panel or press `⌘,`.
- Open the logo picker sheet from `Settings` → `Salary`.

## How to drive / verify
- Run `./scripts/verify-cashflow.sh --quick` to verify logo count, matching keywords, and config persistence tests.
- Run `./scripts/verify-cashflow.sh --full --keep-previews <dir>` and visually inspect `settings-salary-zh.png` and `settings-logo-sheet-zh.png` for `TextField` rendering, icon crispness, and zero clipping.
- When adding/replacing a logo, follow the `cashflow-add-company-logo` skill.

## What usually lies
- **Raw technical jargon**: Scan new strings in `L10n.swift` for `MCP`, `OAuth`, `Allowlist`, `PE (TTM)`, `YTD`, `Session ID`, or untranslated labels.
- **Locale ambiguity**: Mixed system locales like `en-CN` should resolve deterministically via `L10n` language selection, not accidental prefix guesses.
- **Missing resource bundle copy**: `scripts/build-app.sh` copies `Sources/Cashflow/Resources/Logos` and `Cashflow_Cashflow.bundle`; verify built app logos still appear after changing `Package.swift`.
- **Large logo grids in previews**: `ScrollView` blanks in `ImageRenderer`, and even offscreen `NSHostingView` clips fixed `478pt` sheets if rows grow unchecked—inspect `settings-logo-sheet-zh.png` directly.
