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
//
// Accounts: Claude Code keeps one login per config folder (~/.claude by default, or
// whatever CLAUDE_CONFIG_DIR points to), each in its own Keychain item. The menu bar's
// Account submenu lists them all; pick one, or turn on "Show all accounts" to stack them.

import Cocoa
import SwiftUI
import ServiceManagement
import Security
import CryptoKit

// ---- Settings -------------------------------------------------------------
let refreshMinutes: Double = 5      // don't go much lower; the endpoint is rate-limited
let marginLeft: CGFloat = 24        // starting position (and "Reset position"): from the left edge
let marginTop: CGFloat = 40         // ... and from the top (clears the menu bar)
let cardWidth: CGFloat = 260
let cardOpacity: Double = 0.80      // background darkness, 0...1
let repoURL = URL(string: "https://github.com/botikadar/claude-usage-widget")!
let profileRefreshHours: Double = 6 // how often to re-read each account's email and subscription details
// ---------------------------------------------------------------------------

let defaults = UserDefaults.standard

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

// ---- Accounts --------------------------------------------------------------
// Claude Code names the Keychain item "Claude Code-credentials" for ~/.claude, and
// "Claude Code-credentials-<first 8 hex of sha256(folder path)>" for a CLAUDE_CONFIG_DIR folder.
let baseService = "Claude Code-credentials"

func isCredentialService(_ s: String) -> Bool {
    s == baseService || s.range(of: "^Claude Code-credentials-[0-9a-f]{8}$", options: .regularExpression) != nil
}

// Lists the Keychain items' names only: reading attributes never touches the token
// and never shows a Keychain prompt.
func discoverAccounts() -> [String] {
    let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecMatchLimit as String: kSecMatchLimitAll,
        kSecReturnAttributes as String: true,
    ]
    var out: CFTypeRef?
    guard SecItemCopyMatching(query as CFDictionary, &out) == errSecSuccess,
          let items = out as? [[String: Any]] else { return [] }
    let names = Set(items.compactMap { $0[kSecAttrService as String] as? String }.filter(isCredentialService))
    return names.sorted { a, b in
        if a == baseService { return true }
        if b == baseService { return false }
        return a < b
    }
}

// Matches hashed Keychain names back to config folders in your home folder whose
// name starts with ".claude", e.g. ~/.claude-work. Others show as "Login <hash>".
func folderLabels() -> [String: String] {
    var map = [baseService: "~/.claude"]
    let fm = FileManager.default
    let home = fm.homeDirectoryForCurrentUser.path
    for name in (try? fm.contentsOfDirectory(atPath: home)) ?? [] where name.hasPrefix(".claude") {
        let path = (home as NSString).appendingPathComponent(name)
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: path, isDirectory: &isDir), isDir.boolValue else { continue }
        for form in [path, path + "/"] {   // CLAUDE_CONFIG_DIR is hashed exactly as typed
            let digest = SHA256.hash(data: Data(form.precomposedStringWithCanonicalMapping.utf8))
            let hex = digest.map { String(format: "%02x", $0) }.joined().prefix(8)
            map["\(baseService)-\(hex)"] = "~/" + name
        }
    }
    return map
}

func readCredentials(_ service: String) -> [String: Any]? {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/security")
    p.arguments = ["find-generic-password", "-s", service, "-w"]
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

func apiRequest(_ path: String, token: String) -> URLRequest {
    var req = URLRequest(url: URL(string: "https://api.anthropic.com" + path)!, timeoutInterval: 15)
    req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
    req.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")
    req.setValue("application/json", forHTTPHeaderField: "Accept")
    return req
}

// One account's section of the card.
struct AccountCard: Identifiable {
    let id: String              // Keychain service name
    var plan = ""
    var rows: [UsageRow] = []
    var messageTitle: String? = "Loading…"
    var messageText = ""
    var updated: Date?
}

// Reads one account's login and asks for its usage. Calls back on a background queue
// with the card and, when the login could be read, its credentials.
func fetchUsage(_ service: String, done: @escaping (AccountCard, [String: Any]?) -> Void) {
    func fail(_ title: String, _ text: String, plan: String = "", creds: [String: Any]? = nil) {
        done(AccountCard(id: service, plan: plan, messageTitle: title, messageText: text), creds)
    }
    guard let creds = readCredentials(service) else {
        fail("Not logged in",
             "No Claude Code login found in Keychain. Install Claude Code and run `claude` once to log in.")
        return
    }
    guard let token = creds["accessToken"] as? String, !token.isEmpty else {
        fail("No token", "Found the Keychain entry but no access token. Log in to Claude Code again.")
        return
    }
    let plan = (creds["subscriptionType"] as? String) ?? ""
    let expiresAt = (creds["expiresAt"] as? NSNumber)?.doubleValue ?? 0

    URLSession.shared.dataTask(with: apiRequest("/api/oauth/usage", token: token)) { data, resp, err in
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        let nowMs = Date().timeIntervalSince1970 * 1000
        if code == 401 || (expiresAt > 0 && expiresAt < nowMs && code != 200) {
            fail("Login expired",
                 "Run any command in Claude Code with this account to refresh the token; this card picks it up on its next update.",
                 plan: plan, creds: creds)
            return
        }
        if code == 429 {
            fail("Rate limited", "Will try again in \(Int(refreshMinutes)) min.", plan: plan, creds: creds)
            return
        }
        guard code == 200, let data = data,
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else {
            let detail = err?.localizedDescription
                ?? String(data: data ?? Data(), encoding: .utf8).map { String($0.prefix(160)) }
                ?? ""
            fail("Request failed (\(code == 0 ? "no connection" : String(code)))", detail, plan: plan, creds: creds)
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
        done(AccountCard(id: service, plan: plan, rows: rows,
                         messageTitle: rows.isEmpty ? "No usage windows reported" : nil,
                         messageText: "", updated: Date()), creds)
    }.resume()
}

final class Model: ObservableObject {
    @Published var cards: [AccountCard] = []
    @Published var accounts: [String] = []
    // Per Keychain item: "uuid", "plan", "email", "org", "subStatus", "subCreated", "trialEnds",
    // "profiledAt". Saved so names show at once.
    @Published var info: [String: [String: String]] =
        defaults.dictionary(forKey: "accountInfo") as? [String: [String: String]] ?? [:]
    @Published var scale: CGFloat = 1
    @Published var showGrip = true
    var folders: [String: String] = [:]
    var onUpdate: (() -> Void)?
    private var cache: [String: AccountCard] = [:]
    private var profileInFlight: Set<String> = []

    var stacked: Bool {
        get { defaults.bool(forKey: "stackAccounts") }
        set { defaults.set(newValue, forKey: "stackAccounts") }
    }

    // The chosen account, or ~/.claude's (else the first) if that one is gone.
    var selected: String {
        get {
            let saved = defaults.string(forKey: "account") ?? baseService
            if accounts.isEmpty || accounts.contains(saved) { return accounts.isEmpty ? baseService : saved }
            return accounts.contains(baseService) ? baseService : accounts[0]
        }
        set { defaults.set(newValue, forKey: "account") }
    }

    var showNames: Bool { accounts.count > 1 }

    func name(_ s: String) -> String {
        if let e = info[s]?["email"], !e.isEmpty { return e }
        if let f = folders[s] { return f }
        return "Login " + s.dropFirst(baseService.count + 1)
    }

    func menuLabel(_ s: String) -> String {
        var parts = [name(s)]
        let email = info[s]?["email"]
        if let e = email, let org = info[s]?["org"], !org.isEmpty,
           accounts.filter({ info[$0]?["email"] == e }).count > 1 {
            parts.append(org)   // same email in several organizations
        }
        if let p = info[s]?["plan"], !p.isEmpty { parts.append(p.capitalized) }
        if email != nil, let f = folders[s] { parts.append(f) }
        return parts.joined(separator: " · ")
    }

    // Left side of the card's footer: trial end, an unusual status, or the estimated
    // renewal (next monthly anniversary of the subscription's start; the API has no end date).
    func subscriptionNote(_ s: String) -> String? {
        let entry = info[s] ?? [:]
        let now = Date()
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("MMMd")
        if let t = entry["trialEnds"].flatMap(parseDate), t > now {
            return "trial ends " + f.string(from: t)
        }
        if let status = entry["subStatus"], !status.isEmpty, status != "active" {
            return status.replacingOccurrences(of: "_", with: " ")
        }
        guard let start = entry["subCreated"].flatMap(parseDate) else { return nil }
        let cal = Calendar.current
        for n in 1...1200 {   // add whole months to the start date so month-end days clamp correctly
            if let d = cal.date(byAdding: .month, value: n, to: start), d > now {
                return "renews ~" + f.string(from: d)
            }
        }
        return nil
    }

    func discover() {
        accounts = discoverAccounts()
        folders = folderLabels()
    }

    func refresh() {
        discover()
        let targets = stacked && !accounts.isEmpty ? accounts : [selected]
        cards = targets.map { cache[$0] ?? AccountCard(id: $0) }
        onUpdate?()
        for service in targets {
            DispatchQueue.global(qos: .utility).async {
                fetchUsage(service) { card, creds in
                    DispatchQueue.main.async {
                        self.cache[service] = card
                        if let i = self.cards.firstIndex(where: { $0.id == service }) { self.cards[i] = card }
                        if let creds = creds { self.remember(service, creds) }
                        self.onUpdate?()
                    }
                }
            }
        }
    }

    // Reads plan and account details for accounts the menu has no name for yet.
    func loadMissingInfo() {
        for service in accounts where info[service] == nil {
            DispatchQueue.global(qos: .utility).async {
                guard let creds = readCredentials(service) else { return }
                DispatchQueue.main.async { self.remember(service, creds) }
            }
        }
    }

    // Main queue only.
    private func remember(_ service: String, _ creds: [String: Any]) {
        let uuid = (creds["accountUuid"] as? String) ?? ""
        var entry = info[service] ?? [:]
        if entry["uuid"] != uuid {          // a different account logged in to this folder
            entry["email"] = nil
            entry["org"] = nil
        }
        entry["uuid"] = uuid
        entry["plan"] = (creds["subscriptionType"] as? String) ?? ""
        info[service] = entry
        defaults.set(info, forKey: "accountInfo")
        let profiledAt = Double(entry["profiledAt"] ?? "") ?? 0
        let stale = Date().timeIntervalSince1970 - profiledAt > profileRefreshHours * 3600
        if entry["email"] == nil || stale, let token = creds["accessToken"] as? String, !token.isEmpty {
            fetchProfile(service, token: token)
        }
    }

    // Asks for the account's email, organization and subscription details; the result is
    // saved and asked for again every few hours.
    private func fetchProfile(_ service: String, token: String) {
        guard !profileInFlight.contains(service) else { return }
        profileInFlight.insert(service)
        URLSession.shared.dataTask(with: apiRequest("/api/oauth/profile", token: token)) { data, resp, _ in
            let ok = (resp as? HTTPURLResponse)?.statusCode == 200
            let obj = ok ? data.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } : nil
            let email = (obj?["account"] as? [String: Any])?["email"] as? String
            let orgObj = obj?["organization"] as? [String: Any]
            DispatchQueue.main.async {
                self.profileInFlight.remove(service)
                guard let email = email, var entry = self.info[service] else { return }
                entry["email"] = email
                entry["org"] = orgObj?["name"] as? String ?? ""
                entry["subStatus"] = orgObj?["subscription_status"] as? String ?? ""
                entry["subCreated"] = orgObj?["subscription_created_at"] as? String ?? ""
                entry["trialEnds"] = orgObj?["claude_code_trial_ends_at"] as? String ?? ""
                entry["profiledAt"] = String(Date().timeIntervalSince1970)
                self.info[service] = entry
                defaults.set(self.info, forKey: "accountInfo")
                self.onUpdate?()
            }
        }.resume()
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

struct AccountSection: View {
    let card: AccountCard
    let s: CGFloat
    var body: some View {
        if let title = card.messageTitle {
            VStack(alignment: .leading, spacing: 0) {
                Text(title).fontWeight(.medium).padding(.bottom, 4 * s)
                if !card.messageText.isEmpty {
                    Text(card.messageText).opacity(0.7).fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.bottom, 10 * s)
        } else {
            ForEach(card.rows) { RowView(row: $0, s: s) }
        }
    }
}

struct CardView: View {
    @ObservedObject var model: Model
    var body: some View {
        let s = model.scale
        let stacked = model.cards.count > 1
        let single = stacked ? nil : model.cards.first
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                (Text("✳").foregroundColor(Color(red: 0.85, green: 0.47, blue: 0.34)) + Text(" Claude usage"))
                    .font(.system(size: 13 * s, weight: .semibold))
                Spacer()
                if let c = single, !c.plan.isEmpty {
                    Text(c.plan.uppercased()).font(.system(size: 10 * s)).opacity(0.6)
                }
            }
            .padding(.bottom, (single != nil && model.showNames ? 2 : 10) * s)

            if let c = single, model.showNames {
                Text(model.name(c.id))
                    .font(.system(size: 10 * s)).opacity(0.6)
                    .lineLimit(1).truncationMode(.middle)
                    .padding(.bottom, 10 * s)
            }

            ForEach(Array(model.cards.enumerated()), id: \.element.id) { i, c in
                if stacked {
                    if i > 0 {
                        Rectangle().fill(Color.white.opacity(0.1)).frame(height: 1).padding(.bottom, 10 * s)
                    }
                    HStack(alignment: .firstTextBaseline) {
                        Text(model.name(c.id)).fontWeight(.semibold)
                            .lineLimit(1).truncationMode(.middle)
                        Spacer()
                        if !c.plan.isEmpty {
                            Text(c.plan.uppercased()).font(.system(size: 10 * s)).opacity(0.6)
                        }
                    }
                    .padding(.bottom, 8 * s)
                }
                AccountSection(card: c, s: s)
                if stacked, let note = model.subscriptionNote(c.id) {
                    Text(note).font(.system(size: 10 * s)).opacity(0.4).padding(.bottom, 10 * s)
                }
            }

            let note = single.flatMap { model.subscriptionNote($0.id) }
            let updated = model.cards.compactMap({ $0.updated }).max()
            if note != nil || updated != nil {
                HStack {
                    if let note = note { Text(note) }
                    Spacer()
                    if let u = updated {
                        Text("updated " + DateFormatter.localizedString(from: u, dateStyle: .none, timeStyle: .short))
                    }
                }
                .font(.system(size: 10 * s)).opacity(0.4)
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

// ---- Card window ----------------------------------------------------------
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

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate {
    let model = Model()
    var panel: NSPanel!
    var hosting: NSHostingView<CardView>!
    var dragView: DragView!
    var statusItem: NSStatusItem!
    var toggleItem: NSMenuItem!
    var lockItem: NSMenuItem!
    var loginItem: NSMenuItem!
    var accountMenu: NSMenu!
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
        let accountItem = NSMenuItem(title: "Account", action: nil, keyEquivalent: "")
        accountMenu = NSMenu()
        accountMenu.delegate = self
        accountItem.submenu = accountMenu
        menu.addItem(accountItem)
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
        menu.addItem(NSMenuItem(title: "Help on GitHub…", action: #selector(openHelp), keyEquivalent: ""))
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

    // Account submenu, rebuilt each time it opens so new logins show up.
    func menuNeedsUpdate(_ menu: NSMenu) {
        guard menu === accountMenu else { return }
        model.discover()
        model.loadMissingInfo()
        menu.removeAllItems()
        if model.accounts.isEmpty {
            let none = NSMenuItem(title: "No Claude Code logins found", action: nil, keyEquivalent: "")
            none.isEnabled = false
            menu.addItem(none)
        }
        for service in model.accounts {
            let item = NSMenuItem(title: model.menuLabel(service), action: #selector(chooseAccount(_:)), keyEquivalent: "")
            item.representedObject = service
            item.target = self
            item.state = (model.stacked || service == model.selected) ? .on : .off
            menu.addItem(item)
        }
        menu.addItem(.separator())
        let all = NSMenuItem(title: "Show all accounts", action: #selector(toggleStacked), keyEquivalent: "")
        all.target = self
        all.state = model.stacked ? .on : .off
        menu.addItem(all)
        menu.addItem(.separator())
        let add = NSMenuItem(title: "How to add an account…", action: #selector(showAddAccountHelp), keyEquivalent: "")
        add.target = self
        menu.addItem(add)
    }

    @objc func chooseAccount(_ sender: NSMenuItem) {
        guard let service = sender.representedObject as? String else { return }
        model.selected = service
        model.stacked = false
        model.refresh()
    }

    @objc func toggleStacked() {
        model.stacked.toggle()
        model.refresh()
    }

    @objc func showAddAccountHelp() {
        let command = "CLAUDE_CONFIG_DIR=~/.claude-work claude"
        let alert = NSAlert()
        alert.messageText = "Add another account"
        alert.informativeText = """
            Claude Usage lists every account you are logged in to with Claude Code. \
            Claude Code keeps one login per config folder, so log in to the other account \
            from a second folder:

            \(command)

            Then run /login inside it. The account appears in this menu next time you open it. \
            Name the folder ~/.claude-something so this menu can show its folder name.
            """
        alert.addButton(withTitle: "Copy Command")
        alert.addButton(withTitle: "Close")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(command, forType: .string)
        }
    }

    @objc func openHelp() { NSWorkspace.shared.open(repoURL) }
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
