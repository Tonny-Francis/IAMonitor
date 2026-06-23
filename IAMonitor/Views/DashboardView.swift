import SwiftUI

struct DashboardView: View {
    @EnvironmentObject var budgetManager: BudgetManager
    @EnvironmentObject var activityMonitor: ClaudeActivityMonitor

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                usageGauge
                statsGrid
                resetTimer
                recentActivity
            }
            .padding(12)
        }
    }

    private var usageGauge: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .stroke(Color.gray.opacity(0.2), lineWidth: 10)

                Circle()
                    .trim(from: 0, to: budgetManager.usagePercentage / 100)
                    .stroke(gaugeColor, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.easeInOut(duration: 0.5), value: budgetManager.usagePercentage)

                VStack(spacing: 2) {
                    Text("\(Int(budgetManager.usagePercentage))%")
                        .font(.system(.title, design: .rounded, weight: .bold))
                    Text("usado")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 100, height: 100)
        }
    }

    private var statsGrid: some View {
        LazyVGrid(columns: [
            GridItem(.flexible()),
            GridItem(.flexible()),
            GridItem(.flexible())
        ], spacing: 12) {
            StatCard(
                title: "Prompts",
                value: "\(activityMonitor.todaySummary?.promptCount ?? 0)",
                icon: "text.bubble"
            )
            StatCard(
                title: "Sessões",
                value: "\(activityMonitor.todaySummary?.sessionCount ?? 0)",
                icon: "rectangle.stack"
            )
            StatCard(
                title: "Tempo",
                value: formatMinutes(activityMonitor.todaySummary?.activeMinutes ?? 0),
                icon: "clock"
            )
        }
    }

    private var resetTimer: some View {
        HStack {
            Image(systemName: "arrow.clockwise")
                .foregroundStyle(.secondary)
            Text("Reset em")
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            Text(budgetManager.resetTimeText)
                .font(.system(.callout, design: .monospaced, weight: .medium))
        }
        .padding(10)
        .background(.quaternary.opacity(0.5))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private var recentActivity: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Atividade recente")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Image(systemName: activityMonitor.trend.symbol)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if activityMonitor.todayEntries.isEmpty {
                Text("Nenhuma atividade hoje")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 8)
            } else {
                ForEach(activityMonitor.todayEntries.suffix(5).reversed()) { entry in
                    HStack(spacing: 8) {
                        Text(timeString(entry.timestamp))
                            .font(.system(.caption2, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .frame(width: 44, alignment: .leading)

                        Text(entry.promptPreview)
                            .font(.caption)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                }
            }
        }
    }

    private var gaugeColor: Color {
        let pct = budgetManager.usagePercentage
        if pct < 50 { return .green }
        if pct < 80 { return .yellow }
        return .red
    }

    private func formatMinutes(_ minutes: Int) -> String {
        if minutes >= 60 {
            return "\(minutes / 60)h\(minutes % 60)m"
        }
        return "\(minutes)m"
    }

    private func timeString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }
}

struct StatCard: View {
    let title: String
    let value: String
    let icon: String

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(.callout, design: .rounded, weight: .semibold))
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(.quaternary.opacity(0.5))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}
