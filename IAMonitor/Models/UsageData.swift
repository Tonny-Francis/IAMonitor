import Foundation

struct UsageEntry: Identifiable, Codable {
    let id: UUID
    let timestamp: Date
    let project: String
    let sessionId: String
    let promptPreview: String

    init(id: UUID = UUID(), timestamp: Date, project: String, sessionId: String, promptPreview: String) {
        self.id = id
        self.timestamp = timestamp
        self.project = project
        self.sessionId = sessionId
        self.promptPreview = promptPreview
    }
}

struct DailySummary {
    let date: Date
    let promptCount: Int
    let sessionCount: Int
    let activeMinutes: Int
    let projects: [String]
}

struct HistoryLine: Codable {
    let display: String
    let timestamp: Double
    let project: String?
    let sessionId: String?
}

enum UsageTrend {
    case increasing, stable, decreasing

    var symbol: String {
        switch self {
        case .increasing: return "arrow.up.right"
        case .stable: return "arrow.right"
        case .decreasing: return "arrow.down.right"
        }
    }
}
