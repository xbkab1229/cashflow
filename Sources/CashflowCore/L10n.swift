import Foundation

public enum AppLanguage: String, Sendable, Equatable {
    case zhHans = "zh-Hans"
    case en = "en"
}

public enum LanguagePreference: String, CaseIterable, Codable, Identifiable, Sendable {
    case system
    case zhHans = "zh-Hans"
    case en

    public var id: String { rawValue }

    public func resolved(preferredLanguages: [String] = Locale.preferredLanguages) -> AppLanguage {
        switch self {
        case .zhHans:
            return .zhHans
        case .en:
            return .en
        case .system:
            if let first = preferredLanguages.first?.lowercased(), first.hasPrefix("zh") {
                return .zhHans
            }
            return .en
        }
    }
}

public struct L10n: Sendable {
    public let lang: AppLanguage

    public init(_ lang: AppLanguage) {
        self.lang = lang
    }

    public init(preference: LanguagePreference) {
        self.lang = preference.resolved()
    }

    private func t(_ zh: String, _ en: String) -> String {
        lang == .zhHans ? zh : en
    }

    // Header
    public var unsetCompany: String { t("未设置公司", "No Company") }
    public func monthsPill(_ formatted: String) -> String { t("\(formatted) 薪", "\(formatted) mo") }
    public func headerSubtitle(_ currencyCode: String) -> String {
        t("实时计时 · \(currencyCode)", "Live · \(currencyCode)")
    }
    public var privacyTooltip: String { t("隐藏 / 显示金额 (P)", "Hide / Show Amounts (P)") }
    public var settingsTooltip: String { t("设置 (⌘,)", "Settings (⌘,)") }
    public var backTooltip: String { t("返回 (Esc)", "Back (Esc)") }

    // Tabs
    public var tabSalary: String { t("薪资", "Salary") }
    public var tabMarket: String { t("持仓", "Holdings") }
    public var settingsTabSalary: String { t("薪资", "Salary") }
    public var settingsTabDisplay: String { t("显示", "Display") }
    public var settingsTabMarket: String { t("长桥", "Longbridge") }

    // Onboarding (Cold Start)
    public var onboardingTitle: String { t("欢迎使用 Cashflow", "Welcome to Cashflow") }
    public var onboardingSubtitle: String {
        t("填好月薪即可开始，数据仅存在本机", "Enter your pay to start. Stays on your Mac.")
    }
    public var onboardingCTA: String { t("开始计时", "Start Tracking") }

    // Earnings Periods
    public func periodTabName(_ period: EarningsPeriod) -> String {
        switch period {
        case .today: return t("今日", "Today")
        case .month: return t("本月", "Month")
        case .year: return t("今年", "Year")
        case .total: return t("总计", "Total")
        }
    }

    public func menuBarPrefix(for mode: MenuBarDisplayMode) -> String? {
        switch mode {
        case .today: return t("今日", "Today")
        case .month: return t("本月", "Month")
        case .year: return t("今年", "Year")
        case .total: return t("总计", "Total")
        case .iconOnly: return nil
        }
    }

    public func periodHeroLabel(_ period: EarningsPeriod) -> String {
        switch period {
        case .today: return t("今日已赚", "Earned Today")
        case .month: return t("本月已赚", "Earned This Month")
        case .year: return t("今年已赚", "Earned This Year")
        case .total: return t("累计总计", "Total")
        }
    }

    public func periodProgressText(_ period: EarningsPeriod, percent: Double) -> String {
        let intPct = Int(percent.rounded())
        let oneDecPct = String(format: "%.1f", percent)
        switch period {
        case .today: return t("今日已过 \(intPct)%", "Day \(intPct)%")
        case .month: return t("本月已过 \(intPct)%", "Month \(intPct)%")
        case .year: return t("今年已过 \(oneDecPct)%", "Year \(oneDecPct)%")
        case .total: return t("新增占比 \(intPct)%", "New \(intPct)%")
        }
    }

    public func totalBreakdown(initial: String, added: String) -> String {
        t("已有 \(initial) + 新增 \(added)", "Start \(initial) + New \(added)")
    }

    // Salary View
    public func perSecondRate(_ formatted: String) -> String { t("每秒 +\(formatted)", "+\(formatted) / sec") }
    public var clickToCopy: String { t("点击复制金额", "Click to copy") }
    public var copiedToast: String { t("已复制", "Copied") }
    public var metricHour: String { t("时薪", "Hourly") }
    public var metricDay: String { t("日薪", "Daily") }
    public var metricMonthAvg: String { t("月均", "Monthly") }
    public func metricAnnual(_ months: String) -> String { t("年薪(\(months)薪)", "Yearly(\(months)m)") }

    public func paydayCountdown(days: Int) -> String {
        if days <= 0 { return t("今天发工资", "Payday today") }
        if days == 1 { return t("离发工资还有 1 天", "1 day until payday") }
        return t("离发工资还有 \(days) 天", "\(days) days until payday")
    }

    public var labelPayday: String { t("发薪日", "Payday") }
    public var paydayOff: String { t("不显示", "Off") }
    public func paydayDayOption(_ day: Int) -> String { t("每月 \(day) 日", "Day \(day)") }

    public var labelGoals: String { t("小目标", "Small goals") }
    public var goalNamePlaceholder: String { t("例如 一杯咖啡", "e.g. A coffee") }
    public var goalAmountPlaceholder: String { t("金额", "Amount") }
    public var addGoal: String { t("添加", "Add") }
    public var removeGoal: String { t("删除", "Remove") }
    public func goalHorizonName(_ horizon: GoalHorizon) -> String {
        switch horizon {
        case .today: return t("今日", "Today")
        case .month: return t("本月", "Month")
        }
    }
    public func goalReachedHint(_ name: String) -> String { t("✓ \(name)", "✓ \(name)") }
    public var goalReachedMark: String { t("已达成", "Reached") }

    public var combinedTodayTotal: String { t("今日合计", "Today total") }
    public var combinedTodaySalary: String { t("今日工资", "Today pay") }
    public var combinedTodayPnL: String { t("今日盈亏", "Today P&L") }
    public func todayPnLDaysOfPay(_ days: String, loss: Bool) -> String {
        if loss {
            return t("今日亏损 ≈ 你 \(days) 天的工资", "Today's loss ≈ \(days) days of pay")
        }
        return t("今日盈亏 ≈ 你 \(days) 天的工资", "Today's P&L ≈ \(days) days of pay")
    }
    public var todayPnLDaysUnderTenth: String { t("不到 0.1", "under 0.1") }
    public var todayPnLDaysUnavailable: String {
        t("工资为 0，没法按天数换算盈亏", "Pay is 0, so P&L cannot be shown in days")
    }

    // Anchor Modes
    public func anchorName(_ mode: StartAnchorMode) -> String {
        switch mode {
        case .today: return t("今天 00:00", "Today 00:00")
        case .month: return t("本月 1 日", "1st of Month")
        case .year: return t("今年 1 月 1 日", "Jan 1")
        case .custom: return t("自定义日期", "Custom Date")
        }
    }

    public func anchorCaption(_ mode: StartAnchorMode, customDate: Date) -> String {
        switch mode {
        case .today: return t("自今天 00:00 起", "Since today 00:00")
        case .month: return t("自本月 1 日起", "Since month start")
        case .year: return t("自今年 1 月 1 日起", "Since Jan 1")
        case .custom:
            let fmt = DateFormatter()
            fmt.locale = Locale(identifier: lang == .zhHans ? "zh_CN" : "en_US")
            fmt.dateFormat = lang == .zhHans ? "M月d日 HH:mm" : "MMM d, HH:mm"
            return t("自 \(fmt.string(from: customDate)) 起", "Since \(fmt.string(from: customDate))")
        }
    }

    // Holdings View
    public var holdingsTitle: String { t("我的持仓", "My Holdings") }
    public var holdingsValueLabel: String { t("持仓市值", "Holdings Value") }
    public var holdingsTotalPnL: String { t("持仓盈亏", "Total P&L") }
    public var holdingsTodayPnL: String { t("今日盈亏", "Today") }
    public func holdingsCount(_ n: Int) -> String { t("共 \(n) 只", "\(n) stocks") }
    public func sharesUnit(_ qty: String) -> String { t("\(qty) 股", "\(qty) sh") }
    public var holdingsEmptyTitle: String { t("当前暂无股票持仓", "No stock holdings yet") }
    public var holdingsEmptyDesc: String { t("买入股票后点击右上角刷新即可查看", "Click Refresh once you hold stocks.") }
    public var marketTapRefresh: String { t("点击右上角「刷新」同步你的持仓", "Click Refresh to load your holdings.") }
    public var refresh: String { t("刷新", "Refresh") }
    public var openMCPSettings: String { t("去设置重新登录", "Open Longbridge Settings") }
    public var marketNeedConfigError: String {
        t("请先在「设置 → 长桥」中登录或填写本地服务地址。", "Sign in to Longbridge in Settings first.")
    }

    public func sessionStatus(_ raw: String) -> String {
        switch raw {
        case "Trading": return t("交易中", "Open")
        case "Pre-Market": return t("盘前", "Pre")
        case "Post-Market": return t("盘后", "Post")
        case "Overnight": return t("夜盘", "Night")
        case "Mid-Day Break": return t("午休", "Break")
        default: return t("休市", "Closed")
        }
    }

    public func extendedSessionLabel(_ key: String) -> String {
        switch key {
        case "pre_market": return t("盘前", "Pre")
        case "post_market": return t("盘后", "Post")
        case "overnight": return t("夜盘", "Night")
        default: return key
        }
    }

    // Settings
    public var settingsTitle: String { t("设置", "Settings") }
    public var companyPlaceholder: String { t("输入公司名称（自动匹配图标）", "Company name (auto-matches logo)") }
    public var changeLogo: String { t("换图标", "Change Logo") }
    public var importLogo: String { t("导入本地图片", "Import Image") }
    public var resetLogo: String { t("恢复自动", "Reset") }
    public var openPanelTitle: String { t("选择公司图标（仅保存在本机）", "Choose a company logo (stored locally)") }

    public var labelCurrency: String { t("币种", "Currency") }
    public func labelMonthlySalary(_ symbol: String) -> String { t("月工资 (\(symbol))", "Monthly Pay (\(symbol))") }
    public var labelSalaryMonths: String { t("年发薪月数", "Pay Months / Year") }
    public var labelInitialAmount: String { t("已有存款 / 初始金额", "Starting Amount") }
    public var labelStartAnchor: String { t("从哪天开始累计", "Count From") }
    public var labelCustomStart: String { t("自定义时间", "Custom Time") }
    public var resetStartNow: String { t("从现在重新开始", "Reset to Now") }
    public var chooseLogoTitle: String { t("选择公司图标", "Choose Company Logo") }
    public var searchLogoPlaceholder: String { t("搜索公司…", "Search company…") }

    public var labelMenuBar: String { t("顶栏显示", "Menu Bar") }
    public var labelAppearance: String { t("外观", "Appearance") }
    public var labelLanguage: String { t("语言", "Language") }
    public var labelLaunchAtLogin: String { t("开机自启", "Launch at Login") }

    public var sectionShortcuts: String { t("快捷键", "Shortcuts") }
    public var shortcutPrivacy: String { t("隐藏 / 显示金额", "Hide / Show Amounts") }
    public var shortcutSettings: String { t("打开 / 关闭设置", "Open / Close Settings") }
    public var shortcutTabs: String { t("切换 薪资 / 持仓", "Switch Salary / Holdings") }
    public var shortcutClose: String { t("返回 / 关闭", "Back / Close") }

    public var mcpCommandPlaceholder: String { t("本地命令路径", "Local command path") }
    public var mcpURLPlaceholder: String { "http://127.0.0.1:xxxx/mcp" }
    public var testConnection: String { t("测试连接", "Test") }
    public var testingConnection: String { t("测试中…", "Testing…") }
    public func connectedLatency(_ ms: Int) -> String { t("已连接 · \(ms)ms", "Connected · \(ms)ms") }
    public var mcpAllowlistNote: String {
        t(
            "只读模式：仅读取你的持仓与股价，绝不执行下单或资金操作，数据仅留在本机。",
            "Read-only: reads your holdings & prices locally. Never places orders or uploads data."
        )
    }

    // Menu bar
    public var menuBarTooltip: String {
        t("点击打开 Cashflow", "Click to open Cashflow")
    }
    public var menuOpenPanel: String { t("打开面板", "Open Panel") }

    // Holding Detail Sheet
    public var detailIntraday: String { t("今日走势", "Today's Trend") }
    public var detailShares: String { t("持仓股数", "Shares") }
    public var detailAvgCost: String { t("成本价", "Avg Cost") }
    public var detailMarketValue: String { t("持仓市值", "Value") }
    public var detailTotalPnL: String { t("持仓盈亏", "Total P&L") }
    public var detailTodayPnL: String { t("今日盈亏", "Today P&L") }
    public var detailYTD: String { t("今年涨跌", "This Year") }
    public var detailPrevClose: String { t("昨收", "Prev Close") }
    public var detailNoIntraday: String { t("暂无今日分时数据", "No intraday data yet") }
    public var detailNoChart: String { t("暂无该周期走势数据", "No chart data for this range") }
    public var retryButton: String { t("重试", "Retry") }
    public var liveBadge: String { t("实时", "Live") }
    public func chartTimeframeName(_ tf: ChartTimeframe) -> String {
        switch tf {
        case .intraday: return t("分时", "1D")
        case .fiveDay: return t("5日", "5D")
        case .day: return t("日K", "1M")
        case .week: return t("周K", "6M")
        case .month: return t("月K", "1Y")
        }
    }
    public var chartLegendAvg: String { t("均价", "Avg") }
    public var chartLegendCost: String { t("成本", "Cost") }
    public var chartOpenShort: String { t("开", "O") }
    public var chartHighShort: String { t("高", "H") }
    public var chartLowShort: String { t("低", "L") }
    public var chartCloseShort: String { t("收", "C") }
    public var chartVolShort: String { t("量", "Vol") }

    // Longbridge Connection Copy
    public var providerLongbridge: String { t("长桥证券", "Longbridge") }
    public var providerSubtitleOAuth: String {
        t("登录查看你的股票持仓与盈亏，只读不交易", "View your stock holdings & P&L. Read-only.")
    }
    public func regionName(_ region: LongbridgeRegion) -> String {
        switch region {
        case .global: return t("国际版 (.com)", "Global (.com)")
        case .cn: return t("大陆版 (.cn)", "China (.cn)")
        }
    }
    public var connectButton: String { t("登录", "Sign In") }
    public var connectLongbridgeCTA: String { t("登录长桥", "Sign in with Longbridge") }
    public var waitingForBrowser: String { t("请在浏览器中完成登录…", "Finish signing in via browser…") }
    public var cancelButton: String { t("取消", "Cancel") }
    public var disconnectButton: String { t("退出登录", "Sign Out") }
    public var statusConnected: String { t("已连接", "Connected") }
    public var statusNotConnected: String { t("未连接", "Not Connected") }
    public var advancedCustomMCP: String { t("高级设置（自定义本地服务）", "Advanced (Custom Local Server)") }
    public var reconnectNeeded: String { t("登录已过期，请重新登录长桥。", "Session expired. Please sign in again.") }

    public var done: String { t("完成", "Done") }

    // Enum Display Names
    public func menuBarModeName(_ mode: MenuBarDisplayMode) -> String {
        switch mode {
        case .today: return t("今日", "Today")
        case .month: return t("本月", "This Month")
        case .year: return t("今年", "This Year")
        case .total: return t("总计", "Total")
        case .iconOnly: return t("仅图标", "Icon Only")
        }
    }

    public func appearanceName(_ pref: AppearancePreference) -> String {
        switch pref {
        case .system: return t("跟随系统", "System")
        case .light: return t("浅色", "Light")
        case .dark: return t("深色", "Dark")
        }
    }

    public func languagePrefName(_ pref: LanguagePreference) -> String {
        switch pref {
        case .system: return t("跟随系统", "System")
        case .zhHans: return "简体中文"
        case .en: return "English"
        }
    }

    public func transportName(_ type: MCPTransportType) -> String {
        switch type {
        case .stdio: return t("本地命令", "Local Command")
        case .http: return t("HTTP 地址", "HTTP URL")
        }
    }

    // Footer & Context Menu
    public var footerPrivacy: String { t("数据仅保存在本机", "Stored locally on your Mac") }
    public var quit: String { t("退出", "Quit") }
    public var menuTogglePrivacyShow: String { t("显示金额", "Show Amounts") }
    public var menuTogglePrivacyHide: String { t("隐藏金额", "Hide Amounts") }
    public var menuOpenSettings: String { t("设置…", "Settings…") }
}
