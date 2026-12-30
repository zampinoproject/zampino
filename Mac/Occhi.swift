import AppKit
import ApplicationServices
import CryptoKit
import os
import ScreenCaptureKit
import UniformTypeIdentifiers

/// Guarda quale programma è davanti e se c'è un campo dove scrivere.
nonisolated enum Occhi {
    /// Nei terminali il "campo" è tutta la cronologia: lì non facciamo da specchio.
    private static let senzaSpecchio: Set<String> = ["com.apple.Terminal", "com.googlecode.iterm2", "dev.warp.Warp-Stable", "net.kovidgoyal.kitty", "com.mitchellh.ghostty", "org.alacritty"]

    static func campo(pid: pid_t, app nomeApp: String) -> Fuoco? {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.4)
        func leggi(_ e: AXUIElement, _ a: String) -> CFTypeRef? { var r: CFTypeRef?; return AXUIElementCopyAttributeValue(e, a as CFString, &r) == .success ? r : nil }
        var f = leggi(app, kAXFocusedUIElementAttribute)
        if f == nil { // Chrome e le app fatte con Electron rispondono solo se glielo si chiede
            AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue)
            f = leggi(app, kAXFocusedUIElementAttribute)
        }
        guard let f, CFGetTypeID(f) == AXUIElementGetTypeID() else { return nil }
        let e = f as! AXUIElement
        let ruolo = leggi(e, kAXRoleAttribute) as? String ?? "", sotto = leggi(e, kAXSubroleAttribute) as? String ?? ""
        guard ["AXTextField", "AXTextArea", "AXComboBox", "AXSearchField"].contains(ruolo) else { return nil }
        if ruolo == "AXTextArea" {
            var s = DarwinBoolean(false)
            AXUIElementIsAttributeSettable(e, kAXSelectedTextRangeAttribute as CFString, &s)
            guard s.boolValue else { return nil }
        }
        let nome = ["AXPlaceholderValue", kAXTitleAttribute, kAXDescriptionAttribute].lazy.compactMap { leggi(e, $0) as? String }.first { !$0.isEmpty } ?? ""
        var r = Fuoco(id: UInt(CFHash(e)), segreto: sotto == (kAXSecureTextFieldSubrole as String), suggerimento: String(nome.prefix(60)))
        guard !r.segreto, !senzaSpecchio.contains(nomeApp), let s = leggi(e, kAXSelectedTextRangeAttribute), CFGetTypeID(s) == AXValueGetTypeID() else { return r }
        var c = CFRange()
        guard AXValueGetValue(s as! AXValue, .cfRange, &c), c.location >= 0, c.length >= 0 else { return r }
        let lungo = leggi(e, kAXNumberOfCharactersAttribute) as? Int ?? 0
        if lungo > 4000 {
            let inizio = max(0, c.location - 1500)
            var w = CFRange(location: inizio, length: min(lungo - inizio, 2000)), t: CFTypeRef?
            guard let v = AXValueCreate(.cfRange, &w), AXUIElementCopyParameterizedAttributeValue(e, kAXStringForRangeParameterizedAttribute as CFString, v, &t) == .success, let t = t as? String else { return r }
            r.testo = t; r.da = inizio
        } else {
            let t = leggi(e, kAXValueAttribute) as? String ?? ""
            r.testo = t == (leggi(e, "AXPlaceholderValue") as? String) ? "" : t
        }
        let n = (r.testo! as NSString).length, a = min(max(c.location - r.da, 0), n)
        r.sel = [a, min(c.length, n - a)]
        return r
    }

    static func cursore(pid: pid_t, _ da: Int, _ quanti: Int) {
        let app = AXUIElementCreateApplication(pid); AXUIElementSetMessagingTimeout(app, 0.4)
        var f: CFTypeRef?, c = CFRange(location: max(da, 0), length: max(quanti, 0))
        guard AXUIElementCopyAttributeValue(app, kAXFocusedUIElementAttribute as CFString, &f) == .success, let f, CFGetTypeID(f) == AXUIElementGetTypeID(), let v = AXValueCreate(.cfRange, &c) else { return }
        AXUIElementSetAttributeValue(f as! AXUIElement, kAXSelectedTextRangeAttribute as CFString, v)
    }
}

enum Programmi {
    nonisolated static func tutti() -> [(AppMac, URL)] {
        let casa = FileManager.default.homeDirectoryForCurrentUser.path
        var v: [(AppMac, URL)] = [], visti = Set<String>()
        for d in ["/Applications", "/System/Applications", "/System/Applications/Utilities", "/Applications/Utilities", casa + "/Applications"] {
            for n in (try? FileManager.default.contentsOfDirectory(atPath: d)) ?? [] where n.hasSuffix(".app") && !n.hasPrefix(".") {
                let u = URL(fileURLWithPath: d + "/" + n)
                guard let id = Bundle(url: u)?.bundleIdentifier, visti.insert(id).inserted else { continue }
                v.append((AppMac(id: id, nome: nome(u)), u))
            }
        }
        if let f = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Safari"), visti.insert("com.apple.Safari").inserted { v.append((AppMac(id: "com.apple.Safari", nome: "Safari"), f)) }
        v.append((AppMac(id: "com.apple.finder", nome: "Finder"), URL(fileURLWithPath: "/System/Library/CoreServices/Finder.app")))
        return v.sorted { $0.0.nome.localizedCaseInsensitiveCompare($1.0.nome) == .orderedAscending }
    }
    nonisolated static func nome(_ u: URL) -> String { FileManager.default.displayName(atPath: u.path).replacingOccurrences(of: ".app", with: "") }

    static func disegna(_ i: NSImage, _ lato: Int) -> NSBitmapImageRep {
        let b = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: lato, pixelsHigh: lato, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: b)
        i.draw(in: NSRect(x: 0, y: 0, width: lato, height: lato))
        NSGraphicsContext.restoreGraphicsState()
        return b
    }
    /// L'icona, piccola piccola, e una sigla che cambia solo se cambia il disegno. Niente se l'iPhone ha già proprio quella.
    nonisolated static func icona(_ u: URL, tranne: String?, png: Bool = false) -> (Data, String)? {
        guard let g = CGContext(data: nil, width: 128, height: 128, bitsPerComponent: 8, bytesPerRow: 512, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = NSGraphicsContext(cgContext: g, flipped: false)
        NSWorkspace.shared.icon(forFile: u.path).draw(in: NSRect(x: 0, y: 0, width: 128, height: 128))
        NSGraphicsContext.restoreGraphicsState()
        guard let i = g.makeImage(), let p = g.data else { return nil }
        let segno = SHA256.hash(data: Data(bytesNoCopy: p, count: 512 * 128, deallocator: .none)).prefix(6).map { String(format: "%02x", $0) }.joined()
        guard segno != tranne, let d = (png ? nil : immagine(i, .heic)) ?? immagine(i, .png) else { return nil }
        return (d, segno)
    }
    nonisolated static func immagine(_ i: CGImage, _ t: UTType) -> Data? {
        let d = NSMutableData()
        guard let a = CGImageDestinationCreateWithData(d, t.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(a, i, [kCGImageDestinationLossyCompressionQuality: 0.8] as CFDictionary)
        return CGImageDestinationFinalize(a) ? d as Data : nil
    }

    /// Il colore che si nota di più nell'icona.
    static func colore(_ i: NSImage) -> [Double] {
        let b = disegna(i, 24); var s = [0.0, 0, 0], p = 0.0
        for x in 0..<24 { for y in 0..<24 {
            guard let c = b.colorAt(x: x, y: y), c.alphaComponent > 0.5 else { continue }
            let w = pow(c.saturationComponent, 2) * c.brightnessComponent + 0.001
            s[0] += c.redComponent * w; s[1] += c.greenComponent * w; s[2] += c.blueComponent * w; p += w
        } }
        return p > 2 ? s.map { $0 / p } : [0.62, 0.64, 0.7]
    }
}

/// Manda all'iPhone lo schermo dal vivo. Se macOS lo interrompe, riparte da solo.
final class Schermo {
    private var flusso: SCStream?
    let regia = Regia()
    private(set) var area = CGRect.zero
    /// Finestre da non far vedere al telefono (l'alone attorno allo schermo).
    var nascoste: () -> Set<CGWindowID> = { [] }
    var suFermato: () -> Void = {}
    let formato = Formato()
    static func filtro(_ d: SCDisplay, _ c: SCShareableContent, _ n: Set<CGWindowID>) -> SCContentFilter { SCContentFilter(display: d, excludingWindows: c.windows.filter { n.contains($0.windowID) }) }
    func rifaiFiltro() async {
        guard let flusso, let c = try? await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false), let d = c.displays.first(where: { $0.frame == area }) else { return }
        try? await flusso.updateContentFilter(Self.filtro(d, c, nascoste()))
    }

    #if DEBUG
    var diProva: String { "flusso \(flusso != nil) voluto \(voluto) parte \(parte) tentativi \(tentativi) | " + regia.diProva + " | " + formato.diProva }
    #endif
    private var leggero = false, freccia = true, voluto = false, parte = false, riprova: Task<Void, Never>?, tentativi = 0
    init() {
        regia.suFine = { [weak self] quale, apposta in Task { @MainActor in self?.caduto(quale, apposta) } }
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.cambiato() } }
    }
    /// Leggero: da fuori casa, con i dati del telefono. Più piccolo e meno fitto, ma si legge ancora.
    /// `freccia`: se deve vedersi nel video. Non serve quando la disegna l'iPhone.
    func parti(leggero l: Bool, freccia c: Bool) async {
        if l != leggero || c != freccia { leggero = l; freccia = c; stacca() }
        voluto = true
        guard flusso == nil, !parte else { return }
        parte = true; let f = await cattura(l, c); parte = false
        // Mentre partiva può essere cambiato tutto: chi guardava è andato via, o adesso è lontano.
        guard voluto, l == leggero, c == freccia else { if let f { try? await f.stopCapture() }; if voluto { await parti(leggero: leggero, freccia: freccia) }; return }
        guard let f else { ritenta(); return }
        flusso = f; await rifaiFiltro()
        #if DEBUG
        // Per provare: ogni tanti secondi la cattura muore, come quando la chiude macOS.
        if let n = ProcessInfo.processInfo.environment["ZAMPINO_FERMA_PROVA"].flatMap(Double.init) { Task { try? await Task.sleep(for: .seconds(n)); try? await f.stopCapture(); regia.suFine(ObjectIdentifier(f), false) } }
        #endif
        try? await Task.sleep(for: .seconds(5)); if flusso === f { tentativi = 0 }
    }
    private func cattura(_ l: Bool, _ mostra: Bool) async -> SCStream? {
        // Senza permesso non si chiede niente a macOS: farebbe comparire una domanda sul Mac.
        guard CGPreflightScreenCaptureAccess() else { return nil }
        await formato.apri()
        guard let c = try? await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false) else { return nil }
        let m = CGEvent(source: nil)?.location ?? .zero
        guard let d = c.displays.first(where: { $0.frame.contains(m) }) ?? c.displays.first else { return nil }
        area = d.frame; formato.su(d.displayID)
        let f = Self.filtro(d, c, nascoste()), k = SCStreamConfiguration(), veri = Double(d.width) * Double(f.pointPixelScale), w = min(veri, l ? 1100 : 1920)
        k.width = Int(w / 2) * 2; k.height = Int((w * Double(d.height) / Double(d.width) / 2).rounded()) * 2
        k.minimumFrameInterval = CMTime(value: 1, timescale: l ? 30 : 60); k.showsCursor = mostra; k.queueDepth = 5
        k.pixelFormat = kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange; k.colorSpaceName = CGColorSpace.sRGB; k.colorMatrix = CGDisplayStream.yCbCrMatrix_ITU_R_709_2
        let s = SCStream(filter: f, configuration: k, delegate: regia)
        do { try s.addStreamOutput(regia, type: .screen, sampleHandlerQueue: regia.coda); try await s.startCapture() } catch { return nil }
        return s
    }
    private func stacca() { let f = flusso; flusso = nil; if let f { Task { try? await f.stopCapture() } } }
    func ferma() { voluto = false; formato.chiudi(); riprova?.cancel(); riprova = nil; tentativi = 0; stacca() }

    private func caduto(_ quale: ObjectIdentifier, _ apposta: Bool) {
        guard let f = flusso, ObjectIdentifier(f) == quale else { return }
        flusso = nil
        Logger(subsystem: firma, category: "schermo").notice("macOS ha fermato lo schermo, apposta: \(apposta, privacy: .public)")
        if apposta { ferma(); suFermato() } else { ritenta() }
    }
    private func ritenta() {
        guard voluto, riprova == nil else { return }
        tentativi += 1; let attesa = min(3, 0.3 * Double(tentativi))
        riprova = Task { [weak self] in try? await Task.sleep(for: .seconds(attesa)); guard let self, !Task.isCancelled else { return }; self.riprova = nil; if self.voluto { await self.parti(leggero: self.leggero, freccia: self.freccia) } }
    }
    /// Attaccato un monitor, cambiata la risoluzione, riaperto il coperchio.
    private func cambiato() { guard voluto, flusso != nil else { return }; stacca(); tentativi = 0; ritenta() }
}
