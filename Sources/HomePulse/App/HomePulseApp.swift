import AppKit
import SwiftUI

final class HomePulseAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }
}

@main
struct HomePulseApp: App {
    @NSApplicationDelegateAdaptor(HomePulseAppDelegate.self) private var appDelegate
    @State private var store = HomePulseStore()

    var body: some Scene {
        WindowGroup {
            ContentView(store: store)
                .frame(minWidth: 900, minHeight: 620)
                .task {
                    await store.loadIfNeeded()
                }
        }
        .defaultSize(width: 1320, height: 860)
        .windowStyle(.hiddenTitleBar)
    }
}
