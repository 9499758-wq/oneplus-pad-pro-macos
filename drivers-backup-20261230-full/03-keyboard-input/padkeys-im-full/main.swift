import AppKit
import InputMethodKit
import ObjectiveC

// IMKTextInput's doCommandBySelector: is not exposed to Swift; call it
// dynamically (guarded by responds) for delete/newline/arrow commands.
func clientDoCommand(_ client: IMKTextInput?, _ command: Selector) -> Bool {
    guard let obj = client as AnyObject? else { return false }
    let sel = Selector("doCommandBySelector:")
    guard obj.responds(to: sel) else { return false }
    typealias MsgSend = @convention(c) (AnyObject, Selector, Selector) -> Void
    guard let sym = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "objc_msgSend") else {
        return false
    }
    unsafeBitCast(sym, to: MsgSend.self)(obj, sel, command)
    return true
}

// PadKeysIM: a real macOS input method (IMK) on-screen keyboard for OPD2404.
// Why IMK form: the previous CGEvent-injection keyboard needed Accessibility
// trust (never granted / not even listed), and upstream PadTouchKeyboard needs
// a restricted virtual-HID entitlement ad-hoc signing cannot satisfy.
// As an input method, taps insert text through the IMK client (insertText /
// setMarkedText / doCommand) — no Accessibility, no HID entitlement.
// Pinyin engine: Luna Pinyin dictionary (rime-luna-pinyin, 70743 entries),
// exact + segment + completion candidates, space/number/tap to commit.

func logIM(_ s: String) {
    let line = "\(Date()) \(s)\n"
    if let fh = FileHandle(forWritingAtPath: "/tmp/padkeysim.log") {
        fh.seekToEndOfFile(); fh.write(line.data(using: .utf8)!); fh.closeFile()
    } else {
        try? line.write(toFile: "/tmp/padkeysim.log", atomically: true, encoding: .utf8)
    }
}

// MARK: - Pinyin engine

struct Candidate {
    let word: String
    let consume: Int   // letters of the buffer this candidate consumes
    let weight: Float
}

final class PinyinEngine {
    private var map: [String: [(String, Float)]] = [:]
    private var sortedKeys: [String] = []
    private(set) var loaded = 0

    init() {
        guard let url = Bundle.main.url(forResource: "pinyin", withExtension: "tsv"),
              let text = try? String(contentsOf: url, encoding: .utf8) else {
            logIM("dict missing")
            return
        }
        for line in text.split(separator: "\n") {
            let p = line.split(separator: "\t")
            guard p.count == 3, let w = Float(p[2]) else { continue }
            map[String(p[0]), default: []].append((String(p[1]), w))
            loaded += 1
        }
        for k in map.keys {
            map[k]?.sort { $0.1 > $1.1 }
            if let v = map[k], v.count > 60 { map[k] = Array(v.prefix(60)) }
        }
        sortedKeys = map.keys.sorted()
        logIM("dict loaded entries=\(loaded) keys=\(sortedKeys.count)")
    }

    func candidates(for buffer: String) -> [Candidate] {
        guard !buffer.isEmpty else { return [] }
        var out: [Candidate] = []
        var seen = Set<String>()
        func add(_ word: String, _ consume: Int, _ weight: Float) {
            guard !seen.contains(word) else { return }
            seen.insert(word)
            out.append(Candidate(word: word, consume: consume, weight: weight))
        }
        // 1) exact full-buffer matches
        if let exact = map[buffer] {
            for (word, w) in exact.prefix(30) { add(word, buffer.count, w) }
        }
        // 2) longest proper segment prefix (nihaoma -> nihao + ma)
        if buffer.count > 2 {
            for len in stride(from: buffer.count - 1, through: 2, by: -1) {
                let prefix = String(buffer.prefix(len))
                if let seg = map[prefix] {
                    for (word, w) in seg.prefix(10) { add(word, len, w) }
                    break
                }
            }
        }
        // 3) completions: dictionary pinyin starting with buffer
        var lo = 0, hi = sortedKeys.count
        while lo < hi {
            let mid = (lo + hi) / 2
            if sortedKeys[mid] < buffer { lo = mid + 1 } else { hi = mid }
        }
        var completions: [Candidate] = []
        var i = lo
        while i < sortedKeys.count, sortedKeys[i].hasPrefix(buffer), completions.count < 200 {
            let key = sortedKeys[i]
            if key != buffer, let entries = map[key] {
                for (word, w) in entries.prefix(3) {
                    completions.append(Candidate(word: word, consume: buffer.count, weight: w))
                }
            }
            i += 1
        }
        completions.sort { $0.weight > $1.weight }
        for c in completions.prefix(20) { add(c.word, c.consume, c.weight) }
        return Array(out.prefix(45))
    }
}

// MARK: - Keyboard panel

final class KeyButton: NSButton {
    var keyName: String = ""
    var onTap: ((String) -> Void)?
    private var repeatTimer: Timer?
    override func mouseDown(with event: NSEvent) {
        onTap?(keyName)
        let old = layer?.backgroundColor
        layer?.backgroundColor = NSColor.systemGray.cgColor
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
            self?.layer?.backgroundColor = old
        }
        if keyName == "delete" {
            repeatTimer?.invalidate()
            repeatTimer = Timer.scheduledTimer(withTimeInterval: 0.09, repeats: true) { [weak self] _ in
                guard let self else { return }
                self.onTap?(self.keyName)
            }
            repeatTimer?.fireDate = Date().addingTimeInterval(0.45)
        }
    }
    override func mouseUp(with event: NSEvent) {
        repeatTimer?.invalidate()
        repeatTimer = nil
    }
}

final class KeyboardPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

final class KeyboardUI {
    static let shared = KeyboardUI()
    let engine = PinyinEngine()
    weak var client: IMKTextInput?
    private var panel: KeyboardPanel!
    private var fab: KeyboardPanel!
    private var candidateBar: NSView!
    private var compositionLabel: NSTextField!
    private var candidateButtons: [KeyButton] = []
    private var langButton: KeyButton?
    private var shiftButtons: [KeyButton] = []
    private var letterButtons: [KeyButton] = []

    private(set) var buffer = ""
    private var staged = ""   // committed text when no IMK client (not selected yet)
    private var candidates: [Candidate] = []
    private var candidatePage = 0
    private var chineseMode = true
    private var shiftOn = false
    private var userHidden = false
    private var selfTestTimer: Timer?

    private let panelHeight: CGFloat = 428
    private let dockClearance: CGFloat = 84   // keep bottom row above the Dock

    init() {
        buildPanel()
        buildFab()
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil, queue: .main) { [weak self] _ in
            self?.buildPanel()
            self?.buildFab()
            if self?.client != nil, self?.userHidden == false { self?.show() }
        }
        // Self-test hook: write pinyin into /tmp/padkeysim-selftest, engine
        // types it and commits first candidate into the focused client.
        selfTestTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            guard let self else { return }
            // Remote show/hide hooks: the panel must be visible on demand even
            // before this input method is selected (user must see the keyboard).
            if FileManager.default.fileExists(atPath: "/tmp/padkeys-show") {
                try? FileManager.default.removeItem(atPath: "/tmp/padkeys-show")
                self.userHidden = false
                self.show()
                logIM("show hook panel up")
            }
            if FileManager.default.fileExists(atPath: "/tmp/padkeys-hide") {
                try? FileManager.default.removeItem(atPath: "/tmp/padkeys-hide")
                self.hideByUser()
                logIM("hide hook")
            }
            guard let s = try? String(contentsOfFile: "/tmp/padkeysim-selftest", encoding: .utf8)
            else { return }
            try? FileManager.default.removeItem(atPath: "/tmp/padkeysim-selftest")
            let pinyin = s.trimmingCharacters(in: .whitespacesAndNewlines)
            logIM("selftest pinyin=\(pinyin) client=\(self.client != nil)")
            for ch in pinyin { self.handleKey(String(ch)) }
            self.handleKey("space")
            logIM("selftest done buffer=[\(self.buffer)]")
        }
    }

    // MARK: client lifecycle
    func activate(client: IMKTextInput?) {
        self.client = client
        logIM("activate client=\(client != nil)")
        if !userHidden { show() } else { fab.orderFrontRegardless() }
    }

    func deactivate(client: IMKTextInput?) {
        logIM("deactivate")
        commitRaw()
        panel.orderOut(nil)
        fab.orderOut(nil)
        if self.client === (client as AnyObject?) { self.client = nil }
    }

    func show() {
        panel.orderFrontRegardless()
        fab.orderOut(nil)
    }

    func hideByUser() {
        userHidden = true
        panel.orderOut(nil)
        fab.orderFrontRegardless()
    }

    // MARK: text operations
    private func insert(_ s: String) {
        guard let client else {
            // Not selected as current input method yet: stage the text visibly
            // in the candidate bar and copy it, so taps are never lost.
            staged += s
            let pb = NSPasteboard.general
            pb.clearContents()
            pb.setString(staged, forType: .string)
            logIM("insert no client, staged=[\(staged)] copied")
            renderCandidateBar()
            return
        }
        client.insertText(s, replacementRange: NSRange(location: NSNotFound, length: 0))
    }


    private func deleteBackward() {
        if clientDoCommand(client, #selector(NSResponder.deleteBackward(_:))) { return }
        guard let client else {
            if !staged.isEmpty {
                staged.removeLast()
                let pb = NSPasteboard.general
                pb.clearContents()
                pb.setString(staged, forType: .string)
                renderCandidateBar()
            }
            return
        }
        let sel = client.selectedRange()
        if sel.length > 0 {
            client.insertText("", replacementRange: sel)
        } else if sel.location > 0, sel.location != NSNotFound {
            client.insertText("", replacementRange: NSRange(location: sel.location - 1, length: 1))
        }
    }

    private func updateMarked() {
        guard let client else { return }
        if buffer.isEmpty {
            client.setMarkedText("", selectionRange: NSRange(location: 0, length: 0),
                                 replacementRange: NSRange(location: NSNotFound, length: 0))
        } else {
            client.setMarkedText(buffer,
                                 selectionRange: NSRange(location: buffer.count, length: 0),
                                 replacementRange: NSRange(location: NSNotFound, length: 0))
        }
    }

    private func refreshCandidates() {
        candidates = chineseMode ? engine.candidates(for: buffer) : []
        candidatePage = 0
        renderCandidateBar()
        updateMarked()
    }

    func commitRaw() {
        guard !buffer.isEmpty else { return }
        let raw = buffer
        buffer = ""
        candidates = []
        renderCandidateBar()
        insert(raw)
    }

    private func commitCandidate(_ c: Candidate) {
        buffer = String(buffer.dropFirst(min(c.consume, buffer.count)))
        insert(c.word)
        logIM("commit [\(c.word)] rest=[\(buffer)]")
        refreshCandidates()
    }

    // MARK: key handling (panel taps and physical keys share this)
    func handleKey(_ name: String) {
        switch name {
        case "hide":
            commitRaw(); hideByUser()
        case "show":
            userHidden = false; show()
        case "lang":
            commitRaw()
            chineseMode.toggle()
            langButton?.title = chineseMode ? "中" : "EN"
            renderCandidateBar()
            logIM("mode chinese=\(chineseMode)")
        case "shift":
            shiftOn.toggle()
            for b in shiftButtons {
                b.layer?.backgroundColor = (shiftOn ? NSColor.systemBlue
                    : NSColor(white: 0.80, alpha: 1)).cgColor
            }
            for b in letterButtons {
                b.title = shiftOn ? b.keyName.uppercased() : b.keyName
            }
        case "delete":
            if !buffer.isEmpty {
                buffer.removeLast()
                refreshCandidates()
            } else {
                deleteBackward()
            }
        case "space":
            if chineseMode, !buffer.isEmpty {
                if let first = candidates.first { commitCandidate(first) }
                else { commitRaw() }
            } else {
                insert(" ")
            }
        case "return":
            if !buffer.isEmpty { commitRaw() }
            else if !clientDoCommand(client, #selector(NSResponder.insertNewline(_:))) { insert("\n") }
        case "left":
            if buffer.isEmpty { _ = clientDoCommand(client, #selector(NSResponder.moveLeft(_:))) }
        case "right":
            if buffer.isEmpty { _ = clientDoCommand(client, #selector(NSResponder.moveRight(_:))) }
        case "comma": commitRaw(); insert(chineseMode ? "，" : ",")
        case "period": commitRaw(); insert(chineseMode ? "。" : ".")
        case "question": commitRaw(); insert(chineseMode ? "？" : "?")
        case "exclaim": commitRaw(); insert(chineseMode ? "！" : "!")
        case "'":
            if chineseMode, !buffer.isEmpty { buffer.append("'"); refreshCandidates() }
            else { insert("'") }
        default:
            if name.count == 1, let ch = name.first {
                if ch.isNumber, chineseMode, !buffer.isEmpty {
                    let idx = candidatePage * 9 + (Int(name)! - 1)
                    if name != "0", idx < candidates.count {
                        commitCandidate(candidates[idx])
                        return
                    }
                }
                if chineseMode, ch.isLetter, !shiftOn {
                    buffer.append(ch)
                    refreshCandidates()
                } else {
                    commitRaw()
                    insert(shiftOn ? name.uppercased() : name)
                    if shiftOn { handleKey("shift") }
                }
            }
        }
    }

    // MARK: UI construction
    private func buildPanel() {
        panel?.orderOut(nil)
        guard let screen = NSScreen.main else { return }
        let w = screen.frame.width
        let rect = NSRect(x: screen.frame.minX, y: screen.frame.minY + dockClearance,
                          width: w, height: panelHeight)
        panel = KeyboardPanel(contentRect: rect,
                              styleMask: [.nonactivatingPanel, .fullSizeContentView],
                              backing: .buffered, defer: false)
        panel.level = .statusBar
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isOpaque = false
        panel.backgroundColor = NSColor(white: 0.88, alpha: 0.98)
        panel.hasShadow = true

        let content = NSView(frame: NSRect(x: 0, y: 0, width: w, height: panelHeight))
        let barH: CGFloat = 58
        candidateBar = NSView(frame: NSRect(x: 0, y: panelHeight - barH, width: w, height: barH))
        candidateBar.wantsLayer = true
        candidateBar.layer?.backgroundColor = NSColor(white: 0.94, alpha: 1).cgColor
        content.addSubview(candidateBar)
        compositionLabel = NSTextField(labelWithString: "")
        compositionLabel.font = NSFont.systemFont(ofSize: 24, weight: .medium)
        compositionLabel.textColor = .systemBlue
        compositionLabel.frame = NSRect(x: 14, y: 12, width: 220, height: 36)
        candidateBar.addSubview(compositionLabel)

        let rows: [[(String, String, CGFloat)]] = [
            [("1","1",1),("2","2",1),("3","3",1),("4","4",1),("5","5",1),("6","6",1),("7","7",1),("8","8",1),("9","9",1),("0","0",1)],
            [("q","q",1),("w","w",1),("e","e",1),("r","r",1),("t","t",1),("y","y",1),("u","u",1),("i","i",1),("o","o",1),("p","p",1)],
            [("a","a",1),("s","s",1),("d","d",1),("f","f",1),("g","g",1),("h","h",1),("j","j",1),("k","k",1),("l","l",1),("'","'",1)],
            [("⇧","shift",1.4),("z","z",1),("x","x",1),("c","c",1),("v","v",1),("b","b",1),("n","n",1),("m","m",1),("⌫","delete",1.4)],
            [("中","lang",1.4),("，","comma",1),("空格","space",4.4),("。","period",1),("？","question",1),("←","left",1),("→","right",1),("↵","return",1.6),("⌄","hide",1.2)]
        ]
        shiftButtons = []; letterButtons = []
        let keysH = panelHeight - barH
        let pad: CGFloat = 8, gap: CGFloat = 8
        let rowH = (keysH - pad * 2 - gap * CGFloat(rows.count - 1)) / CGFloat(rows.count)
        for (ri, row) in rows.enumerated() {
            let totalUnits = row.reduce(CGFloat(0)) { $0 + $1.2 }
            let unitW = (w - pad * 2 - gap * CGFloat(row.count - 1)) / totalUnits
            var x = pad
            let y = keysH - pad - rowH * CGFloat(ri + 1) - gap * CGFloat(ri)
            for (label, name, units) in row {
                let bw = unitW * units
                let btn = KeyButton(frame: NSRect(x: x, y: y, width: bw, height: rowH))
                btn.title = label
                btn.keyName = name
                btn.isBordered = false
                btn.wantsLayer = true
                btn.layer?.cornerRadius = 10
                let isFunc = ["shift","delete","lang","return","hide","left","right"].contains(name)
                btn.layer?.backgroundColor = (isFunc ? NSColor(white: 0.80, alpha: 1)
                    : NSColor.white).cgColor
                btn.contentTintColor = .black
                btn.font = NSFont.systemFont(ofSize: name == "space" ? 22 : 27, weight: .medium)
                btn.onTap = { [weak self] k in self?.handleKey(k) }
                content.addSubview(btn)
                if name == "shift" { shiftButtons.append(btn) }
                if name == "lang" { langButton = btn }
                if label.count == 1, label.first!.isLetter { letterButtons.append(btn) }
                x += bw + gap
            }
        }
        panel.contentView = content
        panel.orderOut(nil)
        renderCandidateBar()
    }

    private func buildFab() {
        fab?.orderOut(nil)
        guard let screen = NSScreen.main else { return }
        let size: CGFloat = 64
        let rect = NSRect(x: screen.frame.maxX - size - 14,
                          y: screen.frame.minY + dockClearance + 10,
                          width: size, height: size)
        fab = KeyboardPanel(contentRect: rect, styleMask: [.nonactivatingPanel],
                            backing: .buffered, defer: false)
        fab.level = .statusBar
        fab.isFloatingPanel = true
        fab.hidesOnDeactivate = false
        fab.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        fab.isOpaque = false
        fab.backgroundColor = .clear
        fab.hasShadow = true
        let btn = KeyButton(frame: NSRect(x: 0, y: 0, width: size, height: size))
        btn.title = "⌨"
        btn.keyName = "show"
        btn.isBordered = false
        btn.wantsLayer = true
        btn.layer?.cornerRadius = size / 2
        btn.layer?.backgroundColor = NSColor(white: 0.15, alpha: 0.92).cgColor
        btn.contentTintColor = .white
        btn.font = NSFont.systemFont(ofSize: 30)
        btn.onTap = { [weak self] k in self?.handleKey(k) }
        fab.contentView = btn
        fab.orderOut(nil)
    }

    private func renderCandidateBar() {
        guard candidateBar != nil else { return }
        for b in candidateButtons { b.removeFromSuperview() }
        candidateButtons = []
        compositionLabel.stringValue = !buffer.isEmpty ? buffer
            : (!staged.isEmpty ? staged : (chineseMode ? "胖熊猫键盘" : "EN"))
        guard chineseMode, !candidates.isEmpty else { return }
        let w = candidateBar.frame.width
        let startX: CGFloat = 240
        let pageCount = 9
        let start = candidatePage * pageCount
        let slice = Array(candidates.dropFirst(start).prefix(pageCount))
        let hasMore = candidates.count > start + pageCount
        let avail = w - startX - (hasMore || candidatePage > 0 ? 150 : 16)
        let bw = avail / CGFloat(max(slice.count, 1))
        for (i, c) in slice.enumerated() {
            let btn = KeyButton(frame: NSRect(x: startX + CGFloat(i) * bw, y: 7,
                                              width: bw - 6, height: 44))
            btn.title = "\(i + 1) \(c.word)"
            btn.keyName = "cand\(start + i)"
            btn.isBordered = false
            btn.wantsLayer = true
            btn.layer?.cornerRadius = 8
            btn.layer?.backgroundColor = (i == 0 ? NSColor.systemBlue : NSColor.white).cgColor
            btn.contentTintColor = i == 0 ? .white : .black
            btn.font = NSFont.systemFont(ofSize: 25, weight: .medium)
            btn.onTap = { [weak self] _ in self?.commitCandidate(c) }
            candidateBar.addSubview(btn)
            candidateButtons.append(btn)
        }
        if hasMore || candidatePage > 0 {
            let btn = KeyButton(frame: NSRect(x: w - 140, y: 7, width: 124, height: 44))
            btn.title = hasMore ? "更多 ›" : "‹ 回头"
            btn.keyName = "candpage"
            btn.isBordered = false
            btn.wantsLayer = true
            btn.layer?.cornerRadius = 8
            btn.layer?.backgroundColor = NSColor(white: 0.80, alpha: 1).cgColor
            btn.contentTintColor = .black
            btn.font = NSFont.systemFont(ofSize: 22, weight: .medium)
            btn.onTap = { [weak self] _ in
                guard let self else { return }
                self.candidatePage = hasMore ? self.candidatePage + 1 : 0
                self.renderCandidateBar()
            }
            candidateBar.addSubview(btn)
            candidateButtons.append(btn)
        }
    }
}

// MARK: - IMK controller

@objc(PadKeysController)
final class PadKeysController: IMKInputController {
    override func activateServer(_ sender: Any!) {
        KeyboardUI.shared.activate(client: sender as? IMKTextInput)
    }

    override func deactivateServer(_ sender: Any!) {
        KeyboardUI.shared.deactivate(client: sender as? IMKTextInput)
    }

    override func commitComposition(_ sender: Any!) {
        KeyboardUI.shared.commitRaw()
    }

    override func handle(_ event: NSEvent!, client sender: Any!) -> Bool {
        KeyboardUI.shared.client = sender as? IMKTextInput
        guard event.type == .keyDown else { return false }
        if event.modifierFlags.contains(.command) || event.modifierFlags.contains(.control) {
            return false
        }
        let ui = KeyboardUI.shared
        switch event.keyCode {
        case 51: // delete
            if ui.buffer.isEmpty { return false }
            ui.handleKey("delete"); return true
        case 49: // space
            if ui.buffer.isEmpty { return false }
            ui.handleKey("space"); return true
        case 36, 76: // return
            if ui.buffer.isEmpty { return false }
            ui.handleKey("return"); return true
        case 53: // escape
            if ui.buffer.isEmpty { return false }
            ui.handleKey("delete"); return true
        default:
            if let chars = event.characters, chars.count == 1,
               let ch = chars.first, ch.isLetter || ch.isNumber {
                ui.handleKey(String(ch).lowercased())
                return true
            }
            return false
        }
    }
}

// MARK: - main

let connectionName = "com.mengjing.inputmethod.padkeys_Connection"
guard let server = IMKServer(name: connectionName,
                             bundleIdentifier: Bundle.main.bundleIdentifier) else {
    logIM("IMKServer init failed")
    exit(1)
}
_ = server
_ = KeyboardUI.shared
logIM("server started bundle=\(Bundle.main.bundleIdentifier ?? "?") dict=\(KeyboardUI.shared.engine.loaded)")
// Show the keyboard panel right away so the user can see it exists;
// tapping ⌄ hides it to the floating ⌨ button.
DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
    KeyboardUI.shared.show()
    logIM("panel shown on launch")
}
NSApplication.shared.setActivationPolicy(.accessory)
NSApplication.shared.run()
