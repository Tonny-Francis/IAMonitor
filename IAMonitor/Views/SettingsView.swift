import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var budgetManager: BudgetManager
    @EnvironmentObject var activityMonitor: ClaudeActivityMonitor
    @EnvironmentObject var apiService: AnthropicAPIService
    @State private var resetHours = 0
    @State private var resetMinutes = 0
    @State private var showResetConfirm = false
    @State private var tokenInput = ""
    @State private var showToken = false

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                oauthSection
                pollingSection
                planSection
                budgetSection
                resetSection
                manualResetSection
                dangerZone
            }
            .padding(12)
        }
        .onAppear {
            let stored = apiService.oauthToken
            if !stored.isEmpty {
                tokenInput = stored
            }
        }
    }

    private var oauthSection: some View {
        GroupBox("OAuth Token (Pro/Max)") {
            VStack(alignment: .leading, spacing: 8) {
                Text("Envia 1 request Haiku a cada 2min para ler uso da sessão (5h) e semanal (7d)")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if apiService.tokenSource == "claude-code" {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                        Text("Token detectado automaticamente do Claude Code")
                            .font(.caption)
                    }
                } else {
                    HStack {
                        if showToken {
                            TextField("cole seu OAuth token aqui...", text: $tokenInput)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(.caption, design: .monospaced))
                        } else {
                            SecureField("cole seu OAuth token aqui...", text: $tokenInput)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(.caption, design: .monospaced))
                        }
                        Button(action: { showToken.toggle() }) {
                            Image(systemName: showToken ? "eye.slash" : "eye")
                        }
                        .buttonStyle(.plain)
                    }

                    HStack {
                        Button("Salvar") {
                            apiService.oauthToken = tokenInput
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                        .disabled(tokenInput.isEmpty)

                        Spacer()
                    }
                }

                if apiService.hasToken && apiService.tokenSource == "manual" {
                    Button("Remover token manual", role: .destructive) {
                        apiService.oauthToken = ""
                        tokenInput = ""
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                HStack {
                    if apiService.isPolling {
                        HStack(spacing: 4) {
                            Circle().fill(.green).frame(width: 6, height: 6)
                            Text("Polling ativo")
                                .font(.caption2)
                                .foregroundStyle(.green)
                        }
                    }
                    Spacer()
                    Text("Fonte: \(apiService.tokenSource)")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(.vertical, 4)
        }
    }

    private var pollingSection: some View {
        GroupBox("Polling") {
            VStack(alignment: .leading, spacing: 8) {
                Text("Intervalo entre requests de verificação")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Picker("Intervalo", selection: Binding(
                    get: { Int(apiService.pollingInterval) },
                    set: { apiService.pollingInterval = TimeInterval($0) }
                )) {
                    Text("30s").tag(30)
                    Text("1 min").tag(60)
                    Text("2 min").tag(120)
                    Text("5 min").tag(300)
                    Text("10 min").tag(600)
                }
                .pickerStyle(.segmented)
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
