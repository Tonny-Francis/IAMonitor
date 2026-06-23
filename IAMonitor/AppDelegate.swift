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
    let apiService = AnthropicAPIService()
    private var cancellables = Set<AnyCancellable>()
    private var eventMonitor: Any?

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
                .environmentObject(apiService)
        )

        activityMonitor.startMonitoring()
        apiService.startPolling()
        bindActivityToBudget()
        bindAPIToBadge()

        Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.updateStatusIcon()
            }
        }

        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    private func bindAPIToBadge() {
        apiService.$rateLimitData
            .sink { [weak self] _ in
                self?.updateStatusIcon()
            }
            .store(in: &cancellables)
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

        let percentage = apiService.rateLimitData?.tokensUsedPercentage ?? budgetManager.usagePercentage

        if let image = NSImage(systemSymbolName: "brain.head.profile", accessibilityDescription: "IAMonitor") {
            let config = NSImage.SymbolConfiguration(pointSize: 14, weight: .medium)
            let configured = image.withSymbolConfiguration(config) ?? image
            configured.isTemplate = true
            button.image = configured
        }

        button.title = " \(Int(percentage))%"
    }

    @objc func togglePopover() {
        guard let button = statusItem.button else { return }

        if popover.isShown {
            closePopover()
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
            eventMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
                self?.closePopover()
            }
        }
    }

    private func closePopover() {
        popover.performClose(nil)
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
    }
}
