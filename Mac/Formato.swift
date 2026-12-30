import AppKit
import ApplicationServices
import os

/// Un monitor larghissimo sul telefono diventa una strisciolina e non si legge niente.
/// Se davanti al Mac non c'è nessuno, mentre lo guardi dal telefono lo schermo passa a un formato più raccolto. Appena smetti, o qualcuno tocca il mouse, torna com'era.
/// Se Zampino si chiude di colpo ci pensa macOS a rimetterlo a posto: il cambio vale solo finché l'app è viva.
final class Formato {
    private static let chiave = "formatoTelefono"
    var attivo = UserDefaults.standard.object(forKey: chiave) as? Bool ?? true { didSet { if !inProva { UserDefaults.standard.set(attivo, forKey: Self.chiave) }; if !attivo { rimetti() } } }

    private struct Prima { let schermo: CGDirectDisplayID, modo: CGDisplayMode, posti: [(CGDirectDisplayID, CGPoint)]; var finestre: [Finestra] }
    private nonisolated struct Finestra: @unchecked Sendable { let e: AXUIElement, dove: CGRect }
    private var prima: Prima?, scelto: CGDisplayMode?
    /// L'ultima volta che qualcuno ha toccato il Mac con le sue mani, e non dal telefono.
    private var mano = Date.now
    private var ospiti = false, congedo = Date.distantPast
    private var guardano = false, smesso: Date?, dormiva = false
    private var orecchio: CFMachPort?, filo: CFRunLoopSource?, strada = 0.0, mosso = Date.distantPast, cambio = Date.distantPast
    private var giro: Task<Void, Never>?
    private let diario = Logger(subsystem: firma, category: "formato")

    #if DEBUG
    private static let prova = ProcessInfo.processInfo.environment["ZAMPINO_FORMATO_PROVA"].flatMap(Double.init)
    var diProva: String { "formato: \(prima == nil ? "suo" : "telefono"), mani da \(Int(-mano.timeIntervalSinceNow)) s, finestre \(prima?.finestre.count ?? 0)" }
    #else
    private static let prova: Double? = nil
    #endif
    /// Dopo quanto tempo senza mani si pensa che non ci sia nessuno, e quanto si aspetta prima di rimettere tutto a posto.
    private static var attesa: Double { prova ?? 120 }
    private static var pazienza: Double { prova ?? 45 }

    // MARK: Chi c'è davanti

    /// Finché non c'è nessun telefono, tutto quello che si muove lo muove una mano. Va chiamata prima di svegliare lo schermo.
    func arriva() {
        guard !ospiti else { return }; ospiti = true
        let fa = CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: CGEventType(rawValue: ~0)!), quando = Date.now - fa
        if quando > congedo + 1 { mano = max(mano, quando) }
        dormiva = CGDisplayIsAsleep(CGMainDisplayID()) != 0
        ascolta()
    }
    /// L'ultimo telefono se n'è andato.
    func salutano() { guard ospiti else { return }; ospiti = false; congedo = .now; tace() }
    /// Se il mouse non si può ascoltare non si sa chi c'è: allora non si tocca niente.
    private var nessuno: Bool { orecchio != nil && (dormiva || Date.now.timeIntervalSince(mano) > Self.attesa) }
    /// Un tasto che non ha premuto Zampino l'ha premuto qualcuno.
    private func tasti() {
        let k = Date.now - CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: .keyDown)
        if k > max(Mani.ultimoTasto, mano) + 1 { tocca(k) }
    }

    /// I movimenti che manda Zampino portano la sua firma; quelli di un mouse vero non ne hanno nessuna.
    private func ascolta() {
        guard orecchio == nil else { return }
        // Ascoltare i tasti vorrebbe un permesso in più: per quelli basta sapere quando ne è stato premuto uno (vedi `tasti`).
        let tipi: [CGEventType] = [.mouseMoved, .leftMouseDown, .rightMouseDown, .leftMouseDragged, .scrollWheel]
        let maschera = tipi.reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
        orecchio = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .tailAppendEventTap, options: .listenOnly, eventsOfInterest: maschera, callback: { _, t, e, io in
            guard let io else { return Unmanaged.passUnretained(e) }
            let vera = e.getIntegerValueField(.eventSourceUnixProcessID) == 0
            let passo = abs(e.getDoubleValueField(.mouseEventDeltaX)) + abs(e.getDoubleValueField(.mouseEventDeltaY))
            MainActor.assumeIsolated { Unmanaged<Formato>.fromOpaque(io).takeUnretainedValue().sente(t, vera, passo) }
            return Unmanaged.passUnretained(e)
        }, userInfo: Unmanaged.passUnretained(self).toOpaque())
        guard let orecchio else { return }
        filo = CFMachPortCreateRunLoopSource(nil, orecchio, 0); CFRunLoopAddSource(CFRunLoopGetMain(), filo, .commonModes)
    }
    private func tace() {
        if let orecchio { CGEvent.tapEnable(tap: orecchio, enable: false); CFMachPortInvalidate(orecchio) }
        if let filo { CFRunLoopRemoveSource(CFRunLoopGetMain(), filo, .commonModes) }
        orecchio = nil; filo = nil
    }
    private func sente(_ t: CGEventType, _ vera: Bool, _ passo: Double) {
        if t == .tapDisabledByTimeout || t == .tapDisabledByUserInput { if let orecchio { CGEvent.tapEnable(tap: orecchio, enable: true) }; return }
        // Cambiando formato la freccia si sposta da sola: non è una mano.
        guard vera, Date.now.timeIntervalSince(cambio) > 2 else { return }
        if t == .mouseMoved || t == .leftMouseDragged {
            // Un tavolo che trema non conta.
            if Date.now.timeIntervalSince(mosso) > 1 { strada = 0 }
            mosso = .now; strada += passo; guard strada > 40 else { return }
        }
        tocca()
    }
    func tocca(_ quando: Date = .now) { mano = quando; dormiva = false; if prima != nil { diario.notice("qualcuno è al Mac"); rimetti() } }

    // MARK: Il formato

    /// Prima di cominciare a trasmettere: se serve, cambia. Poi ogni tanto si riguarda.
    func apri() async {
        guardano = true; smesso = nil
        await adatta()
        guard giro == nil else { return }
        giro = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(Self.prova == nil ? 3 : 0.5))
                guard let self, !Task.isCancelled else { return }
                if self.orecchio == nil, self.ospiti { self.mano = .now; self.ascolta() }
                self.tasti()
                if self.guardano { await self.adatta() } else if let s = self.smesso, Date.now.timeIntervalSince(s) > Self.pazienza { self.rimetti(); self.giro = nil; return }
            }
        }
    }
    /// Nessuno guarda più. Si aspetta un attimo: spesso si torna subito.
    func chiudi() { guard guardano else { return }; guardano = false; smesso = .now }

    private func adatta() async {
        guard attivo, nessuno, !inProva || Self.prova != nil else { return }
        if let p = prima, let s = scelto {
            // Monitor staccato e riattaccato: macOS può averlo rimesso largo da sé.
            if CGDisplayIsOnline(p.schermo) != 0, CGDisplayIsAsleep(p.schermo) == 0, let ora = CGDisplayCopyDisplayMode(p.schermo), ora.width != s.width || ora.height != s.height { _ = metti(p.schermo, s) }
            return
        }
        // Lo schermo che dormiva ci mette un attimo ad accendersi.
        for _ in 0..<15 where CGDisplayIsAsleep(CGMainDisplayID()) != 0 { try? await Task.sleep(for: .milliseconds(200)) }
        let m = CGEvent(source: nil)?.location ?? .zero, tutti = Self.schermi()
        guard let d = tutti.first(where: { CGDisplayBounds($0).contains(m) }) ?? tutti.first, CGDisplayIsAsleep(d) == 0, CGDisplayIsInMirrorSet(d) == 0,
              let ora = CGDisplayCopyDisplayMode(d), Self.scomodo(ora.width, ora.height),
              let modi = CGDisplayCopyAllDisplayModes(d, [kCGDisplayShowDuplicateLowResolutionModes: true] as CFDictionary) as? [CGDisplayMode] else { return }
        let v = modi.map { Misura(larga: $0.width, alta: $0.height, punti: $0.pixelWidth, giri: $0.refreshRate, buona: $0.isUsableForDesktopGUI()) }
        guard let i = Self.scegli(v) else { return }
        let f = await Task.detached { Self.finestre() }.value
        guard guardano, attivo, nessuno, prima == nil else { return }
        prima = Prima(schermo: d, modo: ora, posti: tutti.map { ($0, CGDisplayBounds($0).origin) }, finestre: f); scelto = modi[i]
        guard metti(d, modi[i]) else { prima = nil; scelto = nil; diario.error("il monitor non accetta il formato"); return }
        diario.notice("formato per il telefono: \(v[i].larga)x\(v[i].alta)")
        try? await Task.sleep(for: .milliseconds(500)) // il tempo di riaccendersi con le misure nuove
    }
    /// Rimette lo schermo com'era, poi ogni finestra al suo posto.
    func rimetti() {
        guard let p = prima else { return }
        prima = nil; scelto = nil
        guard CGDisplayIsOnline(p.schermo) != 0 else { return }
        guard metti(p.schermo, p.modo, p.posti) else { diario.error("non riesco a rimettere il formato di prima"); CGRestorePermanentDisplayConfiguration(); return }
        diario.notice("formato di prima")
        Task.detached { try? await Task.sleep(for: .seconds(1)); Self.riponi(p.finestre) }
    }
    private func metti(_ d: CGDirectDisplayID, _ m: CGDisplayMode, _ posti: [(CGDirectDisplayID, CGPoint)] = []) -> Bool {
        var c: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&c) == .success, let c else { return false }
        guard CGConfigureDisplayWithDisplayMode(c, d, m, nil) == .success else { CGCancelDisplayConfiguration(c); return false }
        if posti.count > 1 { for (s, o) in posti where CGDisplayIsOnline(s) != 0 { CGConfigureDisplayOrigin(c, s, Int32(o.x), Int32(o.y)) } }
        cambio = .now
        return CGCompleteDisplayConfiguration(c, .forAppOnly) == .success
    }

    struct Misura { let larga: Int, alta: Int, punti: Int, giri: Double, buona: Bool }
    /// Troppo largo, o con così tanto posto che su un telefono le scritte spariscono.
    nonisolated static func scomodo(_ l: Int, _ a: Int) -> Bool { a > 0 && (l > 1920 || Double(l) / Double(a) > 2) }
    /// Proporzioni normali, scritte grandi, e se si può nitido: ingrandendo con le dita si legge ancora.
    nonisolated static func scegli(_ v: [Misura]) -> Int? {
        func voto(_ m: Misura) -> (Int, Int, Double) { (m.punti > m.larga ? 1 : 0, -abs(m.larga - 1440), m.giri) }
        return v.indices.filter { let m = v[$0], r = Double(m.larga) / Double(max(m.alta, 1)); return m.buona && (1200...1800).contains(m.larga) && r > 1.45 && r < 1.85 }.max { voto(v[$0]) < voto(v[$1]) }
    }
    private static func schermi() -> [CGDirectDisplayID] {
        var n: UInt32 = 0, ids = [CGDirectDisplayID](repeating: 0, count: 16); CGGetActiveDisplayList(16, &ids, &n)
        return Array(ids.prefix(Int(n)))
    }

    // MARK: Le finestre

    /// Stringendosi, lo schermo stringe anche le finestre: prima ci si segna dov'erano.
    nonisolated private static func finestre() -> [Finestra] {
        guard AXIsProcessTrusted() else { return [] }
        let fine = Date.now + 1.5
        return NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular && $0.processIdentifier != getpid() }.flatMap { p -> [Finestra] in
            guard Date.now < fine else { return [] }
            let a = AXUIElementCreateApplication(p.processIdentifier); AXUIElementSetMessagingTimeout(a, 0.25)
            var r: CFTypeRef?
            guard AXUIElementCopyAttributeValue(a, kAXWindowsAttribute as CFString, &r) == .success, let v = r as? [AXUIElement] else { return [] }
            return v.compactMap { e in AXUIElementSetMessagingTimeout(e, 0.25); return dove(e).map { Finestra(e: e, dove: $0) } }
        }
    }
    nonisolated private static func dove(_ e: AXUIElement) -> CGRect? {
        var p: CFTypeRef?, s: CFTypeRef?, o = CGPoint.zero, m = CGSize.zero
        guard AXUIElementCopyAttributeValue(e, kAXPositionAttribute as CFString, &p) == .success, AXUIElementCopyAttributeValue(e, kAXSizeAttribute as CFString, &s) == .success,
              let p, let s, CFGetTypeID(p) == AXValueGetTypeID(), CFGetTypeID(s) == AXValueGetTypeID(), AXValueGetValue(p as! AXValue, .cgPoint, &o), AXValueGetValue(s as! AXValue, .cgSize, &m) else { return nil }
        return CGRect(origin: o, size: m)
    }
    nonisolated private static func riponi(_ v: [Finestra]) {
        for f in v where dove(f.e).map({ $0 != f.dove }) ?? false {
            var o = f.dove.origin, m = f.dove.size
            guard let p = AXValueCreate(.cgPoint, &o), let s = AXValueCreate(.cgSize, &m) else { continue }
            AXUIElementSetAttributeValue(f.e, kAXPositionAttribute as CFString, p); AXUIElementSetAttributeValue(f.e, kAXSizeAttribute as CFString, s); AXUIElementSetAttributeValue(f.e, kAXPositionAttribute as CFString, p)
        }
    }
}
