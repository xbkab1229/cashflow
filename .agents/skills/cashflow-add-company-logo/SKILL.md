---
name: cashflow-add-company-logo
description: Add or replace a built-in company logo PNG in Cashflow with proper normalization, matching keywords, and tests.
---

# Add a Built-In Company Logo

1. **Source & normalize** the icon to a crisp `128×128` RGBA PNG placed in `Sources/Cashflow/Resources/Logos/<id>.png`.
2. **Register metadata** in `Sources/CashflowCore/CompanyLogoLibrary.swift`:
   - Add `CompanyLogoItem(id:, nameZH:, nameEN:, assetName:, keywords:, accentHex:)`.
   - Do **not** add any salary presets—Cashflow only bundles logos and matches company names.
3. **Update tests** in `Tests/CashflowCoreTests/CashflowCoreTests.swift` to verify the total count and Chinese/English keyword matching.
4. **Build & verify** using `cashflow-build-and-verify`, and visually inspect the logo sheet screenshot.
