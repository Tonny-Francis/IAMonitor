import Foundation
import Combine

@MainActor
class ClaudeActivityMonitor: ObservableObject {
    @Published var todayEntries: [UsageEntry] = []
    @Published var todaySummary: DailySummary?
    @Published var isActive = false
    @Published var lastActivityTime: Date?
    @Published var trend: UsageTrend = .stable

    private var fileMonitor: DispatchSourceFileSystemObject?
    private var timer: Timer?
    private let historyPath: String

    init() {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        self.historyPath = "\(home)/.claude/history.jsonl"
    }

    func startMonitoring() {
        loadTodayHistory()
        watchHistoryFile()

        timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.loadTodayHistory()
                self?.checkActivity()
            }
        }
    }

    func stopMonitoring() {
        fileMonitor?.cancel()
        fileMonitor = nil
        timer?.invalidate()
        timer = nil
    }

    private func watchHistoryFile() {
        let fd = open(historyPath, O_RDONLY)
        guard fd >= 0 else { return }

        fileMonitor = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .extend],
            queue: .main
        )

        fileMonitor?.setEventHandler { [weak self] in
            self?.loadTodayHistory()
            self?.isActive = true
            self?.lastActivityTime = Date()
        }

        fileMonitor?.setCancelHandler {
            close(fd)
        }

        fileMonitor?.resume()
    }

    func loadTodayHistory() {
        guard FileManager.default.fileExists(atPath: historyPath) else { return }

        do {
            let data = try Data(contentsOf: URL(fileURLWithPath: historyPath))
            let lines = String(data: data, encoding: .utf8)?.components(separatedBy: "\n") ?? []

            let calendar = Calendar.current
            let todayStart = calendar.startOfDay(for: Date())

            var entries: [UsageEntry] = []
            var sessions = Set<String>()
            var projects = Set<String>()

            let decoder = JSONDecoder()

            for line in lines where !line.isEmpty {
                guard let lineData = line.data(using: .utf8),
                      let historyLine = try? decoder.decode(HistoryLine.self, from: lineData) else {
                    continue
                }

                let timestamp = Date(timeIntervalSince1970: historyLine.timestamp / 1000)
                guard timestamp >= todayStart else { continue }

                let project = historyLine.project ?? "unknown"
                let sessionId = historyLine.sessionId ?? "unknown"
                let preview = String(historyLine.display.prefix(80))

                entries.append(UsageEntry(
                    timestamp: timestamp,
                    project: project,
                    sessionId: sessionId,
                    promptPreview: preview
                ))

                sessions.insert(sessionId)
                projects.insert(project)
            }

            let activeMinutes = estimateActiveMinutes(from: entries)

            self.todayEntries = entries
            self.todaySummary = DailySummary(
                date: todayStart,
                promptCount: entries.count,
                sessionCount: sessions.count,
                activeMinutes: activeMinutes,
                projects: Array(projects)
            )
            self.updateTrend()
        } catch {
            print("Error loading history: \(error)")
        }
    }

    private func estimateActiveMinutes(from entries: [UsageEntry]) -> Int {
        guard entries.count > 1 else { return entries.isEmpty ? 0 : 1 }

        var totalMinutes = 0.0
        let sorted = entries.sorted { $0.timestamp < $1.timestamp }

        for i in 1..<sorted.count {
            let gap = sorted[i].timestamp.timeIntervalSince(sorted[i-1].timestamp)
            if gap < 600 { // 10-minute gap threshold
                totalMinutes += gap / 60
            } else {
                totalMinutes += 2 // assume 2 min for isolated prompts
            }
        }

        return max(1, Int(totalMinutes))
    }

    private func checkActivity() {
        if let lastActivity = lastActivityTime {
            let idle = Date().timeIntervalSince(lastActivity)
            if idle > 300 {
                isActive = false
            }
        }
    }

    private func updateTrend() {
        let calendar = Calendar.current
        let now = Date()
        let oneHourAgo = calendar.date(byAdding: .hour, value: -1, to: now)!
        let twoHoursAgo = calendar.date(byAdding: .hour, value: -2, to: now)!

        let recentCount = todayEntries.filter { $0.timestamp >= oneHourAgo }.count
        let previousCount = todayEntries.filter { $0.timestamp >= twoHoursAgo && $0.timestamp < oneHourAgo }.count

        if recentCount > previousCount + 2 {
            trend = .increasing
        } else if recentCount < previousCount - 2 {
            trend = .decreasing
        } else {
            trend = .stable
        }
    }
}
