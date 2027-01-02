import AppKit
import ApplicationServices
import os

/// Un monitor larghissimo sul telefono diventa una strisciolina e non si legge niente.
/// Dalla pagina del Mac, sul telefono, un interruttore lo passa a un formato più raccolto. Il monitor lo allargherebbe fino ai bordi, tutto schiacciato: allora resta nero.
/// Da sola non cambia mai. Torna com'era spegnendo l'interruttore, chiudendo l'app sul telefono, smettendo di guardare, o appena qualcuno tocca il Mac.
/// Se Zampino si chiude di colpo ci pensa macOS a rimetterlo a posto: il cambio vale solo finché l'app è viva.
final class Formato {
    /// L'interruttore, e se ha senso farlo vedere: su uno schermo che si legge già bene non serve.
    private(set) var acceso = false { didSet { if acceso != oldValue { suCambio() } } }
    private(set) var serve = false { didSet { if serve != oldValue { suCambio() } } }
    var suCambio: () -> Void = {}

    private struct Prima { let schermo: CGDirectDisplayID, modo: CGDisplayMode, posti: [(CGDirectDisplayID, CGPoint)]; var finestre: [Finestra] }
    private nonisolated struct Finestra: @unchecked Sendable { let e: AXUIElement, dove: CGRect }
    private var prima: Prima?, scelto: CGDisplayMode?
    /// L'ultima volta che qualcuno ha toccato il Mac con le sue mani, e non dal telefono.
    private var mano = Date.now
    private var addio: Task<Void, Never>?
    private var guardano = false, smesso: Date?
    private var orecchio: CFMachPort?, filo: CFRunLoopSource?, strada = 0.0, mosso = Date.distantPast, cambio = Date.distantPast
    private var giro: Task<Void, Never>?
    private let diario = Logger(subsystem: firma, category: "formato")

    #if DEBUG
    var diProva: String { "formato: \(prima == nil ? "suo" : "telefono"), acceso \(acceso) serve \(serve), finestre \(prima?.finestre.count ?? 0), luce \(luce)" }
    /// Quanto è chiaro il bianco sul monitor: 0 è nero.
    private var luce: Double { var r = [CGGammaValue](repeating: 0, count: 256), g = r, b = r, n: UInt32 = 0; CGGetDisplayTransferByTable(prima?.schermo ?? CGMainDisplayID(), 256, &r, &g, &b, &n); return n > 0 ? Double(r[Int(n) - 1]) : -1 }
    #endif
    /// Quanto si aspetta, quando nessuno guarda più, prima di rimettere tutto a posto.
    private static let pazienza = 20.0

    // MARK: Chi c'è davanti

    /// Arriva un telefono: se era solo caduta la linea, resta tutto com'è.
    func arriva() { addio?.cancel(); addio = nil }
    /// L'ultimo telefono se n'è andato: la levetta si spegne e il monitor torna suo. Un attimo si aspetta, per una linea che cade e si riprende.
    func salutano() {
        guard acceso, addio == nil else { return }
        addio = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard let self, !Task.isCancelled else { return }
            self.addio = nil; self.acceso = false; self.rimetti()
        }
    }
    /// Un tasto che non ha premuto Zampino l'ha premuto qualcuno.
    private func tasti() {
        let k = Date.now - CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: .keyDown)
        if k > max(Mani.ultimoTasto, mano) + 1 { tocca() }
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
        guard let o = orecchio else { return }; let f = filo
        orecchio = nil; filo = nil; CGEvent.tapEnable(tap: o, enable: false)
        // Può averlo chiesto proprio lui, mentre raccontava un movimento: si chiude appena ha finito.
        Task { if let f { CFRunLoopRemoveSource(CFRunLoopGetMain(), f, .commonModes) }; CFMachPortInvalidate(o) }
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
    /// Qualcuno è davanti al Mac: il monitor serve a lui.
    func tocca() { guard prima != nil else { return }; mano = .now; diario.notice("qualcuno è al Mac"); acceso = false; rimetti() }

    // MARK: Il formato

    /// L'interruttore, dal telefono.
    func metti(_ si: Bool) async { if si { mano = .now; acceso = true; if guardano { await adatta() } } else { acceso = false; rimetti() } }
    /// Lo schermo che si sta trasmettendo: si vede bene da solo o no?
    func su(_ d: CGDirectDisplayID) { serve = prima != nil || Self.modo(d) != nil }

    /// Prima di cominciare a trasmettere: se l'interruttore è acceso, cambia. Poi ogni tanto si riguarda.
    func apri() async {
        guardano = true; smesso = nil
        await adatta()
        guard giro == nil else { return }
        giro = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard let self, !Task.isCancelled else { return }
                if self.prima != nil { self.tasti() }
                if let p = self.prima { self.buio(p.schermo) } // anche se nessuno guarda più: finché è schiacciato non si vede
                if self.guardano { if self.prima != nil { await self.adatta() } } else if let s = self.smesso, Date.now.timeIntervalSince(s) > Self.pazienza { self.rimetti(); self.giro = nil; return }
            }
        }
    }
    /// Nessuno guarda più. Si aspetta un attimo: spesso si torna subito.
    func chiudi() { guard guardano else { return }; guardano = false; smesso = .now }

    private func adatta() async {
        guard acceso else { return }
        if let p = prima, let s = scelto {
            // Monitor staccato e riattaccato: macOS può averlo rimesso largo da sé.
            if CGDisplayIsOnline(p.schermo) != 0, CGDisplayIsAsleep(p.schermo) == 0, let ora = CGDisplayCopyDisplayMode(p.schermo), ora.width != s.width || ora.height != s.height { _ = metti(p.schermo, s) }
            buio(p.schermo) // Night Shift e il risveglio rimettono i colori
            return
        }
        // Lo schermo che dormiva ci mette un attimo ad accendersi.
        for _ in 0..<15 where CGDisplayIsAsleep(CGMainDisplayID()) != 0 { try? await Task.sleep(for: .milliseconds(200)) }
        let m = CGEvent(source: nil)?.location ?? .zero, tutti = Self.schermi()
        guard let d = tutti.first(where: { CGDisplayBounds($0).contains(m) }) ?? tutti.first, CGDisplayIsAsleep(d) == 0, let (ora, nuovo) = Self.modo(d) else { return }
        let f = await Task.detached { Self.finestre() }.value
        guard guardano, acceso, prima == nil else { return }
        // Il monitor sta per diventare nero: se non ci si accorge di chi tocca il mouse, non si fa.
        ascolta(); guard orecchio != nil else { acceso = false; return }
        prima = Prima(schermo: d, modo: ora, posti: tutti.map { ($0, CGDisplayBounds($0).origin) }, finestre: f); scelto = nuovo; mano = .now
        buio(d)
        guard metti(d, nuovo) else { prima = nil; scelto = nil; colori(); tace(); acceso = false; diario.error("il monitor non accetta il formato"); return }
        diario.notice("formato per il telefono: \(nuovo.width)x\(nuovo.height)")
        // Appena cambiato formato macOS rimette i colori, anche più di una volta: per qualche secondo si insiste.
        Task { [weak self] in for _ in 0..<220 { guard let self, self.prima?.schermo == d else { return }; self.buio(d); try? await Task.sleep(for: .milliseconds(30)) } }
        try? await Task.sleep(for: .milliseconds(500)) // il tempo di riaccendersi con le misure nuove
    }
    /// Nero sul monitor, non per chi guarda dal telefono: si spengono i colori in uscita, non l'immagine. Se Zampino si chiude li rimette macOS.
    private func buio(_ d: CGDirectDisplayID) { if CGSetDisplayTransferByFormula(d, 0, 0, 1, 0, 0, 1, 0, 0, 1) != .success { diario.error("il monitor non diventa nero") } }
    private func colori() { CGDisplayRestoreColorSyncSettings() }
    /// Rimette lo schermo com'era, poi ogni finestra al suo posto.
    func rimetti() {
        guard let p = prima else { return }
        prima = nil; scelto = nil; tace()
        defer { colori() }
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

    /// Com'è adesso e come potrebbe essere. Niente, se si legge già bene o il monitor non sa fare altro.
    private static func modo(_ d: CGDirectDisplayID) -> (CGDisplayMode, CGDisplayMode)? {
        guard CGDisplayIsInMirrorSet(d) == 0, let ora = CGDisplayCopyDisplayMode(d), scomodo(ora.width, ora.height),
              let modi = CGDisplayCopyAllDisplayModes(d, [kCGDisplayShowDuplicateLowResolutionModes: true] as CFDictionary) as? [CGDisplayMode],
              let i = scegli(modi.map { Misura(larga: $0.width, alta: $0.height, punti: $0.pixelWidth, giri: $0.refreshRate, buona: $0.isUsableForDesktopGUI()) }) else { return nil }
        return (ora, modi[i])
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
