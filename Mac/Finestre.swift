import AppKit

/// I comandi sull'app davanti parlano direttamente con lei, non con la tastiera: arrivano anche se sopra c'è una finestra di sistema.
nonisolated enum Finestre {
    private static func leggi(_ e: AXUIElement, _ a: String) -> CFTypeRef? { var v: CFTypeRef?; return AXUIElementCopyAttributeValue(e, a as CFString, &v) == .success ? v : nil }
    private static func elemento(_ e: AXUIElement, _ a: String) -> AXUIElement? { guard let v = leggi(e, a), CFGetTypeID(v) == AXUIElementGetTypeID() else { return nil }; return (v as! AXUIElement) }
    private static func app(_ pid: pid_t) -> AXUIElement { let a = AXUIElementCreateApplication(pid); AXUIElementSetMessagingTimeout(a, 1); return a }
    private static func finestra(_ pid: pid_t) -> AXUIElement? {
        let a = app(pid)
        return elemento(a, kAXFocusedWindowAttribute) ?? elemento(a, kAXMainWindowAttribute) ?? (leggi(a, kAXWindowsAttribute) as? [AXUIElement])?.first
    }

    static func chiudi(_ pid: pid_t) -> Bool {
        guard let w = finestra(pid), let b = elemento(w, kAXCloseButtonAttribute) else { return false }
        return premi(b)
    }
    /// Se il comando apre una domanda (“vuoi salvare?”) l'app risponde in ritardo: è comunque partito.
    private static func premi(_ e: AXUIElement) -> Bool { [.success, .cannotComplete].contains(AXUIElementPerformAction(e, kAXPressAction as CFString)) }
    static func tuttoSchermo(_ pid: pid_t) -> Bool {
        guard let w = finestra(pid), let ora = leggi(w, "AXFullScreen") as? Bool else { return false }
        return AXUIElementSetAttributeValue(w, "AXFullScreen" as CFString, (!ora) as CFBoolean) == .success
    }
    static func nascondi(_ pid: pid_t) -> Bool { AXUIElementSetAttributeValue(app(pid), kAXHiddenAttribute as CFString, kCFBooleanTrue) == .success }

    /// Preme la voce di menu che ha quella scorciatoia (⌘ + lettera), senza passare dalla tastiera.
    static func menu(_ pid: pid_t, _ lettera: String) -> Bool {
        guard let barra = elemento(app(pid), kAXMenuBarAttribute), let titoli = leggi(barra, kAXChildrenAttribute) as? [AXUIElement] else { return false }
        for t in titoli.dropFirst() {
            for m in leggi(t, kAXChildrenAttribute) as? [AXUIElement] ?? [] {
                for v in leggi(m, kAXChildrenAttribute) as? [AXUIElement] ?? [] where (leggi(v, kAXMenuItemCmdCharAttribute) as? String)?.uppercased() == lettera && (leggi(v, kAXMenuItemCmdModifiersAttribute) as? Int) == 0 {
                    guard leggi(v, kAXEnabledAttribute) as? Bool != false else { return false }
                    return premi(v)
                }
            }
        }
        return false
    }

    /// Tutte le voci dei menu dell'app, senza entrare nei sottomenu e senza il menu Apple.
    private static func tutte(_ pid: pid_t) -> [(VoceMenu, AXUIElement)] {
        guard let barra = elemento(app(pid), kAXMenuBarAttribute), let titoli = leggi(barra, kAXChildrenAttribute) as? [AXUIElement] else { return [] }
        let chiedi = [kAXTitleAttribute, kAXMenuItemCmdCharAttribute, kAXMenuItemCmdModifiersAttribute, kAXMenuItemCmdVirtualKeyAttribute, kAXChildrenAttribute] as CFArray
        var fuori: [(VoceMenu, AXUIElement)] = [], visti = Set<VoceMenu>()
        for t in titoli.dropFirst() {
            guard let sopra = leggi(t, kAXTitleAttribute) as? String, let m = (leggi(t, kAXChildrenAttribute) as? [AXUIElement])?.first else { continue }
            for v in (leggi(m, kAXChildrenAttribute) as? [AXUIElement] ?? []).prefix(60) {
                var r: CFArray?
                guard AXUIElementCopyMultipleAttributeValues(v, chiedi, [], &r) == .success, let a = r as? [Any], a.count == 5,
                      let nome = a[0] as? String, !nome.isEmpty, (a[4] as? [AnyObject])?.isEmpty != false else { continue }
                let voce = VoceMenu(strada: [sopra, nome], segno: segno(a[1] as? String, a[2] as? Int ?? 0, a[3] as? Int))
                if visti.insert(voce).inserted { fuori.append((voce, v)) }
            }
        }
        return Array(fuori.prefix(300))
    }
    static let speciali = [36: "↩", 48: "⇥", 49: "Spazio", 51: "⌫", 53: "⎋", 117: "⌦", 123: "←", 124: "→", 125: "↓", 126: "↑", 122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12"]
    private static func segno(_ c: String?, _ m: Int, _ k: Int?) -> String {
        let n: UInt32 = c?.unicodeScalars.first?.value ?? 0
        let stampabile = n > 32 && n != 127 && !(0xF700...0xF8FF).contains(n)
        guard let lettera = stampabile ? c?.uppercased() : k.flatMap({ speciali[$0] }) else { return "" }
        let conTasti = m & 8 == 0 || m & 7 != 0
        guard m & 16 == 0, conTasti || lettera.hasPrefix("F") && lettera.count > 1 else { return "" } // quelle col tasto 🌐 non le sappiamo premere
        return (m & 4 != 0 ? "⌃" : "") + (m & 2 != 0 ? "⌥" : "") + (m & 1 != 0 ? "⇧" : "") + (m & 8 == 0 ? "⌘" : "") + lettera
    }
    static func voci(_ pid: pid_t) -> [VoceMenu] { tutte(pid).map(\.0) }
    /// Prima il nome esatto; se l'app l'ha cambiato (Mostra → Nascondi) vale la scorciatoia.
    enum Esito { case fatto, spenta(String), manca }
    static func premi(_ pid: pid_t, _ strada: [String], _ segno: String) -> Esito {
        let t = tutte(pid)
        guard let v = t.first(where: { $0.0.strada == strada }) ?? (segno.isEmpty ? nil : t.first { $0.0.segno == segno }) else { return .manca }
        if leggi(v.1, kAXEnabledAttribute) as? Bool == false { return .spenta(v.0.segno) }
        return premi(v.1) ? .fatto : .spenta(v.0.segno)
    }
}

extension Server {
    /// Le finestre di sistema (permessi, password) non sono "l'app davanti": l'app davanti è quella padrona della barra dei menu.
    static func inPrimoPiano() -> NSRunningApplication? {
        let f = NSWorkspace.shared.frontmostApplication
        if f?.activationPolicy == .regular || f?.processIdentifier == getpid() { return f }
        return NSWorkspace.shared.menuBarOwningApplication ?? f
    }

    /// Fa la cosa, controlla che sia successa e altrimenti dice perché.
    func esegui(_ a: AzioneApp, su id: String, _ u: Cliente) {
        let d = Self.inPrimoPiano()
        guard let r = d?.bundleIdentifier ?? "?" == id ? d : NSRunningApplication.runningApplications(withBundleIdentifier: id).first else { u.canale.manda(Notizia.avviso(L("Quell’app non è più aperta."))); return }
        if r.processIdentifier == getpid() { noi(a); return }
        let pid = r.processIdentifier, nome = r.localizedName ?? L("L’app")
        Task {
            func fuori(_ f: @escaping @Sendable () -> Bool) async -> Bool { await Task.detached(operation: f).value }
            @MainActor func attendi(_ s: Double, _ vero: () -> Bool) async -> Bool { for _ in 0..<Int(s * 10) { if vero() { return true }; try? await Task.sleep(for: .milliseconds(100)) }; return vero() }
            /// Ultima carta: porta l'app davanti e usa la scorciatoia.
            @MainActor func tasti(_ c: String, _ m: [Mod]) async { await Self.porta(r); _ = await attendi(0.8) { r.isActive }; if r.isActive { Mani.scorciatoia(c, m) } else { u.canale.manda(Notizia.avviso(L("\(nome) non risponde: forse sul Mac c’è una domanda aperta. Tocca qui per vedere."))) } }
            switch a {
            case .chiudi: if !(await fuori { Finestre.chiudi(pid) }) { await tasti("w", [.cmd]) }
            case .scheda: if !(await fuori { Finestre.menu(pid, "W") }) { await tasti("w", [.cmd]) }
            case .nuova: await Self.porta(r); if !(await fuori { Finestre.menu(pid, "N") }) { await tasti("n", [.cmd]) }
            case .tuttoSchermo: if !(await fuori { Finestre.tuttoSchermo(pid) }) { await tasti("f", [.cmd, .ctrl]) }
            case .nascondi:
                r.hide()
                if !(await attendi(0.5) { r.isHidden }) { _ = await fuori { Finestre.nascondi(pid) } }
                if !(await attendi(0.7) { r.isHidden }) { u.canale.manda(Notizia.avviso(L("\(nome) non si lascia nascondere."))) }
            case .solo:
                await Self.porta(r)
                var altre = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular && $0.processIdentifier != pid && !$0.isHidden }
                #if DEBUG
                if let p = ProcessInfo.processInfo.environment["ZAMPINO_SOLO_PROVA"] { altre = altre.filter { $0.bundleIdentifier?.hasPrefix(p) == true } }
                #endif
                altre.forEach { $0.hide() }
            case .esci:
                guard id != "com.apple.finder" else { return }
                r.terminate()
                if !(await attendi(3) { r.isTerminated }) { u.canale.manda(Notizia.avviso(L("\(nome) è ancora aperta: forse ti chiede di salvare. Tocca qui per vedere."))) }
            }
        }
    }
    /// `activate()` da un'app che sta nella barra dei menu a volte viene ignorato: aprirla di nuovo funziona sempre.
    static func porta(_ r: NSRunningApplication) async {
        guard !r.isActive, let u = r.bundleURL else { return }
        let c = NSWorkspace.OpenConfiguration(); c.activates = true
        _ = try? await NSWorkspace.shared.openApplication(at: u, configuration: c)
        for _ in 0..<10 where !r.isActive { try? await Task.sleep(for: .milliseconds(50)) }
    }

    private func aperta(_ id: String) -> NSRunningApplication? {
        let d = Self.inPrimoPiano()
        return d?.bundleIdentifier == id ? d : NSRunningApplication.runningApplications(withBundleIdentifier: id).first
    }
    func menu(_ id: String, _ u: Cliente) {
        guard maniLibere, let r = aperta(id), r.processIdentifier != getpid() else { u.canale.manda(Notizia.menu(id: id, [])); return }
        let pid = r.processIdentifier
        Task { let v = await Task.detached { Finestre.voci(pid) }.value; u.canale.manda(Notizia.menu(id: id, v)) }
    }
    func premi(_ id: String, _ strada: [String], _ segno: String, _ u: Cliente) {
        guard let r = aperta(id), r.processIdentifier != getpid() else { u.canale.manda(Notizia.avviso(L("Per questo tasto l’app deve essere aperta."))); return }
        let pid = r.processIdentifier, nome = r.localizedName ?? L("L’app")
        Task {
            await Self.porta(r)
            switch await Task.detached(operation: { Finestre.premi(pid, strada, segno) }).value {
            case .fatto: break
            // Appena un'app arriva davanti le sue voci possono risultare spente anche se non lo sono: la scorciatoia vera gliele fa ricontrollare.
            case .spenta(let s) where r.isActive && Mani.segno(s): break
            default: u.canale.manda(Notizia.avviso(L("Adesso \(nome) non può farlo.")))
            }
        }
    }
    private func noi(_ a: AzioneApp) {
        switch a {
        case .chiudi: NSApp.windows.filter { $0.isVisible && $0.styleMask.contains(.closable) }.forEach { $0.close() }; NSApp.hide(nil)
        case .nascondi: NSApp.hide(nil)
        default: break
        }
    }
}
