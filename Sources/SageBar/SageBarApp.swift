import AppKit
import Combine
import SageBarCore
import SwiftUI

@main
struct SageBarApplication {
    @MainActor static func main() {
        if let path = argument(after: "--render-screenshots") {
            Screenshots.render(to: URL(fileURLWithPath: path, isDirectory: true))
            return
        }
        if CommandLine.arguments.contains("--check-codex") {
            printLimits(from: CodexClient.fetch) { UsageParser.resetDescription($0.resetsAt) }
            return
        }
        if CommandLine.arguments.contains("--check-antigravity") {
            printLimits(from: AntigravityClient.fetch) { $0.resetDescription() }
            return
        }
        let application = NSApplication.shared
        let delegate = AppDelegate()
        application.delegate = delegate
        application.setActivationPolicy(.accessory)
        application.run()
        withExtendedLifetime(delegate) {}
    }

    private static func printLimits(from fetch: () throws -> UsageSnapshot, describingReset: (UsageLimit) -> String) {
        do {
            let snapshot = try fetch()
            for limit in snapshot.limits { print("\(limit.title): \(limit.roundedPercent)% used; \(describingReset(limit))") }
            if let note = snapshot.note { print(note) }
        } catch { fputs("\(error.localizedDescription)\n", stderr); exit(1) }
    }

    private static func argument(after flag: String) -> String? {
        guard let index = CommandLine.arguments.firstIndex(of: flag), CommandLine.arguments.count > index + 1 else { return nil }
        return CommandLine.arguments[index + 1]
    }
}

/// Everything the menu bar item's image, tooltip, and accessibility value depend on.
private struct MenuBarStatus: Equatable {
    let readings: [MenuBarReading]
    let style: MenuBarStyle
    let colored: Bool
    let showRemaining: Bool
    let appearance: NSAppearance.Name?
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let store = UsageStore(demo: CommandLine.arguments.contains("--demo"))
    private var updater = AppUpdater()
    private let popover = NSPopover()
    private var item: NSStatusItem?
    private var settingsWindow: NSWindow?
    private var dashboardWindow: NSWindow?
    private var popoverDashboard: NSHostingController<DashboardView>?
    private var windowDashboard: NSHostingController<DashboardView>?
    /// Room for the popover’s arrow and border, plus a gap above the bottom of the screen.
    private static let popoverChromeHeight: CGFloat = 32
    /// After a pop-out, menu bar clicks show and hide the standalone window instead of the popup,
    /// until the window's close button ends standalone mode.
    private var standalone = false
    private var subscription: AnyCancellable?
    private var statusTimer: Timer?
    private var appearanceObservation: NSKeyValueObservation?
    private var shownStatus: MenuBarStatus?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = MainMenu.make()
        updater = AppUpdater(demo: store.isDemo)
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item?.button {
            button.target = self
            button.action = #selector(statusItemClicked)
            button.imagePosition = .imageOnly
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            // Colored labels aren't templates, so redraw them when the menu bar flips between light and dark.
            appearanceObservation = button.observe(\.effectiveAppearance) { [weak self] _, _ in
                Task { @MainActor in self?.updateStatus() }
            }
        }
        popover.behavior = .transient
        let dashboard = NSHostingController(rootView: DashboardView(
            store: store,
            openSettings: { [weak self] in self?.showSettings() },
            popOut: { [weak self] in self?.showDashboardWindow() },
            updater: updater
        ))
        // Without a preferred size, apps built with recent SDKs open the popover partly above the screen.
        dashboard.sizingOptions = .preferredContentSize
        popoverDashboard = dashboard
        popover.contentViewController = dashboard
        fitPopoverToScreen()
        subscription = store.objectWillChange.sink { [weak self] _ in
            Task { @MainActor in self?.updateStatus() }
        }
        statusTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.updateStatus() }
        }
        updateStatus()
        store.start()
        if CommandLine.arguments.contains("--preview") { showDashboardWindow() }
    }

    private func updateStatus() {
        guard let button = item?.button else { return }
        let status = MenuBarStatus(
            readings: store.menuBarReadings(), style: store.menuBarStyle, colored: store.colorBars,
            showRemaining: store.showRemaining, appearance: button.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua])
        )
        // Setting the image makes macOS copy the item to every display's menu bar, which briefly changes the button's
        // appearance and calls this again, so setting an unchanged image would loop forever.
        guard status != shownStatus else { return }
        shownStatus = status
        let readings = status.readings
        let metric = status.showRemaining ? "remaining" : "used"
        button.title = ""
        button.image = MenuBarLabel.image(readings: readings, style: status.style, colored: status.colored)
        button.toolTip = readings.map { reading in
            let usage = reading.value == "—" ? "unavailable" : "\(reading.value) \(metric)"
            let reset = reading.reset.map { " · reset \($0)" } ?? ""
            let limit = reading.limitTitle.map { " · \($0)" } ?? ""
            return "\(reading.provider.name)\(limit): \(usage)\(reset)"
        }.joined(separator: "\n")
        button.setAccessibilityLabel("SageBar usage")
        button.setAccessibilityValue(button.toolTip)
    }

    @objc private func statusItemClicked() {
        guard let button = item?.button else { return }
        if standalone, let window = dashboardWindow {
            toggleStandalone(window)
            return
        }
        if popover.isShown { popover.performClose(nil); return }
        fitPopoverToScreen()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        // macOS can ignore activate(), and an unfocused popover stays open when you click outside it.
        popover.contentViewController?.view.window?.makeKey()
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) {
        fitPopoverToScreen()
        fitDashboardWindowToScreen()
    }

    func windowDidChangeScreen(_ notification: Notification) {
        guard (notification.object as? NSWindow) === dashboardWindow else { return }
        fitDashboardWindowToScreen()
    }

    /// The window grows downward as cards are added, so lift it when that pushes the footer off screen.
    func windowDidResize(_ notification: Notification) {
        guard let window = notification.object as? NSWindow, window === dashboardWindow,
              let visibleFrame = window.screen?.visibleFrame, window.frame.minY < visibleFrame.minY else { return }
        window.setFrameOrigin(NSPoint(x: window.frame.minX, y: visibleFrame.minY))
    }

    private func fitPopoverToScreen() {
        guard let screen = item?.button?.window?.screen ?? NSScreen.main else { return }
        popoverDashboard?.rootView.maxHeight = screen.visibleFrame.height - Self.popoverChromeHeight
    }

    private func fitDashboardWindowToScreen() {
        guard let window = dashboardWindow, let screen = window.screen ?? NSScreen.main else { return }
        windowDashboard?.rootView.maxHeight = window.contentRect(forFrameRect: screen.visibleFrame).height
    }

    private func showSettings() {
        popover.performClose(nil)
        if settingsWindow == nil {
            let controller = NSHostingController(rootView: PreferencesView(store: store, updater: updater))
            let window = NSWindow(contentViewController: controller)
            window.title = "SageBar Settings"
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.isReleasedWhenClosed = false
            center(window, fitting: controller.view)
            settingsWindow = window
        }
        settingsWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    /// Apps built with recent SDKs size a new window to its content only when it's shown, too late for centering.
    private func center(_ window: NSWindow, fitting content: NSView) {
        window.setContentSize(content.fittingSize)
        window.center()
    }

    /// Hides the standalone window when any part of it is on screen; otherwise brings it back to the front.
    private func toggleStandalone(_ window: NSWindow) {
        let onScreen = window.isVisible && !window.isMiniaturized && window.occlusionState.contains(.visible)
        if onScreen {
            window.orderOut(nil)
            return
        }
        if window.isMiniaturized { window.deminiaturize(nil) }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    /// Opens the popup's dashboard as a regular window and enters standalone mode; reused if already open.
    private func showDashboardWindow() {
        popover.performClose(nil)
        if dashboardWindow == nil {
            let controller = NSHostingController(rootView: DashboardView(store: store, openSettings: { [weak self] in self?.showSettings() },
                                                                    updater: updater))
            let window = NSWindow(contentViewController: controller)
            window.title = store.isDemo ? "SageBar Preview" : "SageBar"
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.isReleasedWhenClosed = false
            window.delegate = self
            windowDashboard = controller
            dashboardWindow = window
            fitDashboardWindowToScreen()
            center(window, fitting: controller.view)
            window.setFrameAutosaveName("SageBarDashboard")
        }
        fitDashboardWindowToScreen()
        standalone = true
        dashboardWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    /// Only the close button closes the standalone window (menu bar clicks hide it), so closing ends standalone mode.
    func windowWillClose(_ notification: Notification) {
        guard (notification.object as? NSWindow) === dashboardWindow else { return }
        standalone = false
    }
}
