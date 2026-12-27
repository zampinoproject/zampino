import Photos
import SwiftUI
import UIKit

/// Foto dello schermo e file presi dal Mac. Stanno nei documenti dell'app, quindi si vedono anche in File › Sul mio iPhone › Zampino.
@Observable final class Archivio {
    private struct Arrivo { var percorso: String, foto: Bool, nome = "", totale = 0, presi = 0, posto: URL? = nil, mano: FileHandle? = nil }
    struct Scatto: Identifiable, Equatable { let url: URL; var id: URL { url } }
    /// Un file che va dall'iPhone al Mac. Senza quota è ancora in fila.
    struct Invio: Identifiable, Equatable { let id: Int, dentro: String; var nome: String, quota: Double? }
    struct Notizia: Identifiable, Equatable { let id = UUID(); let testo: String, annulla: Bool }
    typealias Prendi = () async throws -> URL

    private(set) var foto: [URL] = []
    private(set) var file: [URL] = []
    private(set) var cartelle: [String: Cartella] = [:]
    private(set) var corso: [String: Double] = [:]
    private(set) var scattando = false
    var ultima: Scatto?
    var guardata: Scatto?
    var aperto: URL?
    var problema: String?
    private(set) var invii: [Invio] = []
    private(set) var nota: Notizia?

    @ObservationIgnored var manda: (Comando) -> Void = { _ in }
    @ObservationIgnored private var arrivi: [Int: Arrivo] = [:]
    @ObservationIgnored private var numero = 0
    @ObservationIgnored var mandaPezzo: (Int, Data) async -> Bool = { _, _ in false }
    @ObservationIgnored private var fila: [(Int, Prendi)] = []
    @ObservationIgnored private var lavoro: Task<Void, Never>?
    /// Le cartelle da riguardare quando il Mac dice che ha fatto.
    @ObservationIgnored private var cambiate: Set<String> = []
    @ObservationIgnored private var ultime: Set<String> = []
    private var presi: [String: URL] = [:]
    private static let casa = URL.documentsDirectory, album = URL.documentsDirectory.appending(path: L("Foto dello schermo"))

    init() { ricarica() }
    var occupato: Bool { !arrivi.isEmpty || !invii.isEmpty }

    func ricarica() {
        if Modello.recita { return }
        func leggi(_ u: URL) -> [URL] {
            let k: Set<URLResourceKey> = [.contentModificationDateKey, .isDirectoryKey]
            let l = (try? FileManager.default.contentsOfDirectory(at: u, includingPropertiesForKeys: Array(k), options: .skipsHiddenFiles)) ?? []
            return l.compactMap { f in let r = try? f.resourceValues(forKeys: k); return r?.isDirectory == true ? nil : (f, r?.contentModificationDate ?? .distantPast) }.sorted { $0.1 > $1.1 }.map(\.0)
        }
        foto = leggi(Self.album); file = leggi(Self.casa)
    }
    func elimina(_ u: URL) { try? FileManager.default.removeItem(at: u); presi = presi.filter { $0.value != u }; if ultima?.url == u { ultima = nil }; withAnimation { ricarica() } }

    // MARK: Chiedere

    func scatta() {
        guard !scattando else { return }
        scattando = true; numero += 1; arrivi[numero] = Arrivo(percorso: "", foto: true); manda(.foto(id: numero))
    }
    func apriCartella(_ p: String) { manda(.cartella(p)) }
    func gia(_ v: Voce) -> URL? { presi[v.percorso] }
    /// Un tocco scarica, il secondo apre (o ferma, se sta ancora arrivando).
    func tocca(_ v: Voce) {
        if let u = presi[v.percorso] { aperto = u; return }
        if corso[v.percorso] != nil {
            for (id, a) in arrivi where a.percorso == v.percorso { manda(.lascia(id)); butta(id) }
            return
        }
        numero += 1; arrivi[numero] = Arrivo(percorso: v.percorso, foto: false); corso[v.percorso] = 0
        manda(.prendi(v.percorso, id: numero))
    }

    // MARK: Mandare e mettere in ordine

    func invia(_ l: [(String, Prendi)], in p: String) {
        for (nome, prendi) in l { numero += 1; fila.append((numero, prendi)); invii.append(Invio(id: numero, dentro: p, nome: nome, quota: nil)) }
        guard lavoro == nil else { return }
        // Uno alla volta: il primo arriva prima, invece di tutti a metà.
        lavoro = Task { while !fila.isEmpty { let (id, prendi) = fila.removeFirst(); if invii.contains(where: { $0.id == id }) { await spedisci(id, prendi) } }; lavoro = nil }
    }
    func ferma(_ id: Int) { withAnimation { invii.removeAll { $0.id == id } }; manda(.lascia(id)) }
    private func spedisci(_ id: Int, _ prendi: Prendi) async {
        var copia: URL?
        defer { if let copia { try? FileManager.default.removeItem(at: copia.deletingLastPathComponent()) } }
        func segna(_ f: (inout Invio) -> Void) -> Bool { guard let i = invii.firstIndex(where: { $0.id == id }) else { return false }; f(&invii[i]); return true }
        guard segna({ $0.quota = 0 }) else { return }
        do {
            let u = try await prendi(); copia = u
            let h = try FileHandle(forReadingFrom: u); defer { try? h.close() }
            let byte = Int(try h.seekToEnd()); try h.seek(toOffset: 0)
            guard segna({ $0.nome = u.lastPathComponent }), let dentro = invii.first(where: { $0.id == id })?.dentro else { return }
            manda(.manda(id: id, nome: u.lastPathComponent, byte: byte, dentro: dentro))
            var fatti = 0, detto = 0.0
            while let d = try await Task.detached(operation: { try h.read(upToCount: 262_144) }).value, !d.isEmpty {
                guard invii.contains(where: { $0.id == id }), await mandaPezzo(id, d) else { return }
                fatti += d.count; let q = min(Double(fatti) / Double(max(byte, 1)), 0.99)
                if q - detto > 0.01 { detto = q; _ = segna { $0.quota = q } }
            }
            if segna({ $0.quota = 1 }) { manda(.mandato(id: id)) }
        } catch { if invii.contains(where: { $0.id == id }) { let n = invii.first { $0.id == id }?.nome ?? ""; ferma(id); problema = L("Non riesco a prendere “\(n)” dall’iPhone.") } }
    }
    func consegnato(_ id: Int, _ guaio: String?) {
        guard let i = invii.first(where: { $0.id == id }) else { return }
        withAnimation { invii.removeAll { $0.id == id } }
        if let guaio { problema = guaio } else if !invii.contains(where: { $0.dentro == i.dentro }) { UINotificationFeedbackGenerator().notificationOccurred(.success); di(L("Sul Mac c’è “\(i.nome)”"), false) }
        apriCartella(i.dentro)
    }
    func crea(_ nome: String, in p: String) { cambiate = [p]; manda(.creaCartella(nome, dentro: p)) }
    func sposta(_ v: [Voce], in p: String) {
        cambiate = Set(v.map { ($0.percorso as NSString).deletingLastPathComponent } + [p]); ultime = cambiate
        manda(.sposta(v.map(\.percorso), dentro: p))
    }
    func rimetti() { cambiate = ultime; scordaNota(); manda(.rimetti) }
    func esito(_ t: String, annulla: Bool, guaio: Bool) {
        cambiate.forEach(apriCartella); cambiate = []
        if guaio { problema = t } else { UINotificationFeedbackGenerator().notificationOccurred(.success); di(t, annulla) }
    }
    private func di(_ t: String, _ annulla: Bool) { withAnimation(.spring(duration: 0.4, bounce: 0.25)) { nota = Notizia(testo: t, annulla: annulla) } }
    func scordaNota() { withAnimation(.smooth) { nota = nil } }

    // MARK: Ricevere

    func ricevi(_ c: Cartella) { cartelle[c.percorso] = c }
    func comincia(_ id: Int, _ nome: String, _ byte: Int) {
        guard arrivi[id] != nil else { return }
        let libero = (try? Self.casa.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]).volumeAvailableCapacityForImportantUsage) ?? .max
        guard Int64(byte) < libero else { manda(.lascia(id)); butta(id); problema = L("Sull’iPhone non c’è abbastanza spazio per “\(nome)”."); return }
        let t = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        FileManager.default.createFile(atPath: t.path, contents: nil)
        arrivi[id]?.nome = (nome as NSString).lastPathComponent; arrivi[id]?.totale = byte; arrivi[id]?.posto = t; arrivi[id]?.mano = try? FileHandle(forWritingTo: t)
    }
    func pezzo(_ id: Int, _ d: Data) {
        guard var a = arrivi[id], let m = a.mano else { return }
        do { try m.write(contentsOf: d) } catch { manda(.lascia(id)); butta(id); problema = L("Non riesco a salvare “\(a.nome)” sull’iPhone."); return }
        a.presi += d.count; arrivi[id] = a
        let f = Double(a.presi) / Double(max(a.totale, 1))
        if !a.foto, f - (corso[a.percorso] ?? 0) > 0.01 { corso[a.percorso] = f }
    }
    func finisci(_ id: Int, _ guaio: String?) {
        guard let a = arrivi[id] else { return }
        try? a.mano?.close()
        guard guaio == nil, let t = a.posto, a.presi == a.totale else { butta(id); problema = guaio ?? L("“\(a.nome)” non è arrivato intero. Riprova."); return }
        let dove = a.foto ? Self.album : Self.casa
        try? FileManager.default.createDirectory(at: dove, withIntermediateDirectories: true)
        let u = libero(dove, a.nome)
        do { try FileManager.default.moveItem(at: t, to: u) } catch { butta(id); problema = error.localizedDescription; return }
        butta(id); UINotificationFeedbackGenerator().notificationOccurred(.success)
        if a.foto { withAnimation(.spring(duration: 0.45, bounce: 0.35)) { ultima = Scatto(url: u); ricarica() } } else { presi[a.percorso] = u; withAnimation { ricarica() } }
    }
    func interrompi() {
        let n = arrivi.count + invii.count; Array(arrivi.keys).forEach(butta); cartelle = [:]; fila = []; invii = []; cambiate = []; nota = nil
        if n > 0 { problema = L("Il collegamento è caduto a metà. Riprova.") }
    }
    /// Un altro Mac ha altri file, anche dove il percorso è uguale.
    func cambioMac() { cartelle = [:]; presi = [:] }
    private func butta(_ id: Int) {
        guard let a = arrivi.removeValue(forKey: id) else { return }
        try? a.mano?.close(); if let t = a.posto { try? FileManager.default.removeItem(at: t) }
        if a.foto { scattando = false } else { corso[a.percorso] = nil }
    }
    private func libero(_ d: URL, _ nome: String) -> URL {
        let n = nome as NSString, est = n.pathExtension; var u = d.appending(path: nome), i = 2
        while FileManager.default.fileExists(atPath: u.path) { u = d.appending(path: "\(n.deletingPathExtension) \(i)" + (est.isEmpty ? "" : ".\(est)")); i += 1 }
        return u
    }

    func salvaInFoto(_ u: URL) async -> Bool {
        (try? await PHPhotoLibrary.shared().performChanges { @Sendable in PHAssetCreationRequest.forAsset().addResource(with: .photo, fileURL: u, options: nil) }) != nil
    }
}

#if DEBUG
extension Archivio {
    /// Cartelle e file inventati, per le foto del sito.
    func recita(_ d: URL, _ it: Bool) {
        func v(_ i: String, _ e: String, _ s: String) -> Voce { Voce(percorso: "/finto/" + e, nome: it ? i : e, cartella: true, simbolo: s) }
        cartelle[""] = Cartella(percorso: "", voci: [v("Scrivania", "Desktop", "menubar.dock.rectangle"), v("Documenti", "Documents", "doc.fill"), v("Download", "Downloads", "arrow.down.circle.fill"), v("Immagini", "Pictures", "photo.fill"), v("Filmati", "Movies", "film.fill"), v("iCloud Drive", "iCloud Drive", "icloud.fill")])
        let t = FileManager.default.temporaryDirectory
        foto = ["scrivania.png", "montagna.jpg"].map { d.appending(path: $0) }
        file = [(it ? "Biglietti treno.pdf" : "Train tickets.pdf", 212_000), (it ? "Pane della nonna.pdf" : "Grandma’s bread.pdf", 640_000), (it ? "Montagna.jpg" : "Mountain.jpg", 4_800_000)].map { n, b in
            let u = t.appending(path: n); try? Data(count: b).write(to: u); return u
        }
    }
}
#endif
