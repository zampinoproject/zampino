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
struct Telefono: Codable, Identifiable, Equatable { var id: String, nome: String, visto: Date }

@Observable final class Server {
    private(set) var collegati: [String] = []
    private(set) var acceso = false
    private(set) var errore: String?
    private(set) var telefoni: [Telefono] = []
    /// La chiave dentro il codice da inquadrare: diventa quella del telefono che la usa per primo.
    private(set) var nuova: Data?
    /// Un iPhone ha già inquadrato il codice: da lì in poi non serve più farlo vedere.
    var abbinato: Bool { !telefoni.isEmpty }
    /// Chiesto apposta, per collegarne un altro.
    var mostraCodice = false { didSet { if mostraCodice != oldValue { sistemaCodice() } } }
    @ObservationIgnored private var chiavi: [String: Data] = [:]
    @ObservationIgnored private var idMac = ""
    @ObservationIgnored private var riapro = false
    var aloneAttivo = UserDefaults.standard.object(forKey: "alone") as? Bool ?? true { didSet { UserDefaults.standard.set(aloneAttivo, forKey: "alone"); aggiornaAlone() } }
    private(set) var maniLibere = AXIsProcessTrusted()
    private(set) var occhiAperti = CGPreflightScreenCaptureAccess()
    private(set) var fileAperti = Cartelle.tutto
    @ObservationIgnored private var fileQuando = Date.distantPast
    @ObservationIgnored private var strade: [String] = []
    @ObservationIgnored private var porta = portaFissa
    func chiediFile() { if let u = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") { NSWorkspace.shared.open(u) } }
    let nome = Host.current().localizedName ?? "Mac"
    /// Abbinato e con i permessi che servono: non c'è niente da far vedere. Quello per i file è facoltativo.
    var tuttoPronto: Bool { abbinato && maniLibere && occhiAperti }
    /// Mancano dei permessi che c'erano già e il Mac è appena acceso: si sistema da solo, non serve chiedere niente.
    var aspettaPermessi: Bool { Ripresa.serve(ora: .init(mani: maniLibere, occhi: occhiAperti, file: fileAperti)) }
    static var aspetta: Bool { Ripresa.serve(ora: .init(mani: AXIsProcessTrusted(), occhi: CGPreflightScreenCaptureAccess(), file: Cartelle.tutto)) }
    static var pronto: Bool { (UserDefaults.standard.data(forKey: "telefoni").flatMap { try? JSONDecoder().decode([Telefono].self, from: $0) } ?? []).isEmpty == false && AXIsProcessTrusted() && CGPreflightScreenCaptureAccess() }

    @ObservationIgnored private var ascolto: NWListener?
    @ObservationIgnored private var clienti: [Cliente] = []
    @ObservationIgnored private var allaPorta: [Cliente] = [] // collegati ma non ancora presentati
    let custode = Custode()
    let insonne = Insonne()
    let novita = Novita()
    @ObservationIgnored private let schermo = Schermo()
    @ObservationIgnored private let medico = Medico()
    @ObservationIgnored private let alone = Alone()
    @ObservationIgnored private let scopa = Scopa()
    @ObservationIgnored private var visita: Task<Void, Never>?
    @ObservationIgnored private var programmi: [(AppMac, URL)] = []
    @ObservationIgnored private var davanti: AppMac?
    @ObservationIgnored private var fuoco: Fuoco?
    @ObservationIgnored private var volume = -1.0
    @ObservationIgnored private var luce = -1.0
    @ObservationIgnored private var domandaAperta = false
    @ObservationIgnored private var aperte: [String] = []
    @ObservationIgnored private var colori: [String: [Double]] = [:]

    init() {
        #if DEBUG
        if let p = ProcessInfo.processInfo.environment["ZAMPINO_CHIAVE_PROVA"] {
            // Con una chiave il telefono di prova è già collegato; con "nuovo" si parte dal codice, scritto in un file.
            idMac = ProcessInfo.processInfo.environment["ZAMPINO_ID_PROVA"] ?? "prova"
            if let d = Data(testoURL: p), d.count == 32 { chiavi[impronta(d)] = d; telefoni = [Telefono(id: impronta(d), nome: "iPhone di prova", visto: .now)] }
            parti(); return
        }
        #endif
        let d = UserDefaults.standard
        idMac = d.string(forKey: "idMac") ?? { let n = Self.caso(8).map { String(format: "%02x", $0) }.joined(); d.set(n, forKey: "idMac"); return n }()
        telefoni = d.data(forKey: "telefoni").flatMap { try? JSONDecoder().decode([Telefono].self, from: $0) } ?? []
        for t in telefoni { if let k = Portachiavi.leggi("telefono." + t.id), k.count == 32 { chiavi[t.id] = k } }
        telefoni.removeAll { chiavi[$0.id] == nil }
        parti()
    }
    private static func caso(_ n: Int) -> Data { var b = [UInt8](repeating: 0, count: n); _ = SecRandomCopyBytes(kSecRandomDefault, n, &b); return Data(b) }

    var codice: String {
        var c = URLComponents(); c.scheme = "zampino"; c.host = "abbina"
        c.queryItems = [.init(name: "n", value: nome), .init(name: "m", value: idMac), .init(name: "k", value: (nuova ?? Data()).testoURL)]
        return c.string ?? ""
    }

    // MARK: Gli iPhone collegati

    /// Il codice vale solo mentre lo si vede: chi lo fotografa e ci riprova dopo resta fuori.
    private func sistemaCodice() {
        let serve = mostraCodice || !abbinato
        guard serve != (nuova != nil) else { return }
        nuova = serve ? Self.caso(32) : nil
        #if DEBUG
        if let f = ProcessInfo.processInfo.environment["ZAMPINO_CODICE_PROVA"] { try? codice.write(toFile: f, atomically: true, encoding: .utf8) }
        #endif
        if ascolto != nil || riapro { riascolta() }
    }
    private func segna() { if !inProva { UserDefaults.standard.set(try? JSONEncoder().encode(telefoni), forKey: "telefoni") } }
    /// Riconosce chi bussa. Se ha usato il codice appena inquadrato, da qui in poi quella chiave è la sua.
    private func riconosci(_ chi: String, _ s: Data, _ nome: String) -> Bool {
        if let k = chiavi[chi] { guard sigillo(k) == s else { return false } } else if let n = nuova, impronta(n) == chi, sigillo(n) == s {
            chiavi[chi] = n; if !inProva { Portachiavi.scrivi("telefono." + chi, n) }
            telefoni.append(Telefono(id: chi, nome: nome, visto: .now)); nuova = nil; mostraCodice = false
        } else { return false }
        if let i = telefoni.firstIndex(where: { $0.id == chi }) { telefoni[i].nome = nome; telefoni[i].visto = .now }
        segna(); return true
    }
    /// Ne toglie uno solo: gli altri restano collegati.
    func scollega(_ t: Telefono) {
        telefoni.removeAll { $0.id == t.id }; chiavi[t.id] = nil; if !inProva { Portachiavi.scrivi("telefono." + t.id, nil) }; segna()
        clienti.filter { $0.chi == t.id }.forEach { $0.canale.chiudi(); via($0) }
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
                    if c.hasPrefix("codice") { self.mostraCodice = true } else if c.hasPrefix("nascondi") { self.mostraCodice = false } else if c.hasPrefix("scollega"), let t = self.telefoni.last { self.scollega(t) }
                    print("telefoni:", self.telefoni.map(\.nome), "codice:", self.nuova != nil); fflush(stdout)
                }
                try? await Task.sleep(for: .milliseconds(200))
            }
        } }
        #endif
        Logger(subsystem: firma, category: "permessi").notice("accesso completo al disco: \(self.fileAperti, privacy: .public)")
        ascolta()
        Task { [weak self] in while let self { self.guarda(); try? await Task.sleep(for: .milliseconds(self.clienti.isEmpty ? 1000 : 150)) } }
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
        schermo.suFermato = { [weak self] in guard let self else { return }; self.clienti.filter(\.vuoleSchermo).forEach { $0.vuoleSchermo = false; $0.canale.manda(Notizia.schermoFermato) }; self.aggiorna() }
    }
    /// Se la porta fissa è occupata da altri, in casa si va avanti lo stesso con una qualsiasi.
    private func ascolta(fissa: Bool = true) {
        porta = inProva ? portaFissa + 1 : portaFissa
        do {
            let buone = Array(chiavi.values) + [nuova].compactMap { $0 }
            let p = parametri(chiavi: buone); p.allowLocalEndpointReuse = true
            let l = try NWListener(using: p, on: fissa ? NWEndpoint.Port(rawValue: porta)! : .any)
            var annuncia = true
            #if DEBUG
            annuncia = ProcessInfo.processInfo.environment["ZAMPINO_SOLO_FUORI"] == nil
            #endif
            if annuncia { l.service = .init(name: nome, type: servizioBonjour, txtRecord: NWTXTRecord(["id": idMac, "t": buone.map(segnetto).sorted().joined(separator: ",")])) }
            l.stateUpdateHandler = { [weak self] s in MainActor.assumeIsolated {
                switch s {
                case .ready: self?.acceso = true; self?.errore = nil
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
        u.spedizioni.values.forEach { $0.cancel() }; Array(u.arrivi.keys).forEach(u.butta)
        allaPorta.removeAll { $0 === u }
        guard clienti.contains(where: { $0 === u }) else { return }
        clienti.removeAll { $0 === u }
        Mani.tieni(false) // mai lasciare il tasto premuto se cade la linea
        aggiorna()
    }
    private func aggiorna() {
        collegati = clienti.map(\.nome)
        aggiornaAlone()
        let guardano = clienti.filter(\.vuoleSchermo), leggero = guardano.allSatisfy(\.lontano)
        schermo.regia.guardano(guardano.map(\.canale), leggero: leggero)
        if guardano.isEmpty { schermo.ferma() } else { Task { await schermo.parti(leggero: leggero) } }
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
        // Solo quando qualcuno sta guardando lo schermo: comandare e basta non accende niente.
        alone.accendi(aloneAttivo && clienti.contains(where: \.vuoleSchermo))
    }
    private func atutti(_ n: Notizia) { clienti.forEach { $0.canale.manda(n) } }

    private func esegui(_ m: Comando, _ u: Cliente) {
        if case .ciao = m {} else { guard clienti.contains(where: { $0 === u }) else { return } }
        switch m {
        case .ciao(let n, let chi, let s, _):
            guard riconosci(chi, s, String(n.prefix(40))) else { u.canale.chiudi(); via(u); return }
            u.nome = String(n.prefix(40)); u.chi = chi; allaPorta.removeAll { $0 === u }
            if !clienti.contains(where: { $0 === u }) { clienti.append(u) }
            aggiorna()
            Mani.svegliaSchermo(); permessi()
            u.canale.manda(Notizia.benvenuto(nome: nome, indirizzi: Strade.fisici(), mani: maniLibere, occhi: occhiAperti, protocollo: protocollo))
            u.canale.manda(Notizia.veglia(insonne.adesso, gia: insonne.giaSveglio))
            if !strade.isEmpty { u.canale.manda(Notizia.strade(strade)) }
            if let davanti { u.canale.manda(Notizia.davanti(davanti)) }
            if let v = Mani.volume { volume = v; u.canale.manda(Notizia.volume(v)) }
            if let v = Mani.luce { luce = v; u.canale.manda(Notizia.luce(v)) }
            u.racconta(fuoco, letto: .now)
        case .muovi(let x, let y):
            Mani.muovi(x, y)
            if u.vuoleSchermo, schermo.area.width > 0, Date.now.timeIntervalSince(u.puntatoreQuando) > 0.03 {
                u.puntatoreQuando = .now
                let p = Mani.punto, a = schermo.area
                u.canale.manda(Notizia.puntatore(x: (p.x - a.minX) / a.width, y: (p.y - a.minY) / a.height))
            }
        case .punta(let x, let y): Mani.vai(CGPoint(x: schermo.area.minX + x * schermo.area.width, y: schermo.area.minY + y * schermo.area.height))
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
        case .schermo(let s): u.vuoleSchermo = s; aggiorna(); if s { schermo.regia.daCapo() }
        case .lontano: u.lontano = true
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
        case .cartella(let p): Task { let c = await Task.detached { p.isEmpty ? Cartelle.luoghi() : Cartelle.elenco(p) }.value; u.canale.manda(Notizia.cartella(c)) }
        case .elencoApp:
            programmi = Programmi.tutti()
            u.canale.manda(Notizia.app(programmi.map(\.0)))
            aperte = []
            let p = programmi
            Task { for (a, f) in p { if let d = Programmi.png(f) { u.canale.manda(Notizia.icona(id: a.id, png: d)) }; try? await Task.sleep(for: .milliseconds(4)) } }
        case .suApp(let a, let id): esegui(a, su: id, u)
        case .menu(let id): menu(id, u)
        case .premi(let id, let strada, let segno): premi(id, strada, segno, u)
        case .sito(let t): if let l = URL(string: t), ["http", "https"].contains(l.scheme?.lowercased()), l.host() != nil { NSWorkspace.shared.open(l) }
        case .apri(let id):
            // Solo programmi già installati e già nell'elenco, mai un percorso scelto dal telefono.
            if let f = programmi.first(where: { $0.0.id == id })?.1 { let c = NSWorkspace.OpenConfiguration(); c.activates = true; NSWorkspace.shared.openApplication(at: f, configuration: c) }
        }
    }

    func permessi() {
        let m = AXIsProcessTrusted(), o = CGPreflightScreenCaptureAccess()
        if m != maniLibere { maniLibere = m }
        if o != occhiAperti { occhiAperti = o; atutti(.occhi(o)) }
        guard Date.now.timeIntervalSince(fileQuando) > 2 else { return }
        fileQuando = .now
        let s = Strade.adesso(porta: porta)
        if s != strade { strade = s; if !s.isEmpty { atutti(.strade(s)) } }
        let f = Cartelle.tutto
        if f != fileAperti { fileAperti = f; atutti(.cartella(Cartelle.luoghi())) }
        if !inProva { Ripresa.ricorda(.init(mani: m, occhi: o, file: f)) }
    }

    /// Ogni attimo: chi c'è davanti, si può scrivere, volume, programmi aperti.
    private func guarda() {
        permessi()
        guard !clienti.isEmpty, let f = Self.inPrimoPiano() else { return }
        let sopra = NSWorkspace.shared.frontmostApplication
        let domanda = ["com.apple.UserNotificationCenter", "com.apple.SecurityAgent", "com.apple.coreservices.uiagent"].contains(sopra?.bundleIdentifier ?? "")
        if domanda != domandaAperta { domandaAperta = domanda; if domanda { atutti(.avviso(L("Il Mac ti sta chiedendo qualcosa. Tocca qui per vedere."))) } }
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
    private func nuovoFuoco(_ n: Fuoco?, _ letto: Date) { fuoco = n; clienti.forEach { $0.racconta(n, letto: letto) } }

    private static func idAperti() -> Set<String> { Set(NSWorkspace.shared.runningApplications.compactMap { $0.bundleIdentifier?.lowercased() }) }
}
