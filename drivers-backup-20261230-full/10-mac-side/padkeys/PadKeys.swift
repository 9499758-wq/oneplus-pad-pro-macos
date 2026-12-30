import AppKit
import ApplicationServices
import Carbon

// PadKeys v2: iPad-style on-screen keyboard for OPD2404 macOS port.
// - Bottom-docked full-width panel, big keys, non-activating (never steals focus)
// - Auto show when a text element gains focus (AX poll), auto hide when focus leaves text
// - Small floating button bottom-right to pop manually; hide key to dismiss
// - Keys post real keycode CGEvents, so system Pinyin IME composition/candidates work
// - v2: AX trust is polled and shown on the FAB (green=can type, red=needs the
//   Accessibility switch); tapping FAB while untrusted opens the exact settings pane.
// - v2: self-test hook — touching /tmp/padkeys-selftest posts "padkeys123" into the
//   focused app so typing can be verified remotely by reading the document back.

let keyCodes: [String: CGKeyCode] = [
    "a":0,"s":1,"d":2,"f":3,"h":4,"g":5,"z":6,"x":7,"c":8,"v":9,"b":11,
    "q":12,"w":13,"e":14,"r":15,"y":16,"t":17,"1":18,"2":19,"3":20,"4":21,"6":22,"5":23,
    "=":24,"9":25,"7":26,"-":27,"8":28,"0":29,"]":30,"o":31,"u":32,"[":33,"i":34,"p":35,
    "return":36,"l":37,"j":38,"'":39,"k":40,";":41,"\\":42,",":43,"/":44,"n":45,"m":46,".":47,
    "tab":48,"space":49,"delete":51,"escape":53,"caps":57,"shift":56,
    "left":123,"right":124,"down":125,"up":126
]

func postKey(_ code: CGKeyCode, shift: Bool = false) {
    let src = CGEventSource(stateID: .hidSystemState)
    for down in [true, false] {
        if let ev = CGEvent(keyboardEventSource: src, virtualKey: code, keyDown: down) {
            if shift { ev.flags = .maskShift }
            ev.post(tap: .cghidEventTap)
        }
    }
}

final class KeyButton: NSButton {
    var keyName: String = ""
    var onTap: ((String) -> Void)?
    var repeatTimer: Timer?
    override func mouseDown(with event: NSEvent) {
        // Fire on touch-down like iPad, not on release.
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
            // first repeat after a hold delay, iPad-style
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

final class AppDelegate: NSObject, NSApplicationDelegate {
    var panel: KeyboardPanel!
    var fab: NSPanel!
    var fabButton: KeyButton!
    var shiftOn = false
    var shiftButtons: [KeyButton] = []
    var letterButtons: [KeyButton] = []
    var manuallyHidden = false
    var lastTextFocus = false
    var timer: Timer?
    var trusted = false

    func applicationDidFinishLaunching(_ note: Notification) {
        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(opts)
        trusted = AXIsProcessTrusted()
        buildPanel()
        buildFab()
        updateFabTrust()
        timer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: true) { [weak self] _ in
            self?.poll()
        }
        log("launched trusted=\(trusted)")
    }

    func log(_ s: String) {
        let line = "\(Date()) \(s)\n"
        if let fh = FileHandle(forWritingAtPath: "/tmp/padkeys.log") {
            fh.seekToEndOfFile(); fh.write(line.data(using: .utf8)!); fh.closeFile()
        } else {
            try? line.write(toFile: "/tmp/padkeys.log", atomically: true, encoding: .utf8)
        }
    }

    func poll() {
        let now = AXIsProcessTrusted()
        if now != trusted {
            trusted = now
            log("trusted changed -> \(now)")
            updateFabTrust()
        }
        if FileManager.default.fileExists(atPath: "/tmp/padkeys-selftest") {
            try? FileManager.default.removeItem(atPath: "/tmp/padkeys-selftest")
            selfTest()
        }
        pollFocus()
    }

    func selfTest() {
        log("selftest start trusted=\(trusted)")
        let text = "padkeys123"
        for (i, ch) in text.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.08) {
                if let code = keyCodes[String(ch)] { postKey(code) }
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + Double(text.count) * 0.08 + 0.2) {
            self.log("selftest posted")
        }
    }

    func updateFabTrust() {
        fabButton?.layer?.borderWidth = 4
        fabButton?.layer?.borderColor = (trusted ? NSColor.systemGreen : NSColor.systemRed).cgColor
    }

    func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: focus polling
    func focusedIsText() -> Bool {
        let sys = AXUIElementCreateSystemWide()
        var focused: CFTypeRef?
        guard AXUIElementCopyAttributeValue(sys, kAXFocusedUIElementAttribute as CFString, &focused) == .success,
              let el = focused else { return false }
        let elem = el as! AXUIElement
        var roleRef: CFTypeRef?
        AXUIElementCopyAttributeValue(elem, kAXRoleAttribute as CFString, &roleRef)
        let role = roleRef as? String ?? ""
        if ["AXTextField", "AXTextArea", "AXComboBox", "AXSearchField"].contains(role) { return true }
        // Electron/web: editable elements often report AXTextArea; some report group with settable value.
        var settable: DarwinBoolean = false
        if AXUIElementIsAttributeSettable(elem, kAXValueAttribute as CFString, &settable) == .success,
           settable.boolValue, role != "AXSlider", role != "AXCheckBox", role != "AXRadioButton" {
            var valRef: CFTypeRef?
            if AXUIElementCopyAttributeValue(elem, kAXValueAttribute as CFString, &valRef) == .success,
               valRef is String { return true }
        }
        return false
    }

    func pollFocus() {
        guard trusted else { return }
        let isText = focusedIsText()
        if isText && !lastTextFocus && !manuallyHidden {
            showKeyboard()
        } else if !isText && lastTextFocus {
            // Focus left text: hide only if it was auto-shown; keep simple: hide.
            hideKeyboard(auto: true)
            manuallyHidden = false
        }
        lastTextFocus = isText
    }

    // MARK: UI
    func buildPanel() {
        guard let screen = NSScreen.main else { return }
        let w = screen.frame.width
        let h: CGFloat = 400
        let rect = NSRect(x: screen.frame.minX, y: screen.frame.minY, width: w, height: h)
        panel = KeyboardPanel(contentRect: rect, styleMask: [.nonactivatingPanel, .fullSizeContentView],
                              backing: .buffered, defer: false)
        panel.level = .statusBar
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isOpaque = false
        panel.backgroundColor = NSColor(white: 0.12, alpha: 0.97)
        panel.hasShadow = true

        let rows: [[(String, String, CGFloat)]] = [
            [("1","1",1),("2","2",1),("3","3",1),("4","4",1),("5","5",1),("6","6",1),("7","7",1),("8","8",1),("9","9",1),("0","0",1)],
            [("q","q",1),("w","w",1),("e","e",1),("r","r",1),("t","t",1),("y","y",1),("u","u",1),("i","i",1),("o","o",1),("p","p",1)],
            [("a","a",1),("s","s",1),("d","d",1),("f","f",1),("g","g",1),("h","h",1),("j","j",1),("k","k",1),("l","l",1),("'","'",1)],
            [("⇧","shift",1.4),("z","z",1),("x","x",1),("c","c",1),("v","v",1),("b","b",1),("n","n",1),("m","m",1),("⌫","delete",1.4)],
            [("中/英","lang",1.6),(",","comma",1),("空格","space",4.2),(".","period",1),("?","question",1),("←","left",1),("→","right",1),("换行","return",1.8),("⌄","hide",1.2)]
        ]
        let content = NSView(frame: NSRect(x: 0, y: 0, width: w, height: h))
        let pad: CGFloat = 8, gap: CGFloat = 8
        let rowH = (h - pad * 2 - gap * CGFloat(rows.count - 1)) / CGFloat(rows.count)
        for (ri, row) in rows.enumerated() {
            let totalUnits = row.reduce(CGFloat(0)) { $0 + $1.2 }
            let unitW = (w - pad * 2 - gap * CGFloat(row.count - 1)) / totalUnits
            var x = pad
            let y = h - pad - rowH * CGFloat(ri + 1) - gap * CGFloat(ri)
            for (label, name, units) in row {
                let bw = unitW * units
                let btn = KeyButton(frame: NSRect(x: x, y: y, width: bw, height: rowH))
                btn.title = label
                btn.keyName = name
                btn.isBordered = false
                btn.wantsLayer = true
                btn.layer?.cornerRadius = 10
                let isFunc = ["shift","delete","lang","return","hide","left","right"].contains(name)
                btn.layer?.backgroundColor = (isFunc ? NSColor(white: 0.32, alpha: 1) : NSColor(white: 0.95, alpha: 1)).cgColor
                btn.contentTintColor = isFunc ? .white : .black
                btn.font = NSFont.systemFont(ofSize: name == "space" ? 22 : 26, weight: .medium)
                btn.onTap = { [weak self] k in self?.handleKey(k) }
                content.addSubview(btn)
                if name == "shift" { shiftButtons.append(btn) }
                if label.count == 1, label.first!.isLetter { letterButtons.append(btn) }
                x += bw + gap
            }
        }
        panel.contentView = content
        panel.orderOut(nil)
    }

    func buildFab() {
        guard let screen = NSScreen.main else { return }
        let size: CGFloat = 64
        let rect = NSRect(x: screen.frame.maxX - size - 14, y: screen.frame.minY + 14, width: size, height: size)
        fab = KeyboardPanel(contentRect: rect, styleMask: [.nonactivatingPanel], backing: .buffered, defer: false)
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
        btn.onTap = { [weak self] _ in
            guard let self else { return }
            self.manuallyHidden = false
            self.showKeyboard()
            if !self.trusted { self.openAccessibilitySettings() }
        }
        fabButton = btn
        fab.contentView = btn
        fab.orderFrontRegardless()
    }

    func showKeyboard() {
        panel.orderFrontRegardless()
        fab.orderOut(nil)
        log("show trusted=\(trusted)")
    }

    func hideKeyboard(auto: Bool = false) {
        panel.orderOut(nil)
        fab.orderFrontRegardless()
        if !auto { manuallyHidden = true }
        log("hide auto=\(auto)")
    }

    func handleKey(_ name: String) {
        switch name {
        case "hide":
            hideKeyboard()
        case "shift":
            shiftOn.toggle()
            for b in shiftButtons {
                b.layer?.backgroundColor = (shiftOn ? NSColor.systemBlue : NSColor(white: 0.32, alpha: 1)).cgColor
            }
            for b in letterButtons {
                b.title = shiftOn ? b.keyName.uppercased() : b.keyName
            }
        case "lang":
            toggleInputSource()
        case "comma":
            postKey(keyCodes[","]!, shift: shiftOn)
        case "period":
            postKey(keyCodes["."]!, shift: shiftOn)
        case "question":
            postKey(keyCodes["/"]!, shift: true)
        default:
            if let code = keyCodes[name] {
                postKey(code, shift: shiftOn)
                if shiftOn && name.count == 1 {
                    // one-shot shift like iPad
                    handleKey("shift")
                }
            }
        }
    }

    func toggleInputSource() {
        guard let list = TISCreateInputSourceList(nil, false)?.takeRetainedValue() as? [TISInputSource] else { return }
        var abc: TISInputSource?, scim: TISInputSource?
        for src in list {
            guard let idPtr = TISGetInputSourceProperty(src, kTISPropertyInputSourceID) else { continue }
            let id = Unmanaged<CFString>.fromOpaque(idPtr).takeUnretainedValue() as String
            if id == "com.apple.keylayout.ABC" { abc = src }
            if id == "com.apple.inputmethod.SCIM.ITABC" { scim = src }
        }
        let current = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue()
        var curID = ""
        if let c = current, let p = TISGetInputSourceProperty(c, kTISPropertyInputSourceID) {
            curID = Unmanaged<CFString>.fromOpaque(p).takeUnretainedValue() as String
        }
        if curID.contains("SCIM"), let abc { TISSelectInputSource(abc) }
        else if let scim { TISSelectInputSource(scim) }
        log("lang toggle from \(curID)")
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
