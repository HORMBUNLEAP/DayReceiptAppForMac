import SwiftUI
import AppKit

struct Entry: Codable { var time: String; var what: String; var minutes: Int; var cost: Double }
struct PinnedReceipt: Codable, Identifiable {
    var id = UUID()
    var date: Date
    var entries: [Entry]
}

func clock() -> String { let f = DateFormatter(); f.dateFormat = "h:mma"; return f.string(from: Date()) }
func span(_ m: Int) -> String { m >= 60 ? "\(m/60)H \(m%60)M" : "\(m)M" }

final class Store: ObservableObject {
    @Published var entries: [Entry] = [] { didSet { UserDefaults.standard.set(try? JSONEncoder().encode(entries), forKey: "entries") } }
    @Published var pinnedReceipts: [PinnedReceipt] = [] {
        didSet { UserDefaults.standard.set(try? JSONEncoder().encode(pinnedReceipts), forKey: "pinnedReceipts") }
    }
    @Published var spiked = UserDefaults.standard.integer(forKey: "spiked") { didSet { UserDefaults.standard.set(spiked, forKey: "spiked") } }
    @Published var what = ""
    @Published var minutes = ""
    @Published var cost = ""
    init() {
        if let d = UserDefaults.standard.data(forKey: "entries"), let e = try? JSONDecoder().decode([Entry].self, from: d) { entries = e }
        if let d = UserDefaults.standard.data(forKey: "pinnedReceipts"),
           let receipts = try? JSONDecoder().decode([PinnedReceipt].self, from: d) { pinnedReceipts = receipts }
    }
    func add() {
        let t = what.trimmingCharacters(in: .whitespaces)
        if t.isEmpty { return }
        entries.append(Entry(time: clock(), what: t, minutes: max(0, Int(minutes) ?? 0), cost: Double(cost) ?? 0))
        what = ""; minutes = ""; cost = ""
    }
}

let paper = Color(red: 0.97, green: 0.96, blue: 0.92)
let cream = Color(red: 0.91, green: 0.86, blue: 0.74)

struct DeskView: View {
    @ObservedObject var store: Store
    var printIt: () -> Void
    var body: some View {
        HStack(spacing: 14) {
            VStack(spacing: 16) {
                Capsule().fill(.black.opacity(0.25)).frame(width: 60, height: 6)
                Capsule().fill(.black.opacity(0.7)).frame(width: 130, height: 8)
            }
            .frame(width: 170, height: 100)
            .background(RoundedRectangle(cornerRadius: 22).fill(cream))
            VStack(alignment: .leading, spacing: 8) {
                Text("what did you do?").bold()
                TextField("workout", text: $store.what).onSubmit { store.add() }
                HStack {
                    TextField("minutes", text: $store.minutes).onSubmit { store.add() }
                    TextField("$ spent", text: $store.cost).onSubmit { store.add() }
                }
                HStack {
                    Text("\(store.entries.count) logged")
                    Spacer()
                    Button("LOG") { store.add() }
                    Button("PRINT") { printIt() }.disabled(store.entries.isEmpty)
                }
            }
            .textFieldStyle(.roundedBorder)
            .font(.system(size: 12, design: .monospaced))
            .padding(12).frame(width: 260)
            .background(RoundedRectangle(cornerRadius: 8).fill(paper))
        }
        .foregroundColor(.black)
        .environment(\.colorScheme, .light)
        .padding(10)
    }
}

final class Feed: ObservableObject { @Published var out = false }

struct ReceiptView: View {
    let entries: [Entry]
    @ObservedObject var feed: Feed
    func row(_ a: String, _ b: String) -> some View {
        HStack { Text(a).lineLimit(1); Spacer(); Text(b) }
    }
    var body: some View {
        GeometryReader { g in
            VStack(spacing: 4) {
                Text("TODAY'S RECEIPT").font(.system(size: 15, weight: .bold, design: .monospaced))
                Text(Date(), style: .date)
                Divider()
                ForEach(entries.indices, id: \.self) { i in
                    row("\(entries[i].time) \(entries[i].what)", span(entries[i].minutes))
                }
                Divider()
                row("ITEMS", "\(entries.count)")
                row("FOCUS TIME", span(entries.reduce(0) { $0 + $1.minutes }))
                row("SPENT", String(format: "$%.2f", entries.reduce(0) { $0 + $1.cost }))
                Text("THANK YOU FOR SHOWING UP").padding(.top, 8)
                Text("║▌║█║▌│║▌║▌█│║▌║").font(.system(size: 20))
                Spacer(minLength: 0)
            }
            .font(.system(size: 10, design: .monospaced))
            .foregroundColor(.black)
            .padding(14)
            .frame(width: g.size.width, height: g.size.height)
            .background(paper)
            .offset(y: feed.out ? 0 : -g.size.height)
        }
        .clipped()
    }
}

struct SpikeView: View {
    @ObservedObject var store: Store
    var onTap: () -> Void
    var body: some View {
        ZStack(alignment: .bottom) {
            Rectangle().fill(.gray).frame(width: 3, height: 150)
            ForEach(0..<min(store.spiked, 25), id: \.self) { i in
                Rectangle().fill(paper).frame(width: 90, height: 6)
                    .shadow(radius: 1)
                    .rotationEffect(.degrees(Double((i * 37) % 17 - 8)))
                    .offset(y: CGFloat(-10 - i * 4))
            }
            Capsule().fill(.gray).frame(width: 70, height: 12)
        }
        .frame(width: 130, height: 170, alignment: .bottom)
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
        .help("Click to view pinned receipts")
    }
}

struct PinnedReceiptsView: View {
    @ObservedObject var store: Store
    var close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("PINNED RECEIPTS").font(.system(size: 14, weight: .bold, design: .monospaced))
                Spacer()
                Button("Close", action: close)
            }
            if store.pinnedReceipts.isEmpty {
                Text("No pinned receipts yet. Drag a printed receipt onto the pin.")
                    .font(.system(size: 12, design: .monospaced))
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(store.pinnedReceipts.reversed()) { receipt in
                            VStack(alignment: .leading, spacing: 5) {
                                Text(receipt.date, style: .date).bold()
                                ForEach(receipt.entries.indices, id: \.self) { i in
                                    let entry = receipt.entries[i]
                                    HStack(alignment: .top) {
                                        Text("\(entry.time) \(entry.what)").lineLimit(2)
                                        Spacer(minLength: 8)
                                        Text(span(entry.minutes))
                                    }
                                    if entry.cost > 0 {
                                        Text(String(format: "$%.2f", entry.cost))
                                            .foregroundColor(.secondary)
                                    }
                                }
                                Divider()
                                HStack {
                                    Text("TOTAL")
                                    Spacer()
                                    Text(span(receipt.entries.reduce(0) { $0 + $1.minutes }))
                                    Text(String(format: "$%.2f", receipt.entries.reduce(0) { $0 + $1.cost }))
                                }.bold()
                            }
                            .font(.system(size: 11, design: .monospaced))
                        }
                    }
                }
            }
        }
        .foregroundColor(.black)
        .padding(12)
        .frame(width: 320, height: 420)
        .background(paper)
    }
}

// A transparent window that stays on top and can be dragged by its background.
final class FloatingWindow: NSWindow {
    var onDrop: (() -> Void)?
    private var grab: NSPoint?
    override var canBecomeKey: Bool { true }
    convenience init<V: View>(_ view: V, size: NSSize, at origin: NSPoint) {
        self.init(contentRect: NSRect(origin: origin, size: size), styleMask: .borderless, backing: .buffered, defer: false)
        isOpaque = false; backgroundColor = .clear; level = .floating
        collectionBehavior = [.canJoinAllSpaces]
        isReleasedWhenClosed = false
        contentView = NSHostingView(rootView: view)
        setContentSize(size)
        makeKeyAndOrderFront(nil)
    }
    override func sendEvent(_ e: NSEvent) {
        if e.type == .leftMouseDown {
            let hit = contentView?.hitTest(e.locationInWindow)
            // leave text fields and buttons alone
            let onControl = hit is NSControl || hit is NSText || (onDrop == nil && e.locationInWindow.x > 190)
            grab = onControl ? nil : e.locationInWindow
        }
        if e.type == .leftMouseDragged, let g = grab {
            let m = NSEvent.mouseLocation
            setFrameOrigin(NSPoint(x: m.x - g.x, y: m.y - g.y))
            return
        }
        super.sendEvent(e)
        if e.type == .leftMouseUp, grab != nil { grab = nil; onDrop?() }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    let store = Store()
    var desk: FloatingWindow!
    var spike: FloatingWindow!
    var receipts: [FloatingWindow] = []
    var pinnedWindow: FloatingWindow?
    var status: NSStatusItem!

    func applicationDidFinishLaunching(_ n: Notification) {
        let s = NSScreen.main!.visibleFrame
        desk = FloatingWindow(DeskView(store: store, printIt: { [weak self] in self?.printReceipt() }),
                              size: NSSize(width: 464, height: 150), at: NSPoint(x: s.minX + 40, y: s.maxY - 180))
        spike = FloatingWindow(SpikeView(store: store, onTap: { [weak self] in self?.showPinnedReceipts() }),
                               size: NSSize(width: 130, height: 170),
                               at: NSPoint(x: s.maxX - 170, y: s.minY + 10))

        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        status.button?.title = "🧾"
        let menu = NSMenu()
        menu.addItem(withTitle: "Show printer", action: #selector(show), keyEquivalent: "")
        menu.addItem(withTitle: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        status.menu = menu

        // Edit menu so copy and paste work in the text fields
        let main = NSMenu(), item = NSMenuItem(), edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        item.submenu = edit; main.addItem(item); NSApp.mainMenu = main
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc func show() { NSApp.activate(ignoringOtherApps: true); desk.makeKeyAndOrderFront(nil); spike.orderFront(nil) }

    func showPinnedReceipts() {
        if let pinnedWindow = pinnedWindow {
            pinnedWindow.makeKeyAndOrderFront(nil)
            return
        }
        let size = NSSize(width: 320, height: 420)
        let screen = NSScreen.main?.visibleFrame ?? spike.frame
        let x = max(screen.minX, min(spike.frame.minX - size.width - 12, screen.maxX - size.width))
        let y = max(screen.minY, min(spike.frame.minY, screen.maxY - size.height))
        pinnedWindow = FloatingWindow(
            PinnedReceiptsView(store: store, close: { [weak self] in self?.pinnedWindow?.orderOut(nil) }),
            size: size,
            at: NSPoint(x: x, y: y)
        )
    }

    func printReceipt() {
        store.add()
        if store.entries.isEmpty { return }
        let printedEntries = store.entries
        let feed = Feed()
        let h = CGFloat(220 + printedEntries.count * 17)
        let w = FloatingWindow(ReceiptView(entries: printedEntries, feed: feed), size: NSSize(width: 230, height: h),
                               at: NSPoint(x: desk.frame.minX + 6, y: desk.frame.minY + 30 - h))
        w.onDrop = { [weak self, weak w] in
            guard let self = self, let w = w, w.frame.intersects(self.spike.frame) else { return }
            w.close()
            self.receipts.removeAll { $0 === w }
            self.store.pinnedReceipts.append(PinnedReceipt(date: Date(), entries: printedEntries))
            self.store.spiked += 1
            NSSound(named: "Pop")?.play()
        }
        receipts.append(w)
        store.entries = []
        NSSound(named: "Tink")?.play()
        DispatchQueue.main.async { withAnimation(.linear(duration: 1.5)) { feed.out = true } }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
