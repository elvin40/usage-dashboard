import SwiftUI
import WebKit
import JavaScriptCore

// The scripts ship inside the app. The working copies are in Application Support, so a downloaded app finds them and the user can edit them.
let root: URL = {
    let fm = FileManager.default
    let r = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Usage Dashboard")
    let to = r.appendingPathComponent("tools"); try? fm.createDirectory(at: to, withIntermediateDirectories: true)
    func date(_ u: URL) -> Date { (try? u.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast }
    for f in (try? fm.contentsOfDirectory(at: Bundle.main.resourceURL!.appendingPathComponent("tools"), includingPropertiesForKeys: nil)) ?? [] {
        let d = to.appendingPathComponent(f.lastPathComponent)
        if date(f) > date(d) { try? fm.removeItem(at: d); try? fm.copyItem(at: f, to: d) } // ponytail: a newer shipped script replaces an edited copy
    }
    return r
}()
let cacheURL = root.appendingPathComponent("cache.json")

struct Item: Codable { var label: String; var used: Double?; var detail: String; var ends: String?; var credit: Bool
    var left: Double?; var icon: String?; var tile: String?; var long: Bool? // long = weekly or longer
    var end: Date? { ends.flatMap { s in
        let f = ISO8601DateFormatter(); if let d = f.date(from: s) { return d }
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]; return f.date(from: s) } } }
struct Saved: Codable { var items: [Item] = []; var updated: Date? }
struct Closed: Encodable { let service: String, label: String, used: Double?, detail: String, ends: String, read: Date? }
// The last reading of each limit whose reset passed; `new` still showing the same reset means the page is not updated yet
func closed(_ id: String, _ old: Saved, _ new: [Item], _ now: Date = .now) -> [Closed] {
    old.items.compactMap { i in
        guard let e = i.end, e <= now, i.used != nil, !new.contains(where: { $0.label == i.label && $0.ends == i.ends }) else { return nil }
        return Closed(service: id, label: i.label, used: i.used, detail: i.detail, ends: i.ends!, read: old.updated)
    }
}
func record(_ rows: [Closed]) throws { // one JSON line per closed limit
    guard !rows.isEmpty else { return }
    let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601; e.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    let u = root.appendingPathComponent("history.jsonl")
    if !FileManager.default.fileExists(atPath: u.path) { FileManager.default.createFile(atPath: u.path, contents: nil) }
    let h = try FileHandle(forWritingTo: u); defer { try? h.close() }
    try h.seekToEnd()
    for r in rows { try h.write(contentsOf: e.encode(r) + Data("\n".utf8)) }
}
struct Tool: Identifiable { let id: String, file: URL, name: String, link: URL?, urls: String?, cmd: String?, hours: Double, type: String, body: String }
struct Status: Encodable { struct Service: Encodable { let id: String, name: String, type: String, link: URL?, hours: Double, updated: Date?, error: String?, items: [Item] }
    let written: Date, services: [Service] } // for agents; the `usage` command reads it
struct Fail: LocalizedError { let msg: String; var errorDescription: String? { msg } }
let signinNeeded = "Sign in needed"

func loadTools() -> [Tool] {
    let fs = (try? FileManager.default.contentsOfDirectory(at: root.appendingPathComponent("tools"), includingPropertiesForKeys: nil)) ?? []
    // A tool with both versions uses JavaScript, unless Python is chosen in Services
    let skip = UserDefaults.standard.bool(forKey: "python") ? "js" : "py", other = skip == "js" ? "py" : "js"
    let names = Set(fs.map(\.lastPathComponent))
    return fs.filter { ["py", "js"].contains($0.pathExtension) && !($0.pathExtension == skip && names.contains("\($0.deletingPathExtension().lastPathComponent).\(other)")) }.sorted { $0.lastPathComponent < $1.lastPathComponent }.compactMap { f in
        guard let s = try? String(contentsOf: f, encoding: .utf8) else { return nil }
        func head(_ k: String) -> String? {
            s.split(separator: "\n").prefix(6).compactMap { l in l.range(of: "\(k): ").map { String(l[$0.upperBound...]) } }.first }
        let id = f.deletingPathExtension().lastPathComponent
        return Tool(id: id, file: f, name: head("name") ?? id, link: head("link").flatMap(URL.init), urls: head("urls"), cmd: head("cmd"), hours: head("hours").flatMap(Double.init) ?? 0, type: head("type") ?? "tokens", body: s)
    }
}

func shell(_ cmd: String, _ args: [String] = []) async throws -> String {
    try await Task.detached {
        let p = Process() // output goes to files: a pipe stays open while a stalled child lives, and the read never ends
        let outURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let errURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        for u in [outURL, errURL] { FileManager.default.createFile(atPath: u.path, contents: nil) }
        defer { for u in [outURL, errURL] { try? FileManager.default.removeItem(at: u) } }
        p.executableURL = URL(fileURLWithPath: "/bin/sh"); p.arguments = ["-c", "set -o pipefail; " + cmd, "sh"] + args
        p.currentDirectoryURL = root
        var env = ProcessInfo.processInfo.environment; let h = NSHomeDirectory()
        env["PATH"] = "\(h)/.local/bin:/opt/homebrew/bin:/usr/local/bin:\(h)/google-cloud-sdk/bin:/usr/bin:/bin:/usr/sbin:/sbin"
        p.environment = env; p.standardOutput = try FileHandle(forWritingTo: outURL); p.standardError = try FileHandle(forWritingTo: errURL)
        p.standardInput = FileHandle.nullDevice
        try p.run()
        // ponytail: stops the shell and its direct children only; a deeper stalled process stays until it ends
        let kill = DispatchWorkItem { _ = try? Process.run(URL(fileURLWithPath: "/usr/bin/pkill"), arguments: ["-P", "\(p.processIdentifier)"]); p.terminate() }
        DispatchQueue.global().asyncAfter(deadline: .now() + 60, execute: kill)
        p.waitUntilExit(); kill.cancel()
        let d = (try? Data(contentsOf: outURL)) ?? Data()
        guard p.terminationStatus == 0, !d.isEmpty else {
            let e = (try? String(contentsOf: errURL, encoding: .utf8)) ?? ""
            throw Fail(msg: e.isEmpty ? (p.terminationStatus == 0 ? "Command returned nothing" : "Command failed or timed out") : String(e.suffix(250))) }
        return String(decoding: d, as: UTF8.self)
    }.value
}

func runJS(_ body: String, _ out: String) throws -> [Item] {
    let c = JSContext()!
    c.setObject(out, forKeyedSubscript: "out" as NSString)
    let r = c.evaluateScript("JSON.stringify((() => {\n\(body)\n})())")
    if let e = c.exception { throw Fail(msg: e.objectForKeyedSubscript("message")?.toString() ?? "Script error") }
    return try JSONDecoder().decode([Item].self, from: Data((r?.toString() ?? "").utf8))
}

@MainActor func makeWeb() -> WKWebView {
    let c = WKWebViewConfiguration()
    c.websiteDataStore = .default()
    c.applicationNameForUserAgent = "Version/26.0 Safari/605.1.15"
    c.preferences.inactiveSchedulingPolicy = .none
    return WKWebView(frame: .init(x: 0, y: 0, width: 1300, height: 900), configuration: c)
}

@MainActor func scrape(_ t: Tool, _ url: URL) async throws -> [Item] {
    let w = makeWeb(); w.load(URLRequest(url: url))
    var last = "The page did not show usage data"
    let stop = Date.now.addingTimeInterval(100) // Google Cloud loads slowly
    while Date.now < stop {
        try await Task.sleep(for: .seconds(1))
        let u = w.url?.absoluteString ?? ""
        if u.contains("accounts.google.com") || u.contains("/auth/login") { throw Fail(msg: signinNeeded) }
        if w.isLoading && w.estimatedProgress < 0.5 { continue }
        do {
            let r = try await w.callAsyncJavaScript("const f = async () => {\n\(t.body)\n}; const r = await f(); return r == null ? null : JSON.stringify(r);",
                                                    contentWorld: .page)
            guard let s = r as? String else { continue }
            if s == "\"signin\"" { throw Fail(msg: signinNeeded) }
            return try JSONDecoder().decode([Item].self, from: Data(s.utf8))
        } catch let e as Fail { throw e }
        catch { last = ((error as NSError).userInfo["WKJavaScriptExceptionMessage"] as? String) ?? error.localizedDescription }
    }
    throw Fail(msg: "\(last) (page: \(w.title ?? "none"), \(w.url?.host ?? ""))")
}

@MainActor final class Store: ObservableObject {
    @Published var tools: [Tool] = []
    @Published var saved: [String: Saved] = [:]
    @Published var errors: [String: String] = [:]
    @Published var busy: Set<String> = []
    @Published var off = Set(UserDefaults.standard.stringArray(forKey: "off") ?? []) { didSet { UserDefaults.standard.set(Array(off), forKey: "off") } }
    var timer: Timer?
    var login: Login?
    init() {
        if let d = try? Data(contentsOf: cacheURL), let s = try? JSONDecoder().decode([String: Saved].self, from: d) { saved = s }
        refresh()
        timer = .scheduledTimer(withTimeInterval: 3600, repeats: true) { _ in Task { @MainActor in self.refresh() } }
    }
    func refresh(force: Bool = false) { tools = loadTools(); for t in tools where !off.contains(t.id) {
        if !force, errors[t.id] == nil, let u = saved[t.id]?.updated, -u.timeIntervalSinceNow < t.hours * 3600 { continue }
        Task { await update(t) } } }
    func toggle(_ t: Tool, _ on: Bool) { if on { off.remove(t.id); Task { await update(t) } } else { off.insert(t.id); errors[t.id] = nil; writeStatus() } }
    func writeStatus() {
        let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601; e.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let on = tools.filter { !off.contains($0.id) }.map { Status.Service(id: $0.id, name: $0.name, type: $0.type, link: $0.link, hours: $0.hours,
            updated: saved[$0.id]?.updated, error: errors[$0.id], items: saved[$0.id]?.items ?? []) }
        try? e.encode(Status(written: .now, services: on)).write(to: root.appendingPathComponent("status.json"), options: .atomic)
    }
    func update(_ t: Tool) async {
        guard busy.insert(t.id).inserted else { return }
        defer { busy.remove(t.id); writeStatus() }
        do {
            var items: [Item] = []
            if t.file.pathExtension == "py" {
                items = try JSONDecoder().decode([Item].self, from: Data(try await shell("exec python3 \"$1\"", [t.file.path]).utf8))
            } else if let c = t.cmd {
                items = try runJS(t.body, try await shell(c))
            } else {
                var urls = [t.link].compactMap { $0 }
                if let c = t.urls {
                    var o = try? await shell(c)
                    if o == nil { try await Task.sleep(for: .seconds(5)); o = try await shell(c) } // gcloud fails now and then
                    urls = o!.split(separator: "\n").compactMap { URL(string: String($0)) }
                }
                if urls.isEmpty { throw Fail(msg: "No page to read. Check the network or run: gcloud auth login") }
                for u in urls { // one at a time: four Google Cloud pages together time out on a slow network
                    do { items += try await scrape(t, u) }
                    catch let e as Fail where e.msg == signinNeeded { throw e }
                    catch { items += try await scrape(t, u) }
                    print(t.id, "page done,", items.count, "items"); fflush(stdout)
                }
            }
            // ponytail: a missing total = the highest count seen; it stays too high if the plan's limit drops
            var peaks = UserDefaults.standard.dictionary(forKey: "peaks") as? [String: Double] ?? [:]
            for n in items.indices where items[n].used == nil {
                guard let l = items[n].left else { continue }
                let k = "\(t.id)/\(items[n].label)", m = max(l, peaks[k] ?? 0)
                peaks[k] = m; items[n].used = m > 0 ? 100 * (1 - l / m) : 100
            }
            UserDefaults.standard.set(peaks, forKey: "peaks")
            if let o = saved[t.id] { try record(closed(t.id, o, items)) }
            saved[t.id] = Saved(items: items, updated: .now); errors[t.id] = nil
            try JSONEncoder().encode(saved).write(to: cacheURL, options: .atomic)
        } catch { errors[t.id] = error.localizedDescription }
        print(t.id, errors[t.id] ?? "ok", saved[t.id]?.items.map { "\($0.label): \($0.detail) \($0.ends ?? "")" } ?? []); fflush(stdout)
    }
    func signIn(_ t: Tool) {
        guard let u = t.link else { return }
        login = Login(u, t.name) { [weak self] in self?.login = nil; self?.refresh() }
    }
}

@MainActor final class Login: NSObject, NSWindowDelegate, WKUIDelegate {
    let win: NSWindow, web = makeWeb(), done: () -> Void
    init(_ u: URL, _ name: String, _ done: @escaping () -> Void) {
        self.done = done
        win = NSWindow(contentRect: .init(x: 0, y: 0, width: 1000, height: 760), styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        super.init()
        win.isReleasedWhenClosed = false; win.title = "Sign in to \(name), then close this window"
        win.contentView = web; win.delegate = self; web.uiDelegate = self
        web.load(URLRequest(url: u)); win.center(); win.makeKeyAndOrderFront(nil)
    }
    var popups: [NSWindow] = []
    func windowWillClose(_ n: Notification) {
        if n.object as? NSWindow === win { popups.forEach { $0.close() }; done() }
    }
    // A real second window: Google sign-in sends its result back to the page that opened it
    func webView(_ w: WKWebView, createWebViewWith c: WKWebViewConfiguration, for a: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        let v = WKWebView(frame: .init(x: 0, y: 0, width: 560, height: 680), configuration: c); v.uiDelegate = self
        let p = NSWindow(contentRect: v.frame, styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        p.isReleasedWhenClosed = false; p.title = win.title; p.contentView = v; p.center(); p.makeKeyAndOrderFront(nil)
        popups.append(p); return v }
    func webViewDidClose(_ w: WKWebView) { if w !== web { w.window?.close() } }
}

struct Entry: Identifiable {
    let id: String, tool: String, type: String, old: Bool, i: Item
    var left: Double? { i.used.map { max(0, min(100, 100 - $0)) } }
    var tone: Color { (i.end?.timeIntervalSinceNow ?? .infinity) < 86400 ? .alarm : .warn } // red within 24 hours, else yellow
    var urgent: Bool { // unused and lost soon: weekly or longer resets within 24 hours, other credits within 7 days
        guard let t = i.end?.timeIntervalSinceNow, (left ?? 100) > 10 else { return false }
        return i.long == true ? t < 86400 : i.credit && t < 7 * 86400
    }
    var when: String {
        guard let e = i.end else { return "No end date" }
        if e < .now { return "Reset time passed" }
        return "\(i.credit ? "Use" : "Resets") \(i.credit ? "within " + e.formatted(.relative(presentation: .numeric)).replacingOccurrences(of: "in ", with: "") : e.formatted(.relative(presentation: .numeric)))"
    }
    func value(_ raw: Bool) -> String { raw || left == nil ? i.detail : "\(Int(left!.rounded()))% left" }
    var short: String {
        guard let e = i.end else { return "No end date" }
        return e < .now ? "Reset time passed" : e.formatted(.relative(presentation: .numeric)).replacingOccurrences(of: "in ", with: "")
    }
    var date: String { i.end?.formatted(date: .abbreviated, time: .shortened) ?? "" }
}

extension Color {
    static func pair(_ l: UInt32, _ d: UInt32) -> Color {
        func c(_ h: UInt32) -> NSColor { NSColor(srgbRed: CGFloat(h >> 16 & 255) / 255, green: CGFloat(h >> 8 & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: 1) }
        return Color(nsColor: NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? c(d) : c(l) })
    }
    static let page = pair(0xF3F7FC, 0x0C1524), panel = pair(0xFFFFFF, 0x15233A), track = pair(0xDCE7F5, 0x243651)
    static let brand = pair(0x2563EB, 0x60A5FA), ink = pair(0x0F2440, 0xE8F0FB), soft = pair(0x5B708C, 0x93A8C4), warn = pair(0xB45309, 0xFBBF24), alarm = pair(0xDC2626, 0xEF4444)
}

struct Meter: View {
    let v: Double
    var body: some View {
        GeometryReader { g in ZStack(alignment: .leading) {
            Capsule().fill(Color.track)
            Capsule().fill(Color.brand).frame(width: g.size.width * v / 100)
        } }.frame(height: 6)
    }
}
struct When: View {
    let e: Entry
    var body: some View {
        Text(e.old ? "Old data. \(e.when)" : e.when).font(.caption).foregroundStyle(e.urgent ? e.tone : e.old ? Color.warn : .soft).help(e.date)
    }
}

struct ToolGroup: Identifiable {
    let id: String, es: [Entry]
    var tool: String { es[0].tool }
    var sameEnd: Bool { Set(es.map { "\($0.when)\($0.urgent)" }).count == 1 }
}
func grouped(_ es: [Entry]) -> [ToolGroup] {
    var ids: [String] = []
    for e in es where !ids.contains(e.tool) { ids.append(e.tool) }
    return ids.map { t in ToolGroup(id: t, es: es.filter { $0.tool == t }) }
}
let shades: [Color] = [.brand, .pair(0x38BDF8, 0x22D3EE), .pair(0x6366F1, 0xA5B4FC), .pair(0x0E7490, 0x2DD4BF)]

struct Value: View {
    let e: Entry, raw: Bool, size: CGFloat
    var body: some View {
        let p = e.value(raw).split(separator: " ", maxSplits: 1).map(String.init)
        ViewThatFits(in: .horizontal) { // no room: drop "left" first, then "of $100.00"
            row(p)
            if p.last!.hasPrefix("of "), p.last!.hasSuffix(" left") { row([p[0], String(p.last!.dropLast(5))]) }
            row([p[0], p.last!.hasSuffix("left") ? "left" : ""])
            row([p[0]])
        }.help(e.i.detail)
    }
    func row(_ p: [String]) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Text(p[0]).font(.system(size: size, weight: .bold, design: .rounded)).monospacedDigit().layoutPriority(1)
            if p.count > 1 { Text(p[1]).font(.caption).foregroundStyle(Color.soft) }
        }.lineLimit(1)
    }
}
struct Tile<C: View>: View {
    let g: ToolGroup
    @ViewBuilder let content: C
    @EnvironmentObject var s: Store
    var offers: [Entry] {
        s.off.contains("offers") ? [] : (s.saved["offers"]?.items ?? []).filter { $0.tile == g.tool && ($0.end ?? .distantFuture) > .now }
            .map { Entry(id: $0.label, tool: g.tool, type: "", old: false, i: $0) }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(g.tool).font(.headline)
                Spacer()
                ForEach(offers) { o in
                    Label("\(o.i.label), \(o.short)", systemImage: "gift").font(.caption).lineLimit(1)
                        .foregroundStyle(o.urgent ? o.tone : .brand).padding(.horizontal, 7).padding(.vertical, 3)
                        .background((o.urgent ? o.tone : .brand).opacity(0.14), in: .capsule).help("Offer ends \(o.date)")
                }
            }.frame(height: 18)
            content
            Spacer(minLength: 0)
            if g.sameEnd && g.es.count < 3 { When(e: g.es[0]) }
        }
        .padding(18).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.panel, in: .rect(cornerRadius: 16))
        .overlay { if let e = g.es.first(where: \.urgent) { RoundedRectangle(cornerRadius: 16).strokeBorder(e.tone, lineWidth: 2) } } // sorted by date, so the first is the most urgent
    }
}
struct Uniform<C: View>: View { // equal heights; a tile with many limits is two columns wide
    let gs: [ToolGroup], wideOver: Int, height: CGFloat
    @ViewBuilder let tile: (ToolGroup) -> C
    @State var width: CGFloat = 850
    var n: Int { max(1, Int((width + 14) / 284)) }
    func span(_ g: ToolGroup) -> Int { g.es.count > wideOver ? min(2, n) : 1 }
    var rows: [[ToolGroup]] {
        var rest = gs, out: [[ToolGroup]] = []
        while !rest.isEmpty {
            var free = n, row: [ToolGroup] = []
            for g in rest where span(g) <= free { row.append(g); free -= span(g) }
            rest.removeAll { g in row.contains { $0.id == g.id } }
            out.append(row)
        }
        return out
    }
    var body: some View {
        let w = (width - 14 * CGFloat(n - 1)) / CGFloat(n)
        VStack(alignment: .leading, spacing: 14) {
            ForEach(rows, id: \.first!.id) { row in
                HStack(spacing: 14) { ForEach(row) { g in tile(g).frame(width: w * CGFloat(span(g)) + 14 * CGFloat(span(g) - 1), height: height) } }
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }
}
struct Cards: View {
    let es: [Entry], raw: Bool
    var body: some View {
        Uniform(gs: grouped(es), wideOver: 2, height: 208) { g in
                Tile(g: g) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 22, alignment: .top), count: g.es.count > 2 ? 3 : 1), spacing: 14) { ForEach(g.es) { e in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(alignment: .firstTextBaseline) {
                                Value(e: e, raw: raw, size: 26)
                                Spacer()
                                Text(e.i.label).font(.caption).foregroundStyle(Color.soft).lineLimit(1).help(e.i.label)
                            }
                            if let l = e.left { Meter(v: l) }
                            if !g.sameEnd || g.es.count > 2 { When(e: e) }
                        }
                    } }
                }
        }
    }
}

struct MiniRings: View {
    let es: [Entry], raw: Bool
    var body: some View {
        HStack(alignment: .top, spacing: 4) {
            ForEach(es) { e in
                VStack(spacing: 2) {
                    ZStack {
                        Circle().inset(by: 2.5).stroke(Color.track, lineWidth: 5)
                        if let l = e.left {
                            Circle().inset(by: 2.5).trim(from: 0, to: l / 100).stroke(Color.brand, style: .init(lineWidth: 5, lineCap: .round)).rotationEffect(.degrees(-90))
                        }
                        Image(systemName: e.i.icon ?? (e.type == "compute" ? "cpu" : "text.bubble")).foregroundStyle(Color.soft)
                    }.frame(width: 50, height: 50).padding(.bottom, 3)
                    Text(e.value(raw).split(separator: " ").first.map(String.init) ?? "").font(.system(size: 22, weight: .bold, design: .rounded)).lineLimit(1).minimumScaleFactor(0.7)
                    Text(e.i.label).font(.caption).lineLimit(1)
                    Text(e.short).font(.caption).foregroundStyle(e.urgent ? e.tone : e.old ? Color.warn : .soft).lineLimit(1)
                }.frame(maxWidth: .infinity).help("\(e.i.label): \(e.i.detail). \(e.when), \(e.date)")
            }
        }
    }
}

struct Rings: View {
    let es: [Entry], raw: Bool
    var body: some View {
        Uniform(gs: grouped(es), wideOver: 4, height: 218) { g in
                Tile(g: g) {
                    if g.es.count > 2 { MiniRings(es: g.es, raw: raw) } else { HStack(spacing: 18) {
                        ZStack {
                            ForEach(Array(g.es.enumerated()), id: \.offset) { n, e in
                                Circle().inset(by: CGFloat(n) * 11 + 4).stroke(Color.track, lineWidth: 8)
                                if let l = e.left {
                                    Circle().inset(by: CGFloat(n) * 11 + 4).trim(from: 0, to: l / 100)
                                        .stroke(shades[n], style: .init(lineWidth: 8, lineCap: .round)).rotationEffect(.degrees(-90))
                                }
                            }
                            Image(systemName: g.es[0].type == "compute" ? "cpu" : "text.bubble").foregroundStyle(Color.soft)
                        }.frame(width: 104, height: 104)
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(Array(g.es.enumerated()), id: \.offset) { n, e in
                                VStack(alignment: .leading, spacing: 1) {
                                    Value(e: e, raw: raw, size: 28)
                                    HStack(spacing: 5) {
                                        Circle().fill(shades[n % 4]).frame(width: 7)
                                        Text(e.i.label).font(.caption).foregroundStyle(Color.soft).lineLimit(1).help(e.i.label)
                                    }
                                    if !g.sameEnd { When(e: e) }
                                }
                            }
                        }.fixedSize(horizontal: false, vertical: true)
                    } }
                }
        }
    }
}

struct Timeline: View {
    let es: [Entry], raw: Bool
    var groups: [(String, [Entry])] {
        let g = Dictionary(grouping: es) { e -> Int in
            guard let d = e.i.end?.timeIntervalSinceNow else { return 4 }
            return d < 86400 ? 0 : d < 7 * 86400 ? 1 : d < 31 * 86400 ? 2 : 3 }
        return ["Next 24 hours", "Next 7 days", "Next 31 days", "Later", "No end date"].enumerated().compactMap { n, t in g[n].map { (t, $0) } }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            ForEach(groups, id: \.0) { name, list in
                VStack(alignment: .leading, spacing: 0) {
                    Text(name).font(.headline).foregroundStyle(Color.brand).padding(.bottom, 4)
                    ForEach(grouped(list)) { g in
                        HStack(alignment: .top, spacing: 14) {
                            Text(g.tool).fontWeight(.semibold).frame(width: 100, height: 40, alignment: .leading)
                            VStack(spacing: 10) {
                                ForEach(g.es) { e in
                                    HStack(spacing: 14) {
                                        Text(e.i.label).foregroundStyle(Color.soft).lineLimit(1).frame(width: 130, alignment: .leading)
                                        if let l = e.left { Meter(v: l) } else { Spacer() }
                                        VStack(alignment: .trailing, spacing: 2) { Value(e: e, raw: raw, size: 20); When(e: e) }.frame(width: 140, alignment: .trailing)
                                    }.frame(minHeight: 40)
                                }
                            }
                        }.padding(.vertical, 10)
                        Divider()
                    }
                }
            }
        }
    }
}

struct Services: View {
    @EnvironmentObject var s: Store
    @AppStorage("python") var python = false
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(s.tools) { t in
                HStack {
                    Circle().fill(s.errors[t.id] != nil ? Color.warn : .brand).frame(width: 8)
                    if let l = t.link { Link(t.name, destination: l) } else { Text(t.name) }
                    Spacer()
                    if s.off.contains(t.id) { EmptyView() }
                    else if s.busy.contains(t.id) { ProgressView().controlSize(.small) }
                    else if s.errors[t.id] == signinNeeded { Button("Sign in") { s.signIn(t) } }
                    else if let e = s.errors[t.id] { Text(e).font(.caption).foregroundStyle(Color.warn).lineLimit(3).help(e) }
                    else if let u = s.saved[t.id]?.updated { Text("Updated \(u.formatted(.relative(presentation: .numeric)))").font(.caption).foregroundStyle(Color.soft) }
                    Toggle(t.name, isOn: Binding(get: { !s.off.contains(t.id) }, set: { s.toggle(t, $0) })).toggleStyle(.switch).controlSize(.mini).labelsHidden()
                }
            }
            Divider()
            Picker("Scripts", selection: $python) { Text("JavaScript").tag(false); Text("Python").tag(true) }
                .pickerStyle(.segmented).onChange(of: python) { s.refresh() }
                .help("Modal, Kaggle, and Claude have both versions")
            Button("Open tools folder") { NSWorkspace.shared.open(root.appendingPathComponent("tools")) }
        }.padding(18).frame(width: 380)
    }
}

struct ContentView: View {
    @EnvironmentObject var s: Store
    @AppStorage("view") var view = "all"
    @AppStorage("layout") var layout = "rings"
    @AppStorage("raw") var raw = true
    @State var services = false
    @AppStorage("theme") var theme = "system"
    var entries: [Entry] {
        var out: [Entry] = []
        for t in s.tools where !s.off.contains(t.id) && (view == "all" || t.type == view) {
            for (n, i) in (s.saved[t.id]?.items ?? []).enumerated() where i.tile == nil && (!i.credit || (i.used ?? 0) < 100) {
                out.append(Entry(id: "\(t.id)-\(n)", tool: t.name, type: t.type, old: s.errors[t.id] != nil, i: i))
            }
        }
        return out.enumerated().sorted { ($0.element.i.end ?? .distantFuture, $0.offset) < ($1.element.i.end ?? .distantFuture, $1.offset) }.map(\.element)
    }
    var body: some View {
        VStack(spacing: 0) {
            Picker("Show", selection: $view) { Text("All").tag("all"); Text("Compute").tag("compute"); Text("Tokens").tag("tokens") }
                .pickerStyle(.segmented).labelsHidden().frame(width: 240)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 22).padding(.top, 10).padding(.bottom, 8)
            ScrollView {
                TimelineView(.everyMinute) { now in Group { // redraw each minute, or the countdowns go stale
                    if entries.isEmpty { Text("No data yet. Open Services to sign in.").foregroundStyle(Color.soft).padding(60) }
                    else if layout == "cards" { Cards(es: entries, raw: raw) }
                    else if layout == "timeline" { Timeline(es: entries, raw: raw) }
                    else { Rings(es: entries, raw: raw) }
                }.id(now.date).padding(.horizontal, 22).padding(.top, 8).padding(.bottom, 22) }
            }
        }
        .foregroundStyle(Color.ink).background(Color.page).tint(.brand)
        .preferredColorScheme(theme == "light" ? .light : theme == "dark" ? .dark : nil)
        .toolbarBackground(Color.page, for: .windowToolbar)
        .toolbar {
            ToolbarItem { Picker("Numbers", selection: $raw) { Text("%").tag(false); Text("Raw").tag(true) }.pickerStyle(.segmented).help("Percentages or raw amounts") }
            ToolbarItem {
                Picker("Layout", selection: $layout) {
                    Image(systemName: "square.grid.2x2").accessibilityLabel("Cards").help("Cards").tag("cards")
                    Image(systemName: "circle.circle").accessibilityLabel("Rings").help("Rings").tag("rings")
                    Image(systemName: "list.bullet").accessibilityLabel("Timeline").help("Timeline").tag("timeline")
                }.pickerStyle(.segmented).help("Cards, rings, or timeline")
            }
            ToolbarItemGroup {
            Menu("Appearance", systemImage: "circle.lefthalf.filled") {
                Picker("Appearance", selection: $theme) { Text("Match system").tag("system"); Text("Light").tag("light"); Text("Dark").tag("dark") }.pickerStyle(.inline)
            }.help("Light or dark")
            Button("Services", systemImage: s.errors.isEmpty ? "checkmark.circle" : "exclamationmark.circle") { services.toggle() }
                .popover(isPresented: $services) { Services() }
            Button("Refresh", systemImage: "arrow.clockwise") { s.refresh(force: true) }.keyboardShortcut("r")
            }
        }
        .frame(minWidth: 640, minHeight: 600)
    }
}

@main struct UsageApp: App {
    @StateObject var s = Store()
    init() { // one copy only: show the open one and quit
        let me = NSRunningApplication.current
        if let o = NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "").first(where: { $0 != me }) {
            o.activate(); exit(0)
        }
    }
    var body: some Scene { Window("Usage Dashboard", id: "wide") { ContentView().environmentObject(s) }.defaultSize(width: 1190, height: 800) }
}
