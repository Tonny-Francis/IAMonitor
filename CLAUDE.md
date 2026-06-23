# IAMonitor

macOS menu bar app que monitora uso do Claude Pro/Max em tempo real.

## Stack

- **SwiftUI + AppKit** — macOS 14+, Swift 6, Xcode 16+
- **Sem dependências externas** — só frameworks do sistema
- **Sem sandbox** — precisa acessar Keychain e `~/.claude/`

## Build & Run

```bash
# Debug
xcodebuild -project IAMonitor.xcodeproj -scheme IAMonitor -configuration Debug build

# Release
xcodebuild -project IAMonitor.xcodeproj -scheme IAMonitor -configuration Release build

# O .app fica em ~/Library/Developer/Xcode/DerivedData/IAMonitor-*/Build/Products/{Debug,Release}/IAMonitor.app
```

## Arquitetura

### Entry point
- `IAMonitorApp.swift` — @main, registra AppDelegate
- `AppDelegate.swift` — NSStatusItem (menu bar), NSPopover, conecta os services

### Services
- `AnthropicAPIService.swift` — Polling da API Anthropic com OAuth Bearer token. Envia request Haiku (max_tokens:1) no intervalo configurado. Lê headers:
  - `anthropic-ratelimit-unified-5h-utilization` — uso da sessão (0.0-1.0)
  - `anthropic-ratelimit-unified-5h-reset` — epoch reset sessão
  - `anthropic-ratelimit-unified-7d-utilization` — uso semanal
  - `anthropic-ratelimit-unified-7d-reset` — epoch reset semanal
- `ClaudeActivityMonitor.swift` — Monitora `~/.claude/history.jsonl` via DispatchSource (file watcher). Conta prompts, sessões, tempo ativo do dia.
- `BudgetManager.swift` — Budget diário auto-gerenciado, tarefas com alocação de tempo, reset automático, notificações.
- `KeychainHelper` (dentro de AnthropicAPIService.swift) — CRUD genérico no Keychain + `loadFromService` para ler credenciais do Claude Code.

### Views
- `PopoverView.swift` — Container com header + tabs (Dashboard/Tarefas/Config)
- `DashboardView.swift` — Dois modos: API (gauges sessão+semanal) ou local (fallback estimado)
- `TaskBudgetView.swift` — CRUD de tarefas com budget de tempo
- `SettingsView.swift` — OAuth token, polling interval, plano, budget, reset

### Models
- `UsageData.swift` — UsageEntry, DailySummary, HistoryLine (decode do history.jsonl)
- `TaskBudget.swift` — TaskBudget, PlanConfig, PlanType

## Token OAuth

O app lê automaticamente do Keychain entry `Claude Code-credentials` (service name), campo `claudeAiOauth.accessToken`. Fallback para token manual salvo em `IAMonitor.oauthToken`.

## Persistência

- **Keychain** — OAuth token (manual)
- **UserDefaults** — PlanConfig (`IAMonitor.planConfig`), tarefas (`IAMonitor.tasks`), polling interval (`IAMonitor.pollingInterval`), last reset (`IAMonitor.lastReset`)

## Info.plist

- `LSUIElement = true` — app não aparece no Dock, só na menu bar

## Criar release

```bash
# Build release
xcodebuild -project IAMonitor.xcodeproj -scheme IAMonitor -configuration Release build

# Criar DMG
mkdir -p /tmp/IAMonitor-dmg
cp -R ~/Library/Developer/Xcode/DerivedData/IAMonitor-*/Build/Products/Release/IAMonitor.app /tmp/IAMonitor-dmg/
ln -s /Applications /tmp/IAMonitor-dmg/Applications
hdiutil create -volname "IAMonitor" -srcfolder /tmp/IAMonitor-dmg -ov -format UDZO /tmp/IAMonitor-vX.Y.Z.dmg

# Criar zip
ditto -c -k --keepParent ~/Library/Developer/Xcode/DerivedData/IAMonitor-*/Build/Products/Release/IAMonitor.app /tmp/IAMonitor-vX.Y.Z.zip

# Publicar
gh release create vX.Y.Z /tmp/IAMonitor-vX.Y.Z.dmg /tmp/IAMonitor-vX.Y.Z.zip --title "IAMonitor vX.Y.Z"
```

## Concurrency

Todas as classes @MainActor. Timers usam pattern `{ [weak self] _ in Task { @MainActor in ... } }` para satisfazer Swift 6 strict concurrency.

## Créditos

Ideia do polling via headers veio do [hamada-minoro/api-claude-usage](https://github.com/hamada-minoro/api-claude-usage).
