import AppKit
import IOKit.ps
import os

/// Se il Mac resta chiuso e senza corrente per tre minuti, lo spegne del tutto: nella borsa non consuma più niente.
/// Prima chiede alle app di chiudersi con le buone. Se qualcuna ha cose da salvare non si spegne e lo dice, a meno che non si sia scelto di spegnere lo stesso.
@Observable final class Custode {
    enum Permesso { case si, no, daChiedere }
    private static let chiave = "spegniChiuso"
    private(set) var attivo = UserDefaults.standard.bool(forKey: chiave)
    /// Spegne anche se qualche app ha cose non salvate, che così si perdono. Di partenza no: lo si sceglie sul Mac.
    var perForza = UserDefaults.standard.bool(forKey: "spegniPerForza") { didSet { if !inProva { UserDefaults.standard.set(perForza, forKey: "spegniPerForza") } } }
    private(set) var permesso = Permesso.daChiedere
    var suAvviso: (String) -> Void = { _ in }
    var suSpengo: (_ daSolo: Bool) -> Void = { _ in }
    /// Le app che hanno cose da salvare, per cui non si è spento.
    var suResta: ([String]) -> Void = { _ in }
    /// Chiuso com'è ci ha già provato, e un'app aveva cose da salvare: non insiste finché non lo riapri.
    @ObservationIgnored private var rinuncio = false
    /// Lo si sta tenendo sveglio apposta: intanto si aspetta.
    var inPausa: () -> Bool = { false }
    @ObservationIgnored private var spengo = false
    @ObservationIgnored private var da: Date?
    @ObservationIgnored private var avvisato = false
    @ObservationIgnored private var fermo: Date?
    @ObservationIgnored private let diario = Logger(subsystem: firma, category: "custode")
    /// Quello che vede l'iPhone: 0 spento, 1 acceso, 2 acceso ma manca il sì di macOS.
    var stato: Int { !attivo ? 0 : permesso == .si ? 1 : 2 }

    init() {
        Task { [weak self] in
            var n = 0
            while let self {
                // Appena acceso macOS può dire "no" per sbaglio: finché non è un sì si riguarda ogni tanto.
                if n % 6 == 0, self.permesso != .si { await self.controlla() }
                n += 1
                if self.attivo { await self.guarda() }; try? await Task.sleep(for: .seconds(Self.prova == nil ? 5 : 1))
            }
        }
    }
    func metti(_ si: Bool) { attivo = si; da = nil; fermo = nil; if !inProva { UserDefaults.standard.set(si, forKey: Self.chiave) }; Task { await controlla() } }

    // MARK: Il permesso

    /// macOS vuole un sì, una volta sola, per lasciarsi spegnere da un'app. La domanda compare solo se `chiedi`, cioè dal menu sul Mac: mai dal telefono.
    func controlla(chiedi: Bool = false) async {
        if Self.prova != nil { permesso = .si; return }
        let s = await Task.detached { () -> OSStatus in
            var m = NSAppleEventDescriptor(bundleIdentifier: "com.apple.loginwindow").aeDesc!.pointee
            return AEDeterminePermissionToAutomateTarget(&m, AEEventClass(kCoreEventClass), AEEventID(kAEShutDown), chiedi)
        }.value
        permesso = s == noErr ? .si : s == OSStatus(errAEEventNotPermitted) ? .no : .daChiedere
    }

    // MARK: Chiuso e senza corrente

    static func leggi(_ cosa: String) -> Any? {
        let r = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain")); guard r != 0 else { return nil }; defer { IOObjectRelease(r) }
        return IORegistryEntryCreateCFProperty(r, cosa as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
    }
    private static func chiuso() -> Bool { leggi("AppleClamshellState") as? Bool ?? false }
    /// Quanta batteria resta, da 0 a 1.
    static func carica() -> Double? {
        if let p = prova, let t = try? String(contentsOfFile: p, encoding: .utf8), let l = t.firstMatch(of: /livello=(\d+)/) { return Double(l.1).map { $0 / 100 } }
        guard let i = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(), let l = IOPSCopyPowerSourcesList(i)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for s in l { if let d = IOPSGetPowerSourceDescription(i, s)?.takeUnretainedValue() as? [String: Any], d[kIOPSTypeKey] as? String == kIOPSInternalBatteryType, let c = d[kIOPSCurrentCapacityKey] as? Double, let m = d[kIOPSMaxCapacityKey] as? Double, m > 0 { return c / m } }
        return nil
    }
    static func aBatteria() -> Bool {
        if let p = prova { return (try? String(contentsOfFile: p, encoding: .utf8))?.contains("batteria") == true }
        guard let i = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(), let t = IOPSGetProvidingPowerSourceType(i)?.takeUnretainedValue() else { return false }
        return t as String == kIOPMBatteryPowerKey
    }
    /// Nelle prove lo stato si legge da un file e non si spegne niente davvero.
    private static var prova: String? {
        #if DEBUG
        ProcessInfo.processInfo.environment["ZAMPINO_CUSTODE_PROVA"] ?? (inProva ? "/dev/null" : nil)
        #else
        nil
        #endif
    }
    private static var tocca: Bool {
        if let p = prova { return (try? String(contentsOfFile: p, encoding: .utf8))?.contains("chiuso batteria") == true }
        return chiuso() && aBatteria()
    }
    private static var attesa: Double { prova == nil ? 180 : 6 }

    private func guarda() async {
        guard Self.tocca, !inPausa() else { da = nil; avvisato = false; fermo = nil; rinuncio = false; return }
        guard !rinuncio else { return }
        let inizio = da ?? .now; da = inizio
        let t = Date.now.timeIntervalSince(inizio)
        if t > Self.attesa * 2 / 3, !avvisato { avvisato = true; suAvviso(L("Sono chiuso e senza corrente: tra un minuto mi spengo.")) }
        // Se macOS non si è spento, si riprova con calma.
        guard t >= Self.attesa, permesso == .si, fermo.map({ Date.now.timeIntervalSince($0) > Self.attesa }) ?? true else { return }
        await spegni(daSolo: true, comunque: perForza)
    }
    /// Chiesto adesso, dall'iPhone.
    func subito(comunque: Bool = false) {
        guard !spengo else { return }
        Task {
            await controlla()
            guard permesso == .si else { suAvviso(L("Per spegnermi serve un sì sul Mac: zampa in alto, “Permetti a Zampino di spegnere il Mac”.")); return }
            await spegni(daSolo: false, comunque: comunque || perForza)
        }
    }
    private func app() -> [NSRunningApplication] {
        #if DEBUG
        if Self.prova != nil { let solo = ProcessInfo.processInfo.environment["ZAMPINO_CUSTODE_SOLO"]; return NSWorkspace.shared.runningApplications.filter { solo != nil && $0.bundleIdentifier == solo } }
        #endif
        return NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular && $0.bundleIdentifier != "com.apple.finder" && $0.processIdentifier != getpid() }
    }
    private func spegni(daSolo: Bool, comunque: Bool) async {
        guard !spengo else { return }; spengo = true; defer { spengo = false }
        // Senza il sì di macOS le app si chiuderebbero per niente: lo si controlla prima di toccarle.
        await controlla(); guard permesso == .si else { return }
        diario.notice("\(daSolo ? "chiuso e senza corrente" : "chiesto dall'iPhone", privacy: .public): chiedo alle app di chiudersi")
        app().forEach { $0.terminate() }
        for _ in 0..<(Self.prova != nil ? 4 : daSolo ? 60 : 20) {
            if app().isEmpty { break }
            try? await Task.sleep(for: .seconds(1))
            // Aperto o attaccato alla corrente proprio adesso: ci si ferma.
            guard !daSolo || attivo && Self.tocca && !inPausa() else { da = nil; diario.notice("ripensato"); return }
        }
        let restano = app()
        if !restano.isEmpty {
            guard comunque else {
                diario.notice("\(restano.count, privacy: .public) app con cose da salvare: non mi spengo")
                rinuncio = daSolo; suResta(restano.compactMap(\.localizedName)); if Self.prova != nil { print("RESTA ACCESO"); fflush(stdout) }; return
            }
            diario.notice("\(restano.count, privacy: .public) app non si chiudono: le chiudo io")
            restano.forEach { $0.forceTerminate() }
            try? await Task.sleep(for: .seconds(2))
            guard !daSolo || attivo && Self.tocca && !inPausa() else { da = nil; diario.notice("ripensato"); return }
        }
        fermo = .now; suSpengo(daSolo); try? await Task.sleep(for: .milliseconds(400))
        if Self.prova != nil { print("SPENTO (per finta)"); fflush(stdout); return }
        diario.notice("mi spengo")
        do {
            _ = try NSAppleEventDescriptor(eventClass: AEEventClass(kCoreEventClass), eventID: AEEventID(kAEShutDown), targetDescriptor: NSAppleEventDescriptor(bundleIdentifier: "com.apple.loginwindow"), returnID: AEReturnID(kAutoGenerateReturnID), transactionID: AETransactionID(kAnyTransactionID)).sendEvent(options: [.noReply], timeout: 10)
        } catch { diario.error("macOS non mi lascia spegnere: \(error.localizedDescription, privacy: .public)"); suAvviso(L("macOS non mi lascia spegnere.")); await controlla() }
    }
}
