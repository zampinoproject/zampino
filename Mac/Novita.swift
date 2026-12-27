import AppKit

/// Una volta al giorno guarda sul sito se c'è uno Zampino più nuovo. Non manda niente di tuo: scarica un numero e basta.
@Observable final class Novita {
    private struct Foglio: Decodable { var mac: String }
    private(set) var nuova: String?
    var cerca = UserDefaults.standard.object(forKey: "cercaNovita") as? Bool ?? true { didSet { UserDefaults.standard.set(cerca, forKey: "cercaNovita"); if cerca { Task { await guarda() } } else { nuova = nil } } }
    static let mia = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"

    init() {
        guard !inProva else { return }
        Task { [weak self] in while let self { if self.cerca { await self.guarda() }; try? await Task.sleep(for: .seconds(86400)) } }
    }
    private func guarda() async {
        guard let u = URL(string: sito + "/versione.json") else { return }
        let r = URLRequest(url: u, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        guard let (d, s) = try? await URLSession(configuration: .ephemeral).data(for: r), (s as? HTTPURLResponse)?.statusCode == 200, let f = try? JSONDecoder().decode(Foglio.self, from: d) else { return }
        nuova = Self.dopo(f.mac, Self.mia) ? f.mac : nil
    }
    static func dopo(_ a: String, _ b: String) -> Bool { a.compare(b, options: .numeric) == .orderedDescending }
    func apri() { if let u = URL(string: sito + "/#installa") { NSWorkspace.shared.open(u) } }
}
