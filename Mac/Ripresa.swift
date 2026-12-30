import AppKit
import os

/// Appena acceso il Mac si aprono tante app tutte insieme e per un attimo macOS risponde "no" anche a chi il permesso ce l'ha già.
/// Invece di chiederlo un'altra volta, Zampino aspetta un momento e si riapre da solo. Al massimo tre volte per ogni accensione, poi lo dice.
enum Ripresa {
    private static let d = UserDefaults.standard
    /// Cambia a ogni accensione del Mac.
    private static let accensione: String = {
        var n = 0; sysctlbyname("kern.bootsessionuuid", nil, &n, nil, 0); guard n > 0 else { return "?" }
        var b = [UInt8](repeating: 0, count: n); sysctlbyname("kern.bootsessionuuid", &b, &n, nil, 0)
        return String(decoding: b.prefix { $0 != 0 }, as: UTF8.self)
    }()
    private static var tentativi: Int { d.string(forKey: "ripresaAccensione") == accensione ? d.integer(forKey: "ripresaTentativi") : 0 }

    struct Permessi: OptionSet {
        let rawValue: Int
        init(rawValue: Int) { self.rawValue = rawValue }
        init(mani: Bool, occhi: Bool, file: Bool) { rawValue = (mani ? 1 : 0) | (occhi ? 2 : 0) | (file ? 4 : 0) }
    }
    private static var avuti: Permessi { Permessi(rawValue: d.integer(forKey: "permessiAvuti")) }
    /// Un permesso c'era, manca adesso e il Mac è acceso da poco: non l'ha tolto nessuno. Quelli mai dati non contano.
    static func serve(ora: Permessi, entro: TimeInterval = 600) -> Bool {
        !avuti.subtracting(ora).isEmpty && tentativi < 3 && ProcessInfo.processInfo.systemUptime < entro
    }
    /// Se spariscono a Mac acceso da un pezzo li ha tolti qualcuno, e allora non si insiste.
    static func ricorda(_ ora: Permessi, entro: TimeInterval = 600) {
        let n = ProcessInfo.processInfo.systemUptime >= entro ? ora : avuti.union(ora)
        if n != avuti { d.set(n.rawValue, forKey: "permessiAvuti") }
    }
    /// Si è appena riaperto da sé: nessuno ha chiesto di vedere la finestra.
    static func riaperto() -> Bool { defer { d.removeObject(forKey: "riaperto") }; return d.bool(forKey: "riaperto") }
    static func riapri() {
        let n = tentativi + 1; d.set(accensione, forKey: "ripresaAccensione"); d.set(n, forKey: "ripresaTentativi")
        Logger(subsystem: firma, category: "permessi").notice("macOS non riconosce un permesso già dato: mi riapro, tentativo \(n, privacy: .public)")
        d.set(true, forKey: "riaperto")
        riavvia()
    }
    /// Si chiude e torna. Serve anche dopo un aggiornamento.
    static func riavvia() {
        let p = Process(); p.executableURL = URL(fileURLWithPath: "/bin/sh")
        // Appena un'app si chiude macOS a volte la crede ancora aperta e non la riapre: si insiste finché non c'è davvero.
        let giro = "while /bin/kill -0 \"$0\" 2>/dev/null; do /bin/sleep 0.3; done; for i in 1 2 3 4 5 6 7 8 9 10; do /bin/sleep 1; /usr/bin/open -g \"$1\"; /bin/sleep 1.5; /usr/bin/pgrep -f \"^$2\" >/dev/null && exit 0; done"
        p.arguments = ["-c", giro, "\(getpid())", Bundle.main.bundlePath, Bundle.main.executablePath ?? Bundle.main.bundlePath]
        guard (try? p.run()) != nil else { return }
        NSApp.terminate(nil)
    }
}
