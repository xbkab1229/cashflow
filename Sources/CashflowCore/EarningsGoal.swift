import Foundation

public enum GoalHorizon: String, CaseIterable, Codable, Identifiable, Sendable {
    case today
    case month

    public var id: String { rawValue }
}

public struct EarningsGoal: Codable, Identifiable, Sendable, Equatable {
    public var id: UUID
    public var name: String
    public var amount: Double
    public var horizon: GoalHorizon

    public init(
        id: UUID = UUID(),
        name: String,
        amount: Double,
        horizon: GoalHorizon
    ) {
        self.id = id
        self.name = name
        self.amount = amount
        self.horizon = horizon
    }

    public var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public var isValid: Bool {
        !trimmedName.isEmpty && amount.isFinite && amount > 0
    }
}

public enum GoalProgress {
    public static func earned(for goal: EarningsGoal, snapshot: EarningsSnapshot) -> Double {
        switch goal.horizon {
        case .today: return snapshot.todayEarned
        case .month: return snapshot.monthEarned
        }
    }

    public static func fraction(for goal: EarningsGoal, snapshot: EarningsSnapshot) -> Double {
        guard goal.amount.isFinite, goal.amount > 0 else { return 0 }
        let value = earned(for: goal, snapshot: snapshot)
        guard value.isFinite else { return 0 }
        return min(1.0, max(0.0, value / goal.amount))
    }

    public static func isReached(_ goal: EarningsGoal, snapshot: EarningsSnapshot) -> Bool {
        guard goal.isValid else { return false }
        return earned(for: goal, snapshot: snapshot) + 0.000_000_1 >= goal.amount
    }

    public static func celebrationKey(
        for goal: EarningsGoal,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> String {
        switch goal.horizon {
        case .today:
            let comps = calendar.dateComponents([.year, .month, .day], from: now)
            let stamp = String(format: "%04d-%02d-%02d", comps.year ?? 0, comps.month ?? 0, comps.day ?? 0)
            return "\(goal.id.uuidString)|today|\(stamp)"
        case .month:
            let comps = calendar.dateComponents([.year, .month], from: now)
            let stamp = String(format: "%04d-%02d", comps.year ?? 0, comps.month ?? 0)
            return "\(goal.id.uuidString)|month|\(stamp)"
        }
    }
}
