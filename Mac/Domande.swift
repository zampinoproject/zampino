import AppKit
import ApplicationServices

/// Le finestre con cui macOS chiede un permesso. Si leggono come sono, e si preme solo il tasto che hai scelto tu sul telefono:
/// se nel frattempo la finestra è cambiata, non si preme niente.
nonisolated enum Domande {
    static let chi: Set<String> = ["com.apple.UserNotificationCenter", "com.apple.SecurityAgent", "com.apple.coreservices.uiagent", "com.apple.accessibility.universalAccessAuthWarn", "com.apple.CoreLocationAgent"]
    @MainActor static func processi() -> [pid_t] { NSWorkspace.shared.runningApplications.filter { chi.contains($0.bundleIdentifier ?? "") }.map(\.processIdentifier) }

    private struct Pezzo { var e: AXUIElement, testo: String, dove: CGRect }
    private struct Trovata { var domanda: Domanda, tasti: [AXUIElement] }

    static func leggi(_ p: [pid_t]) -> Domanda? { trova(p)?.domanda }
    /// Vero se la finestra se n'è andata.
    static func premi(_ id: String, _ n: Int, _ p: [pid_t]) async -> Bool {
        guard let t = trova(p), t.domanda.id == id, t.tasti.indices.contains(n) else { return true }
        AXUIElementPerformAction(t.tasti[n], kAXPressAction as CFString)
        if await andata(id, p) { return true }
        // Certe finestre vogliono un clic vero, come quello che faresti dal trackpad. Solo se sotto c'è proprio quel tasto.
        guard let t = trova(p), t.domanda.id == id, t.tasti.indices.contains(n) else { return true }
        let r = cornice(t.tasti[n]), c = CGPoint(x: r.midX, y: r.midY); var sotto: AXUIElement?
        guard r.width > 0, AXUIElementCopyElementAtPosition(AXUIElementCreateSystemWide(), Float(c.x), Float(c.y), &sotto) == .success, let sotto, CFEqual(sotto, t.tasti[n]) else { return false }
        await MainActor.run { Mani.vai(c); Mani.clic(destro: false, volte: 1) }
        return await andata(id, p)
    }
    private static func andata(_ id: String, _ p: [pid_t]) async -> Bool {
        for _ in 0..<8 { try? await Task.sleep(for: .milliseconds(120)); if leggi(p)?.id != id { return true } }
        return false
    }

    private static func trova(_ p: [pid_t]) -> Trovata? {
        for pid in p {
            let a = AXUIElementCreateApplication(pid); AXUIElementSetMessagingTimeout(a, 0.4)
            for f in valore(a, kAXWindowsAttribute) as? [AXUIElement] ?? [] {
                var testi: [Pezzo] = [], tasti: [Pezzo] = [], campi = false
                raccogli(f, 0, &testi, &tasti, &campi)
                guard let titolo = testi.first, !tasti.isEmpty else { continue }
                let colonna = tasti.count > 1 && abs(tasti[0].dove.midY - tasti[1].dove.midY) > 6
                tasti.sort { colonna ? $0.dove.minY < $1.dove.minY : $0.dove.minX < $1.dove.minX }
                let primo = valore(f, kAXDefaultButtonAttribute).map { $0 as! AXUIElement }
                let nomi = tasti.map(\.testo), corpo = testi.dropFirst().map(\.testo).joined(separator: "\n")
                return Trovata(domanda: Domanda(id: "\(pid)-\(CFHash(f))-\((nomi + [titolo.testo, corpo]).hashValue)", titolo: titolo.testo, testo: corpo, tasti: nomi, primo: primo.flatMap { b in tasti.firstIndex { CFEqual($0.e, b) } }, colonna: colonna, campi: campi), tasti: tasti.map(\.e))
            }
        }
        return nil
    }
    private static func raccogli(_ e: AXUIElement, _ giu: Int, _ testi: inout [Pezzo], _ tasti: inout [Pezzo], _ campi: inout Bool) {
        guard giu < 8 else { return }
        for f in valore(e, kAXChildrenAttribute) as? [AXUIElement] ?? [] {
            switch valore(f, kAXRoleAttribute) as? String {
            case kAXStaticTextRole: if let t = (valore(f, kAXValueAttribute) as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty { testi.append(Pezzo(e: f, testo: String(t.prefix(1200)), dove: .zero)) }
            case kAXButtonRole: if let t = valore(f, kAXTitleAttribute) as? String, !t.isEmpty, valore(f, kAXEnabledAttribute) as? Bool != false { tasti.append(Pezzo(e: f, testo: String(t.prefix(120)), dove: cornice(f))) }
            case kAXTextFieldRole, kAXComboBoxRole: campi = true
            default: raccogli(f, giu + 1, &testi, &tasti, &campi)
            }
        }
    }
    private static func valore(_ e: AXUIElement, _ a: String) -> CFTypeRef? { var r: CFTypeRef?; return AXUIElementCopyAttributeValue(e, a as CFString, &r) == .success ? r : nil }
    private static func cornice(_ e: AXUIElement) -> CGRect {
        var p = CGPoint.zero, s = CGSize.zero
        if let v = valore(e, kAXPositionAttribute) { AXValueGetValue(v as! AXValue, .cgPoint, &p) }
        if let v = valore(e, kAXSizeAttribute) { AXValueGetValue(v as! AXValue, .cgSize, &s) }
        return CGRect(origin: p, size: s)
    }
}
