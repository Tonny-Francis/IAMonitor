import SwiftUI

struct PopoverView: View {
    @EnvironmentObject var budgetManager: BudgetManager
    @EnvironmentObject var activityMonitor: ClaudeActivityMonitor
    @EnvironmentObject var apiService: AnthropicAPIService
    @State private var selectedTab = 0

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()

            Picker("", selection: $selectedTab) {
                Text("Dashboard").tag(0)
                Text("Tarefas").tag(1)
                Text("Config").tag(2)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            switch selectedTab {
            case 0:
                DashboardView()
            case 1:
                TaskBudgetView()
            default:
                SettingsView()
            }

            Spacer()
            Divider()
            footer
        }
        .frame(width: 340, height: 480)
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("IAMonitor")
                    .font(.headline)
                HStack(spacing: 4) {
                    Circle()
                        .fill(activityMonitor.isActive ? .green : .gray)
                        .frame(width: 8, height: 8)
                    Text(activityMonitor.isActive ? "Ativo" : "Inativo")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                if let rl = apiService.rateLimitData {
                    Text("\(Int(rl.tokensUsedPercentage))%")
                        .font(.system(.title2, design: .monospaced, weight: .bold))
                        .foregroundStyle(usageColor)
                    Text("tokens usados")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                } else {
                    Text(budgetManager.remainingBudgetText)
                        .font(.system(.title2, design: .monospaced, weight: .bold))
                        .foregroundStyle(usageColor)
                    Text("restante")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(12)
    }

    private var footer: some View {
        HStack {
            if let summary = activityMonitor.todaySummary {
                Text("\(summary.promptCount) prompts hoje")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button("Sair") {
                NSApplication.shared.terminate(nil)
            }
            .buttonStyle(.plain)
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private var usageColor: Color {
        let pct = apiService.rateLimitData?.tokensUsedPercentage ?? budgetManager.usagePercentage
        if pct < 50 { return .green }
        if pct < 80 { return .yellow }
        return .red
    }
}
