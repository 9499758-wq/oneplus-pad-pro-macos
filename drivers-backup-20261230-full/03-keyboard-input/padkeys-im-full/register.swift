import Carbon
import Foundation

// Register + enable + select the PadKeysIM input source on the pad.
// Usage: register <path-to-PadKeysIM.app> [select]
let args = CommandLine.arguments
guard args.count >= 2 else { print("usage: register <app path> [select]"); exit(2) }
let url = URL(fileURLWithPath: args[1]) as CFURL
let regStatus = TISRegisterInputSource(url)
print("register status=\(regStatus)")

let targetID = "com.mengjing.inputmethod.padkeys"
guard let list = TISCreateInputSourceList(nil, true)?.takeRetainedValue() as? [TISInputSource] else {
    print("no input source list"); exit(1)
}
var found: TISInputSource?
for src in list {
    guard let p = TISGetInputSourceProperty(src, kTISPropertyInputSourceID) else { continue }
    let id = Unmanaged<CFString>.fromOpaque(p).takeUnretainedValue() as String
    if id == targetID || id.hasPrefix(targetID + ".") {
        var name = ""
        if let np = TISGetInputSourceProperty(src, kTISPropertyLocalizedName) {
            name = Unmanaged<CFString>.fromOpaque(np).takeUnretainedValue() as String
        }
        var enabled = false, selectable = false
        if let ep = TISGetInputSourceProperty(src, kTISPropertyInputSourceIsEnabled) {
            enabled = Unmanaged<CFBoolean>.fromOpaque(ep).takeUnretainedValue() == kCFBooleanTrue
        }
        if let sp = TISGetInputSourceProperty(src, kTISPropertyInputSourceIsSelectCapable) {
            selectable = Unmanaged<CFBoolean>.fromOpaque(sp).takeUnretainedValue() == kCFBooleanTrue
        }
        print("found id=\(id) name=\(name) enabled=\(enabled) selectable=\(selectable)")
        if id.hasSuffix(".Hans") { found = src }
        else if found == nil { found = src }
    }
}
guard let src = found else { print("NOT_FOUND"); exit(1) }
print("enable status=\(TISEnableInputSource(src))")
if args.count >= 3, args[2] == "select" {
    print("select status=\(TISSelectInputSource(src))")
    if let cur = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue(),
       let p = TISGetInputSourceProperty(cur, kTISPropertyInputSourceID) {
        let id = Unmanaged<CFString>.fromOpaque(p).takeUnretainedValue() as String
        print("current=\(id)")
    }
}
