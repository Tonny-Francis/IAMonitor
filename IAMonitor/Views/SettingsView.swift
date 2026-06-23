import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var budgetManager: BudgetManager
    @EnvironmentObject var activityMonitor: ClaudeActivityMonitor
    @EnvironmentObject var apiService: AnthropicAPIService
    @State private var resetHours = 0
    @State private var resetMinutes = 0
    @State private var showResetConfirm = false
    @State private var apiKeyInput = ""
    @State private var showAPIKey = false

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                apiKeySection
                planSection
                budgetSection
                resetSection
                manualResetSection
                dangerZone
            }
            .padding(12)
        }
        .onAppear {
            let stored = apiService.apiKey
            if !stored.isEmpty {
                apiKeyInput = stored
            }
        }
    }

    private var apiKeySection: some View {
        GroupBox("API Anthropic") {
            VStack(alignment: .leading, spacing: 8) {
                Text("Envia 1 token a cada 2min para ler os headers de rate limit")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                HStack {
                    if showAPIKey {
                        TextField("sk-ant-...", text: $apiKeyInput)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(.caption, design: .monospaced))
                    } else {
                        SecureField("sk-ant-...", text: $apiKeyInput)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(.caption, design: .monospaced))
                    }
                    Button(action: { showAPIKey.toggle() }) {
                        Image(systemName: showAPIKey ? "eye.slash" : "eye")
                    }
                    .buttonStyle(.plain)
                }

                HStack {
                    Button("Salvar") {
                        apiService.apiKey = apiKeyInput
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .disabled(apiKeyInput.isEmpty)

                    if apiService.hasAPIKey {
                        Button("Remover", role: .destructive) {
                            apiService.apiKey = ""
                            apiKeyInput = ""
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }

                    Spacer()

                    if apiService.isPolling {
                        HStack(spacing: 4) {
                            Circle().fill(.green).frame(width: 6, height: 6)
                            Text("Polling ativo")
                                .font(.caption2)
                                .foregroundStyle(.green)
                        }
                    }
                }

                Text("Salva no Keychain do macOS")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            .padding(.vertical, 4)
        }
    }

    private var planSection: some View {
        GroupBox("Plano") {
            VStack(alignment: .leading, spacing: 8) {
                Picker("Tipo", selection: $budgetManager.planConfig.planType) {
                    ForEach(PlanType.allCases, id: \.self) { plan in
                        Text(plan.description).tag(plan)
                    }
                }
                .onChange(of: budgetManager.planConfig.planType) {
                    budgetManager.saveConfig()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 4)
        }
    }

    private var budgetSection: some View {
        GroupBox("Budget Diário") {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Limite")
                    Spacer()
                    TextField("", value: $budgetManager.planConfig.dailyBudgetMinutes, format: .number)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 80)
                    Text("min")
                        .foregroundStyle(.secondary)
                }

                HStack {
                    Text("Alerta em")
                    Spacer()
                    TextField("", value: $budgetManager.planConfig.alertAtPercentage, format: .number)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 60)
                    Text("%")
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 4)
            .onChange(of: budgetManager.planConfig.dailyBudgetMinutes) {
                budgetManager.saveConfig()
            }
            .onChange(of: budgetManager.planConfig.alertAtPercentage) {
                budgetManager.saveConfig()
            }
        }
    }

    private var resetSection: some View {
        GroupBox("Reset Automático") {
            HStack {
                Text("Hora do reset")
                Spacer()
                Picker("", selection: $budgetManager.planConfig.resetHour) {
                    ForEach(0..<24, id: \.self) { hour in
                        Text(String(format: "%02d:00", hour)).tag(hour)
                    }
                }
                .frame(width: 100)
            }
            .padding(.vertical, 4)
            .onChange(of: budgetManager.planConfig.resetHour) {
                budgetManager.saveConfig()
            }
        }
    }

    private var manualResetSection: some View {
        GroupBox("Timer Manual") {
            VStack(spacing: 8) {
                Text("Use quando atingir o limite do Claude")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                HStack {
                    Stepper("h: \(resetHours)", value: $resetHours, in: 0...24)
                    Stepper("m: \(resetMinutes)", value: $resetMinutes, in: 0...59, step: 5)
                }

                Button("Iniciar timer de reset") {
                    budgetManager.setManualResetTimer(hours: resetHours, minutes: resetMinutes)
                }
                .buttonStyle(.bordered)
                .disabled(resetHours == 0 && resetMinutes == 0)

                if budgetManager.manualResetCountdown != nil {
                    HStack {
                        Image(systemName: "timer")
                            .foregroundStyle(.orange)
                        Text("Reset em \(budgetManager.resetTimeText)")
                            .font(.callout)
                            .fontWeight(.medium)
                    }
                }
            }
            .padding(.vertical, 4)
        }
    }

    private var dangerZone: some View {
        GroupBox {
            Button("Resetar dados de hoje", role: .destructive) {
                showResetConfirm = true
            }
            .alert("Confirmar reset?", isPresented: $showResetConfirm) {
                Button("Cancelar", role: .cancel) {}
                Button("Resetar", role: .destructive) {
                    budgetManager.updateUsedMinutes(0)
                }
            } message: {
                Text("Isso vai zerar o contador de uso de hoje.")
            }
        } label: {
            Label("Danger Zone", systemImage: "exclamationmark.triangle")
        }
    }
}
