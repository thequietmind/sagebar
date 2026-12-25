import AppKit
import SageBarCore
import SwiftUI

private let sage = Color(red: 0.40, green: 0.56, blue: 0.44)

/// The dropdown header's glyph. wand.and.sparkles needs macOS 15, so macOS 14 shows the older wand.and.stars.
private var headerSymbol: String {
    if #available(macOS 15, *) { return "wand.and.sparkles" }
    return "wand.and.stars"
}

extension Provider {
    /// Grok's Usage view is a tab inside grok.com's Settings dialog with no address of its own, and Antigravity
    /// has no known usage page.
    var usageURL: URL? {
        switch self {
        case .claude: URL(string: "https://claude.ai/settings/usage")!
        case .codex: URL(string: "https://chatgpt.com/codex/settings/usage")!
        case .grok: URL(string: "https://grok.com/")!
        case .antigravity: nil
        }
    }

    /// Providers connected by pasting a website session into Settings, rather than through an installed CLI.
    var usesPastedSession: Bool {
        switch self {
        case .claude, .grok: true
        case .codex, .antigravity: false
        }
    }

    var introduction: String {
        switch self {
        case .claude: "A little clarity for your Claude limits."
        case .codex: "Your Codex limits, without another login."
        case .grok: "Your weekly Grok pool, at a glance."
        case .antigravity: "Your Antigravity limits, through its CLI."
        }
    }
}

struct DashboardView: View {
    @ObservedObject var store: UsageStore
    let openSettings: () -> Void
    /// Opens the dashboard in its own window; nil when this view already is that window.
    var popOut: (() -> Void)?
    var updater = AppUpdater()
    /// The tallest the dashboard may be on its screen, past which its cards scroll. Nil lays every card out in
    /// full without a scroll view, which ImageRenderer can't draw.
    var maxHeight: CGFloat?

    private let margin: CGFloat = 14

    var body: some View {
        HeightCap(maxHeight: maxHeight ?? .infinity) {
            VStack(spacing: 10) {
                header.padding(.horizontal, margin + 3)
                UpdateReminderRow(updater: updater).padding(.horizontal, margin)
                if maxHeight == nil {
                    cards
                } else {
                    ScrollView { cards }.scrollBounceBehavior(.basedOnSize)
                }
                footer.padding(.horizontal, margin + 4)
            }
            .padding(.vertical, margin)
            .frame(width: 380)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var header: some View {
        HStack(spacing: 6) {
            Image(systemName: headerSymbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(sage)
            Text("SageBar").font(.system(size: 14, weight: .semibold))
            Spacer()
            Button(action: store.refreshAll) { Image(systemName: "arrow.clockwise") }
                .disabled(store.states.values.contains { $0.refreshing })
                .help("Refresh enabled providers").accessibilityLabel("Refresh usage")
            if let popOut {
                Button(action: popOut) { Image(systemName: "macwindow.on.rectangle") }
                    .help("Open in a window").accessibilityLabel("Open SageBar in a window")
            }
            Button(action: openSettings) { Image(systemName: "gearshape") }
                .help("Settings").accessibilityLabel("Open settings")
        }
        .buttonStyle(.plain)
    }

    private var cards: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            VStack(spacing: 10) {
                ForEach(store.visibleProviders) { provider in
                    ProviderCard(provider: provider, state: store.state(provider), limits: store.limits(for: provider),
                                 remaining: store.showRemaining, now: context.date,
                                 refreshMinutes: store.refreshMinutes, connect: openSettings)
                }
            }
        }
        .padding(.horizontal, margin)
    }

    private var footer: some View {
        HStack {
            Image(systemName: "clock").font(.system(size: 10))
            Text("Every \(store.refreshMinutes) min").font(.system(size: 11))
            Spacer()
            Button("Quit") { NSApp.terminate(nil) }
                .buttonStyle(.plain).font(.system(size: 11))
                .keyboardShortcut("q")
        }
        .foregroundStyle(.secondary)
    }
}

/// Sizes its one subview to its ideal height up to `maxHeight`, so a scroll view inside shrinks only on overflow.
private struct HeightCap: Layout {
    let maxHeight: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let ideal = subviews.first?.sizeThatFits(.unspecified) ?? .zero
        return CGSize(width: ideal.width, height: min(ideal.height.rounded(.up), maxHeight))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}

/// Shown after a scheduled check finds an update, until Sparkle's session for it ends.
private struct UpdateReminderRow: View {
    @ObservedObject var updater: AppUpdater

    var body: some View {
        if let version = updater.reminder.version {
            Button(action: updater.checkForUpdates) {
                HStack(spacing: 7) {
                    Image(systemName: "arrow.down.circle.fill")
                        .font(.system(size: 14)).foregroundStyle(sage)
                    Text("Update available").font(.system(size: 12, weight: .semibold))
                    Text("SageBar \(version)").font(.system(size: 11)).foregroundStyle(.secondary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .semibold)).foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.primary.opacity(0.06)))
                .contentShape(RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(.plain)
            .help("Show the update")
            .accessibilityLabel("Update available: SageBar \(version)")
        }
    }
}

private struct ProviderCard: View {
    let provider: Provider
    let state: ProviderState
    let limits: [UsageLimit]
    let remaining: Bool
    let now: Date
    let refreshMinutes: Int
    let connect: () -> Void

    private var stale: Bool {
        state.error != nil || state.snapshot.map { now.timeIntervalSince($0.fetchedAt) > Double(refreshMinutes * 60 + 60) } == true
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                ProviderMark(provider: provider)
                Text(provider.name).font(.system(size: 14, weight: .semibold))
                Spacer()
                if state.refreshing {
                    ProgressView().controlSize(.mini).accessibilityLabel("Refreshing \(provider.name)")
                } else if let fetchedAt = state.snapshot?.fetchedAt {
                    HStack(spacing: 6) {
                        Circle().fill(stale ? Color.orange : sage).frame(width: 5, height: 5)
                        Text(stale ? "Last known" : "Live").font(.system(size: 10, weight: .medium)).foregroundStyle(.secondary)
                    }
                    .help("Read \(fetchedAt.formatted(date: .omitted, time: .shortened))")
                }
                if let usageURL = provider.usageURL {
                    Button { NSWorkspace.shared.open(usageURL) } label: {
                        Image(systemName: "arrow.up.right").font(.system(size: 11, weight: .medium))
                    }
                    .buttonStyle(.plain).foregroundStyle(.secondary)
                    .help("Open \(provider.name) usage").accessibilityLabel("Open \(provider.name) usage page")
                }
            }

            if state.snapshot != nil, !limits.isEmpty {
                VStack(spacing: 6) {
                    ForEach(limits) { LimitRow(limit: $0, remaining: remaining, now: now) }
                }
                .opacity(stale ? 0.65 : 1)
            } else if state.refreshing {
                Text("Reading your usage…").font(.system(size: 12)).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
            } else if state.snapshot == nil {
                VStack(alignment: .leading, spacing: 8) {
                    Text(provider.introduction)
                        .font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    if provider.usesPastedSession {
                        Button("Connect \(provider.name)", action: connect).controlSize(.small)
                    } else if provider == .codex {
                        Button("Open Codex") { NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications/Codex.app")) }
                            .controlSize(.small)
                    }
                }
            }

            if let note = state.snapshot?.note {
                Label(note, systemImage: state.snapshot?.isBlocked == true ? "exclamationmark.circle" : "info.circle")
                    .font(.system(size: 11)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            if let error = state.error, !(provider.usesPastedSession && error == UsageError.notConnected.localizedDescription) {
                Label(error, systemImage: "exclamationmark.circle")
                    .font(.system(size: 11)).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.primary.opacity(0.06)))
    }
}

/// One limit's title, reset time, and percentage above its meter. Only the reset time gives up space.
private struct LimitRow: View {
    let limit: UsageLimit
    let remaining: Bool
    let now: Date

    var body: some View {
        let reset = limit.resetDescription(now: now)
        VStack(spacing: 7) {
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Text(limit.title).font(.system(size: 12, weight: .medium))
                    .layoutPriority(1)
                Text(reset).font(.system(size: 11)).foregroundStyle(.secondary)
                    .truncationMode(.tail)
                    .help(limit.resetsAt?.formatted(date: .complete, time: .shortened) ?? reset)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("\(remaining ? limit.remainingPercent : limit.roundedPercent)% \(remaining ? "left" : "used")")
                    .font(.system(size: 12, weight: .semibold)).monospacedDigit()
                    .layoutPriority(2)
            }
            .lineLimit(1)
            Meter(limit: limit, remaining: remaining)
        }
        .padding(.vertical, 2)
    }
}

/// A provider's logo in the popup, colored the way each provider presents it.
private struct ProviderMark: View {
    let provider: Provider

    var body: some View {
        ZStack {
            if provider == .codex {
                // The bundled cloud has its >_ prompt cut out; a white plate behind it keeps the
                // prompt white in dark mode, as in the Codex app icon.
                RoundedRectangle(cornerRadius: 1.5).fill(.white)
                    .frame(width: 9.6, height: 6.6)
                    .offset(x: -0.2, y: -0.4)
            }
            Image(nsImage: ProviderIcons.image(for: provider))
                .resizable().renderingMode(.template).scaledToFit()
                .foregroundStyle(style)
        }
        .frame(width: 16, height: 16)
        .accessibilityHidden(true)
    }

    private var style: AnyShapeStyle {
        switch provider {
        case .claude:
            AnyShapeStyle(Color(red: 0.75, green: 0.47, blue: 0.34))
        case .codex:
            // Lavender to deep blue, sampled from the Codex desktop app icon.
            AnyShapeStyle(LinearGradient(colors: [Color(red: 203 / 255, green: 191 / 255, blue: 250 / 255),
                                                  Color(red: 135 / 255, green: 160 / 255, blue: 249 / 255),
                                                  Color(red: 63 / 255, green: 71 / 255, blue: 247 / 255)],
                                         startPoint: .top, endPoint: .bottom))
        case .grok, .antigravity:
            AnyShapeStyle(.primary)
        }
    }
}

private struct Meter: View {
    let limit: UsageLimit
    let remaining: Bool
    private var color: Color {
        switch limit.severity {
        case .normal: sage
        case .warning: .orange
        case .critical: .red
        }
    }
    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(.primary.opacity(0.07))
                Capsule().fill(color)
                    .frame(width: max(0, geometry.size.width * (remaining ? 1 - limit.fraction : limit.fraction)))
            }
        }
        .frame(height: 6)
        .accessibilityLabel("\(limit.title): \(limit.roundedPercent) percent used")
    }
}

/// Paste, save, and disconnect rows for a provider connected by website session.
private struct SessionFields: View {
    let provider: Provider
    @ObservedObject var store: UsageStore
    let instructions: String
    let placeholder: String
    @State private var cookie = ""

    var body: some View {
        Text(instructions).font(.callout).foregroundStyle(.secondary)
        SecureField(placeholder, text: $cookie)
            .textFieldStyle(.roundedBorder)
            .onSubmit(save)
        HStack {
            Button("Save session", action: save).disabled(cookie.isEmpty)
            Spacer()
            Button("Disconnect", role: .destructive) { store.disconnect(provider) }
        }
        if store.state(provider).connected {
            Label("Session saved", systemImage: "checkmark.circle.fill").foregroundStyle(sage)
        }
    }

    private func save() {
        store.connect(provider, cookie: cookie)
        if store.notice == nil { cookie = "" }
    }
}

private struct UpdatesSection: View {
    @ObservedObject var updater: AppUpdater

    var body: some View {
        Section("Updates") {
            Toggle("Check for updates automatically", isOn: $updater.automaticallyChecks)
                .disabled(!updater.isActive)
            Button("Check for Updates…", action: updater.checkForUpdates)
                .disabled(!updater.canCheckForUpdates)
            Text(updater.isActive
                 ? "When on, SageBar checks sagebar.io once a day. It asks before downloading or installing an update."
                 : "Updates are off in demo mode and in builds without SageBar’s update key.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}

private struct ProviderLabel: View {
    let provider: Provider

    var body: some View {
        HStack(spacing: 7) {
            Image(nsImage: ProviderIcons.image(for: provider))
                .resizable().renderingMode(.template).scaledToFit()
                .frame(width: 16, height: 16).accessibilityHidden(true)
            Text(provider.name)
        }
    }
}

struct PreferencesView: View {
    @ObservedObject var store: UsageStore
    var updater = AppUpdater()

    var body: some View {
        Form {
            Section("Providers") {
                ForEach(Provider.allCases) { provider in
                    Toggle(isOn: Binding(
                        get: { store.enabledProviders.contains(provider) },
                        set: { store.setEnabled($0, for: provider) }
                    )) {
                        ProviderLabel(provider: provider)
                    }
                    .disabled(store.enabledProviders.count == 1 && store.enabledProviders.contains(provider))
                }
                Text("Choose which providers appear and refresh. Keep at least one enabled.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Show in menu bar") {
                ForEach(store.visibleProviders) { provider in
                    Toggle(isOn: Binding(
                        get: { store.menuBarSelection.contains(provider) },
                        set: { store.setInMenuBar($0, for: provider) }
                    )) {
                        ProviderLabel(provider: provider)
                    }
                    .disabled(store.menuBarSelection.isLast(provider))
                    .accessibilityLabel("Show \(provider.name) in menu bar")
                }
                Text("Providers left out stay in the dropdown and keep refreshing. Keep at least one in the menu bar.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Appearance") {
                Picker("Menu bar shows", selection: $store.menuBarStyle) {
                    ForEach(MenuBarStyle.allCases) { Text($0.title).tag($0) }
                }
                if store.menuBarStyle == .bar {
                    Toggle(isOn: $store.colorBars) {
                        Text("Color bars by usage")
                        Text("Green below 70% used, yellow from 70%, red from 90%.")
                    }
                }
                Toggle("Show remaining capacity", isOn: $store.showRemaining)
                Toggle("Show reset countdowns", isOn: $store.showResetCountdown)
                Text(store.menuBarStyle == .bar
                     ? "Add a compact reset time, such as 3d4h, beneath each bar."
                     : "Add a reset icon and time, such as 3d4h, beside each percentage.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Refresh") {
                Picker("Refresh every", selection: $store.refreshMinutes) {
                    ForEach([1, 2, 5, 10, 15], id: \.self) { Text("\($0) minutes").tag($0) }
                }
                Toggle("Launch at login", isOn: Binding(get: { store.launchAtLogin }, set: store.toggleLogin))
            }
            Section("Claude") {
                SessionFields(provider: .claude, store: store,
                              instructions: "Paste a session key from claude.ai. SageBar saves it in your Mac’s Keychain.",
                              placeholder: "Session key or Cookie header")
                Toggle("Show Fable weekly limit", isOn: $store.showFable)
            }
            Section("Codex") {
                Text("Uses the current Codex CLI sign-in to read your plan’s limits. This can differ from the account selected in Codex Desktop.")
                    .font(.callout).foregroundStyle(.secondary)
                if let label = store.state(.codex).snapshot?.accountLabel, !label.isEmpty {
                    Text(label).font(.callout).textSelection(.enabled)
                }
                Button("Refresh Codex") { store.refresh(.codex) }
                    .disabled(!store.enabledProviders.contains(.codex) || store.state(.codex).refreshing)
            }
            Section("Grok") {
                SessionFields(provider: .grok, store: store,
                              instructions: "In your browser’s developer tools, open any grok.com request and copy its whole cookie request header, every name=value pair, not a single cookie. SageBar saves it in your Mac’s Keychain.",
                              placeholder: "Cookie header")
            }
            Section("Antigravity") {
                Text("Uses the Antigravity CLI’s existing sign-in to read your limits. To sign in, run agy in Terminal.")
                    .font(.callout).foregroundStyle(.secondary)
                Button("Refresh Antigravity") { store.refresh(.antigravity) }
                    .disabled(!store.enabledProviders.contains(.antigravity) || store.state(.antigravity).refreshing)
            }
            UpdatesSection(updater: updater)
            if let notice = store.notice {
                Section { Label(notice, systemImage: "exclamationmark.circle").foregroundStyle(.orange) }
            }
            Section {
                Text("SageBar \(AppInfo.version)\nProvider connections go directly to each provider. Update checks go to sagebar.io, and updates download from GitHub only when you choose to install one. No analytics or SageBar account.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 470, height: 640)
    }
}
