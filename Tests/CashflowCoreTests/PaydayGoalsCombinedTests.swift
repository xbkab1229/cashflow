import XCTest

@testable import CashflowCore

final class PaydayGoalsCombinedTests: XCTestCase {
    private var utcCalendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        return cal
    }

    private func makeUTCDate(
        _ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0
    ) -> Date {
        utcCalendar.date(
            from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    func testPaydayCountdownUsesCalendarDays() {
        let now = makeUTCDate(2026, 12, 30, 18, 0)
        XCTAssertEqual(PaydayCalculator.daysUntilPayday(day: 31, now: now, calendar: utcCalendar), 1)
        XCTAssertEqual(PaydayCalculator.daysUntilPayday(day: 5, now: now, calendar: utcCalendar), 6)
        XCTAssertEqual(PaydayCalculator.daysUntilPayday(day: 30, now: now, calendar: utcCalendar), 0)
        XCTAssertTrue(PaydayCalculator.isPayday(day: 30, now: now, calendar: utcCalendar))
    }

    func testPaydayClampsToLastDayOfShortMonth() {
        let feb = makeUTCDate(2026, 2, 10, 9, 0)
        XCTAssertEqual(PaydayCalculator.daysUntilPayday(day: 31, now: feb, calendar: utcCalendar), 18)

        let febLast = makeUTCDate(2026, 2, 28, 8, 0)
        XCTAssertEqual(PaydayCalculator.daysUntilPayday(day: 31, now: febLast, calendar: utcCalendar), 0)
        XCTAssertTrue(PaydayCalculator.isPayday(day: 31, now: febLast, calendar: utcCalendar))

        let april = makeUTCDate(2026, 4, 30, 12, 0)
        XCTAssertTrue(PaydayCalculator.isPayday(day: 31, now: april, calendar: utcCalendar))

        let leap = makeUTCDate(2024, 2, 29, 12, 0)
        XCTAssertTrue(PaydayCalculator.isPayday(day: 31, now: leap, calendar: utcCalendar))
        XCTAssertEqual(
            PaydayCalculator.daysUntilPayday(day: 31, now: makeUTCDate(2024, 2, 28), calendar: utcCalendar), 1)
    }

    func testPaydayAfterThisMonthRollsForward() {
        let now = makeUTCDate(2026, 1, 31, 21, 0)
        XCTAssertEqual(PaydayCalculator.daysUntilPayday(day: 15, now: now, calendar: utcCalendar), 15)
        let next = PaydayCalculator.nextPayday(day: 31, now: makeUTCDate(2026, 2, 28, 23, 0), calendar: utcCalendar)
        XCTAssertEqual(utcCalendar.component(.month, from: next), 2)
        XCTAssertEqual(utcCalendar.component(.day, from: next), 28)
    }

    func testNormalizedPaydayDayRejectsOutOfRange() {
        XCTAssertNil(PaydayCalculator.normalizedDay(nil))
        XCTAssertNil(PaydayCalculator.normalizedDay(0))
        XCTAssertNil(PaydayCalculator.normalizedDay(32))
        XCTAssertEqual(PaydayCalculator.normalizedDay(1), 1)
        XCTAssertEqual(PaydayCalculator.normalizedDay(31), 31)
    }

    func testGoalProgressAndReachedDetection() {
        let now = makeUTCDate(2026, 12, 30, 12, 0)
        let snap = EarningsCalculator.calculate(
            config: SalaryConfig(monthlySalary: 30_000, salaryMonths: 12, startMode: .year),
            at: now,
            calendar: utcCalendar
        )

        let coffee = EarningsGoal(name: "一杯咖啡", amount: 20, horizon: .today)
        XCTAssertEqual(GoalProgress.earned(for: coffee, snapshot: snap), snap.todayEarned, accuracy: 0.0001)
        XCTAssertGreaterThan(snap.todayEarned, 20)
        XCTAssertTrue(GoalProgress.isReached(coffee, snapshot: snap))
        XCTAssertEqual(GoalProgress.fraction(for: coffee, snapshot: snap), 1.0, accuracy: 0.0001)

        let rent = EarningsGoal(name: "房租", amount: snap.monthEarned + 500, horizon: .month)
        XCTAssertFalse(GoalProgress.isReached(rent, snapshot: snap))
        XCTAssertLessThan(GoalProgress.fraction(for: rent, snapshot: snap), 1.0)
        XCTAssertEqual(
            GoalProgress.fraction(for: rent, snapshot: snap),
            snap.monthEarned / rent.amount,
            accuracy: 0.0001
        )

        let invalid = EarningsGoal(name: "  ", amount: 10, horizon: .today)
        XCTAssertFalse(invalid.isValid)
        XCTAssertFalse(GoalProgress.isReached(invalid, snapshot: snap))
    }

    func testGoalCelebrationKeyResetsByHorizon() {
        let goal = EarningsGoal(
            id: UUID(uuidString: "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE")!,
            name: "咖啡",
            amount: 30,
            horizon: .today
        )
        let morning = makeUTCDate(2026, 12, 30, 8, 0)
        let nextDay = makeUTCDate(2026, 12, 31, 8, 0)
        XCTAssertNotEqual(
            GoalProgress.celebrationKey(for: goal, now: morning, calendar: utcCalendar),
            GoalProgress.celebrationKey(for: goal, now: nextDay, calendar: utcCalendar)
        )

        let monthGoal = EarningsGoal(id: goal.id, name: "房租", amount: 3_000, horizon: .month)
        XCTAssertEqual(
            GoalProgress.celebrationKey(for: monthGoal, now: morning, calendar: utcCalendar),
            GoalProgress.celebrationKey(for: monthGoal, now: nextDay, calendar: utcCalendar)
        )
        XCTAssertNotEqual(
            GoalProgress.celebrationKey(for: monthGoal, now: morning, calendar: utcCalendar),
            GoalProgress.celebrationKey(
                for: monthGoal, now: makeUTCDate(2027, 1, 1, 8, 0), calendar: utcCalendar)
        )
    }

    func testCombinedTotalsWhenCurrenciesMatch() {
        let summary = CurrencyHoldingsSummary(
            currency: "CNY",
            currencyPrefix: "¥",
            totalMarketValue: 10_000,
            totalCostBasis: 9_000,
            totalUnrealizedPnL: 1_000,
            totalUnrealizedPnLRate: 11.1,
            totalTodayPnL: 230,
            count: 2
        )
        let combined = CombinedDayChangeCalculator.make(
            salaryToday: 100,
            salaryPerDay: 100,
            salaryCurrency: .cny,
            summaries: [summary],
            holdingsLoaded: true
        )
        XCTAssertEqual(combined?.mode, .combined)
        XCTAssertEqual(combined?.matchedTodayPnL ?? 0, 230, accuracy: 0.0001)
        XCTAssertEqual(combined?.combinedTotal ?? 0, 330, accuracy: 0.0001)
        XCTAssertEqual(combined?.salaryDaysEquivalent ?? 0, 2.3, accuracy: 0.0001)
    }

    func testCombinedHandlesNegativePnLAndZeroSalary() {
        let loss = CurrencyHoldingsSummary(
            currency: "USD",
            currencyPrefix: "$",
            totalMarketValue: 1_000,
            totalCostBasis: 1_200,
            totalUnrealizedPnL: -200,
            totalUnrealizedPnLRate: -16.6,
            totalTodayPnL: -46,
            count: 1
        )
        let negative = CombinedDayChangeCalculator.make(
            salaryToday: 50,
            salaryPerDay: 20,
            salaryCurrency: .usd,
            summaries: [loss],
            holdingsLoaded: true
        )
        XCTAssertEqual(negative?.combinedTotal ?? 0, 4, accuracy: 0.0001)
        XCTAssertEqual(negative?.salaryDaysEquivalent ?? 0, -2.3, accuracy: 0.0001)

        let zeroPay = CombinedDayChangeCalculator.make(
            salaryToday: 0,
            salaryPerDay: 0,
            salaryCurrency: .usd,
            summaries: [loss],
            holdingsLoaded: true
        )
        XCTAssertEqual(zeroPay?.mode, .combined)
        XCTAssertEqual(zeroPay?.combinedTotal ?? 0, -46, accuracy: 0.0001)
        XCTAssertNil(zeroPay?.salaryDaysEquivalent)
    }

    func testCombinedKeepsCurrenciesSeparateWhenTheyDiffer() {
        let usd = CurrencyHoldingsSummary(
            currency: "USD",
            currencyPrefix: "$",
            totalMarketValue: 6_000,
            totalCostBasis: 5_000,
            totalUnrealizedPnL: 1_000,
            totalUnrealizedPnLRate: 20,
            totalTodayPnL: 59.2,
            count: 3
        )
        let separate = CombinedDayChangeCalculator.make(
            salaryToday: 1_268.9,
            salaryPerDay: 1_315,
            salaryCurrency: .cny,
            summaries: [usd],
            holdingsLoaded: true
        )
        XCTAssertEqual(separate?.mode, .separate)
        XCTAssertNil(separate?.combinedTotal)
        XCTAssertNil(separate?.salaryDaysEquivalent)
        XCTAssertEqual(separate?.unmatchedHoldings.count, 1)
        XCTAssertEqual(separate?.unmatchedHoldings.first?.currency, "USD")
        XCTAssertEqual(separate?.salaryToday ?? 0, 1_268.9, accuracy: 0.0001)
    }

    func testCombinedHiddenWhenHoldingsAreNotLoaded() {
        let summary = CurrencyHoldingsSummary(
            currency: "CNY",
            currencyPrefix: "¥",
            totalMarketValue: 1,
            totalCostBasis: 1,
            totalUnrealizedPnL: 0,
            totalUnrealizedPnLRate: 0,
            totalTodayPnL: 0,
            count: 1
        )
        XCTAssertNil(
            CombinedDayChangeCalculator.make(
                salaryToday: 10,
                salaryPerDay: 10,
                salaryCurrency: .cny,
                summaries: [summary],
                holdingsLoaded: false
            )
        )
        XCTAssertNil(
            CombinedDayChangeCalculator.make(
                salaryToday: 10,
                salaryPerDay: 10,
                salaryCurrency: .cny,
                summaries: [],
                holdingsLoaded: true
            )
        )
    }

    func testPaydayAndGoalCopy() {
        let zh = L10n(.zhHans)
        let en = L10n(.en)
        XCTAssertEqual(zh.paydayCountdown(days: 5), "离发工资还有 5 天")
        XCTAssertEqual(zh.paydayCountdown(days: 0), "今天发工资")
        XCTAssertEqual(en.paydayCountdown(days: 1), "1 day until payday")
        XCTAssertEqual(en.paydayCountdown(days: 0), "Payday today")
        XCTAssertEqual(zh.todayPnLDaysOfPay("2.3", loss: false), "今日盈亏 ≈ 你 2.3 天的工资")
        XCTAssertEqual(en.todayPnLDaysOfPay("2.3", loss: true), "Today's loss ≈ 2.3 days of pay")
    }
}
