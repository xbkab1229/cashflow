import Foundation

public struct EarningsSnapshot: Sendable, Equatable {
    public let totalEarned: Double
    public let cumulativeNewEarned: Double
    public let todayEarned: Double
    public let monthEarned: Double
    public let yearEarned: Double
    public let perSecond: Double
    public let perHour: Double
    public let perDay: Double
    public let perMonthAverage: Double
    public let annualTotal: Double
    public let todayProgress: Double
    public let monthProgress: Double
    public let yearProgress: Double
    public let startDate: Date

    public init(
        totalEarned: Double,
        cumulativeNewEarned: Double,
        todayEarned: Double,
        monthEarned: Double,
        yearEarned: Double,
        perSecond: Double,
        perHour: Double,
        perDay: Double,
        perMonthAverage: Double,
        annualTotal: Double,
        todayProgress: Double,
        monthProgress: Double,
        yearProgress: Double,
        startDate: Date
    ) {
        self.totalEarned = totalEarned
        self.cumulativeNewEarned = cumulativeNewEarned
        self.todayEarned = todayEarned
        self.monthEarned = monthEarned
        self.yearEarned = yearEarned
        self.perSecond = perSecond
        self.perHour = perHour
        self.perDay = perDay
        self.perMonthAverage = perMonthAverage
        self.annualTotal = annualTotal
        self.todayProgress = todayProgress
        self.monthProgress = monthProgress
        self.yearProgress = yearProgress
        self.startDate = startDate
    }

    public func amount(for period: EarningsPeriod) -> Double {
        switch period {
        case .today: return todayEarned
        case .month: return monthEarned
        case .year: return yearEarned
        case .total: return totalEarned
        }
    }

    public func progress(for period: EarningsPeriod) -> Double {
        switch period {
        case .today:
            return todayProgress
        case .month:
            return monthProgress
        case .year:
            return yearProgress
        case .total:
            guard totalEarned > 0 else { return 0 }
            return min(1.0, max(0.0, cumulativeNewEarned / totalEarned))
        }
    }
}

public enum EarningsCalculator {
    public static let secondsPerDay: Double = 86_400
    public static let secondsPerYear: Double = 365 * secondsPerDay

    public static func resolveStartDate(
        config: SalaryConfig,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Date {
        switch config.startMode {
        case .today:
            return calendar.startOfDay(for: now)
        case .month:
            let comps = calendar.dateComponents([.year, .month], from: now)
            return calendar.date(from: comps) ?? calendar.startOfDay(for: now)
        case .year:
            let comps = calendar.dateComponents([.year], from: now)
            return calendar.date(from: comps) ?? calendar.startOfDay(for: now)
        case .custom:
            return config.customStartDate
        }
    }

    public static func calculate(
        config: SalaryConfig,
        at now: Date = Date(),
        calendar: Calendar = .current
    ) -> EarningsSnapshot {
        let safeMonthly = max(0, config.monthlySalary.isFinite ? config.monthlySalary : 0)
        let safeMonths = max(0, config.salaryMonths.isFinite ? config.salaryMonths : 0)
        let safeInitial = config.initialAmount.isFinite ? max(0, config.initialAmount) : 0

        let annualTotal = safeMonthly * safeMonths
        let perSecond = annualTotal / secondsPerYear
        let perHour = perSecond * 3_600
        let perDay = perSecond * secondsPerDay
        let perMonthAverage = annualTotal / 12.0

        let startDate = resolveStartDate(config: config, now: now, calendar: calendar)
        let elapsedSinceStart = max(0, now.timeIntervalSince(startDate))
        let cumulativeNewEarned = elapsedSinceStart * perSecond
        let totalEarned = safeInitial + cumulativeNewEarned

        let todayStart = calendar.startOfDay(for: now)
        let todayElapsed = max(0, now.timeIntervalSince(todayStart))
        let todayEarned = todayElapsed * perSecond
        let todayProgress = min(1.0, max(0.0, todayElapsed / secondsPerDay))

        let monthComps = calendar.dateComponents([.year, .month], from: now)
        let monthStart = calendar.date(from: monthComps) ?? todayStart
        let monthElapsed = max(0, now.timeIntervalSince(monthStart))
        let monthEarned = monthElapsed * perSecond
        let daysInMonth = Double(calendar.range(of: .day, in: .month, for: now)?.count ?? 30)
        let monthProgress = min(1.0, max(0.0, monthElapsed / (daysInMonth * secondsPerDay)))

        let yearComps = calendar.dateComponents([.year], from: now)
        let yearStart = calendar.date(from: yearComps) ?? monthStart
        let nextYearStart =
            calendar.date(byAdding: .year, value: 1, to: yearStart) ?? yearStart.addingTimeInterval(secondsPerYear)
        let totalYearSeconds = max(secondsPerDay, nextYearStart.timeIntervalSince(yearStart))
        let yearElapsed = max(0, now.timeIntervalSince(yearStart))
        let yearEarned = yearElapsed * perSecond
        let yearProgress = min(1.0, max(0.0, yearElapsed / totalYearSeconds))

        return EarningsSnapshot(
            totalEarned: totalEarned,
            cumulativeNewEarned: cumulativeNewEarned,
            todayEarned: todayEarned,
            monthEarned: monthEarned,
            yearEarned: yearEarned,
            perSecond: perSecond,
            perHour: perHour,
            perDay: perDay,
            perMonthAverage: perMonthAverage,
            annualTotal: annualTotal,
            todayProgress: todayProgress,
            monthProgress: monthProgress,
            yearProgress: yearProgress,
            startDate: startDate
        )
    }
}
