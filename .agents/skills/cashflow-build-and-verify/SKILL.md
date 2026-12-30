---
name: cashflow-build-and-verify
description: Build, unit-test, render 2x Retina preview screenshots, visually verify layout, and safely restart Cashflow.app without wiping user data.
---

# Build & Verify Cashflow

1. **Run the CI checks locally**:
   ```bash
   xcrun swift-format lint --strict --configuration .swift-format --recursive Sources Tests Package.swift
   swift test && ./scripts/build-app.sh
   ```
   Require `0` lint findings, `0` test failures, and a clean ad-hoc signature on `build/Cashflow.app`. If lint fails, format with `xcrun swift-format format --in-place --configuration .swift-format --recursive Sources Tests Package.swift`.

2. **Render preview PNGs** (uses synthetic demo data only):
   ```bash
   build/Cashflow.app/Contents/MacOS/Cashflow --render-previews docs/assets
   ```
   Inspect updated screenshots visually to verify zero clipping, crisp typography, and plain bilingual copy. Keep preview fixtures compact (`<= 3` rows). `--render-previews` uses `NSHostingView` so `TextField` controls render; do not switch it back to `ImageRenderer`.

3. **Restart live app safely** (NEVER clear `UserDefaults` domain `dev.cashflow.app` or macOS Keychain):
   ```bash
   (pkill -x Cashflow || true) && sleep 0.4 && open build/Cashflow.app && sleep 1 && pgrep -fl Cashflow
   ```
