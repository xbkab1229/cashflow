import Foundation

public struct HoldingsDayPnLPart: Sendable, Equatable {
    public let currency: String
    public let prefix: String
    public let todayPnL: Double

    public init(currency: String, prefix: String, todayPnL: Double) {
        self.currency = currency
        self.prefix = prefix
        self.todayPnL = todayPnL
    }
}

public struct CombinedDayChange: Sendable, Equatable {
    public enum Mode: Sendable, Equatable {
        case combined
        case separate
    }

    public let mode: Mode
    public let salaryToday: Double
    public let salaryCurrency: CurrencyOption
    public let salaryPerDay: Double
    public let matchedTodayPnL: Double?
    public let combinedTotal: Double?
    public let salaryDaysEquivalent: Double?
    public let unmatchedHoldings: [HoldingsDayPnLPart]

    public init(
        mode: Mode,
        salaryToday: Double,
        salaryCurrency: CurrencyOption,
        salaryPerDay: Double,
        matchedTodayPnL: Double?,
        combinedTotal: Double?,
        salaryDaysEquivalent: Double?,
        unmatchedHoldings: [HoldingsDayPnLPart]
    ) {
        self.mode = mode
        self.salaryToday = salaryToday
        self.salaryCurrency = salaryCurrency
        self.salaryPerDay = salaryPerDay
        self.matchedTodayPnL = matchedTodayPnL
        self.combinedTotal = combinedTotal
        self.salaryDaysEquivalent = salaryDaysEquivalent
        self.unmatchedHoldings = unmatchedHoldings
    }
}

public enum CombinedDayChangeCalculator {
    public static func make(
        salaryToday: Double,
        salaryPerDay: Double,
        salaryCurrency: CurrencyOption,
        summaries: [CurrencyHoldingsSummary],
        holdingsLoaded: Bool
    ) -> CombinedDayChange? {
        guard holdingsLoaded, !summaries.isEmpty else { return nil }

        let safeSalary = salaryToday.isFinite ? salaryToday : 0
        let safePerDay = salaryPerDay.isFinite ? salaryPerDay : 0
        let salaryCode = salaryCurrency.rawValue.uppercased()

        if let matched = summaries.first(where: { $0.currency.uppercased() == salaryCode }) {
            let pnl = matched.totalTodayPnL.isFinite ? matched.totalTodayPnL : 0
            let days: Double?
            if safePerDay > 0 {
                days = pnl / safePerDay
            } else {
                days = nil
            }
            return CombinedDayChange(
                mode: .combined,
                salaryToday: safeSalary,
                salaryCurrency: salaryCurrency,
                salaryPerDay: safePerDay,
                matchedTodayPnL: pnl,
                combinedTotal: safeSalary + pnl,
                salaryDaysEquivalent: days,
                unmatchedHoldings:
                    summaries
                    .filter { $0.currency.uppercased() != salaryCode }
                    .map {
                        HoldingsDayPnLPart(
                            currency: $0.currency, prefix: $0.currencyPrefix, todayPnL: $0.totalTodayPnL)
                    }
            )
        }

        return CombinedDayChange(
            mode: .separate,
            salaryToday: safeSalary,
            salaryCurrency: salaryCurrency,
            salaryPerDay: safePerDay,
            matchedTodayPnL: nil,
            combinedTotal: nil,
            salaryDaysEquivalent: nil,
            unmatchedHoldings: summaries.map {
                HoldingsDayPnLPart(currency: $0.currency, prefix: $0.currencyPrefix, todayPnL: $0.totalTodayPnL)
            }
        )
    }
}
