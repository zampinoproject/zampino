import AppKit
import os

/// Una volta al giorno guarda sul sito se c'è uno Zampino più nuovo. Non manda niente di tuo: scarica un numero e basta.
/// Se premi Aggiorna, scarica quello nuovo, controlla che sia davvero nostro, prende il suo posto e si riapre.
@Observable final class Novita {
    private struct Foglio: Decodable { var mac: String }
    enum Passo: Equatable { case fermo, scarico, installo, male(Guaio) }
    enum Guaio: Error { case rete, falso, posto }
    private(set) var nuova: String?
    private(set) var passo = Passo.fermo
    var lavora: Bool { passo == .scarico || passo == .installo }
    var cerca = UserDefaults.standard.object(forKey: "cercaNovita") as? Bool ?? true { didSet { UserDefaults.standard.set(cerca, forKey: "cercaNovita"); if cerca { Task { await guarda() } } else if !lavora { nuova = nil; passo = .fermo } } }
    static let mia = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"

    private static let prova: URL? = {
        #if DEBUG
        ProcessInfo.processInfo.environment["ZAMPINO_NOVITA_PROVA"].flatMap(URL.init(string:))
        #else
        nil
        #endif
    }()
    private static var foglio: URL? { prova?.appending(path: "versione.json") ?? URL(string: sito + "/versione.json") }
    private static var disco: URL? { prova?.appending(path: "Zampino.dmg") ?? URL(string: "https://github.com/zampinoproject/zampino/releases/latest/download/Zampino.dmg") }

    init() {
        guard !inProva || Self.prova != nil else { return }
        Task { [weak self] in while let self { if self.cerca { await self.guarda() }; try? await Task.sleep(for: .seconds(86400)) } }
    }
    private func guarda() async {
        guard !lavora, let u = Self.foglio, let f = try? await Self.scarica(u, entro: 20), let n = try? JSONDecoder().decode(Foglio.self, from: Data(contentsOf: f)) else { return }
        try? FileManager.default.removeItem(at: f)
        if !lavora { nuova = Self.dopo(n.mac, Self.mia) ? n.mac : nil }
    }
    static func dopo(_ a: String, _ b: String) -> Bool { a.compare(b, options: .numeric) == .orderedDescending }
    /// La strada a mano, se da solo non ci riesce.
    func apri() { if let u = URL(string: sito + "/#installa") { NSWorkspace.shared.open(u) } }

    // MARK: Aggiornarsi

    /// Solo quando lo chiedi tu, e solo da qui: mai dal telefono, perché dopo serve la password sul Mac.
    func aggiorna() {
        guard nuova != nil, !lavora, let u = Self.disco else { return }
        passo = .scarico
        Task {
            do {
                let dmg = try await Self.scarica(u, entro: 180)
                defer { try? FileManager.default.removeItem(at: dmg) }
                passo = .installo
                try await Task.detached(priority: .userInitiated) { try Self.installa(dmg) }.value
                Ripresa.riavvia()
            } catch {
                let g = error as? Guaio ?? .rete
                Logger(subsystem: firma, category: "novita").error("non mi sono aggiornato: \(String(describing: g), privacy: .public)")
                passo = .male(g)
            }
        }
    }
    private static func scarica(_ u: URL, entro: Double) async throws -> URL {
        let c = URLSessionConfiguration.ephemeral; c.timeoutIntervalForRequest = 20; c.timeoutIntervalForResource = entro
        let s = URLSession(configuration: c); defer { s.finishTasksAndInvalidate() }
        guard let (f, r) = try? await s.download(for: URLRequest(url: u, cachePolicy: .reloadIgnoringLocalCacheData)), u.isFileURL || (r as? HTTPURLResponse)?.statusCode == 200 else { throw Guaio.rete }
        let mio = FileManager.default.temporaryDirectory.appending(path: "Zampino-\(UUID().uuidString).dmg")
        try FileManager.default.moveItem(at: f, to: mio); return mio
    }
    nonisolated private static func installa(_ dmg: URL) throws {
        let fm = FileManager.default, qui = Bundle.main.bundleURL
        // Aperto dal disco scaricato, o ancora in quarantena: macOS lo fa girare da una copia che non si può toccare.
        guard !qui.path.contains("/AppTranslocation/"), fm.isWritableFile(atPath: qui.deletingLastPathComponent().path),
              let banco = try? fm.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: qui, create: true) else { throw Guaio.posto }
        defer { try? fm.removeItem(at: banco) }
        let monte = fm.temporaryDirectory.appending(path: "Zampino-\(UUID().uuidString)"), copia = banco.appending(path: "Zampino.app")
        try? fm.createDirectory(at: monte, withIntermediateDirectories: true)
        guard comando("/usr/bin/hdiutil", ["attach", "-nobrowse", "-readonly", "-noautoopen", "-mountpoint", monte.path, dmg.path]) else { throw Guaio.falso }
        defer { _ = comando("/usr/bin/hdiutil", ["detach", "-force", monte.path]); try? fm.removeItem(at: monte) }
        guard (try? fm.copyItem(at: monte.appending(path: "Zampino.app"), to: copia)) != nil else { throw Guaio.falso }
        // Si controlla la copia, non il disco: quello che si guarda è quello che si installa.
        guard nostra(copia), let n = Bundle(url: copia)?.infoDictionary?["CFBundleShortVersionString"] as? String, dopoDi(n) else { throw Guaio.falso }
        guard (try? fm.replaceItemAt(qui, withItemAt: copia, options: .usingNewMetadataOnly)) != nil else { throw Guaio.posto }
    }
    nonisolated private static func dopoDi(_ n: String) -> Bool { n.compare(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0", options: .numeric) == .orderedDescending }
    /// Intera e firmata con la stessa firma di questa. Chi se l'è costruita da sé ha una firma sua, e si aggiorna da sé.
    nonisolated private static func nostra(_ u: URL) -> Bool {
        var io: SecCode?, mio: SecStaticCode?, regola: SecRequirement?, altra: SecStaticCode?
        guard SecCodeCopySelf([], &io) == errSecSuccess, let io, SecCodeCopyStaticCode(io, [], &mio) == errSecSuccess, let mio, SecCodeCopyDesignatedRequirement(mio, [], &regola) == errSecSuccess, let regola,
              SecStaticCodeCreateWithPath(u as CFURL, [], &altra) == errSecSuccess, let altra else { return false }
        return SecStaticCodeCheckValidity(altra, SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSStrictValidate | kSecCSCheckNestedCode), regola) == errSecSuccess
    }
    nonisolated private static func comando(_ p: String, _ a: [String]) -> Bool {
        let t = Process(); t.executableURL = URL(filePath: p); t.arguments = a; t.standardOutput = FileHandle.nullDevice; t.standardError = FileHandle.nullDevice; t.standardInput = FileHandle.nullDevice
        guard (try? t.run()) != nil else { return false }
        t.waitUntilExit(); return t.terminationStatus == 0
    }
}
