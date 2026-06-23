import SwiftUI

struct DashboardView: View {
    @EnvironmentObject var budgetManager: BudgetManager
    @EnvironmentObject var activityMonitor: ClaudeActivityMonitor
    @EnvironmentObject var apiService: AnthropicAPIService

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if let rl = apiService.rateLimitData {
                    apiDashboard(rl)
                } else {
                    localDashboard
                }
                recentActivity
            }
            .padding(12)
        }
    }

    // MARK: - API Data (real)

    private func apiDashboard(_ rl: RateLimitData) -> some View {
        VStack(spacing: 16) {
            HStack(spacing: 20) {
                usageGauge(percentage: rl.session.usedPercent, label: "Sessão 5h")
                usageGauge(percentage: rl.week.usedPercent, label: "Semanal 7d")
            }

            VStack(spacing: 8) {
                windowRow(window: rl.session)
                windowRow(window: rl.week)
            }

            if let lastPoll = apiService.lastPollTime {
                HStack {
                    Circle()
                        .fill(.green)
                        .frame(width: 6, height: 6)
                    Text("Atualizado \(timeString(lastPoll))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("polling 2min")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }

            if let error = apiService.lastError {
                HStack {
                    Image(systemName: "exclamationmark.triangle")
                        .foregroundStyle(.red)
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
    }

    private func windowRow(window: UsageWindow) -> some View {
        HStack {
            Text(window.label)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 80, alignment: .leading)

            ProgressView(value: window.usedPercent, total: 100)
                .tint(gaugeColor(window.usedPercent))

            Text("\(Int(window.usedPercent))%")
                .font(.system(.caption, design: .monospaced, weight: .medium))
                .frame(width: 36, alignment: .trailing)

            Divider().frame(height: 12)

            Image(systemName: "arrow.clockwise")
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(window.resetText)
                .font(.system(.caption2, design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(width: 50, alignment: .trailing)
        }
        .padding(8)
        .background(.quaternary.opacity(0.5))
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }

    // MARK: - Local Data (fallback)

    private var localDashboard: some View {
        VStack(spacing: 16) {
            usageGauge(percentage: budgetManager.usagePercentage, label: "estimado")
            statsGrid

            if !apiService.hasToken {
                HStack(spacing: 6) {
                    Image(systemName: "key")
                        .foregroundStyle(.orange)
                    Text("Adicione seu OAuth token na aba Config para dados reais")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(10)
                .background(.orange.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }

            resetTimer
        }
    }

    private func usageGauge(percentage: Double, label: String) -> some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .stroke(Color.gray.opacity(0.2), lineWidth: 8)

                Circle()
                    .trim(from: 0, to: min(percentage, 100) / 100)
                    .stroke(gaugeColor(percentage), style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.easeInOut(duration: 0.5), value: percentage)

                VStack(spacing: 2) {
                    Text("\(Int(percentage))%")
                        .font(.system(.title3, design: .rounded, weight: .bold))
                    Text(label)
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 90, height: 90)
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

    private func gaugeColor(_ pct: Double) -> Color {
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
