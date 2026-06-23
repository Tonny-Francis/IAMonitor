import AppKit
import SwiftUI
import Combine
import UserNotifications

@MainActor
class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    let budgetManager = BudgetManager()
    let activityMonitor = ClaudeActivityMonitor()
    private var cancellables = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        if let button = statusItem.button {
            updateStatusIcon()
            button.action = #selector(togglePopover)
            button.target = self
        }

        popover = NSPopover()
        popover.contentSize = NSSize(width: 340, height: 480)
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(
            rootView: PopoverView()
                .environmentObject(budgetManager)
                .environmentObject(activityMonitor)
        )

        activityMonitor.startMonitoring()
        bindActivityToBudget()

        Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.updateStatusIcon()
            }
        }

        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    private func bindActivityToBudget() {
        activityMonitor.$todaySummary
            .compactMap { $0 }
            .sink { [weak self] summary in
                self?.budgetManager.updateUsedMinutes(summary.activeMinutes)
                self?.updateStatusIcon()
            }
            .store(in: &cancellables)
    }

    func updateStatusIcon() {
        guard let button = statusItem.button else { return }

        let percentage = budgetManager.usagePercentage
        let symbol: String
        let color: NSColor

        switch percentage {
        case 0..<50:
            symbol = "brain.head.profile"
            color = .systemGreen
        case 50..<80:
            symbol = "brain.head.profile"
            color = .systemYellow
        default:
            symbol = "brain.head.profile"
            color = .systemRed
        }

        if let image = NSImage(systemSymbolName: symbol, accessibilityDescription: "IAMonitor") {
            let config = NSImage.SymbolConfiguration(pointSize: 16, weight: .medium)
            let colored = image.withSymbolConfiguration(config)
            button.image = colored
            button.contentTintColor = color
        }

        let remaining = budgetManager.remainingBudgetText
        button.title = " \(remaining)"
    }

    @objc func togglePopover() {
        guard let button = statusItem.button else { return }

        if popover.isShown {
            popover.performClose(nil)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}
