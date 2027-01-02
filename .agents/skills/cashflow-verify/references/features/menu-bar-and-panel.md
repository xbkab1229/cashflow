# Menu Bar & Panel Shell

## What exists
- Native AppKit `NSStatusItem` with a compact `NSStatusBarButton` displaying `[Logo] <Prefix> <Amount>` (or icon-only).
- Opaque borderless `KeyablePanel: NSPanel` with fixed geometry (`PanelMetrics`: `372×438pt` main, `372×478pt` settings).
- Right-click context menu (Open Panel, Mask Amounts, Menu Bar Display, Settings, Language, Quit).
- Keyboard shortcuts when focused: `P`/`⌘⇧P` (privacy mask), `⌘,` (settings), `1`/`2` (Salary/Holdings tabs), `Esc` (back/close).

## How it is reached
- Launch `build/Cashflow.app` (or with `--open-panel` to auto-open on launch).
- Left-click anywhere on the status bar item to toggle the panel; right-click for the menu.

## How to drive / verify
- Build & run unit tests via `./scripts/verify-cashflow.sh --full`.
- Check fixed-size panel framing in all rendered preview PNGs (`salary-year-zh-light.png`, `salary-en-dark.png`, `settings-salary-zh.png`).
- Restart live app safely without deleting `UserDefaults` (`dev.cashflow.app`) or Keychain:
  `(pkill -x Cashflow || true) && sleep 0.4 && open build/Cashflow.app && sleep 1 && pgrep -fl Cashflow`

## What usually lies
- **`ImageRenderer` vs `NSHostingView`**: `ImageRenderer` blanks `ScrollView` and paints yellow placeholders for `TextField`. `--render-previews` must stay on offscreen `NSHostingView`.
- **Bleed-through regressions**: Never switch back to SwiftUI `MenuBarExtra(.window)`; it breaks opacity and click-to-toggle reliability.
- **Hitbox / spacing drift**: Custom SwiftUI views inside `NSStatusItem` can introduce wide gaps or dead clicks—keep the native `NSStatusBarButton`.
