# Cashflow Feature Verification Map

Behavior-level references modeled after `@poteto`'s `verification-skill-example`. Each doc answers four questions:
1. **What exists**
2. **How it is reached**
3. **How to drive / verify it**
4. **What usually lies** (known failure modes or false-green traps)

| Feature Area | Guide | Primary Code |
| :--- | :--- | :--- |
| Menu bar & panel shell | [`menu-bar-and-panel.md`](./menu-bar-and-panel.md) | `StatusBarController.swift`, `CashflowApp.swift`, `PopoverChromeViews.swift` |
| Salary, payday & goals | [`salary-payday-goals.md`](./salary-payday-goals.md) | `SalaryPanelViews.swift`, `EarningsCalculator.swift`, `PaydayCalculator.swift`, `EarningsGoal.swift`, `CombinedDayChange.swift` |
| Holdings & K-line charts | [`holdings-and-charts.md`](./holdings-and-charts.md) | `HoldingsPanelViews.swift`, `ProStockChartView.swift`, `MCPClient.swift`, `MCPReadOnlyPolicy.swift`, `LongbridgeResponseParser.swift` |
| Settings, copy & logos | [`settings-and-logos.md`](./settings-and-logos.md) | `SettingsPanelViews.swift`, `LogoPickerSheet.swift`, `CompanyLogoLibrary.swift`, `L10n.swift` |
