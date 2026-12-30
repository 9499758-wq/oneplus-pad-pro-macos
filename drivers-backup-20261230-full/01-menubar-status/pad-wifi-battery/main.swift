import AppKit
import CoreWLAN
import Foundation

final class AppDelegate: NSObject, NSApplicationDelegate {
    var item: NSStatusItem!
    var timer: Timer?

    func applicationDidFinishLaunching(_ n: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.imagePosition = .imageLeading
        item.button?.font = NSFont.menuBarFont(ofSize: 12)
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "WiFi / 电池", action: nil, keyEquivalent: ""))
        menu.addItem(.separator())
        let net = NSMenuItem(title: "打开网络设置", action: #selector(openNet), keyEquivalent: "")
        net.target = self; menu.addItem(net)
        let bat = NSMenuItem(title: "打开电池设置", action: #selector(openBat), keyEquivalent: "")
        bat.target = self; menu.addItem(bat)
        item.menu = menu
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in self?.refresh() }
    }

    @objc func openNet() { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.wifi-settings-extension")!) }
    @objc func openBat() { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Battery-Settings.extension")!) }

    func shell(_ path: String, _ args: [String]) -> String {
        let p = Process(); p.executableURL = URL(fileURLWithPath: path); p.arguments = args
        let pipe = Pipe(); p.standardOutput = pipe; p.standardError = Pipe()
        try? p.run(); p.waitUntilExit()
        return String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
    }

    func refresh() {
        let iface = CWWiFiClient.shared().interface()
        let power = iface?.powerOn() ?? false
        let rssi = iface?.rssiValue() ?? 0
        let chan = iface?.wlanChannel()?.channelNumber ?? 0
        let ip = shell("/usr/sbin/ipconfig", ["getifaddr", "en0"]).trimmingCharacters(in: .whitespacesAndNewlines)
        let batt = shell("/usr/bin/pmset", ["-g", "batt"])
        var pct = "?"; var charging = false
        if let r = batt.range(of: #"(\d+)%"#, options: .regularExpression) { pct = String(batt[r]) }
        charging = batt.contains("charging") && !batt.contains("discharging")
        let sym = !power ? "wifi.slash" : (rssi >= -60 ? "wifi" : (rssi >= -75 ? "wifi" : "wifi.exclamationmark"))
        if let img = NSImage(systemSymbolName: sym, accessibilityDescription: "WiFi") {
            img.isTemplate = true
            item.button?.image = img
        }
        item.button?.title = " \(pct)\(charging ? "⚡" : "")"
        item.button?.toolTip = "WiFi \(power ? "开" : "关") 信号 \(rssi)dBm 信道 \(chan) IP \(ip) 电池 \(pct)\(charging ? " 充电中" : "")"
        if let first = item.menu?.items.first {
            first.title = "WiFi \(rssi)dBm · 信道\(chan) · \(ip) · 电池 \(pct)\(charging ? " 充电中" : "")"
        }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
