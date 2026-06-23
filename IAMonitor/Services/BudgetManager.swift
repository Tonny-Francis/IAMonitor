import Foundation
import Combine
import UserNotifications

@MainActor
class BudgetManager: ObservableObject {
    @Published var planConfig: PlanConfig
    @Published var tasks: [TaskBudget]
    @Published var todayUsedMinutes: Int = 0
    @Published var resetDate: Date?
    @Published var manualResetCountdown: TimeInterval?

    private var timer: Timer?
    private let configKey = "IAMonitor.planConfig"
    private let tasksKey = "IAMonitor.tasks"
    private let resetKey = "IAMonitor.lastReset"

    init() {
        if let data = UserDefaults.standard.data(forKey: configKey),
           let config = try? JSONDecoder().decode(PlanConfig.self, from: data) {
            self.planConfig = config
        } else {
            self.planConfig = .default
        }

        if let data = UserDefaults.standard.data(forKey: tasksKey),
           let tasks = try? JSONDecoder().decode([TaskBudget].self, from: data) {
            self.tasks = tasks
        } else {
            self.tasks = []
        }

        checkDailyReset()
        startResetTimer()
    }

    var usagePercentage: Double {
        guard planConfig.dailyBudgetMinutes > 0 else { return 0 }
        return min(100, Double(todayUsedMinutes) / Double(planConfig.dailyBudgetMinutes) * 100)
    }

    var remainingMinutes: Int {
        max(0, planConfig.dailyBudgetMinutes - todayUsedMinutes)
    }

    var remainingBudgetText: String {
        let hours = remainingMinutes / 60
        let mins = remainingMinutes % 60
        if hours > 0 {
            return "\(hours)h\(String(format: "%02d", mins))m"
        }
        return "\(mins)m"
    }

    var timeUntilReset: TimeInterval? {
        if let manualResetCountdown {
            return manualResetCountdown
        }

        let calendar = Calendar.current
        var components = calendar.dateComponents([.year, .month, .day], from: Date())
        components.hour = planConfig.resetHour
        components.minute = 0
        components.second = 0

        guard var resetTime = calendar.date(from: components) else { return nil }

        if resetTime <= Date() {
            resetTime = calendar.date(byAdding: .day, value: 1, to: resetTime)!
        }

        return resetTime.timeIntervalSince(Date())
    }

    var resetTimeText: String {
        guard let interval = timeUntilReset else { return "--:--" }
        let hours = Int(interval) / 3600
        let minutes = (Int(interval) % 3600) / 60
        return "\(hours)h \(minutes)m"
    }

    func updateUsedMinutes(_ minutes: Int) {
        todayUsedMinutes = minutes
        checkAlerts()
    }

    func addTask(_ task: TaskBudget) {
        tasks.append(task)
        saveTasks()
    }

    func removeTask(at offsets: IndexSet) {
        tasks.remove(atOffsets: offsets)
        saveTasks()
    }

    func toggleTask(_ taskId: UUID) {
        if let index = tasks.firstIndex(where: { $0.id == taskId }) {
            for i in tasks.indices {
                tasks[i].isActive = false
            }
            tasks[index].isActive = true
            saveTasks()
        }
    }

    func updateTaskUsage(_ taskId: UUID, minutes: Int) {
        if let index = tasks.firstIndex(where: { $0.id == taskId }) {
            tasks[index].usedMinutes = minutes
            saveTasks()
        }
    }

    func setManualResetTimer(hours: Int, minutes: Int) {
        let interval = TimeInterval(hours * 3600 + minutes * 60)
        manualResetCountdown = interval
        resetDate = Date().addingTimeInterval(interval)

        Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] timer in
            let shouldInvalidate = self == nil
            if shouldInvalidate { timer.invalidate(); return }
            Task { @MainActor in
                guard let self else { return }
                if let reset = self.resetDate {
                    let remaining = reset.timeIntervalSince(Date())
                    if remaining <= 0 {
                        self.performReset()
                        self.manualResetCountdown = nil
                    } else {
                        self.manualResetCountdown = remaining
                    }
                }
            }
        }
    }

    func saveConfig() {
        if let data = try? JSONEncoder().encode(planConfig) {
            UserDefaults.standard.set(data, forKey: configKey)
        }
    }

    private func saveTasks() {
        if let data = try? JSONEncoder().encode(tasks) {
            UserDefaults.standard.set(data, forKey: tasksKey)
        }
    }

    private func checkDailyReset() {
        let calendar = Calendar.current
        let lastResetDate = UserDefaults.standard.object(forKey: resetKey) as? Date ?? .distantPast

        if !calendar.isDateInToday(lastResetDate) {
            performReset()
        }
    }

    private func performReset() {
        todayUsedMinutes = 0
        manualResetCountdown = nil
        resetDate = nil
        UserDefaults.standard.set(Date(), forKey: resetKey)

        for i in tasks.indices {
            tasks[i].usedMinutes = 0
        }
        saveTasks()
    }

    private func startResetTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.checkDailyReset()
                self?.objectWillChange.send()
            }
        }
    }

    private func checkAlerts() {
        let pct = usagePercentage
        if pct >= Double(planConfig.alertAtPercentage) {
            sendAlert(title: "IAMonitor", body: "Você usou \(Int(pct))% do seu budget diário!")
        }
    }

    private func sendAlert(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil
        )

        UNUserNotificationCenter.current().add(request)
    }
}
