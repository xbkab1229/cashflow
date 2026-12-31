import Foundation

public struct FormattedMoneyParts: Sendable, Equatable {
    public let symbol: String
    public let integerPart: String
    public let fractionPart: String

    public init(symbol: String, integerPart: String, fractionPart: String) {
        self.symbol = symbol
        self.integerPart = integerPart
        self.fractionPart = fractionPart
    }

    public var combined: String {
        "\(symbol)\(integerPart)\(fractionPart)"
    }
}

public enum CurrencyOption: String, CaseIterable, Codable, Identifiable, Sendable {
    case cny = "CNY"
    case usd = "USD"
    case hkd = "HKD"
    case eur = "EUR"
    case jpy = "JPY"
    case gbp = "GBP"
    case sgd = "SGD"
    case twd = "TWD"
    case aud = "AUD"
    case cad = "CAD"

    public var id: String { rawValue }

    public var symbol: String {
        switch self {
        case .cny: return "¥"
        case .usd: return "$"
        case .hkd: return "HK$"
        case .eur: return "€"
        case .jpy: return "¥"
        case .gbp: return "£"
        case .sgd: return "S$"
        case .twd: return "NT$"
        case .aud: return "A$"
        case .cad: return "C$"
        }
    }

    public var displayName: String {
        switch self {
        case .cny: return "CNY · 人民币"
        case .usd: return "USD · 美元"
        case .hkd: return "HKD · 港币"
        case .eur: return "EUR · 欧元"
        case .jpy: return "JPY · 日元"
        case .gbp: return "GBP · 英镑"
        case .sgd: return "SGD · 新元"
        case .twd: return "TWD · 新台币"
        case .aud: return "AUD · 澳元"
        case .cad: return "CAD · 加元"
        }
    }

    public var fractionDigits: Int {
        switch self {
        case .jpy: return 0
        default: return 2
        }
    }

    public var rateFractionDigits: Int {
        switch self {
        case .jpy: return 3
        default: return 4
        }
    }

    public func format(_ value: Double, overrideFractionDigits: Int? = nil) -> String {
        let digits = overrideFractionDigits ?? fractionDigits
        let safeValue = value.isFinite ? value : 0
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: "en_US")
        formatter.usesGroupingSeparator = true
        formatter.groupingSeparator = ","
        formatter.decimalSeparator = "."
        formatter.minimumFractionDigits = digits
        formatter.maximumFractionDigits = digits
        let formatted = formatter.string(from: NSNumber(value: safeValue)) ?? String(format: "%.*f", digits, safeValue)
        return "\(symbol)\(formatted)"
    }

    public func formatParts(_ value: Double, overrideFractionDigits: Int? = nil) -> FormattedMoneyParts {
        let digits = overrideFractionDigits ?? fractionDigits
        let safeValue = value.isFinite ? value : 0
        let formatted = format(safeValue, overrideFractionDigits: digits)
        let withoutSymbol =
            formatted.hasPrefix(symbol)
            ? String(formatted.dropFirst(symbol.count))
            : formatted
        if digits > 0, let dotIdx = withoutSymbol.lastIndex(of: ".") {
            let intPart = String(withoutSymbol[..<dotIdx])
            let fracPart = String(withoutSymbol[dotIdx...])
            return FormattedMoneyParts(symbol: symbol, integerPart: intPart, fractionPart: fracPart)
        }
        return FormattedMoneyParts(symbol: symbol, integerPart: withoutSymbol, fractionPart: "")
    }

    public func masked(dots: String = "••••") -> String {
        "\(symbol) \(dots)"
    }
}

public enum StartAnchorMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case today
    case month
    case year
    case custom

    public var id: String { rawValue }
}

public enum EarningsPeriod: String, CaseIterable, Codable, Identifiable, Sendable, Hashable {
    case today
    case month
    case year
    case total

    public var id: String { rawValue }
}

public enum MenuBarDisplayMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case today
    case month
    case year
    case total
    case iconOnly

    public var id: String { rawValue }

    public init(period: EarningsPeriod) {
        switch period {
        case .today: self = .today
        case .month: self = .month
        case .year: self = .year
        case .total: self = .total
        }
    }
}

public enum AppearancePreference: String, CaseIterable, Codable, Identifiable, Sendable {
    case system
    case light
    case dark

    public var id: String { rawValue }
}

public struct SalaryConfig: Codable, Sendable, Equatable {
    public var companyName: String
    public var selectedLogoID: String?
    public var monogramColorHex: String
    public var monthlySalary: Double
    public var salaryMonths: Double
    public var initialAmount: Double
    public var currency: CurrencyOption
    public var startMode: StartAnchorMode
    public var customStartDate: Date
    public var selectedHeroPeriod: EarningsPeriod
    public var menuBarMode: MenuBarDisplayMode
    public var appearance: AppearancePreference
    public var language: LanguagePreference
    public var privacyMasked: Bool
    /// Day of month for payday. `nil` means the countdown is off.
    public var paydayDay: Int?
    public var goals: [EarningsGoal]

    public init(
        companyName: String = "",
        selectedLogoID: String? = nil,
        monogramColorHex: String = "#1A73E8",
        monthlySalary: Double = 0,
        salaryMonths: Double = 12,
        initialAmount: Double = 0,
        currency: CurrencyOption = .cny,
        startMode: StartAnchorMode = .year,
        customStartDate: Date = Calendar.current.date(from: Calendar.current.dateComponents([.year], from: Date()))
            ?? Date(),
        selectedHeroPeriod: EarningsPeriod = .today,
        menuBarMode: MenuBarDisplayMode = .total,
        appearance: AppearancePreference = .system,
        language: LanguagePreference = .system,
        privacyMasked: Bool = false,
        paydayDay: Int? = nil,
        goals: [EarningsGoal] = []
    ) {
        self.companyName = companyName
        self.selectedLogoID = selectedLogoID
        self.monogramColorHex = monogramColorHex
        self.monthlySalary = monthlySalary
        self.salaryMonths = salaryMonths
        self.initialAmount = initialAmount
        self.currency = currency
        self.startMode = startMode
        self.customStartDate = customStartDate
        self.selectedHeroPeriod = selectedHeroPeriod
        self.menuBarMode = menuBarMode
        self.appearance = appearance
        self.language = language
        self.privacyMasked = privacyMasked
        self.paydayDay = PaydayCalculator.normalizedDay(paydayDay)
        self.goals = goals
    }

    private enum CodingKeys: String, CodingKey {
        case companyName, selectedLogoID, monogramColorHex, monthlySalary
        case salaryMonths, initialAmount, currency, startMode
        case customStartDate, selectedHeroPeriod, menuBarMode, appearance, language, privacyMasked
        case paydayDay, goals
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let defaultYearStart =
            Calendar.current.date(from: Calendar.current.dateComponents([.year], from: Date())) ?? Date()
        self.companyName = try c.decodeIfPresent(String.self, forKey: .companyName) ?? ""
        self.selectedLogoID = try c.decodeIfPresent(String.self, forKey: .selectedLogoID)
        self.monogramColorHex = try c.decodeIfPresent(String.self, forKey: .monogramColorHex) ?? "#1A73E8"
        self.monthlySalary = try c.decodeIfPresent(Double.self, forKey: .monthlySalary) ?? 0
        self.salaryMonths = try c.decodeIfPresent(Double.self, forKey: .salaryMonths) ?? 12
        self.initialAmount = try c.decodeIfPresent(Double.self, forKey: .initialAmount) ?? 0
        self.currency = try c.decodeIfPresent(CurrencyOption.self, forKey: .currency) ?? .cny
        self.startMode = try c.decodeIfPresent(StartAnchorMode.self, forKey: .startMode) ?? .year
        self.customStartDate = try c.decodeIfPresent(Date.self, forKey: .customStartDate) ?? defaultYearStart
        self.selectedHeroPeriod = try c.decodeIfPresent(EarningsPeriod.self, forKey: .selectedHeroPeriod) ?? .today
        self.menuBarMode = try c.decodeIfPresent(MenuBarDisplayMode.self, forKey: .menuBarMode) ?? .total
        self.appearance = try c.decodeIfPresent(AppearancePreference.self, forKey: .appearance) ?? .system
        self.language = try c.decodeIfPresent(LanguagePreference.self, forKey: .language) ?? .system
        self.privacyMasked = try c.decodeIfPresent(Bool.self, forKey: .privacyMasked) ?? false
        self.paydayDay = PaydayCalculator.normalizedDay(try c.decodeIfPresent(Int.self, forKey: .paydayDay))
        self.goals = try c.decodeIfPresent([EarningsGoal].self, forKey: .goals) ?? []
    }

    public var formattedMonths: String {
        let clamped = max(0, salaryMonths)
        if abs(clamped.rounded() - clamped) < 0.01 {
            return "\(Int(clamped.rounded()))"
        }
        return String(format: "%.1f", clamped)
    }

    public func displayCompanyName(in lang: AppLanguage) -> String {
        let trimmed = companyName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? L10n(lang).unsetCompany : trimmed
    }

    public var displayCompanyName: String {
        displayCompanyName(in: language.resolved())
    }
}

public enum MCPTransportType: String, CaseIterable, Codable, Identifiable, Sendable {
    case stdio
    case http

    public var id: String { rawValue }
}

public enum LongbridgeRegion: String, CaseIterable, Codable, Identifiable, Sendable {
    case global
    case cn

    public var id: String { rawValue }

    public var serverURL: String {
        switch self {
        case .global: return "https://mcp.longbridge.com"
        case .cn: return "https://mcp.longbridge.cn"
        }
    }

    public var provider: MCPBuiltinProvider {
        switch self {
        case .global: return .longbridgeGlobal
        case .cn: return .longbridgeCN
        }
    }
}

public enum MarketConnectionMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case longbridgeOAuth
    case custom

    public var id: String { rawValue }
}

public struct MarketConfig: Codable, Sendable, Equatable {
    public var enabled: Bool
    public var connectionMode: MarketConnectionMode
    public var longbridgeRegion: LongbridgeRegion
    public var transport: MCPTransportType
    public var command: String
    public var arguments: [String]
    public var endpointURL: String
    /// Retained only for backward-compatible decoding of older saved configs.
    public var symbols: [String]

    public init(
        enabled: Bool = false,
        connectionMode: MarketConnectionMode = .longbridgeOAuth,
        longbridgeRegion: LongbridgeRegion = .global,
        transport: MCPTransportType = .http,
        command: String = "",
        arguments: [String] = [],
        endpointURL: String = "",
        symbols: [String] = []
    ) {
        self.enabled = enabled
        self.connectionMode = connectionMode
        self.longbridgeRegion = longbridgeRegion
        self.transport = transport
        self.command = command
        self.arguments = arguments
        self.endpointURL = endpointURL
        self.symbols = symbols
    }

    private enum CodingKeys: String, CodingKey {
        case enabled, connectionMode, longbridgeRegion
        case transport, command, arguments, endpointURL, symbols
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? false
        if let rawMode = try c.decodeIfPresent(String.self, forKey: .connectionMode),
            let decodedMode = MarketConnectionMode(rawValue: rawMode)
        {
            self.connectionMode = decodedMode
        } else {
            self.connectionMode = .longbridgeOAuth
        }
        self.longbridgeRegion = try c.decodeIfPresent(LongbridgeRegion.self, forKey: .longbridgeRegion) ?? .global
        self.transport = try c.decodeIfPresent(MCPTransportType.self, forKey: .transport) ?? .http
        self.command = try c.decodeIfPresent(String.self, forKey: .command) ?? ""
        self.arguments = try c.decodeIfPresent([String].self, forKey: .arguments) ?? []
        self.endpointURL = try c.decodeIfPresent(String.self, forKey: .endpointURL) ?? ""
        self.symbols = try c.decodeIfPresent([String].self, forKey: .symbols) ?? []
    }

    public var activeProviderKey: String {
        switch connectionMode {
        case .longbridgeOAuth:
            return longbridgeRegion.provider.providerKey
        case .custom:
            let trimmed = endpointURL.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            return "custom_\(trimmed.hashValue)"
        }
    }

    public var effectiveTransport: MCPTransportType {
        switch connectionMode {
        case .longbridgeOAuth:
            return .http
        case .custom:
            return transport
        }
    }

    public var effectiveHTTPURL: String {
        switch connectionMode {
        case .longbridgeOAuth:
            return longbridgeRegion.serverURL
        case .custom:
            return endpointURL.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    public var isConfigured: Bool {
        switch effectiveTransport {
        case .stdio:
            return !command.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .http:
            return URL(string: effectiveHTTPURL)?.scheme?.hasPrefix("http") == true
        }
    }
}
