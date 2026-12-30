import AppKit
import Network
import os
import SwiftUI

final class Cliente {
    let canale: Canale
    var nome = "iPhone"
    /// Quale telefono è: l'impronta della sua chiave.
    var chi = ""
    var vuoleSchermo = false
    var vuoleSalute = false
    /// Sa disegnare le finestre con cui il Mac chiede un permesso.
    var domande = false
    /// La freccia se la disegna da sé: ha bisogno di sapere dov'è, e quanti dei suoi movimenti sono già contati.
    var frecciaSua = false, passi = 0
    /// Cosa non sa aprire, se è un browser.
    var avc = false, png = false
    /// Le icone che ha già.
    var icone: [String: String] = [:], elenco: Task<Void, Never>?
    private var detta: (CGPoint, CGRect, Int)?, disegno: Data??
    func indica(_ p: CGPoint, _ a: CGRect) {
        if let detta, detta == (p, a, passi) { return }
        detta = (p, a, passi); canale.manda(Notizia.freccia(x: p.x - a.minX, y: p.y - a.minY, largo: a.width, alto: a.height, mosse: passi))
    }
    func veste(_ f: Freccia.Forma) {
        if let disegno, disegno == f.png { return }
        disegno = .some(f.png); canale.manda(Notizia.forma(png: f.png, largo: f.lato.width, alto: f.lato.height, x: f.punta.x, y: f.punta.y))
    }
    func scordaFreccia() { detta = nil; disegno = nil }
    /// Sta passando da internet.
    var lontano = false
    var scritti = 0, scrittoQuando = Date.distantPast, puntatoreQuando = Date.distantPast
    var spedizioni: [Int: Task<Void, Never>] = [:]
    var arrivi: [Int: ArrivoDaiPhone] = [:], mosse: [Facchino.Mossa] = []
    private var detto: (Fuoco?, Int)?
    /// `letto` è quando abbiamo guardato il campo: solo se le lettere erano già arrivate diciamo "vista".
    func racconta(_ f: Fuoco?, letto: Date) {
        let v = letto.timeIntervalSince(scrittoQuando) > 0.09 ? scritti : scritti - 1
        if let detto, detto == (f, v) { return }
        detto = (f, v); canale.manda(Notizia.fuoco(f, visto: v))
    }
    init(_ c: Canale) { canale = c }
}

/// Un iPhone che può comandare questo Mac. La sua chiave sta nel portachiavi.
/// `web`: comanda dal browser, senza l'app.
struct Telefono: Codable, Identifiable, Equatable { var id: String, nome: String, visto: Date, web: Bool? = nil }

@Observable final class Server {
    private(set) var collegati: [String] = []
    /// Chi c'è adesso, tra i telefoni che possono entrare.
    private(set) var dentro: Set<String> = []
    /// La pagina aperta nella finestra.
    var stanza = Stanza.mac
    private(set) var acceso = false
    private(set) var errore: String?
    private(set) var telefoni: [Telefono] = []
    /// La chiave dentro il codice da inquadrare: diventa quella del telefono che la usa per primo.
    private(set) var nuova: Data?
    /// Un iPhone ha già inquadrato il codice: da lì in poi non serve più farlo vedere.
    var abbinato: Bool { !telefoni.isEmpty }
    /// Chiesto apposta, per collegarne un altro.
    var mostraCodice = false { didSet { if mostraCodice != oldValue { sistemaCodice() } } }
    /// Il codice per chi usa il browser. Non è la chiave: serve solo a farsela dare, perché un indirizzo resta nella cronologia del telefono.
    private(set) var nuovaWeb: Data?
    /// Si sta facendo vedere quello, al posto del codice per l'app.
    /// Per trovarsi, una pagina ha bisogno del ponte. Se nessuno la usa davvero, dopo torna com'era.
    var dalBrowser = false {
        didSet {
            guard dalBrowser != oldValue else { return }
            if dalBrowser { if !fuori.attivo { prestato = true; fuori.metti(true) } } else if prestato { prestato = false; if !telefoni.contains(where: { $0.web == true }) { fuori.metti(false) } }
            posti()
        }
    }
    @ObservationIgnored private var prestato = false
    @ObservationIgnored private let sportello = Sportello(portaDiretta: portaFissa + (inProva ? 3 : 2))
    @ObservationIgnored private var chiavi: [String: Data] = [:]
    @ObservationIgnored private var cassa = Chiavi()
    /// Dopo un aggiornamento macOS ridà le chiavi solo con un sì di chi sta al Mac. Finché non arriva, nessun iPhone può entrare.
    private(set) var serveSi = false { didSet { Self.aspettaSi = serveSi } }
    private(set) var chiedo = false
    private(set) var negato = false
    private static var aspettaSi = false
    @ObservationIgnored private var idMac = ""
    @ObservationIgnored private var riapro = false
    var aloneAttivo = UserDefaults.standard.object(forKey: "alone") as? Bool ?? true { didSet { UserDefaults.standard.set(aloneAttivo, forKey: "alone"); aggiornaAlone() } }
    private(set) var maniLibere = AXIsProcessTrusted()
    private(set) var occhiAperti = CGPreflightScreenCaptureAccess()
    private(set) var fileAperti = Cartelle.tutto
    @ObservationIgnored private var fileQuando = Date.distantPast
    @ObservationIgnored private var strade: [String] = []
    @ObservationIgnored private var porta = portaFissa
    /// Quella su cui si sta ascoltando davvero.
    @ObservationIgnored private var portaVera: UInt16 = 0
    func chiediFile() { if let u = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") { NSWorkspace.shared.open(u) } }
    let nome: String = {
        #if DEBUG
        if let n = ProcessInfo.processInfo.environment["ZAMPINO_NOME_PROVA"] { return n }
        #endif
        return Host.current().localizedName ?? "Mac"
    }()
    /// Abbinato e con i permessi che servono: non c'è niente da far vedere. Quello per i file è facoltativo.
    var tuttoPronto: Bool { abbinato && !serveSi && maniLibere && occhiAperti }
    /// Mancano dei permessi che c'erano già e il Mac è appena acceso: si sistema da solo, non serve chiedere niente.
    var aspettaPermessi: Bool { Ripresa.serve(ora: .init(mani: maniLibere, occhi: occhiAperti, file: fileAperti)) }
    static var aspetta: Bool { Ripresa.serve(ora: .init(mani: AXIsProcessTrusted(), occhi: CGPreflightScreenCaptureAccess(), file: Cartelle.tutto)) }
    static var pronto: Bool { !aspettaSi && (UserDefaults.standard.data(forKey: "telefoni").flatMap { try? JSONDecoder().decode([Telefono].self, from: $0) } ?? []).isEmpty == false && AXIsProcessTrusted() && CGPreflightScreenCaptureAccess() }

    @ObservationIgnored private var ascolto: NWListener?
    @ObservationIgnored private var clienti: [Cliente] = [] { didSet { restaSveglia(); quietaRadio() } }
    @ObservationIgnored private var impegno: (any NSObjectProtocol)?
    @ObservationIgnored private var allaPorta: [Cliente] = [] // collegati ma non ancora presentati
    let custode = Custode()
    let insonne = Insonne()
    let novita = Novita()
    let fuori = FuoriCasa()
    @ObservationIgnored private let schermo = Schermo()
    @ObservationIgnored private let medico = Medico()
    @ObservationIgnored private let alone = Alone()
    @ObservationIgnored private let scopa = Scopa()
    @ObservationIgnored private var visita: Task<Void, Never>?
    @ObservationIgnored private var segue: Task<Void, Never>?
    /// Se ci si annuncia anche da dispositivo a dispositivo.
    @ObservationIgnored private var vicino = true
    @ObservationIgnored private var radio: Task<Void, Never>?
    @ObservationIgnored private var programmi: [(AppMac, URL)] = []
    @ObservationIgnored private var davanti: AppMac?
    @ObservationIgnored private var fuoco: Fuoco?
    @ObservationIgnored private var volume = -1.0
    @ObservationIgnored private var luce = -1.0
    @ObservationIgnored private var domandaAperta = false
    /// La finestra di macOS che aspetta una risposta, e quelle che da lontano non si lasciano premere.
    @ObservationIgnored private var domanda: Domanda?
    @ObservationIgnored private var dure = Set<String>()
    @ObservationIgnored private var cercoDomande = false
    @ObservationIgnored private var cercateQuando = Date.distantPast
    @ObservationIgnored private var aVuoto = 0
    @ObservationIgnored private var aperte: [String] = []
    @ObservationIgnored private var colori: [String: [Double]] = [:]

    init() {
        #if DEBUG
        if let p = ProcessInfo.processInfo.environment["ZAMPINO_CHIAVE_PROVA"] {
            // Con una chiave il telefono di prova è già collegato; con "nuovo" si parte dal codice, scritto in un file.
            idMac = ProcessInfo.processInfo.environment["ZAMPINO_ID_PROVA"] ?? "prova"
            if let d = Data(testoURL: p), d.count == 32 { chiavi[impronta(d)] = d; telefoni = [Telefono(id: impronta(d), nome: "iPhone di prova", visto: .now)] }
            // Un portachiavi finto, per provare che cosa succede dopo un aggiornamento.
            if let s = ProcessInfo.processInfo.environment["ZAMPINO_CASSA_PROVA"] { cassa.servizio = s; cassa.finestre = false; chiavi = [:]; apriCassa() }
            parti(); return
        }
        #endif
        let d = UserDefaults.standard
        idMac = d.string(forKey: "idMac") ?? { let n = Self.caso(8).map { String(format: "%02x", $0) }.joined(); d.set(n, forKey: "idMac"); return n }()
        telefoni = d.data(forKey: "telefoni").flatMap { try? JSONDecoder().decode([Telefono].self, from: $0) } ?? []
        apriCassa(); parti()
    }
    private func apriCassa() {
        if case .ecco(let c) = cassa.guarda(telefoni.map(\.id)) { tieni(c); return }
        serveSi = true; Self.aspettaSi = true
        // Appena acceso il Mac il portachiavi può essere solo in ritardo: si riprova in silenzio, senza finestre.
        Task { [weak self] in
            for _ in 0..<12 {
                try? await Task.sleep(for: .seconds(5))
                guard let self, self.serveSi else { return }
                if !self.chiedo, case .ecco(let c) = self.cassa.guarda(self.telefoni.map(\.id)) { self.ritrovate(c); return }
            }
        }
    }
    private func tieni(_ c: [String: Data]) {
        chiavi = c.filter { k in telefoni.contains { $0.id == k.key } }
        telefoni.removeAll { chiavi[$0.id] == nil }
    }
    /// Fa comparire la domanda di macOS. Intanto Zampino resta viva: la risposta può arrivare anche fra un'ora.
    func ritrova() {
        guard serveSi, !chiedo else { return }
        chiedo = true
        Task {
            let c = cassa, chi = telefoni.map(\.id)
            let e = await withCheckedContinuation { r in DispatchQueue.global(qos: .userInitiated).async { r.resume(returning: c.chiedi(chi)) } }
            chiedo = false
            guard serveSi else { return }
            if case .ecco(let k) = e { ritrovate(k) } else { negato = true }
        }
    }
    private func ritrovate(_ c: [String: Data]) {
        serveSi = false; negato = false; tieni(c); segna()
        if chiavi.count != c.count { cassa.salva(chiavi) }
        sistemaCodice(); riascolta()
    }
    private static func caso(_ n: Int) -> Data { var b = [UInt8](repeating: 0, count: n); _ = SecRandomCopyBytes(kSecRandomDefault, n, &b); return Data(b) }

    var codice: String {
        var c = URLComponents(); c.scheme = "zampino"; c.host = "abbina"
        c.queryItems = [.init(name: "n", value: nome), .init(name: "m", value: idMac), .init(name: "k", value: (nuova ?? Data()).testoURL)]
        return c.string ?? ""
    }
    /// Quello che sta dopo il cancelletto il telefono non lo manda a nessun sito: resta tra lui e questo Mac.
    var codiceWeb: String {
        var base = sito + "/app/"
        #if DEBUG
        if let p = ProcessInfo.processInfo.environment["ZAMPINO_WEB"] { base = p }
        #endif
        return base + "#" + (nuovaWeb ?? Data()).testoURL
    }
    /// Le stanze sul ponte e chi può entrare dal browser.
    private func posti() {
        let web = telefoni.filter { $0.web == true }.compactMap { chiavi[$0.id] }, mostra = dalBrowser ? nuovaWeb : nil
        sportello.aggiorna(chiavi: web, codice: mostra, nuova: nuova, portaApp: portaVera, nome: nome) { [weak self] in self?.stanze() }
        stanze()
    }
    private func stanze() {
        let s = sportello.porta
        var m = Dictionary(uniqueKeysWithValues: telefoni.compactMap { t in chiavi[t.id].map { (t.id, FuoriCasa.Meta(chiave: $0, porta: t.web == true ? s : portaVera)) } })
        if dalBrowser { for k in [nuova, nuovaWeb].compactMap({ $0 }) { m[impronta(k)] = .init(chiave: k, porta: s) } }
        fuori.aggiorna(m)
    }

    // MARK: Gli iPhone collegati

    /// Il codice vale solo mentre lo si vede: chi lo fotografa e ci riprova dopo resta fuori.
    private func sistemaCodice() {
        let serve = !serveSi && (mostraCodice || !abbinato)
        guard serve != (nuova != nil) else { return }
        nuova = serve ? Self.caso(32) : nil; nuovaWeb = serve ? Self.caso(32) : nil
        #if DEBUG
        if let f = ProcessInfo.processInfo.environment["ZAMPINO_CODICE_PROVA"] { try? codice.write(toFile: f, atomically: true, encoding: .utf8); try? codiceWeb.write(toFile: f + ".web", atomically: true, encoding: .utf8) }
        #endif
        posti()
        if ascolto != nil || riapro { riascolta() }
    }
    private func segna() { if !inProva { UserDefaults.standard.set(try? JSONEncoder().encode(telefoni), forKey: "telefoni") } }
    /// Riconosce chi bussa. Se ha usato il codice appena inquadrato, da qui in poi quella chiave è la sua.
    private func riconosci(_ chi: String, _ s: Data, _ nome: String) -> Bool {
        defer { posti() }
        if let k = chiavi[chi] { guard sigillo(k) == s else { return false } } else if let n = nuova, impronta(n) == chi, sigillo(n) == s {
            chiavi[chi] = n; if !inProva { cassa.salva(chiavi) }
            telefoni.append(Telefono(id: chi, nome: nome, visto: .now, web: sportello.haDato(chi) ? true : nil)); nuova = nil; nuovaWeb = nil; mostraCodice = false; dalBrowser = false
        } else { return false }
        if let i = telefoni.firstIndex(where: { $0.id == chi }) { telefoni[i].nome = nome; telefoni[i].visto = .now }
        segna(); return true
    }
    /// Ne toglie uno solo: gli altri restano collegati.
    func scollega(_ t: Telefono) {
        telefoni.removeAll { $0.id == t.id }; chiavi[t.id] = nil; segna()
        if !inProva {
            cassa.scorda(t.id)
            // Finché serve un sì non si sa quali sono le altre chiavi: le mette a posto ritrovate().
            if serveSi, telefoni.isEmpty { ritrovate([:]); cassa.salva([:]) } else if !serveSi { cassa.salva(chiavi) }
        }
        clienti.filter { $0.chi == t.id }.forEach { $0.canale.chiudi(); via($0) }
        posti()
        if !abbinato, nuova == nil { sistemaCodice() } else { riascolta() }
    }
    func scollegaTutti() { telefoni.forEach(scollega) }
    /// La porta è sempre quella: prima si libera, poi si riapre con le chiavi di adesso. Chi è già dentro non se ne accorge.
    private func riascolta() {
        guard !riapro else { return }
        guard let vecchio = ascolto else { ascolta(); return }
        riapro = true; ascolto = nil
        vecchio.stateUpdateHandler = { [weak self] s in MainActor.assumeIsolated { if case .cancelled = s { self?.riapro = false; self?.ascolta() } } }
        vecchio.cancel()
    }

    private func parti() {
        sistemaCodice()
        #if DEBUG
        // Nelle prove il menu non c'è: gli stessi comandi si leggono da un file.
        if let f = ProcessInfo.processInfo.environment["ZAMPINO_COMANDI_PROVA"] { Task { [weak self] in
            while let self {
                if let c = try? String(contentsOfFile: f, encoding: .utf8), !c.isEmpty {
                    try? "".write(toFile: f, atomically: true, encoding: .utf8)
                    if c.hasPrefix("apri") { Delegato.apri?(); print("finestra:", NSApp.windows.first { $0.identifier?.rawValue.hasPrefix("casa") == true }.map { w in w.orderBack(nil); return w.windowNumber } ?? -1) } else if c.hasPrefix("stanza "), let x = Stanza(rawValue: c.dropFirst(7).trimmingCharacters(in: .whitespacesAndNewlines)) { self.stanza = x } else if c.hasPrefix("finti") {
                        self.telefoni = [Telefono(id: "a", nome: "iPhone di Sofia", visto: .now), Telefono(id: "b", nome: "iPhone di Luca", visto: .now - 7200, web: true), Telefono(id: "c", nome: "Pixel di Marta", visto: .now - 3 * 86400, web: true)]
                    } else if c.hasPrefix("entra") { self.collegati = ["iPhone di Sofia"]; self.dentro = ["a"] } else if c.hasPrefix("sveglio") { self.insonne.metti(Veglia(restano: 3600)) } else if c.hasPrefix("browser") { self.dalBrowser = true; self.mostraCodice = true } else if c.hasPrefix("codice") { self.dalBrowser = false; self.mostraCodice = true } else if c.hasPrefix("aggiorna") { self.novita.aggiorna(); try? await Task.sleep(for: .seconds(4)); print("novita:", self.novita.nuova ?? "-", self.novita.passo) } else if c.hasPrefix("mano") { self.schermo.formato.tocca() } else if c.hasPrefix("nascondi") { self.mostraCodice = false } else if c.hasPrefix("scollega"), let t = self.telefoni.last { self.scollega(t) } else if c.hasPrefix("si "), let k = Data(testoURL: c.dropFirst(3).trimmingCharacters(in: .whitespacesAndNewlines)) {
                        self.cassa.salva([impronta(k): k]); self.ritrova() // come dopo il sì, senza la finestra
                    }
                    print("clienti:", self.clienti.map { "\(ObjectIdentifier($0).hashValue % 10000) schermo \($0.vuoleSchermo) lontano \($0.lontano) freccia \($0.frecciaSua) avc \($0.avc)" }, self.schermo.diProva)
                    print("telefoni:", self.telefoni.map(\.nome), "codice:", self.nuova != nil, "serve un sì:", self.serveSi); fflush(stdout)
                }
                try? await Task.sleep(for: .milliseconds(200))
            }
        } }
        #endif
        Logger(subsystem: firma, category: "permessi").notice("accesso completo al disco: \(self.fileAperti, privacy: .public)")
        diStrade()
        ascolta()
        Task { [weak self] in while let self { self.guarda(); try? await Task.sleep(for: .milliseconds(self.clienti.isEmpty ? 1000 : 150)) } }
        fuori.occupato = { [weak self] in self?.clienti.contains { !$0.spedizioni.isEmpty || !$0.arrivi.isEmpty } ?? false }
        fuori.suCambio = { [weak self] in
            guard let self else { return }
            self.diStrade()
            if !self.fuori.attivo { self.clienti.filter(\.lontano).forEach { $0.canale.chiudi(); self.via($0) } }
        }
        custode.suAvviso = { [weak self] in self?.atutti(.avviso($0)) }
        custode.suSpengo = { [weak self] in self?.atutti(.spengo(daSolo: $0)) }
        custode.suResta = { [weak self] in self?.atutti(.nonSpengo($0)) }
        custode.inPausa = { [weak self] in self?.insonne.copre ?? false }
        insonne.suAvviso = { [weak self] in self?.atutti(.avviso($0)) }
        insonne.suSpegni = { [weak self] in self?.custode.subito() }
        insonne.suCambio = { [weak self] in if let self { self.atutti(.veglia(self.insonne.adesso, gia: self.insonne.giaSveglio)) } }
        if !inProva { Task { [weak self] in
            // Subito dopo l'accensione i permessi possono sembrare spariti: un po' di pazienza, poi ci si riapre.
            while let self, self.aspettaPermessi {
                try? await Task.sleep(for: .seconds(25)); self.permessi()
                if self.aspettaPermessi, self.clienti.allSatisfy({ $0.arrivi.isEmpty && $0.spedizioni.isEmpty }) { Ripresa.riapri(); return }
            }
        } }
        schermo.nascoste = { [weak self] in self?.alone.numeri ?? [] }
        alone.suCambio = { [weak self] in Task { await self?.schermo.rifaiFiltro() } }
        schermo.formato.suCambio = { [weak self] in guard let self else { return }; self.atutti(self.formato) }
        schermo.suFermato = { [weak self] in guard let self else { return }; self.clienti.filter(\.vuoleSchermo).forEach { $0.vuoleSchermo = false; $0.canale.manda(Notizia.schermoFermato) }; self.aggiorna() }
    }
    /// Se la porta fissa è occupata da altri, in casa si va avanti lo stesso con una qualsiasi.
    private func ascolta(fissa: Bool = true) {
        guard !serveSi else { return }
        porta = inProva ? portaFissa + 1 : portaFissa
        do {
            let buone = Array(chiavi.values) + [nuova].compactMap { $0 }
            let p = parametri(chiavi: buone, vicino: vicino); p.allowLocalEndpointReuse = true
            let l = try NWListener(using: p, on: fissa ? NWEndpoint.Port(rawValue: porta)! : .any)
            var annuncia = true
            #if DEBUG
            annuncia = ProcessInfo.processInfo.environment["ZAMPINO_SOLO_FUORI"] == nil
            #endif
            if annuncia { l.service = .init(name: nome, type: servizioBonjour, txtRecord: NWTXTRecord(["id": idMac, "t": buone.map(segnetto).sorted().joined(separator: ",")])) }
            l.stateUpdateHandler = { [weak self] s in MainActor.assumeIsolated {
                switch s {
                case .ready:
                    guard let self else { return }
                    self.acceso = true; self.errore = nil
                    if let p = self.ascolto?.port?.rawValue { self.portaVera = p; self.posti() }
                case .waiting(.posix(.EADDRINUSE)) where fissa, .failed(.posix(.EADDRINUSE)) where fissa:
                    self?.ascolto?.stateUpdateHandler = nil; self?.ascolto?.cancel(); self?.ascolta(fissa: false)
                case .waiting(let e), .failed(let e): self?.acceso = false; self?.errore = e.localizedDescription
                default: break
                }
            } }
            l.newConnectionHandler = { [weak self] c in MainActor.assumeIsolated { self?.accogli(c) } }
            l.start(queue: .main); ascolto = l
        } catch { errore = error.localizedDescription }
    }

    private func accogli(_ c: NWConnection) {
        guard allaPorta.count < 24 else { c.cancel(); return } // chi bussa a raffica senza presentarsi resta fuori
        let u = Cliente(Canale(c)), regia = schermo.regia
        let canale = u.canale, avvisa: @Sendable () -> Void = { [weak canale] in if let canale { regia.arrivata(canale) } }
        canale.corsia.withLock { $0.arrivata = avvisa }
        u.canale.suStato = { [weak self, weak u] s in
            guard let self, let u else { return }
            switch s {
            case .failed, .cancelled: self.via(u)
            default: break
            }
        }
        u.canale.suMessaggio = { [weak self, weak u] d in
            guard let self, let u, let m = try? JSONDecoder().decode(Comando.self, from: d) else { return }
            self.esegui(m, u)
        }
        u.canale.suPezzo = { [weak self, weak u] i, d in if let self, let u, self.clienti.contains(where: { $0 === u }) { u.pezzo(i, d) } }
        allaPorta.append(u)
        u.canale.avvia()
        Task { [weak self, weak u] in
            try? await Task.sleep(for: .seconds(6))
            if let self, let u, self.allaPorta.contains(where: { $0 === u }) { u.canale.chiudi(); self.via(u) }
        }
    }
    private func via(_ u: Cliente) {
        u.elenco?.cancel(); u.spedizioni.values.forEach { $0.cancel() }; Array(u.arrivi.keys).forEach(u.butta)
        allaPorta.removeAll { $0 === u }
        guard clienti.contains(where: { $0 === u }) else { return }
        clienti.removeAll { $0 === u }
        Mani.tieni(false) // mai lasciare il tasto premuto se cade la linea
        if clienti.isEmpty { domanda = nil; dure = []; domandaAperta = false; aVuoto = 0 }
        aggiorna()
    }
    /// Con un iPhone collegato macOS non deve mettere l'app a sonnecchiare: ogni attesa si allungherebbe, e i file andrebbero a passo di lumaca.
    /// Riguarda solo Zampino: il Mac può andare in stop come sempre.
    private func restaSveglia() {
        if clienti.isEmpty { impegno.map(ProcessInfo.processInfo.endActivity); impegno = nil }
        else if impegno == nil { impegno = ProcessInfo.processInfo.beginActivity(options: [.userInitiatedAllowingIdleSystemSleep, .latencyCritical], reason: "iPhone collegato") }
    }
    /// Chi non è ancora collegato può trovarci anche senza rete. Mentre qualcuno ci comanda, invece, quella radio spezzerebbe il Wi-Fi ogni secondo.
    private func quietaRadio() {
        let serve = clienti.isEmpty
        radio?.cancel(); radio = nil
        guard serve != vicino else { return }
        radio = Task { [weak self] in
            try? await Task.sleep(for: .seconds(serve ? 10 : 1))
            guard !Task.isCancelled, let self else { return }
            self.radio = nil; self.vicino = serve; self.riascolta()
        }
    }
    private func aggiorna() {
        if clienti.isEmpty { schermo.formato.salutano() }
        collegati = clienti.map { $0.lontano ? L("\($0.nome), da fuori casa") : $0.nome }
        dentro = Set(clienti.map(\.chi))
        aggiornaAlone()
        let guardano = clienti.filter(\.vuoleSchermo), leggero = guardano.allSatisfy(\.lontano)
        schermo.regia.guardano(guardano.map(\.canale), leggero: leggero, avc: !guardano.isEmpty && guardano.allSatisfy(\.avc))
        let nelVideo = !guardano.allSatisfy(\.frecciaSua)
        if guardano.isEmpty { schermo.ferma() } else { Task { await schermo.parti(leggero: leggero, freccia: nelVideo) } }
        if !guardano.contains(where: \.frecciaSua) { segue?.cancel(); segue = nil } else if segue == nil {
            segue = Task { [weak self] in
                var n = 0
                while !Task.isCancelled, let self {
                    let a = self.schermo.area, p = Mani.punto, loro = self.clienti.filter { $0.vuoleSchermo && $0.frecciaSua }
                    if a.width > 0 { loro.forEach { $0.indica(p, a) }; if n % 4 == 0 { let f = Freccia.adesso(); loro.forEach { $0.veste(f) } } }
                    n += 1; try? await Task.sleep(for: .milliseconds(33))
                }
            }
        }
        if !clienti.contains(where: \.vuoleSalute) { visita?.cancel(); visita = nil } else if visita == nil {
            visita = Task { [weak self] in
                var attesa = 0.35 // la prima volta servono due sguardi ravvicinati, poi con calma
                while !Task.isCancelled, let self {
                    if var s = await self.medico.visita(Medico.aperte()) { s.custode = s.batteria == nil ? nil : self.custode.stato; s.spegnibile = self.custode.permesso == .si; s.perForza = self.custode.perForza; self.clienti.filter(\.vuoleSalute).forEach { $0.canale.manda(Notizia.salute(s)) }; attesa = 1.5 }
                    try? await Task.sleep(for: .seconds(attesa))
                }
            }
        }
    }
    private func aggiornaAlone() {
        #if DEBUG
        if inProva, ProcessInfo.processInfo.environment["ZAMPINO_ALONE_PROVA"] == nil { return }
        #endif
        if let davanti { alone.tingi(davanti.colore) }
        // Solo quando qualcuno sta guardando lo schermo: comandare e basta non accende niente. Se l'hai spenta resta spenta, anche da fuori casa.
        alone.accendi(aloneAttivo && clienti.contains(where: \.vuoleSchermo))
    }
    private var formato: Notizia { .formato(serve: schermo.formato.serve, acceso: schermo.formato.acceso) }
    private func atutti(_ n: Notizia) { clienti.forEach { $0.canale.manda(n) } }

    private func esegui(_ m: Comando, _ u: Cliente) {
        if case .ciao = m {} else { guard clienti.contains(where: { $0 === u }) else { return } }
        switch m {
        case .ciao(let n, let chi, let s, _):
            guard riconosci(chi, s, String(n.prefix(40))) else { u.canale.chiudi(); via(u); return }
            schermo.formato.arriva()
            u.nome = String(n.prefix(40)); u.chi = chi; allaPorta.removeAll { $0 === u }
            if !clienti.contains(where: { $0 === u }) { clienti.append(u) }
            aggiorna()
            Mani.svegliaSchermo(); permessi()
            u.canale.manda(Notizia.benvenuto(nome: nome, indirizzi: Strade.fisici(), mani: maniLibere, occhi: occhiAperti, protocollo: protocollo))
            u.canale.manda(Notizia.veglia(insonne.adesso, gia: insonne.giaSveglio))
            u.canale.manda(Notizia.strade(strade))
            if let davanti { u.canale.manda(Notizia.davanti(davanti)) }
            if let v = Mani.volume { volume = v; u.canale.manda(Notizia.volume(v)) }
            if let v = Mani.luce { luce = v; u.canale.manda(Notizia.luce(v)) }
            u.racconta(fuoco, letto: .now)
        case .muovi(let x, let y):
            Mani.muovi(x, y); u.passi += 1
            if u.vuoleSchermo, !u.frecciaSua, schermo.area.width > 0, Date.now.timeIntervalSince(u.puntatoreQuando) > 0.03 {
                u.puntatoreQuando = .now
                let p = Mani.punto, a = schermo.area
                u.canale.manda(Notizia.puntatore(x: (p.x - a.minX) / a.width, y: (p.y - a.minY) / a.height))
            }
        case .punta(let x, let y): u.passi += 1; Mani.vai(CGPoint(x: schermo.area.minX + x * schermo.area.width, y: schermo.area.minY + y * schermo.area.height))
        case .clic(let d, let n): Mani.clic(destro: d, volte: n)
        case .tieni(let g): Mani.tieni(g)
        case .scorri(let x, let y): Mani.scorri(x, y)
        case .testo(let t): Mani.scrivi(t)
        case .cancella(let n): for _ in 0..<min(max(n, 0), 500) { Mani.tasto(51, []) }
        case .cursore(let d, let n): Mani.cursore(d, n)
        case .scritto(let n): u.scritti = n; u.scrittoQuando = .now
        case .tasto(let k, let m): Mani.tasto(k, m)
        case .scorciatoia(let c, let m): Mani.scorciatoia(c, m)
        case .media(let k): Mani.media(k)
        case .volume(let v): Mani.volume = v; volume = v
        case .luce(let v): Mani.cambiaLuce(v); luce = v
        case .azione(.spegni): custode.subito()
        case .spegniComunque: custode.subito(comunque: true)
        case .azione(let a): Mani.fai(a)
        case .schermo(let s): u.vuoleSchermo = s; u.scordaFreccia(); aggiorna(); if s { schermo.regia.daCapo(); u.canale.manda(formato) }
        case .formato(let si): Task { await schermo.formato.metti(si); u.canale.manda(formato) }
        case .lontano: u.lontano = true; aggiorna()
        case .frecciaMia: u.frecciaSua = true; aggiorna()
        case .browser(let h, let p): u.avc = h; u.png = p
        case .icone(let i): u.icone = i
        case .foto(let id): u.spedisci(id) { [alone] in try await Scatto.fai(senza: alone.numeri) }
        case .prendi(let p, let id): u.spedisci(id) { try await Task.detached { try Cartelle.pronto(p) }.value }
        case .mostraPermesso: chiediFile()
        case .salute(let s): u.vuoleSalute = s; aggiorna()
        case .pulizie: Task { u.canale.manda(Notizia.pulizie(await scopa.cerca(Self.idAperti()))) }
        case .pulisci(let id): Task {
            let (b, p) = await scopa.pulisci(id, Self.idAperti())
            u.canale.manda(Notizia.pulito(id: id, byte: b, problema: p))
            u.canale.manda(Notizia.pulizie(await scopa.cerca(Self.idAperti())))
        }
        case .lascia(let id): u.spedizioni[id]?.cancel(); u.butta(id)
        case .creaCartella(let n, let p): u.crea(n, in: p)
        case .sposta(let l, let p): u.sposta(l, in: p)
        case .rimetti: u.rimetti()
        case .manda(let id, let n, let b, let p): u.accetta(id, n, b, in: p)
        case .mandato(let id): u.consegna(id)
        case .custode(let s): custode.metti(s)
        case .veglia(let v): insonne.metti(v)
        case .domande: u.domande = true; if let domanda { u.canale.manda(Notizia.domanda(domanda)) }
        case .rispondi(let id, let n): rispondi(id, n, u)
        case .cartella(let p): Task { let c = await Task.detached { p.isEmpty ? Cartelle.luoghi() : Cartelle.elenco(p) }.value; u.canale.manda(Notizia.cartella(c)) }
        case .elencoApp:
            u.elenco?.cancel()
            // Lontano dal filo principale: mentre si preparano le icone il Mac deve già obbedire.
            u.elenco = Task { [weak self, weak u] in
                let p = await Task.detached { Programmi.tutti() }.value
                guard let self, let u, !Task.isCancelled else { return }
                self.programmi = p; u.canale.manda(Notizia.app(p.map(\.0))); self.aperte = []
                let vive = Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier)), gia = u.icone, lontano = u.lontano, png = u.png
                for (a, f) in p.filter({ vive.contains($0.0.id) }) + p.filter({ !vive.contains($0.0.id) }) {
                    let i = await Task.detached(priority: .utility) { Programmi.icona(f, tranne: gia[a.id], png: png) }.value
                    if Task.isCancelled { return }
                    guard let i else { continue }
                    u.canale.manda(Notizia.icona(id: a.id, png: i.0, segno: i.1))
                    if lontano { try? await Task.sleep(for: .milliseconds(25)) } // una alla volta: la strada serve allo schermo
                }
            }
        case .suApp(let a, let id): esegui(a, su: id, u)
        case .menu(let id): menu(id, u)
        case .premi(let id, let strada, let segno): premi(id, strada, segno, u)
        case .sito(let t): if let l = URL(string: t), ["http", "https"].contains(l.scheme?.lowercased()), l.host() != nil { NSWorkspace.shared.open(l) }
        case .apri(let id):
            // Solo programmi già installati e già nell'elenco, mai un percorso scelto dal telefono.
            if let f = programmi.first(where: { $0.0.id == id })?.1 { let c = NSWorkspace.OpenConfiguration(); c.activates = true; NSWorkspace.shared.openApplication(at: f, configuration: c) }
        }
    }

    /// Da dove l'iPhone può raggiungere questo Mac. Se si spegne il fuori casa, l'iPhone deve dimenticarselo.
    private func diStrade() {
        let s = Strade.adesso(porta: porta) + (fuori.attivo ? [Ponte.strada] : [])
        if s != strade { strade = s; atutti(.strade(s)) }
    }
    func permessi() {
        #if DEBUG
        // Per i ritratti: si fa finta di averli o di non averli.
        if let p = ProcessInfo.processInfo.environment["ZAMPINO_PERMESSI_PROVA"] { maniLibere = p.contains("mani"); occhiAperti = p.contains("occhi"); fileAperti = p.contains("file"); return }
        #endif
        let m = AXIsProcessTrusted(), o = CGPreflightScreenCaptureAccess()
        if m != maniLibere { maniLibere = m }
        if o != occhiAperti { occhiAperti = o; atutti(.occhi(o)) }
        guard Date.now.timeIntervalSince(fileQuando) > 2 else { return }
        fileQuando = .now
        diStrade()
        let f = Cartelle.tutto
        if f != fileAperti { fileAperti = f; atutti(.cartella(Cartelle.luoghi())) }
        if !inProva { Ripresa.ricorda(.init(mani: m, occhi: o, file: f)) }
    }

    /// Ogni attimo: chi c'è davanti, si può scrivere, volume, programmi aperti.
    private func guarda() {
        permessi()
        guard !clienti.isEmpty, let f = Self.inPrimoPiano() else { return }
        let sopra = NSWorkspace.shared.frontmostApplication
        let domanda = Domande.chi.contains(sopra?.bundleIdentifier ?? "")
        cercaDomande(davanti: domanda)
        let id = f.bundleIdentifier ?? "?"
        if id != davanti?.id {
            let c = colori[id] ?? f.icon.map(Programmi.colore) ?? [0.6, 0.6, 0.65]; colori[id] = c
            davanti = AppMac(id: id, nome: f.localizedName ?? "Mac", colore: c); atutti(.davanti(davanti!)); aggiornaAlone()
        }
        let pid = sopra?.processIdentifier ?? f.processIdentifier
        if maniLibere, pid != getpid() {
            let ora = Date.now
            Task.detached { [weak self] in let n = Occhi.campo(pid: pid, app: id); await self?.nuovoFuoco(n, ora) }
        }
        if let v = Mani.volume, abs(v - volume) > 0.01 { volume = v; atutti(.volume(v)) }
        if let v = Mani.luce, abs(v - luce) > 0.01 { luce = v; atutti(.luce(v)) }
        let a = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }.compactMap(\.bundleIdentifier).sorted()
        if a != aperte { aperte = a; atutti(.aperte(a)) }
    }
    // MARK: Il Mac chiede qualcosa

    private func cercaDomande(davanti: Bool) {
        guard !cercoDomande, Date.now.timeIntervalSince(cercateQuando) > 0.4 else { return }
        cercateQuando = .now
        guard maniLibere else { return nuovaDomanda(nil, davanti) }
        cercoDomande = true; let p = Domande.processi()
        Task.detached { [weak self] in let d = Domande.leggi(p); await self?.nuovaDomanda(d, davanti) }
    }
    private func nuovaDomanda(_ letta: Domanda?, _ davanti: Bool) {
        cercoDomande = false
        var d = letta; let prima = domanda?.id
        if let l = letta { d!.dura = dure.contains(l.id); d!.app = l.id == prima ? domanda?.app : diChi(l.titolo) } else { dure = [] }
        // C'è, ma non si lascia leggere: si avvisa e basta, come sempre.
        aVuoto = d == nil && davanti ? aVuoto + 1 : 0
        let muta = aVuoto > 1, avvisa = L("Il Mac ti sta chiedendo qualcosa. Tocca qui per vedere.")
        if muta, !domandaAperta { atutti(.avviso(avvisa)) }
        domandaAperta = muta
        guard d != domanda else { return }; domanda = d
        for u in clienti { if u.domande { u.canale.manda(Notizia.domanda(d)) } else if let d, d.id != prima { u.canale.manda(Notizia.avviso(avvisa)) } }
    }
    /// L'app nominata fra virgolette nella domanda, se è una di quelle installate: l'iPhone ne ha già l'icona.
    private func diChi(_ t: String) -> String? {
        t.matches(of: /[“"«„]([^”"»“]+)[”"»“]/).lazy.compactMap { n in self.programmi.first { $0.0.nome.localizedCaseInsensitiveCompare(String(n.1)) == .orderedSame }?.0.id }.first
    }
    private func rispondi(_ id: String, _ n: Int, _ u: Cliente) {
        guard let domanda, domanda.id == id, !domanda.campi, maniLibere else { u.canale.manda(Notizia.domanda(domanda)); return }
        let p = Domande.processi()
        Task { if await !Domande.premi(id, n, p) { dure.insert(id) }; cercateQuando = .distantPast }
    }

    private func nuovoFuoco(_ n: Fuoco?, _ letto: Date) { fuoco = n; clienti.forEach { $0.racconta(n, letto: letto) } }

    private static func idAperti() -> Set<String> { Set(NSWorkspace.shared.runningApplications.compactMap { $0.bundleIdentifier?.lowercased() }) }
}
