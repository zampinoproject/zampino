import AppKit
import Carbon.HIToolbox
import CoreAudio
import IOKit.pwr_mgt

/// Tutto quello che tocca il Mac: mouse, tasti, volume, stop.
enum Mani {
    static var premuto = false
    private static let fonte = CGEventSource(stateID: .hidSystemState)
    private static var ultima = CGPoint.zero, quando = Date.distantPast
    /// Il sistema aggiorna la posizione un attimo dopo: durante un movimento ci fidiamo della nostra, o si perde strada.
    private static var dove: CGPoint { Date.now.timeIntervalSince(quando) < 0.12 ? ultima : CGEvent(source: nil)?.location ?? .zero }

    private static func dentro(_ p: CGPoint) -> CGPoint {
        var n: UInt32 = 0, ids = [CGDirectDisplayID](repeating: 0, count: 8)
        CGGetActiveDisplayList(8, &ids, &n)
        let r = ids.prefix(Int(n)).map(CGDisplayBounds)
        if r.contains(where: { $0.contains(p) }) { return p }
        let qui = dove, s = r.first { $0.contains(qui) } ?? r.first ?? .zero
        return CGPoint(x: min(max(p.x, s.minX), s.maxX - 1), y: min(max(p.y, s.minY), s.maxY - 1))
    }

    static func vai(_ p: CGPoint) {
        let da = dove, a = dentro(p)
        ultima = a; quando = .now
        let e = CGEvent(mouseEventSource: fonte, mouseType: premuto ? .leftMouseDragged : .mouseMoved, mouseCursorPosition: a, mouseButton: .left)
        e?.setIntegerValueField(.mouseEventDeltaX, value: Int64(a.x - da.x))
        e?.setIntegerValueField(.mouseEventDeltaY, value: Int64(a.y - da.y))
        e?.post(tap: .cghidEventTap)
    }
    static func muovi(_ x: Double, _ y: Double) { let q = dove; vai(CGPoint(x: q.x + x, y: q.y + y)) }
    static var punto: CGPoint { dove }

    static func clic(destro: Bool, volte: Int) {
        let p = dove, b: CGMouseButton = destro ? .right : .left
        for t in [destro ? CGEventType.rightMouseDown : .leftMouseDown, destro ? .rightMouseUp : .leftMouseUp] {
            let e = CGEvent(mouseEventSource: fonte, mouseType: t, mouseCursorPosition: p, mouseButton: b)
            e?.setIntegerValueField(.mouseEventClickState, value: Int64(min(max(volte, 1), 3)))
            e?.post(tap: .cghidEventTap)
        }
    }
    static func tieni(_ giu: Bool) {
        guard giu != premuto else { return }
        premuto = giu
        CGEvent(mouseEventSource: fonte, mouseType: giu ? .leftMouseDown : .leftMouseUp, mouseCursorPosition: dove, mouseButton: .left)?.post(tap: .cghidEventTap)
    }
    static func scorri(_ x: Double, _ y: Double) {
        CGEvent(scrollWheelEvent2Source: fonte, units: .pixel, wheelCount: 2, wheel1: Int32(clamping: Int(y)), wheel2: Int32(clamping: Int(x)), wheel3: 0)?.post(tap: .cghidEventTap)
    }

    static var ultimoTasto = Date.distantPast
    static func scrivi(_ t: String) {
        ultimoTasto = .now
        for c in t {
            // In un testo incollato si va a capo senza "inviare": nelle chat Invio spedisce il messaggio.
            if c == "\n" { tasto(36, t.count > 1 ? [.shift] : []); continue }
            let u = Array(String(c).utf16)
            for giu in [true, false] {
                let e = CGEvent(keyboardEventSource: fonte, virtualKey: 0, keyDown: giu)
                e?.flags = []
                e?.keyboardSetUnicodeString(stringLength: u.count, unicodeString: u)
                e?.post(tap: .cghidEventTap)
            }
        }
    }
    static func tasto(_ k: UInt16, _ m: [Mod]) {
        ultimoTasto = .now
        var f: CGEventFlags = []
        if m.contains(.cmd) { f.insert(.maskCommand) }
        if m.contains(.opt) { f.insert(.maskAlternate) }
        if m.contains(.ctrl) { f.insert(.maskControl) }
        if m.contains(.shift) { f.insert(.maskShift) }
        if (123...126).contains(k) { f.insert(.maskNumericPad); f.insert(.maskSecondaryFn) }
        for giu in [true, false] {
            let e = CGEvent(keyboardEventSource: fonte, virtualKey: k, keyDown: giu)
            e?.flags = f
            e?.post(tap: .cghidEventTap)
        }
    }
    static func cursore(_ da: Int, _ quanti: Int) {
        guard let p = NSWorkspace.shared.frontmostApplication?.processIdentifier, p != getpid() else { return }
        // Prima lasciamo arrivare le lettere già mandate, altrimenti il cursore si sposterebbe sotto di loro.
        let fa = Date.now.timeIntervalSince(ultimoTasto); if fa < 0.05 { usleep(UInt32((0.05 - fa) * 1_000_000)) }
        Occhi.cursore(pid: p, da, quanti)
    }
    /// Trova il tasto giusto per una lettera sulla tastiera impostata sul Mac.
    @discardableResult static func scorciatoia(_ c: String, _ m: [Mod]) -> Bool {
        guard let s = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
              let p = TISGetInputSourceProperty(s, kTISPropertyUnicodeKeyLayoutData) else { return false }
        let d = Unmanaged<CFData>.fromOpaque(p).takeUnretainedValue() as Data
        for k in UInt16(0)..<128 {
            var morti: UInt32 = 0, n = 0, u = [UniChar](repeating: 0, count: 4)
            d.withUnsafeBytes { b in
                _ = UCKeyTranslate(b.bindMemory(to: UCKeyboardLayout.self).baseAddress!, k, UInt16(kUCKeyActionDown), 0, UInt32(LMGetKbdType()), OptionBits(kUCKeyTranslateNoDeadKeysMask), &morti, 4, &n, &u)
            }
            if n > 0, String(utf16CodeUnits: u, count: n) == c.lowercased() { tasto(k, m); return true }
        }
        return false
    }
    /// Preme una scorciatoia scritta come nei menu: ⇧⌘T.
    static func segno(_ s: String) -> Bool {
        let nomi: [Character: Mod] = ["⌃": .ctrl, "⌥": .opt, "⇧": .shift, "⌘": .cmd]
        let m = s.prefix { nomi[$0] != nil }.compactMap { nomi[$0] }, c = String(s.drop { nomi[$0] != nil })
        guard !c.isEmpty else { return false }
        if let k = Finestre.speciali.first(where: { $0.value == c })?.key { tasto(UInt16(k), m); return true }
        return scorciatoia(c, m)
    }
    static func media(_ k: Int) {
        for giu in [true, false] {
            let f = giu ? 0xA00 : 0xB00
            NSEvent.otherEvent(with: .systemDefined, location: .zero, modifierFlags: .init(rawValue: UInt(f)), timestamp: 0, windowNumber: 0, context: nil, subtype: 8, data1: (k << 16) | f, data2: -1)?.cgEvent?.post(tap: .cghidEventTap)
        }
    }

    private static func uscita() -> AudioObjectID? {
        var a = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        var d = AudioObjectID(0), n = UInt32(MemoryLayout<AudioObjectID>.size)
        return AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &a, 0, nil, &n, &d) == noErr ? d : nil
    }
    private static var indirizzoVolume: AudioObjectPropertyAddress { .init(mSelector: AudioObjectPropertySelector(0x766D_7663), mScope: kAudioDevicePropertyScopeOutput, mElement: kAudioObjectPropertyElementMain) }
    static var volume: Double? {
        get { guard let d = uscita() else { return nil }
            var a = indirizzoVolume, v = Float32(0), n = UInt32(4)
            return AudioObjectGetPropertyData(d, &a, 0, nil, &n, &v) == noErr ? Double(v) : nil }
        set { guard let d = uscita(), let x = newValue else { return }
            var a = indirizzoVolume, v = Float32(min(max(x, 0), 1))
            AudioObjectSetPropertyData(d, &a, 0, nil, 4, &v)
            // Se era muto e alzi il volume, deve tornare a sentirsi.
            var b = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyMute, mScope: kAudioDevicePropertyScopeOutput, mElement: kAudioObjectPropertyElementMain), no = UInt32(0)
            if x > 0, AudioObjectHasProperty(d, &b) { AudioObjectSetPropertyData(d, &b, 0, nil, 4, &no) } }
    }

    static var luce: Double? { Luce.adesso }
    private static var voluta: Double?, cambio = false
    /// Mentre il dito scorre ne arrivano tante al secondo: conta sempre l'ultima.
    static func cambiaLuce(_ v: Double) {
        voluta = v
        guard !cambio else { return }
        cambio = true
        Task { while let x = voluta { voluta = nil; await Task.detached { Luce.metti(x) }.value }; cambio = false }
    }

    static func svegliaSchermo() {
        var id = IOPMAssertionID(0)
        IOPMAssertionDeclareUserActivity("Zampino" as CFString, kIOPMUserActiveLocal, &id)
    }
    private static func lancia(_ p: String, _ a: [String]) { let t = Process(); t.executableURL = URL(fileURLWithPath: p); t.arguments = a; try? t.run() }

    /// Da macOS 27 la ricerca è dentro Siri: se è chiusa ⌘Spazio non fa niente, quindi prima la apriamo.
    private static func cerca() {
        let siri = URL(fileURLWithPath: "/System/Applications/Siri AI.app")
        func aperta(_ id: String) -> Bool { !NSRunningApplication.runningApplications(withBundleIdentifier: id).isEmpty }
        guard !aperta("com.apple.campo"), !aperta("com.apple.Spotlight"), FileManager.default.fileExists(atPath: siri.path) else { tasto(49, [.cmd]); return }
        Task {
            _ = try? await NSWorkspace.shared.openApplication(at: siri, configuration: .init())
            try? await Task.sleep(for: .seconds(1.2)); tasto(49, [.cmd])
        }
    }

    static func fai(_ a: Azione) {
        switch a {
        case .missionControl: NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: "/System/Applications/Mission Control.app"), configuration: .init())
        case .spotlight: cerca()
        case .blocca: tasto(12, [.cmd, .ctrl])
        case .spegniSchermo: lancia("/usr/bin/pmset", ["displaysleepnow"])
        case .spegni: break // ci pensa il Custode
        case .stop: lancia("/usr/bin/pmset", ["sleepnow"])
        case .sveglia: svegliaSchermo()
        case .spazioSinistra: tasto(123, [.ctrl])
        case .spazioDestra: tasto(124, [.ctrl])
        }
    }
}
