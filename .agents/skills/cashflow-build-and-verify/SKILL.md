---
name: cashflow-build-and-verify
description: Build, unit-test, render 2x Retina preview screenshots, visually verify layout, and safely restart Cashflow.app without wiping user data.
---

# Build & Verify Cashflow

1. **Run unit tests and release build**:
   ```bash
   swift test && ./scripts/build-app.sh
   ```
   Require `0` failures and clean ad-hoc signature on `build/Cashflow.app`.

2. **Render preview PNGs** (uses synthetic demo data only):
   ```bash
   build/Cashflow.app/Contents/MacOS/Cashflow --render-previews docs/assets
   ```
   Inspect updated screenshots visually to verify zero clipping, crisp typography, and plain bilingual copy. Remember SwiftUI `ImageRenderer` blanks out `ScrollView`—keep preview fixtures compact (`<= 3` rows).

3. **Restart live app safely** (NEVER clear `UserDefaults` domain `dev.cashflow.app` or macOS Keychain):
   ```bash
   (pkill -x Cashflow || true) && sleep 0.4 && open build/Cashflow.app && sleep 1 && pgrep -fl Cashflow
   ```
