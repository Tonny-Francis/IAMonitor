<p align="center">
  <img src="icon.png" width="128" height="128" alt="IAMonitor Icon">
</p>

<h1 align="center">IAMonitor</h1>

<p align="center">
  macOS menu bar app to monitor your Claude Pro/Max usage in real-time.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/platform-macOS%2014%2B-blue" alt="macOS 14+">
  <img src="https://img.shields.io/badge/swift-6.0-orange" alt="Swift 6">
  <img src="https://img.shields.io/badge/license-MIT-green" alt="MIT License">
</p>

---

## About

IAMonitor sits in your macOS menu bar and shows your Claude Pro/Max usage percentage in real-time. It reads rate limit headers from the Anthropic API by sending a minimal request (1 token via Haiku) every 2 minutes — costing virtually nothing from your session limit.

**The problem:** When coding with Claude Code, it's easy to burn through your entire session limit on a single feature, leaving nothing for other tasks.

**The solution:** A lightweight menu bar indicator that shows your current usage so you can pace yourself.

## Features

- **Real-time usage data** — Reads `anthropic-ratelimit-unified-5h-utilization` and `anthropic-ratelimit-unified-7d-utilization` headers
- **Dual gauges** — Session (5h window) and weekly (7d window) usage
- **Auto-detect token** — Reads the OAuth token directly from Claude Code's Keychain entry (zero config)
- **Menu bar indicator** — Shows usage percentage with brain icon
- **Activity tracking** — Monitors `~/.claude/history.jsonl` for prompt count, sessions, and active time
- **Task budgets** — Create tasks with time budgets to manage your work across features
- **Reset countdown** — Shows time until your session/weekly limit resets
- **macOS notifications** — Alerts when approaching your configured usage threshold
- **Native & lightweight** — SwiftUI + AppKit, no Electron, no web views

## Screenshots

<p align="center">
  <img src="screenshots/menubar.png" alt="Menu Bar" height="32">
  <br>
  <em>Menu bar indicator with usage percentage</em>
</p>

<p align="center">
  <img src="screenshots/dashboard.png" alt="Dashboard" width="340">
  <br>
  <em>Dashboard with session (5h) and weekly (7d) gauges</em>
</p>

## Requirements

- macOS 14.0+
- Xcode 16+ (to build)
- Claude Code installed (for auto token detection)

## Installation

### From Release

1. Download the latest `.zip` from [Releases](https://github.com/Tonny-Francis/IAMonitor/releases)
2. Extract and move `IAMonitor.app` to `/Applications`
3. Open the app — it appears in the menu bar, not the Dock

### Build from Source

```bash
git clone https://github.com/Tonny-Francis/IAMonitor.git
cd IAMonitor
xcodebuild -project IAMonitor.xcodeproj -scheme IAMonitor -configuration Release build
```

The built app will be in `~/Library/Developer/Xcode/DerivedData/IAMonitor-*/Build/Products/Release/IAMonitor.app`.

## How It Works

1. **Token detection**: On launch, reads the OAuth access token from the `Claude Code-credentials` Keychain entry (or you can paste one manually in Settings)
2. **Polling**: Every 2 minutes, sends a minimal API request (`claude-haiku-4-5`, `max_tokens: 1`, prompt: `"ping"`) with `Authorization: Bearer <token>`
3. **Header parsing**: Reads the response headers:
   - `anthropic-ratelimit-unified-5h-utilization` — session usage (0.0 to 1.0)
   - `anthropic-ratelimit-unified-5h-reset` — epoch timestamp for session reset
   - `anthropic-ratelimit-unified-7d-utilization` — weekly usage
   - `anthropic-ratelimit-unified-7d-reset` — epoch for weekly reset
4. **Display**: Updates the menu bar percentage and popover dashboard

The Haiku request with 1 max token consumes a negligible amount of your session limit.

## Configuration

Open the popover and go to the **Config** tab:

- **OAuth Token** — Auto-detected from Claude Code, or paste manually
- **Plan type** — Pro, Max 5x, or Max 20x
- **Daily budget** — Set a self-imposed limit in minutes
- **Alert threshold** — Get notified at a configurable usage percentage
- **Reset timer** — Manual countdown for when you hit the limit

## Credits

Inspired by [hamada-minoro/api-claude-usage](https://github.com/hamada-minoro/api-claude-usage) for the API polling approach.

## License

MIT
