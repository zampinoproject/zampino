import Foundation

/// Sposta, crea e mette a posto quello che chiede l'iPhone. Non sovrascrive e non cancella mai niente.
nonisolated enum Facchino {
    struct Mossa: Sendable { let da: URL, a: URL }
    private static let serve = Cartelle.Errore(testo: L("Prima serve il permesso per i file: sul Mac apri Zampino e premi Attiva. Una volta sola."))

    /// Una cartella dove si può mettere qualcosa.
    static func meta(_ p: String) throws -> URL {
        if Cartelle.chiusa(p) { throw serve }
        guard let u = Cartelle.lecito(p) else { throw Cartelle.Errore(testo: L("In questa cartella non si può mettere niente dall’iPhone.")) }
        if Cartelle.chiusa(u.path) { throw serve }
        let r = try? u.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
        guard r?.isDirectory == true, r?.isPackage != true else { throw Cartelle.Errore(testo: L("Quella cartella non c’è più.")) }
        return u
    }
    /// Una cosa da spostare. Se è un collegamento si sposta lui, non quello a cui porta. I posti del Mac (Scrivania, dischi…) restano dove sono.
    static func cosa(_ p: String) throws -> URL {
        let q = URL(fileURLWithPath: p).standardizedFileURL, nome = q.lastPathComponent
        let u = try meta(q.deletingLastPathComponent().path).appending(path: nome)
        if Cartelle.chiusa(u.path) { throw serve }
        let c = Cartelle.casa.path, fissi = ["Desktop", "Documents", "Downloads", "Pictures", "Movies", "Music", "Library", "Public", "Applications"].map { c + "/" + $0 } + [c, Cartelle.nuvola.path]
        guard !nome.hasPrefix("."), !fissi.contains(where: { $0.caseInsensitiveCompare(u.path) == .orderedSame }), u.deletingLastPathComponent().path != "/Volumes" else { throw Cartelle.Errore(testo: L("“\(nome)” serve al Mac dov’è.")) }
        guard (try? u.checkResourceIsReachable()) == true else { throw Cartelle.Errore(testo: L("“\(nome)” non c’è più.")) }
        return u
    }
    static func nome(_ n: String) throws -> String {
        let s = String(n.map { "/:\0\n\r".contains($0) ? "-" : $0 }).trimmingCharacters(in: .whitespacesAndNewlines), p = String(s.drop { $0 == "." })
        guard !p.isEmpty else { throw Cartelle.Errore(testo: L("Serve un nome.")) }
        guard p.utf8.count <= 240 else { throw Cartelle.Errore(testo: L("Il nome è troppo lungo.")) }
        return p
    }
    /// Il primo nome libero: foto.jpg, foto 2.jpg, foto 3.jpg…
    static func libero(_ d: URL, _ nome: String) -> URL {
        let n = nome as NSString, est = n.pathExtension; var u = d.appending(path: nome), i = 2
        while (try? u.checkResourceIsReachable()) == true { u = d.appending(path: "\(n.deletingPathExtension) \(i)" + (est.isEmpty ? "" : ".\(est)")); i += 1 }
        return u
    }

    static func crea(_ n: String, in p: String) throws -> String {
        let d = try meta(p), pulito = try nome(n), u = d.appending(path: pulito)
        guard (try? u.checkResourceIsReachable()) != true else { throw Cartelle.Errore(testo: L("Qui c’è già “\(pulito)”.")) }
        do { try FileManager.default.createDirectory(at: u, withIntermediateDirectories: false) } catch { throw Cartelle.Errore(testo: Cartelle.spiega(error)) }
        return pulito
    }
    static func sposta(_ l: [String], in p: String) -> (mosse: [Mossa], problema: String?) {
        var fatte: [Mossa] = [], guai: [String] = []
        do {
            let d = try meta(p)
            for q in l.prefix(2000) {
                do {
                    let u = try cosa(q)
                    if u.deletingLastPathComponent().path == d.path { continue }
                    guard d.path != u.path, !d.path.hasPrefix(u.path + "/") else { throw Cartelle.Errore(testo: L("“\(u.lastPathComponent)” non può finire dentro sé stessa.")) }
                    let a = libero(d, u.lastPathComponent)
                    try FileManager.default.moveItem(at: u, to: a); fatte.append(Mossa(da: u, a: a))
                } catch { guai.append((error as? Cartelle.Errore)?.testo ?? Cartelle.spiega(error)) }
            }
        } catch { guai.append((error as? Cartelle.Errore)?.testo ?? Cartelle.spiega(error)) }
        return (fatte, guai.isEmpty ? nil : guai.count == 1 ? guai[0] : L("\(guai[0]) E altre \(guai.count - 1) cose sono rimaste dov’erano."))
    }
    /// Annulla: ognuno torna dov'era, se il posto è ancora libero.
    static func rimetti(_ m: [Mossa]) -> String? {
        var guai = 0
        for x in m.reversed() { do { try FileManager.default.moveItem(at: x.a, to: x.da) } catch { guai += 1 } }
        return guai == 0 ? nil : guai == 1 ? L("Una cosa non è potuta tornare dov’era.") : L("\(guai) cose non sono potute tornare dov’erano.")
    }
}

/// Un file che sta arrivando dall'iPhone: si scrive da parte, e va al suo posto solo quando c'è tutto.
struct ArrivoDaiPhone { let nome: String, dentro: String, posto: URL, mano: FileHandle, totale: Int; var presi = 0 }

extension Cliente {
    func accetta(_ id: Int, _ n: String, _ byte: Int, in p: String) {
        do {
            let d = try Facchino.meta(p), nome = try Facchino.nome((n as NSString).lastPathComponent)
            for (dove, v) in [(d, L("Su quel disco")), (FileManager.default.temporaryDirectory, L("Sul Mac"))] {
                if let libero = try? dove.resourceValues(forKeys: [.volumeAvailableCapacityKey]).volumeAvailableCapacity, byte > libero - 200_000_000 { throw Cartelle.Errore(testo: L("\(v) non c’è abbastanza spazio per “\(nome)”.")) }
            }
            let t = Cartelle.temporaneo("arrivo")
            guard byte >= 0, arrivi[id] == nil, FileManager.default.createFile(atPath: t.path, contents: nil) else { throw Cartelle.Errore(testo: L("Non riesco a salvare “\(nome)” sul Mac.")) }
            arrivi[id] = ArrivoDaiPhone(nome: nome, dentro: p, posto: t, mano: try FileHandle(forWritingTo: t), totale: byte)
        } catch { canale.manda(Notizia.consegnato(id: id, problema: (error as? Cartelle.Errore)?.testo ?? error.localizedDescription)) }
    }
    func pezzo(_ id: Int, _ d: Data) {
        guard let a = arrivi[id] else { return }
        do {
            guard a.presi + d.count <= a.totale else { throw Cartelle.Errore(testo: "") }
            try a.mano.write(contentsOf: d); arrivi[id]?.presi += d.count
        } catch { butta(id); canale.manda(Notizia.consegnato(id: id, problema: L("Non riesco a salvare “\(a.nome)” sul Mac."))) }
    }
    func consegna(_ id: Int) {
        guard let a = arrivi[id] else { return }
        try? a.mano.close()
        guard a.presi == a.totale else { butta(id); canale.manda(Notizia.consegnato(id: id, problema: L("“\(a.nome)” non è arrivato intero. Riprova."))); return }
        arrivi[id] = nil
        Task { [canale] in
            let p: String? = await Task.detached {
                do { try FileManager.default.moveItem(at: a.posto, to: Facchino.libero(try Facchino.meta(a.dentro), a.nome)); return nil }
                catch { try? FileManager.default.removeItem(at: a.posto); return (error as? Cartelle.Errore)?.testo ?? Cartelle.spiega(error) }
            }.value
            canale.manda(Notizia.consegnato(id: id, problema: p))
        }
    }
    func butta(_ id: Int) { if let a = arrivi.removeValue(forKey: id) { try? a.mano.close(); try? FileManager.default.removeItem(at: a.posto) } }

    func sposta(_ l: [String], in p: String) {
        Task {
            let (m, guaio) = await Task.detached { Facchino.sposta(l, in: p) }.value
            if !m.isEmpty { mosse = m }
            let cambiati = m.filter { $0.da.lastPathComponent != $0.a.lastPathComponent }, dove = FileManager.default.displayName(atPath: p)
            if let guaio { canale.manda(Notizia.esito(guaio, annulla: !m.isEmpty, guaio: true)); return }
            guard let primo = m.first else { canale.manda(Notizia.esito(L("Era già lì"), annulla: false, guaio: false)); return }
            canale.manda(Notizia.esito(m.count > 1 ? L("\(m.count) cose in \(dove)") : cambiati.isEmpty ? L("“\(primo.a.lastPathComponent)” in \(dove)") : L("C’era già: ora è “\(primo.a.lastPathComponent)”"), annulla: true, guaio: false))
        }
    }
    func rimetti() {
        let m = mosse; mosse = []
        guard !m.isEmpty else { return }
        Task { let g = await Task.detached { Facchino.rimetti(m) }.value; canale.manda(Notizia.esito(g ?? L("Tutto com’era"), annulla: false, guaio: g != nil)) }
    }
    func crea(_ n: String, in p: String) {
        Task {
            let r = await Task.detached { Result { try Facchino.crea(n, in: p) } }.value
            switch r {
            case .success(let n): canale.manda(Notizia.esito(L("Creata “\(n)”"), annulla: false, guaio: false))
            case .failure(let e): canale.manda(Notizia.esito((e as? Cartelle.Errore)?.testo ?? e.localizedDescription, annulla: false, guaio: true))
            }
        }
    }
}
