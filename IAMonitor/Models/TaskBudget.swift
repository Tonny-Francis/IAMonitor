import Foundation

struct TaskBudget: Identifiable, Codable {
    let id: UUID
    var name: String
    var allocatedMinutes: Int
    var usedMinutes: Int
    var isActive: Bool
    var createdAt: Date

    init(id: UUID = UUID(), name: String, allocatedMinutes: Int, usedMinutes: Int = 0, isActive: Bool = false, createdAt: Date = Date()) {
        self.id = id
        self.name = name
        self.allocatedMinutes = allocatedMinutes
        self.usedMinutes = usedMinutes
        self.isActive = isActive
        self.createdAt = createdAt
    }

    var remainingMinutes: Int {
        max(0, allocatedMinutes - usedMinutes)
    }

    var progress: Double {
        guard allocatedMinutes > 0 else { return 0 }
        return min(1.0, Double(usedMinutes) / Double(allocatedMinutes))
    }

    var isOverBudget: Bool {
        usedMinutes >= allocatedMinutes
    }
}

struct PlanConfig: Codable {
    var planType: PlanType
    var dailyBudgetMinutes: Int
    var resetHour: Int
    var alertAtPercentage: Int

    static let `default` = PlanConfig(
        planType: .pro,
        dailyBudgetMinutes: 480,
        resetHour: 0,
        alertAtPercentage: 80
    )
}

enum PlanType: String, Codable, CaseIterable {
    case pro = "Pro"
    case max5 = "Max (5x)"
    case max20 = "Max (20x)"

    var description: String {
        switch self {
        case .pro: return "Claude Pro"
        case .max5: return "Claude Max 5x"
        case .max20: return "Claude Max 20x"
        }
    }
}
