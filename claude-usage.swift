// Claude Usage — a tiny always-on-top card for macOS.
// Shows your Claude plan limits (5-hour session + weekly) as % used, with reset times.
//
// It reads the login token Claude Code keeps in your Keychain ("Claude Code-credentials")
// and calls the same endpoint Claude Code's /usage screen uses. That endpoint is
// unofficial and may change without notice. The token is only sent to api.anthropic.com.
//
// The card floats above every window, on every desktop and over full-screen apps.
// Drag it anywhere; it remembers the spot. Use the ✳ item in the menu bar to refresh,
// hide, lock it in place (clicks then pass through it), reset position & size,
// turn "Open at login" on or off, or quit.
// Drag the bottom-right corner to resize it.

import Cocoa
import SwiftUI
import ServiceManagement

// ---- Settings -------------------------------------------------------------
let refreshMinutes: Double = 5      // don't go much lower; the endpoint is rate-limited
let marginLeft: CGFloat = 24        // starting position (and "Reset position"): from the left edge
let marginTop: CGFloat = 40         // ... and from the top (clears the menu bar)
let cardWidth: CGFloat = 260
let cardOpacity: Double = 0.80      // background darkness, 0...1
// ---------------------------------------------------------------------------

struct UsageRow: Identifiable {
    let id: String
    let label: String
    let pct: Double
    let resetsAt: Date?
}

let labels: [String: String] = [
    "five_hour": "Session · 5h",
    "seven_day": "Week · all models",
    "seven_day_opus": "Week · Opus",
    "seven_day_sonnet": "Week · Sonnet",
    "seven_day_oauth_apps": "Week · apps",
]

func prettyKey(_ k: String) -> String {
    if let l = labels[k] { return l }
    return k.split(separator: "_").map { $0.capitalized }.joined(separator: " ")
}

func parseDate(_ s: String) -> Date? {
    let f1 = ISO8601DateFormatter()
    f1.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    if let d = f1.date(from: s) { return d }
    let f2 = ISO8601DateFormatter()
    f2.formatOptions = [.withInternetDateTime]
    if let d = f2.date(from: s) { return d }
    // Strip fractional seconds of any length (e.g. microseconds) and retry.
    let stripped = s.replacingOccurrences(of: "\\.[0-9]+", with: "", options: .regularExpression)
    return f2.date(from: stripped)
}

func formatReset(_ d: Date?) -> String {
    guard let d = d else { return "" }
    let secs = d.timeIntervalSinceNow
    if secs <= 0 { return "resetting now" }
    let mins = Int((secs / 60).rounded())
    if mins < 60 { return "resets in \(mins)m" }
    if mins < 24 * 60 { return "resets in \(mins / 60)h \(mins % 60)m" }
    let f = DateFormatter()
    f.dateFormat = "EEE HH:mm"
    return "resets " + f.string(from: d)
}

func readCredentials() -> [String: Any]? {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/security")
    p.arguments = ["find-generic-password", "-s", "Claude Code-credentials", "-w"]
    let out = Pipe()
    p.standardOutput = out
    p.standardError = Pipe()
    do { try p.run() } catch { return nil }
    let data = out.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    guard p.terminationStatus == 0,
          let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    else { return nil }
    return obj["claudeAiOauth"] as? [String: Any]
}

final class Model: ObservableObject {
    @Published var plan = ""
    @Published var rows: [UsageRow] = []
    @Published var messageTitle: String? = "Loading…"
    @Published var messageText = ""
    @Published var updated: Date?
    @Published var scale: CGFloat = 1
    @Published var showGrip = true
    var onUpdate: (() -> Void)?

    private func show(_ title: String, _ text: String, plan: String = "") {
        DispatchQueue.main.async {
            if !plan.isEmpty { self.plan = plan }
            self.messageTitle = title
            self.messageText = text
            self.onUpdate?()
        }
    }

    func refresh() {
        DispatchQueue.global(qos: .utility).async {
            guard let creds = readCredentials() else {
                self.show("Not logged in",
                          "No Claude Code login found in Keychain. Install Claude Code and run `claude` once to log in.")
                return
            }
            guard let token = creds["accessToken"] as? String, !token.isEmpty else {
                self.show("No token", "Found the Keychain entry but no access token. Log in to Claude Code again.")
                return
            }
            let plan = (creds["subscriptionType"] as? String) ?? ""
            let expiresAt = (creds["expiresAt"] as? NSNumber)?.doubleValue ?? 0

            var req = URLRequest(url: URL(string: "https://api.anthropic.com/api/oauth/usage")!,
                                 timeoutInterval: 15)
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            req.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")
            req.setValue("application/json", forHTTPHeaderField: "Accept")

            URLSession.shared.dataTask(with: req) { data, resp, err in
                let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
                let nowMs = Date().timeIntervalSince1970 * 1000
                if code == 401 || (expiresAt > 0 && expiresAt < nowMs && code != 200) {
                    self.show("Login expired",
                              "Run any command in Claude Code to refresh the token; this card picks it up on its next update.",
                              plan: plan)
                    return
                }
                if code == 429 {
                    self.show("Rate limited", "Will try again in \(Int(refreshMinutes)) min.", plan: plan)
                    return
                }
                guard code == 200, let data = data,
                      let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
                else {
                    let detail = err?.localizedDescription
                        ?? String(data: data ?? Data(), encoding: .utf8).map { String($0.prefix(160)) }
                        ?? ""
                    self.show("Request failed (\(code == 0 ? "no connection" : String(code)))", detail, plan: plan)
                    return
                }

                var rows: [UsageRow] = []
                for (key, value) in obj {
                    guard let w = value as? [String: Any],
                          let pct = (w["utilization"] as? NSNumber)?.doubleValue else { continue }
                    let resets = (w["resets_at"] as? String).flatMap(parseDate)
                    rows.append(UsageRow(id: key, label: prettyKey(key), pct: pct, resetsAt: resets))
                }
                rows.sort { a, b in
                    if a.id == "five_hour" { return true }
                    if b.id == "five_hour" { return false }
                    return a.id < b.id
                }

                DispatchQueue.main.async {
                    self.plan = plan
                    self.rows = rows
                    self.messageTitle = rows.isEmpty ? "No usage windows reported" : nil
                    self.messageText = ""
                    self.updated = Date()
                    self.onUpdate?()
                }
            }.resume()
        }
    }
}

func barColor(_ p: Double) -> Color {
    if p >= 80 { return Color(red: 0.97, green: 0.44, blue: 0.44) }
    if p >= 50 { return Color(red: 0.98, green: 0.75, blue: 0.14) }
    return Color(red: 0.29, green: 0.87, blue: 0.50)
}

struct RowView: View {
    let row: UsageRow
    let s: CGFloat
    var body: some View {
        let p = max(0, min(100, row.pct.rounded()))
        VStack(alignment: .leading, spacing: 4 * s) {
            HStack {
                Text(row.label)
                Spacer()
                Text("\(Int(p))%").fontWeight(.semibold).monospacedDigit()
            }
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.12))
                GeometryReader { g in
                    Capsule().fill(barColor(p)).frame(width: g.size.width * CGFloat(p) / 100)
                }
            }
            .frame(height: 6 * s)
            Text(formatReset(row.resetsAt)).font(.system(size: 10 * s)).opacity(0.55)
        }
        .padding(.bottom, 10 * s)
    }
}

struct CardView: View {
    @ObservedObject var model: Model
    var body: some View {
        let s = model.scale
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                (Text("✳").foregroundColor(Color(red: 0.85, green: 0.47, blue: 0.34)) + Text(" Claude usage"))
                    .font(.system(size: 13 * s, weight: .semibold))
                Spacer()
                if !model.plan.isEmpty {
                    Text(model.plan.uppercased()).font(.system(size: 10 * s)).opacity(0.6)
                }
            }
            .padding(.bottom, 10 * s)

            if let title = model.messageTitle {
                Text(title).fontWeight(.medium).padding(.bottom, 4 * s)
                if !model.messageText.isEmpty {
                    Text(model.messageText).opacity(0.7).fixedSize(horizontal: false, vertical: true)
                }
            } else {
                ForEach(model.rows) { RowView(row: $0, s: s) }
                if let u = model.updated {
                    HStack {
                        Spacer()
                        Text("updated " + DateFormatter.localizedString(from: u, dateStyle: .none, timeStyle: .short))
                            .font(.system(size: 10 * s)).opacity(0.4)
                    }
                }
            }
        }
        .font(.system(size: 12 * s))
        .foregroundColor(Color(white: 0.96))
        .padding(.horizontal, 16 * s)
        .padding(.vertical, 14 * s)
        .frame(width: cardWidth * s, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14 * s).fill(Color(white: 0.09, opacity: cardOpacity))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14 * s).stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
        .overlay(
            // Resize grip, shown while the card is unlocked.
            Image(systemName: "arrow.up.left.and.arrow.down.right")
                .font(.system(size: 9 * s, weight: .semibold))
                .foregroundColor(.white)
                .opacity(model.showGrip ? 0.35 : 0)
                .padding(5 * s),
            alignment: .bottomTrailing
        )
    }
}

// Transparent layer over the card: drag anywhere to move it, drag the
// bottom-right corner to resize it.
let gripSize: CGFloat = 22

final class DragView: NSView {
    var onResize: ((CGFloat) -> Void)?      // new width in points
    var onResizeEnd: (() -> Void)?
    private var resizing = false
    private var startMouseX: CGFloat = 0
    private var startWidth: CGFloat = 0

    private var gripRect: NSRect {
        NSRect(x: bounds.maxX - gripSize, y: bounds.minY, width: gripSize, height: gripSize)
    }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        if gripRect.contains(p) {
            resizing = true
            startMouseX = NSEvent.mouseLocation.x
            startWidth = window?.frame.width ?? bounds.width
        } else {
            resizing = false
            window?.performDrag(with: event)
        }
    }
    override func mouseDragged(with event: NSEvent) {
        guard resizing else { return }
        onResize?(startWidth + NSEvent.mouseLocation.x - startMouseX)
    }
    override func mouseUp(with event: NSEvent) {
        if resizing { onResizeEnd?() }
        resizing = false
    }
    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .openHand)
        addCursorRect(gripRect, cursor: .crosshair)
    }
}

let defaults = UserDefaults.standard

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    let model = Model()
    var panel: NSPanel!
    var hosting: NSHostingView<CardView>!
    var dragView: DragView!
    var statusItem: NSStatusItem!
    var toggleItem: NSMenuItem!
    var lockItem: NSMenuItem!
    var loginItem: NSMenuItem!
    var timers: [Timer] = []
    var locked: Bool {
        get { defaults.bool(forKey: "locked") }
        set { defaults.set(newValue, forKey: "locked") }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        hosting = NSHostingView(rootView: CardView(model: model))
        hosting.autoresizingMask = [.width, .height]
        dragView = DragView()
        dragView.autoresizingMask = [.width, .height]
        let container = NSView(frame: NSRect(x: 0, y: 0, width: cardWidth, height: 100))
        hosting.frame = container.bounds
        dragView.frame = container.bounds
        container.addSubview(hosting)
        container.addSubview(dragView)
        let savedScale = defaults.double(forKey: "scale")
        if savedScale > 0 { model.scale = CGFloat(savedScale) }
        dragView.onResize = { [weak self] width in
            guard let self = self else { return }
            self.model.scale = max(0.7, min(2.5, width / cardWidth))
            DispatchQueue.main.async { self.layoutPanel() }
        }
        dragView.onResizeEnd = { [weak self] in
            guard let self = self else { return }
            defaults.set(Double(self.model.scale), forKey: "scale")
            self.dragView.window?.invalidateCursorRects(for: self.dragView)
        }

        panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: cardWidth, height: 100),
                        styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.hidesOnDeactivate = false
        panel.contentView = container
        panel.delegate = self
        layoutPanel()
        panel.orderFrontRegardless()

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "✳"
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Refresh now", action: #selector(refreshNow), keyEquivalent: "r"))
        toggleItem = NSMenuItem(title: "Hide card", action: #selector(toggleCard), keyEquivalent: "h")
        menu.addItem(toggleItem)
        menu.addItem(.separator())
        lockItem = NSMenuItem(title: "Lock position (click-through)", action: #selector(toggleLock), keyEquivalent: "l")
        menu.addItem(lockItem)
        menu.addItem(NSMenuItem(title: "Reset position & size", action: #selector(resetPosition), keyEquivalent: ""))
        menu.addItem(.separator())
        loginItem = NSMenuItem(title: "Open at login", action: #selector(toggleLogin), keyEquivalent: "")
        menu.addItem(loginItem)
        menu.addItem(.separator())
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev"
        let versionItem = NSMenuItem(title: "Claude Usage \(version)", action: nil, keyEquivalent: "")
        versionItem.isEnabled = false
        menu.addItem(versionItem)
        menu.addItem(NSMenuItem(title: "Quit Claude Usage", action: #selector(quit), keyEquivalent: "q"))
        for item in menu.items { item.target = self }
        statusItem.menu = menu
        applyLock()
        setupLoginItem()

        model.onUpdate = { [weak self] in self?.layoutPanel() }
        model.refresh()

        timers.append(Timer.scheduledTimer(withTimeInterval: refreshMinutes * 60, repeats: true) { [weak self] _ in
            self?.model.refresh()
        })
        // Keep the "resets in …" text current between refreshes.
        timers.append(Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            self?.model.objectWillChange.send()
        })

        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged),
                                               name: NSApplication.didChangeScreenParametersNotification,
                                               object: nil)
    }

    // The card is anchored by its top-left corner, so it grows/shrinks downward.
    func savedTopLeft() -> NSPoint? {
        guard defaults.object(forKey: "cardX") != nil else { return nil }
        let p = NSPoint(x: defaults.double(forKey: "cardX"), y: defaults.double(forKey: "cardTopY"))
        let visible = NSScreen.screens.contains { $0.frame.contains(NSPoint(x: p.x + 20, y: p.y - 20)) }
        return visible ? p : nil   // ignore a spot on a monitor that's no longer connected
    }

    func defaultTopLeft() -> NSPoint {
        guard let screen = NSScreen.screens.first else { return NSPoint(x: 100, y: 800) }
        let f = screen.frame   // the screen with the menu bar
        return NSPoint(x: f.minX + marginLeft, y: f.maxY - marginTop)
    }

    func layoutPanel() {
        hosting.layoutSubtreeIfNeeded()
        let size = hosting.fittingSize
        let tl = savedTopLeft() ?? defaultTopLeft()
        panel.setFrame(NSRect(x: tl.x, y: tl.y - size.height, width: size.width, height: size.height),
                       display: true)
    }

    func windowDidMove(_ notification: Notification) {
        defaults.set(Double(panel.frame.minX), forKey: "cardX")
        defaults.set(Double(panel.frame.maxY), forKey: "cardTopY")
    }

    func applyLock() {
        panel.ignoresMouseEvents = locked
        model.showGrip = !locked
        lockItem.state = locked ? .on : .off
    }

    @objc func toggleLock() {
        locked.toggle()
        applyLock()
    }

    @objc func resetPosition() {
        defaults.removeObject(forKey: "cardX")
        defaults.removeObject(forKey: "cardTopY")
        defaults.removeObject(forKey: "scale")
        model.scale = 1
        DispatchQueue.main.async { self.layoutPanel() }
    }

    // Open at login: turned on automatically the first time the app runs (macOS 13+).
    func setupLoginItem() {
        if #available(macOS 13.0, *) {
            if !defaults.bool(forKey: "loginConfigured") {
                try? SMAppService.mainApp.register()
                defaults.set(true, forKey: "loginConfigured")
            }
            updateLoginItem()
        } else {
            loginItem.isHidden = true
        }
    }

    func updateLoginItem() {
        if #available(macOS 13.0, *) {
            loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
        }
    }

    @objc func toggleLogin() {
        if #available(macOS 13.0, *) {
            let service = SMAppService.mainApp
            do {
                if service.status == .enabled {
                    try service.unregister()
                } else {
                    try service.register()
                }
            } catch {
                NSSound.beep()
            }
            if service.status == .requiresApproval {
                SMAppService.openSystemSettingsLoginItems()
            }
            updateLoginItem()
        }
    }

    @objc func screensChanged() { layoutPanel() }
    @objc func refreshNow() { model.refresh() }
    @objc func quit() { NSApp.terminate(nil) }

    @objc func toggleCard() {
        if panel.isVisible {
            panel.orderOut(nil)
            toggleItem.title = "Show card"
        } else {
            panel.orderFrontRegardless()
            toggleItem.title = "Hide card"
        }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)   // no Dock icon
app.run()
