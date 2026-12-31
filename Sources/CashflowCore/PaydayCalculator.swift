import Foundation

public enum PaydayCalculator {
    public static func normalizedDay(_ day: Int?) -> Int? {
        guard let day, (1...31).contains(day) else { return nil }
        return day
    }

    public static func paydayDate(
        day: Int,
        inMonthContaining date: Date,
        calendar: Calendar = .current
    ) -> Date {
        let clampedDay = min(max(day, 1), 31)
        let daysInMonth = calendar.range(of: .day, in: .month, for: date)?.count ?? 30
        var comps = calendar.dateComponents([.year, .month], from: date)
        comps.day = min(clampedDay, daysInMonth)
        return calendar.date(from: comps) ?? calendar.startOfDay(for: date)
    }

    public static func nextPayday(
        day: Int,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Date {
        let today = calendar.startOfDay(for: now)
        let thisMonth = calendar.startOfDay(for: paydayDate(day: day, inMonthContaining: today, calendar: calendar))
        if thisMonth >= today {
            return thisMonth
        }
        let nextMonth =
            calendar.date(byAdding: .month, value: 1, to: today)
            ?? today.addingTimeInterval(EarningsCalculator.secondsPerDay * 32)
        return calendar.startOfDay(for: paydayDate(day: day, inMonthContaining: nextMonth, calendar: calendar))
    }

    public static func daysUntilPayday(
        day: Int,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Int {
        let today = calendar.startOfDay(for: now)
        let payday = nextPayday(day: day, now: now, calendar: calendar)
        return max(0, calendar.dateComponents([.day], from: today, to: payday).day ?? 0)
    }

    public static func isPayday(
        day: Int,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Bool {
        daysUntilPayday(day: day, now: now, calendar: calendar) == 0
    }
}
