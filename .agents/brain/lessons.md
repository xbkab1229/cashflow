# Lessons Learned

Empirical gotchas verified in this repository. Before changing a related subsystem, scan the matching bullet.

## macOS Menu Bar & Rendering
- **Opaque `KeyablePanel` over `MenuBarExtra(.window)`**: SwiftUI's `MenuBarExtra(.window)` produced window bleed-through and focus quirks. Cashflow uses AppKit `NSStatusItem` + tight native `NSStatusBarButton` + opaque `KeyablePanel: NSPanel` (`372×438pt` main, `372×478pt` settings) in `Sources/Cashflow/StatusBarController.swift`.
- **Offscreen `NSHostingView` over `ImageRenderer` for previews**: `ImageRenderer` blanks `ScrollView` and draws yellow placeholders for AppKit-backed controls like `TextField`. `--render-previews` in `Sources/Cashflow/CashflowApp.swift` hosts views in an offscreen `NSHostingView` window. Keep preview fixtures at `<= 3` rows.
- **Dedicated right price-axis column in `ProStockChartView`**: Floating price labels overlapped the rightmost candle. Keep the `44pt` right-axis column separated from the plot area and account for it in hover scrubbing math (`geo.size.width - (masked ? 0 : 44)`).

## Networking, OAuth & Charts
- **POSIX loopback over `NWListener` on macOS 26**: `NWListener` failed with `EINVAL` for ephemeral loopback binds. `Sources/CashflowCore/MCPOAuth.swift` uses a POSIX `Darwin` socket bound to `127.0.0.1:0`.
- **Never swallow chart errors with empty `catch {}`**: An empty catch in `1D` intraday loading previously hid real errors behind `"Chart appears during market hours"`. Keep the 3-tier `1D` fallback (`intraday` → `all` → `5m` bars with computed VWAP), envelope error parsing (`error_code` / `error_reason` / `recoverable`), visible `chartError` + Retry button, and `os.Logger`.
- **Persistent HTTP session reuse**: Keeping `MCPClient.cachedHTTPSession` warm makes each `3s` tick a single lightweight `quote` POST instead of repeated handshakes. Recover once on stale-session errors.

## Environment, Git & Safety
- **Git HTTP/2 push stalls**: Large packs over HTTP/2 can fail with `RPC failed; HTTP 400 curl 22`. Use `git -c http.version=HTTP/1.1 -c http.postBuffer=524288000` for pushes/fetches when needed.
- **Never chain `gh` and `git` on one shell line**: Per the GitHub CLI safety contract, run `git` and `gh` as separate commands. Quote API URLs containing `?` in `zsh`.
- **Local app state is live user data**: Never wipe or overwrite `UserDefaults` (`dev.cashflow.app`), `~/Library/Application Support/Cashflow/custom-logo.png`, or macOS Keychain (`dev.cashflow.app.mcp-oauth`).
- **Locale matching**: Prefer explicit `zh-Hans` / `en` checks via `Sources/CashflowCore/L10n.swift` so mixed locales like `en-CN` resolve cleanly.

## Autonomous Run & Verification
- **Clear stale `menuBarHint` on wake/day rollover**: A `2.5s` goal celebration hint triggered before midnight can linger in `refreshMenuBarDisplay` after rolling into the next day. Always cancel `hintTask` and nil `menuBarHint` at the start of `handleSystemWakeOrDayChange`.
- **Disable `marketConfig.command` in error-state previews**: `MarketConfig.isConfigured` checks non-empty `command` for `.stdio` (not `enabled`). Clear `command = ""` during error-state `--render-previews` snapshots so `holdingDetailSheet`'s `.task` does not immediately overwrite the error with a loading spinner.
- **Serialize `todos.md` edits across parallel PRs**: When opening several narrow PRs concurrently, leave `.agents/backlog/todos.md` untouched in each feature PR and archive all closed IDs with exact PR numbers in one final closure PR to avoid needless merge conflicts.
