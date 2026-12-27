import UIKit

/// Le icone delle app del Mac, tenute da parte: la prossima volta si vedono subito e non devono rifare il viaggio.
nonisolated struct Icone: Sendable {
    private(set) var segni: [String: String] = [:]
    private var dove: URL?
    private static func cartella(_ mac: String) -> URL { URL.cachesDirectory.appending(path: "icone").appending(path: mac.filter { $0.isLetter || $0.isNumber }) }

    init() {}
    init(mac: String) {
        let d = Self.cartella(mac); dove = d
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        for f in (try? FileManager.default.contentsOfDirectory(atPath: d.path)) ?? [] { if let i = f.lastIndex(of: "@") { segni[String(f[..<i])] = String(f[f.index(after: i)...]) } }
    }
    func tutte() -> [(String, UIImage)] { segni.compactMap { id, s in dove.flatMap { UIImage(contentsOfFile: $0.appending(path: id + "@" + s).path) }.map { (id, $0) } } }
    mutating func tieni(_ id: String, _ segno: String, _ d: Data) {
        guard let dove, !id.contains("/"), !id.hasPrefix("."), segno.allSatisfy(\.isHexDigit) else { return }
        if let v = segni[id] { try? FileManager.default.removeItem(at: dove.appending(path: id + "@" + v)) }
        if (try? d.write(to: dove.appending(path: id + "@" + segno))) != nil { segni[id] = segno }
    }
    static func butta(_ mac: String) { try? FileManager.default.removeItem(at: cartella(mac)) }
}
