import SwiftUI

@main
struct IAMonitorApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            SettingsView()
                .environmentObject(appDelegate.budgetManager)
                .environmentObject(appDelegate.activityMonitor)
                .environmentObject(appDelegate.apiService)
        }
    }
}
