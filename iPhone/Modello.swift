import Network
import SwiftUI
import UIKit

enum Pagina: Hashable { case plancia, mac, app, file }

@Observable final class Modello {
    static let noi = "com.getzampino.mac"
    enum Stato: Equatable { case daAbbinare, cerco, collegato, nonTrovato, codiceCambiato }

    private(set) var stato = Stato.daAbbinare
    /// Collegato da fuori casa, passando da internet.
    private(set) var lontano = false
    /// La linea è appena caduta: per qualche secondo la pagina resta dov'è mentre cerca un'altra strada.
    private(set) var riprendo = false
    private(set) var senzaWifi = false
    /// I Mac collegati, e quello che si sta usando.
    private(set) var macs: [MacMio] = UserDefaults.standard.data(forKey: "macs").flatMap { try? JSONDecoder().decode([MacMio].self, from: $0) } ?? [] { didSet { if macs != oldValue { UserDefaults.standard.set(try? JSONEncoder().encode(macs), forKey: "macs") } } }
    private var scelto = UserDefaults.standard.string(forKey: "macScelto") { didSet { UserDefaults.standard.set(scelto, forKey: "macScelto") } }
    var mio: MacMio? { macs.first { $0.id == scelto } }
    private func segna(_ f: (inout MacMio) -> Void) { if let i = macs.firstIndex(where: { $0.id == scelto }) { f(&macs[i]) } }
    var strade: [String] { mio?.strade ?? [] }
    var nomeMac: String { mio?.nome ?? "Mac" }
    /// La fotocamera aperta per inquadrare il codice.
    var inquadro = false
    /// La finestra con cui il Mac sta chiedendo qualcosa, e quella messa da parte con la X: sul Mac resta aperta.
    private(set) var domanda: Domanda?
    private(set) var ignorata: String?
    /// Il tasto appena premuto, finché il Mac non dice com'è andata.
    private(set) var rispondo: Int?
    var daVedere: Domanda? { stato == .collegato && domanda?.id != ignorata ? domanda : nil }
    private(set) var davanti = AppMac(id: "", nome: "Mac")
    private(set) var programmi: [AppMac] = []
    private(set) var icone: [String: UIImage] = [:]
    /// Il colore di ogni icona, per accendere il suo tasto.
    private(set) var tinte: [String: Color] = [:]
    private(set) var aperte: Set<String> = []
    private(set) var fuoco: Fuoco?
    private(set) var visto = 0
    /// Quanto è grande lo schermo del Mac; vuoto finché non se ne vede la prima immagine.
    private(set) var schermoMac: CGSize?
    @ObservationIgnored private(set) lazy var proiettore = Proiettore(
        suMisura: { [weak self] s in DispatchQueue.main.async { MainActor.assumeIsolated { if let self, self.guardo, self.schermoMac != s { self.schermoMac = s } } } },
        suBuio: { [weak self] in DispatchQueue.main.async { MainActor.assumeIsolated { if let self, self.guardo { self.manda(.schermo(true)) } } } })
    /// La freccia si muove di continuo: chi la segue la riceve così, senza ridisegnare la pagina.
    @ObservationIgnored var suPuntatore: (CGPoint) -> Void = { _ in }
    /// Da fuori casa la freccia la si disegna qui, sopra lo schermo del Mac.
    @ObservationIgnored private(set) lazy var freccia = Freccia(su: proiettore.telo) { [weak self] in self?.suPuntatore($0) }
    @ObservationIgnored private var iconeMie = Icone()
    private(set) var mani = true
    private(set) var occhi = true
    var volume = 0.5
    /// Vuota se questo Mac non può regolare il suo schermo.
    private(set) var luce: Double?
    var tastiera = false
    var pagina = Pagina.plancia { didSet { if pagina != .mac { tastiera = false }; if pagina == .plancia { chiediMenu() }; guardaSchermo(); ascolta() } }
    /// Di lato, con lo schermo del Mac: se il menu raccolto a destra è aperto.
    var menuPagine = false
    /// Lo schermo dal vivo sopra al trackpad. Si ricorda com'era l'ultima volta.
    var schermo = UserDefaults.standard.bool(forKey: "schermo") { didSet { UserDefaults.standard.set(schermo, forKey: "schermo"); guardaSchermo() } }
    private(set) var menu: [String: [VoceMenu]] = [:]
    /// Se il monitor del Mac è troppo largo per leggerlo da qui, e se adesso è adattato al telefono.
    private(set) var largoTroppo = false
    private(set) var adattato = false
    var levaServe: Bool { schermo && largoTroppo && !tastiera && schermoMac != nil }

    /// La pagina "Come sta il Mac".
    var comeSta = false { didSet { if comeSta, !oldValue { tastiera = false; esito = nil; pulizie = .cerco; manda(.pulizie) }; ascolta() } }
    private(set) var salute: Salute?
    /// CPU e GPU degli ultimi momenti, dal più vecchio.
    private(set) var storia: [SIMD2<Double>] = []
    enum Pulizie: Equatable { case cerco, vietate, ecco([Pulizia]) }
    private(set) var pulizie = Pulizie.cerco
    /// Cosa sta buttando adesso, e com'è andata l'ultima volta.
    private(set) var pulendo: String?
    private(set) var esito: String?
    var chiediStop = false
    /// La scheda dello spegnimento.
    var chiediSpegni = false
    private(set) var spegnendo = false
    /// Il Mac tenuto sveglio apposta: come, e fino a quando.
    private(set) var veglia: Veglia?
    private(set) var vegliaFine: Date?
    /// Sul Mac c'è già qualcos'altro che non lo fa dormire mai.
    private(set) var giaSveglio = false
    var vegliaCopre: Bool { veglia.map { $0.chiuso && $0.batteria && !$0.pausa } ?? false }
    /// Quanto manca, da 1 a 0.
    func vegliaQuota(_ ora: Date) -> Double { if let f = vegliaFine, let t = veglia?.tutti, t > 0 { min(1, max(0, f.timeIntervalSince(ora) / t)) } else { 1 } }
    struct Spento: Codable, Equatable { var quando: Date, daSolo: Bool }
    var spento: Spento? { mio?.spento }
    /// Le app con cose da salvare, per cui il Mac non si è spento.
    var restano: [String] = []
    func spegniMac(comunque: Bool = false) {
        spegnendo = true; restano = []; manda(comunque ? .spegniComunque : .azione(.spegni))
        Task { try? await Task.sleep(for: .seconds(60)); spegnendo = false }
    }
    /// Sta provando a svegliarlo, oppure ci ha già provato e non ha risposto.
    private(set) var svegliando = false
    private(set) var sordo = false
    var spegneDaSolo: Bool { mio?.spegneDaSolo ?? false }
    /// L'interruttore appena toccato, finché il Mac non lo conferma.
    private(set) var custode: Bool?
    func metti(custode si: Bool) { custode = si; manda(.custode(si)) }
    let mazzo = Mazzo()

    var tinta: Color { Color(red: davanti.colore[0], green: davanti.colore[1], blue: davanti.colore[2]) }

    @ObservationIgnored private var canale: Canale?
    @ObservationIgnored private var esplora: NWBrowser?
    @ObservationIgnored private var cercaVicino = false
    @ObservationIgnored private var trovato: NWEndpoint?
    @ObservationIgnored private var primoFuoco = true
    @ObservationIgnored private var inviati = 0
    @ObservationIgnored private var volumeToccato = Date.distantPast
    @ObservationIgnored private var luceToccata = Date.distantPast
    @ObservationIgnored private var rifiuti = 0
    /// La linea sul ponte, e quando si può riprovare se è caduta.
    @ObservationIgnored private var ponte: Linea?
    @ObservationIgnored private var ponteDopo = Date.distantPast
    @ObservationIgnored private var ponteProve = 0
    /// Il ponte risponde ma il Mac non c'è: è spento, dorme o non ha internet.
    private(set) var macAssente = false
    /// Per oggi è passata troppa roba.
    private(set) var pontePieno = false
    @ObservationIgnored private var gara: [(Canale, lontana: Bool)] = []
    @ObservationIgnored private var perso = Date.now
    @ObservationIgnored private let sentinella = NWPathMonitor()
    @ObservationIgnored private var giro = 0
    /// L'ultima volta si passava da fuori: è inutile aspettare prima quella di casa.
    @ObservationIgnored private var eraLontano = false
    @ObservationIgnored private var guardo = false
    @ObservationIgnored private var ascolto = false
    @ObservationIgnored private var chiave: Data?
    @ObservationIgnored private var scadenzaDetta = false
    @ObservationIgnored private var promemoriaChiesto = false
    /// Da quando il Mac annuncia che la nostra chiave non vale più.
    @ObservationIgnored private var tolto: Date?

    let archivio = Archivio()
    init() {
        // Il portachiavi sopravvive anche se si toglie l'app: valgono solo i Mac di cui c'è ancora la chiave.
        let vivi = macs.filter { Portachiavi.leggi("mac." + $0.id)?.count == 32 }; if vivi != macs { macs = vivi }
        if mio == nil { scelto = macs.first?.id }
        chiave = scelto.flatMap { Portachiavi.leggi("mac." + $0) }
        ripescaIcone()
        if chiave != nil { stato = .cerco }; archivio.manda = { [weak self] in self?.manda($0) }
        archivio.mandaPezzo = { [weak self] i, d in await self?.canale?.mandaPezzo(i, d) ?? false }
        sentinella.pathUpdateHandler = { [weak self] p in MainActor.assumeIsolated { let s = !p.usesInterfaceType(.wifi) && !p.usesInterfaceType(.wiredEthernet); if let self, self.senzaWifi != s { self.senzaWifi = s; self.ponteDopo = .distantPast; self.ponteProve = 0 } } }
        sentinella.start(queue: .main)
    }

    // MARK: Abbinamento

    /// Il codice arrivato da un link o dalla Fotocamera, in attesa di un sì: un link qualsiasi non deve poter collegare questo iPhone al Mac di un estraneo.
    var proposta: URL?
    var propostaNome: String { proposta.flatMap(Self.codice)?.nome ?? "Mac" }
    func proponi(_ u: URL) { if Self.codice(u) != nil { inquadro = false; proposta = u } }
    private static func codice(_ u: URL) -> (nome: String, id: String, chiave: Data)? {
        guard u.scheme == "zampino", u.host() == "abbina", let q = URLComponents(url: u, resolvingAgainstBaseURL: false)?.queryItems,
              let n = q.first(where: { $0.name == "n" })?.value, !n.isEmpty,
              let i = q.first(where: { $0.name == "m" })?.value, !i.isEmpty, i.count <= 40,
              let k = q.first(where: { $0.name == "k" })?.value.flatMap({ Data(testoURL: $0) }), k.count == 32 else { return nil }
        return (String(n.prefix(60)), i, k)
    }
    /// Accetta solo il codice mostrato da Zampino sul Mac.
    @discardableResult func abbina(_ u: URL) -> Bool {
        guard let (n, i, k) = Self.codice(u) else { return false }
        Portachiavi.scrivi("mac." + i, k)
        if let x = macs.firstIndex(where: { $0.id == i }) { macs[x].nome = n; macs[x].spento = nil } else { macs.append(MacMio(id: i, nome: n)) }
        inquadro = false; scegli(i, sempre: true); return true
    }
    /// Passa a un altro Mac: quello di prima resta collegabile con un tocco.
    func scegli(_ i: String, sempre: Bool = false) {
        guard sempre || i != scelto, let k = Portachiavi.leggi("mac." + i) else { return }
        spegni(); pulito(); scelto = i; chiave = k; stato = .cerco; eraLontano = false; ripescaIcone(); accendi()
    }
    /// Lascia questo Mac. Se ce n'è un altro si passa a quello.
    func dimentica() {
        spegni(); pulito()
        if let s = scelto { Portachiavi.scrivi("mac." + s, nil); Icone.butta(s); macs.removeAll { $0.id == s } }
        chiave = nil; scelto = nil; stato = .daAbbinare
        if let x = macs.first { scegli(x.id) }
    }
    private func pulito() { sordo = false; svegliando = false; programmi = []; icone = [:]; tinte = [:]; aperte = []; menu = [:]; salute = nil; storia = []; veglia = nil; vegliaFine = nil; giaSveglio = false; restano = []; pulizie = .cerco; davanti = AppMac(id: "", nome: "Mac"); archivio.cambioMac() }

    // MARK: Collegamento

    func accendi() {
        guard let chiave, canale == nil, esplora == nil else { return }
        giro += 1; let mio = giro
        rifiuti = 0; tolto = nil; stato = .cerco; perso = .now; ponteDopo = .distantPast; ponteProve = 0; macAssente = false; pontePieno = false
        cerca(chiave, vicino: true)
        Task { [weak self] in
            // Finché l'app è aperta non molla: ogni secondo guarda se c'è una strada libera. Quella di casa parte per prima.
            var n = 0
            while let self, mio == self.giro {
                if n == 0, self.senzaWifi || self.eraLontano { self.prova(chiave, lontane: true) } // senza Wi-Fi è inutile aspettare quella di casa
                if n > 0, self.stato != .codiceCambiato {
                    // Qualche secondo di pazienza: l'annuncio appena cambiato può arrivare in ritardo.
                    if self.canale == nil, let t = self.tolto, Date.now.timeIntervalSince(t) > 3 { self.stato = .codiceCambiato } else if self.canale == nil {
                        if !self.cercaVicino, Date.now.timeIntervalSince(self.perso) > 5 { self.cerca(chiave, vicino: true) }
                        self.prova(chiave, lontane: false); self.prova(chiave, lontane: true)
                        let da = Date.now.timeIntervalSince(self.perso)
                        if da > 4, self.stato == .collegato { self.riprendo = false; self.stato = .cerco }
                        if da > (self.strade.isEmpty ? 5 : 9), self.stato == .cerco { self.stato = .nonTrovato }
                    } else if n % 10 == 0 { self.prova(chiave, lontane: false) } // tornato a casa
                }
                n += 1
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }
    /// Cerca il Mac in casa. `vicino`: anche senza rete, da dispositivo a dispositivo; una volta collegati si smette, perché quella radio disturba il Wi-Fi.
    private func cerca(_ chiave: Data, vicino: Bool) {
        let mio = giro, mia = scelto, p = NWParameters(); p.includePeerToPeer = vicino
        let b = NWBrowser(for: .bonjourWithTXTRecord(type: servizioBonjour, domain: nil), using: p)
        b.browseResultsChangedHandler = { [weak self, weak b] r, _ in MainActor.assumeIsolated {
            guard let self, mio == self.giro, b === self.esplora else { return }
            let lui = r.first { if case .bonjour(let t) = $0.metadata { t["id"] == mia } else { false } }
            self.trovato = lui?.endpoint
            if case .bonjour(let t)? = lui?.metadata, let buone = t["t"] {
                if !buone.split(separator: ",").contains(where: { $0 == segnetto(chiave) }) { self.tolto = self.tolto ?? .now } else {
                    self.tolto = nil; if self.stato == .codiceCambiato { self.rifiuti = 0; self.perso = .now; self.stato = .cerco }
                }
            }
            self.prova(chiave, lontane: false)
        } }
        esplora?.cancel(); esplora = b; cercaVicino = vicino; b.start(queue: .main)
    }

    func spegni() {
        giro += 1; esplora?.cancel(); esplora = nil; canale?.chiudi(); canale = nil; trovato = nil
        gara.forEach { $0.0.chiudi() }; gara = []; lontano = false; riprendo = false; giuDalPonte()
        guardo = false; freccia.via(); proiettore.spegni(); schermoMac = nil; tastiera = false; fuoco = nil; archivio.interrompi()
        if stato == .collegato { stato = .cerco }
    }

    /// Fa partire i tentativi verso casa o verso fuori. Corrono insieme e il primo che risponde vince.
    private func prova(_ k: Data, lontane: Bool) {
        // Già collegato: si riprova solo la strada di casa, se adesso si sta passando da fuori e non c'è un file per aria.
        if lontane { salSulPonte(k) }
        guard canale == nil || (lontano && !lontane && !archivio.occupato), !gara.contains(where: { $0.lontana == lontane }) else { return }
        for meta in lontane ? strade.compactMap(Self.meta) : [trovato].compactMap({ $0 }) { corri(meta, k, lontane) }
    }
    private func corri(_ meta: NWEndpoint, _ k: Data, _ lontane: Bool) {
        let c = Canale(NWConnection(to: meta, using: parametri(chiavi: [k], soloNuova: lontane)))
        gara.append((c, lontane))
        c.suStato = { [weak self, weak c] s in
            guard let self, let c else { return }
            switch s {
            case .ready: self.vinta(c, lontane)
            case .waiting(let e), .failed(let e):
                if self.canale === c { self.caduto(c); return }
                // Il codice cambiato lo dice solo il Mac di casa: fuori, a quell'indirizzo potrebbe rispondere chiunque.
                if case .tls = e, !lontane { self.rifiuti += 1; if self.rifiuti >= 3, self.canale == nil { self.stato = .codiceCambiato } }
                self.scarta(c)
            case .cancelled: if self.canale === c { self.caduto(c) } else { self.scarta(c) }
            default: break
            }
        }
        c.avvia()
    }
    /// Aspetta il Mac sul ponte: quando arriva, ci si collega come a casa, solo che la strada è più lunga.
    private func salSulPonte(_ k: Data) {
        guard canale == nil, ponte == nil, strade.contains(Ponte.strada), !pontePieno, Date.now >= ponteDopo else { return }
        final class Io: Sendable { nonisolated(unsafe) weak var linea: Linea? }
        let io = Io()
        let l = Linea(chiave: k, lato: .iphone) { [weak self] e in DispatchQueue.main.async { MainActor.assumeIsolated {
            guard let self, let mia = io.linea, mia === self.ponte else { return }
            switch e {
            case .aperta, .brutta: break
            case .solo: self.macAssente = true; self.ponteProve = 0
            case .pieno: self.pontePieno = true
            case .pronta(let qui): self.macAssente = false; if self.canale == nil { self.corri(qui, k, true) } else { self.giuDalPonte() }
            case .finita: self.ponte = nil; self.ponteProve += 1; self.ponteDopo = .now + [0.5, 2, 5, 10, 20][min(self.ponteProve - 1, 4)]
            }
        } } }
        io.linea = l; ponte = l; l.avvia()
    }
    private func giuDalPonte() { let l = ponte; ponte = nil; l?.chiudi() }
    private static func meta(_ s: String) -> NWEndpoint? {
        guard let i = s.lastIndex(of: ":"), let p = UInt16(s[s.index(after: i)...]), let porta = NWEndpoint.Port(rawValue: p) else { return nil }
        return .hostPort(host: .init(String(s[..<i])), port: porta)
    }
    private func scarta(_ c: Canale) { c.chiudi(); gara.removeAll { $0.0 === c } }
    private func vinta(_ c: Canale, _ lontana: Bool) {
        if canale != nil, lontana || archivio.occupato { scarta(c); return }
        let vecchio = canale
        canale = c; lontano = lontana; eraLontano = lontana; freccia.daCapo(); riprendo = false; macAssente = false; ponteProve = 0
        if !lontana { giuDalPonte() }
        gara.forEach { if $0.0 !== c { $0.0.chiudi() } }; gara = []; vecchio?.chiudi()
        c.suMessaggio = { [weak self, weak c] d in if let self, self.canale === c, let n = try? JSONDecoder().decode(Notizia.self, from: d) { self.ricevi(n) } }
        vecchio?.corsia.withLock { $0 = Canale.Corsia() }
        let p = proiettore; c.corsia.withLock { $0.immagine = { p.mostra($0) } }
        c.suPezzo = { [weak self] i, d in self?.archivio.pezzo(i, d) }
        primoFuoco = true
        if let chiave { c.manda(Comando.ciao(nome: Telefonino.nome, chi: impronta(chiave), sigillo: sigillo(chiave), protocollo: protocollo)) }
        if let chiave, cercaVicino { cerca(chiave, vicino: false) }
        if lontana { c.manda(Comando.lontano); c.manda(Comando.frecciaMia) }
        else if let h = c.rete.currentPath?.remoteEndpoint, case .hostPort(let o, _) = h { segna { $0.ip = "\(o)" } }
    }
    private func caduto(_ c: Canale) {
        c.chiudi(); canale = nil; lontano = false; domanda = nil; rispondo = nil; largoTroppo = false; adattato = false; perso = .now; tastiera = false; fuoco = nil; archivio.interrompi()
        guard stato == .collegato, let k = chiave else { return }
        if spento != nil { stato = .nonTrovato; return }
        riprendo = true; prova(k, lontane: false); prova(k, lontane: true)
    }

    private func ricevi(_ n: Notizia) {
        switch n {
        case .benvenuto(let nome, let indirizzi, let m, let o, let p):
            segna { $0.nome = nome; $0.spento = nil; if !indirizzi.isEmpty { $0.fisici = indirizzi } }
            mani = m; occhi = o; stato = .collegato; spegnendo = false; svegliando = false; sordo = false; rifiuti = 0; inviati = 0; visto = 0; luce = nil
            if p != protocollo { di(p > protocollo ? L("Sul Mac c’è uno Zampino più nuovo: aggiorna anche questo.") : L("Sul Mac c’è uno Zampino vecchio: aggiornalo da getzampino.com."), guarda: false) }
            else if !scadenzaDetta, let f = Scadenza.vicina { scadenzaDetta = true; di(L("Zampino scade \(f.formatted(.relative(presentation: .named))): ricollega il cavo e reinstallalo."), guarda: false) }
            else { ricorda() }
            manda(.icone(iconeMie.segni)); manda(.elencoApp); manda(.domande)
            guardo = false; guardaSchermo(); pulendo = nil
            ascolto = false; ascolta(); if comeSta { pulizie = .cerco; manda(.pulizie) }
        case .davanti(let a): withAnimation(.smooth(duration: 0.6)) { davanti = a }; if pagina == .plancia { chiediMenu() }
        case .menu(let id, let v): withAnimation(.smooth(duration: 0.3)) { menu[id] = v }
        case .app(let a): programmi = a
        case .icona(let id, let png, let s): if let i = UIImage(data: png) { icone[id] = i; tinte[id] = Self.colore(i); if let s { iconeMie.tieni(id, s, png) } }
        case .aperte(let a): aperte = Set(a)
        case .cartella(let c): archivio.ricevi(c)
        case .avviso(let t): spegnendo = false; di(t)
        case .nonSpengo(let a): spegnendo = false; restano = a.isEmpty ? [L("Un’app")] : a; if !chiediSpegni { di(L("\(restano[0]) ha qualcosa da salvare: il Mac resta acceso.")) }
        case .spengo(let s): segna { $0.spento = Spento(quando: .now, daSolo: s) }; chiediSpegni = false; comeSta = false
        case .strade(let s): segna { $0.strade = s }
        case .consegnato(let id, let p): archivio.consegnato(id, p)
        case .esito(let t, let a, let g): archivio.esito(t, annulla: a, guaio: g)
        case .arriva(let id, let n, let b): archivio.comincia(id, n, b)
        case .arrivato(let id, let p): archivio.finisci(id, p)
        case .puntatore(let x, let y): suPuntatore(CGPoint(x: x, y: y))
        case .freccia(let x, let y, let l, let a, let n): if guardo { freccia.vera(CGPoint(x: x, y: y), CGSize(width: l, height: a), contate: n) }
        case .forma(let d, let l, let a, let x, let y): if guardo { freccia.veste(d, CGSize(width: l, height: a), CGPoint(x: x, y: y)) }
        case .occhi(let o): occhi = o
        case .domanda(let d): chiede(d)
        case .formato(let s, let a): withAnimation(.smooth(duration: 0.35)) { largoTroppo = s; adattato = a }
        case .veglia(let v, let g): withAnimation(.smooth(duration: 0.3)) { veglia = v; vegliaFine = v?.restano.map { .now + $0 }; giaSveglio = g }
        case .schermoFermato: withAnimation(.smooth(duration: 0.35)) { schermo = false }; di(L("Lo schermo è stato fermato dal Mac."))
        case .salute(var s):
            // Le app si rimettono in ordine di rado: un tasto non deve scappare da sotto il dito.
            if storia.count % 8 != 0, let prima = salute?.pesi.map(\.id) { s.pesi.sort { (prima.firstIndex(of: $0.id) ?? 99) < (prima.firstIndex(of: $1.id) ?? 99) } }
            withAnimation(.smooth(duration: 0.8)) { salute = s }
            if let c = custode, c == ((s.custode ?? 0) > 0) { custode = nil }
            if spegneDaSolo != (s.custode == 1) { segna { $0.spegneDaSolo = s.custode == 1 } }
            // Se dopo un minuto e mezzo parla ancora, alla fine non si è spento.
            if let q = spento?.quando, Date.now.timeIntervalSince(q) > 90 { segna { $0.spento = nil } }
            storia.append([s.cpu, s.gpu ?? 0]); if storia.count > 80 { storia.removeFirst(8) }
        case .pulizie(let p): withAnimation(.smooth(duration: 0.35)) { pulizie = p.map { .ecco($0) } ?? .vietate }
        case .pulito(let id, let b, let p):
            pulendo = nil
            let quanto = b.formatted(.byteCount(style: .file))
            withAnimation(.smooth(duration: 0.35)) { esito = [b == 0 ? nil : id == "download" ? L("\(quanto) nel Cestino: svuotalo e lo spazio torna.") : L("Fatto: \(quanto) in meno."), p].compactMap { $0 }.joined(separator: " ") }
            UINotificationFeedbackGenerator().notificationOccurred(p == nil ? .success : .warning)
        case .volume(let v): if Date.now.timeIntervalSince(volumeToccato) > 1 { volume = v }
        case .luce(let v): if Date.now.timeIntervalSince(luceToccata) > 1.5 { luce = v }
        case .fuoco(let f, let v):
            let prima = fuoco; fuoco = f; visto = v
            defer { primoFuoco = false }
            // La magia: il cursore entra in un campo di testo e la tastiera sale da sola.
            guard !primoFuoco, pagina == .mac, !comeSta else { return }
            if let f { if f.id != prima?.id { tastiera = true } } else { tastiera = false }
        }
    }

    /// Il colore che si nota di più nell'icona, un po' scurito perché ci si legga sopra.
    private nonisolated static func colore(_ i: UIImage) -> Color {
        let n = 20; var p = [UInt8](repeating: 0, count: n * n * 4)
        guard let g = i.cgImage, let c = CGContext(data: &p, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return Color(white: 0.22) }
        c.draw(g, in: CGRect(x: 0, y: 0, width: n, height: n))
        var s = SIMD3<Double>.zero, peso = 0.0
        for k in stride(from: 0, to: p.count, by: 4) where p[k + 3] > 128 {
            let v = SIMD3(Double(p[k]), Double(p[k + 1]), Double(p[k + 2])) / 255, alto = v.max(), sat = alto > 0 ? (alto - v.min()) / alto : 0
            let w = sat * sat * alto + 0.0005; s += v * w; peso += w
        }
        guard peso > 2 else { return Color(white: 0.24) }
        s = s / peso * 0.62
        return Color(red: s.x, green: s.y, blue: s.z)
    }

    // MARK: Il Mac chiede qualcosa

    private func chiede(_ d: Domanda?) {
        if d?.id != domanda?.id || d?.dura == true { rispondo = nil }
        if d == nil { ignorata = nil }
        if let d, d.id != domanda?.id, d.id != ignorata { tastiera = false; UINotificationFeedbackGenerator().notificationOccurred(.warning) }
        domanda = d
    }
    func rispondi(_ n: Int) {
        guard let d = domanda, rispondo == nil else { return }
        rispondo = n; UIImpactFeedbackGenerator(style: .light).impactOccurred(); manda(.rispondi(id: d.id, tasto: n))
        Task { try? await Task.sleep(for: .seconds(5)); if domanda?.id == d.id { rispondo = nil } }
    }
    func ignora() { ignorata = domanda?.id }
    func riprendiDomanda() { ignorata = nil }
    func domandaSulloSchermo() { ignora(); comeSta = false; pagina = .mac; withAnimation(.smooth(duration: 0.35)) { schermo = true } }

    // MARK: Comandi

    private(set) var avviso: String?
    /// Toccandolo si va a vedere lo schermo del Mac; per certe cose non c'è niente da vedere.
    @ObservationIgnored private var avvisoGuarda = true
    /// La prima volta che si collega chiede di poter mandare il promemoria della scadenza, e dice perché.
    private func ricorda() {
        guard !promemoriaChiesto else { return }; promemoriaChiesto = true
        Task {
            guard await Promemoria.uno.daChiedere() else { return }
            di(L("Ti avviso io il giorno prima che scada: consenti le notifiche."), guarda: false)
            try? await Task.sleep(for: .seconds(1.5)); await Promemoria.uno.chiedi()
        }
    }
    private func di(_ t: String, guarda: Bool = true) {
        avvisoGuarda = guarda
        withAnimation(.spring(duration: 0.4, bounce: 0.3)) { avviso = t }
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
        Task { try? await Task.sleep(for: .seconds(5)); if avviso == t { withAnimation { avviso = nil } } }
    }
    func leggiAvviso() { withAnimation { avviso = nil }; guard avvisoGuarda else { return }; comeSta = false; pagina = .mac; withAnimation(.smooth(duration: 0.35)) { schermo = true } }

    func manda(_ c: Comando) {
        guard let canale else { return }
        canale.manda(c)
        // Il Mac conta gli stessi movimenti: così si sa quali ha già fatto e quali sono ancora per strada.
        switch c {
        case .muovi(let x, let y): freccia.mossa(x, y, salto: false)
        case .punta(let x, let y): freccia.mossa(x, y, salto: true)
        default: break
        }
    }
    /// Le icone di questo Mac già viste: si vedono subito, e il Mac non le rimanda.
    private func ripescaIcone() {
        guard let s = scelto else { return }
        let mie = Icone(mac: s); iconeMie = mie
        Task {
            let t = await Task.detached { mie.tutte().map { ($0, $1, Self.colore($1)) } }.value
            guard scelto == s else { return }
            icone.merge(t.map { ($0.0, $0.1) }) { a, _ in a }; tinte.merge(t.map { ($0.0, $0.2) }) { a, _ in a }
        }
    }
    /// Dopo ogni modifica: finché il Mac non la conferma, il suo testo è vecchio e non lo mostriamo.
    func scritto() { inviati += 1; manda(.scritto(inviati)) }
    var inPari: Bool { visto >= inviati }
    func livello(_ l: Lato) -> Double? { l == .volume ? volume : luce }
    func regola(_ l: Lato, _ v: Double) {
        switch l {
        case .volume: volumeToccato = .now; volume = v; manda(.volume(v))
        case .luce: luceToccata = .now; luce = v; manda(.luce(v))
        }
    }
    /// La levetta sotto lo schermo del Mac.
    func adatta() {
        adattato.toggle(); UIImpactFeedbackGenerator(style: .light).impactOccurred(); manda(.formato(adattato))
        if adattato, !UserDefaults.standard.bool(forKey: "buio") { UserDefaults.standard.set(true, forKey: "buio"); di(L("Il monitor del Mac resta nero. Appena qualcuno tocca il mouse, torna com’era."), guarda: false) }
    }
    private func guardaSchermo() {
        let voglio = schermo && pagina == .mac
        guard voglio != guardo, canale != nil else { return }
        guardo = voglio; freccia.via(); if voglio { proiettore.accendi() } else { proiettore.spegni(); schermoMac = nil }; manda(.schermo(voglio))
    }
    /// Il Mac racconta come sta solo finché qualcuno guarda: la plancia o la pagina intera.
    private func ascolta() {
        let voglio = comeSta || pagina == .plancia
        guard voglio != ascolto, canale != nil else { return }
        ascolto = voglio; if voglio { salute = nil; storia = [] }; manda(.salute(voglio))
    }
    func pulisci(_ p: Pulizia) { guard pulendo == nil else { return }; pulendo = p.id; esito = nil; manda(.pulisci(p.id)) }
    func chiediMenu() { if !davanti.id.isEmpty { manda(.menu(davanti.id)) } }

    /// Un'azione. Quasi tutte sono comandi e basta; due ti portano dove c'è da scrivere o da scegliere.
    func premi(_ t: Tasto) {
        for c in t.cosa {
            switch c {
            case .foto: archivio.scatta()
            case .azione(.stop): chiediStop = true
            case .azione(.spegni): chiediSpegni = true
            case .azione(.spotlight): manda(c); pagina = .mac; tastiera = true
            case .azione(.missionControl): manda(c); pagina = .mac
            default: manda(c)
            }
        }
    }

    /// Se esci dall'app mentre arriva un file, iOS ci lascia ancora qualche secondo per finirlo.
    func vaiDietro() {
        if adattato { adattato = false; manda(.formato(false)) } // il monitor del Mac torna normale subito
        guard archivio.occupato else { spegni(); return }
        var t = UIBackgroundTaskIdentifier.invalid
        func basta() { guard t != .invalid else { return }; if UIApplication.shared.applicationState == .background { spegni() }; UIApplication.shared.endBackgroundTask(t); t = .invalid }
        t = UIApplication.shared.beginBackgroundTask { basta() }
        Task { while archivio.occupato { try? await Task.sleep(for: .milliseconds(300)) }; basta() }
    }

    /// Il "pacchetto magico" che sveglia un computer in stop. Un Mac spento non lo sente: se non risponde lo si dice.
    func sveglia() {
        guard !svegliando else { return }
        let f = (mio?.fisici ?? []).map { $0.split(separator: ":").compactMap { UInt8($0, radix: 16) } }.filter { $0.count == 6 }, ip = mio?.ip
        svegliando = true; sordo = false
        spegni(); accendi(); stato = .nonTrovato
        Task {
            for _ in 0..<5 {
                for x in f { Self.chiama(x, a: [ip, "255.255.255.255"].compactMap { $0?.split(separator: "%").first.map(String.init) }) }
                try? await Task.sleep(for: .seconds(3))
                if stato != .nonTrovato { break }
            }
            svegliando = false
            if stato == .nonTrovato { withAnimation(.smooth) { sordo = true }; UINotificationFeedbackGenerator().notificationOccurred(.warning) }
        }
    }
    private static func chiama(_ f: [UInt8], a mete: [String]) {
        var p = Data(repeating: 0xFF, count: 6); for _ in 0..<16 { p.append(contentsOf: f) }
        let pacco = p
        for m in mete {
            let c = NWConnection(host: .init(m), port: 9, using: .udp)
            c.stateUpdateHandler = { s in if case .ready = s { for _ in 0..<4 { c.send(content: pacco, completion: .idempotent) } } }
            c.start(queue: .main)
            Task { try? await Task.sleep(for: .seconds(3)); c.cancel() }
        }
    }
}

#if DEBUG
extension Modello {
    /// Un Mac finto, solo per vedere le pagine nelle anteprime di Xcode.
    /// Per le foto del sito: dati inventati, nessun Mac. Si apre con ZAMPINO_FINTO=plancia, mac, schermo, app, file, comesta o spento.
    static let recita = ProcessInfo.processInfo.environment["ZAMPINO_FINTO"] != nil
    /// Una cartella con icone/<id dell'app>.png, scrivania.png e montagna.jpg.
    private static let dati = ProcessInfo.processInfo.environment["ZAMPINO_FINTO_DATI"].map { URL(filePath: $0) }
    static let scrivania = dati.flatMap { UIImage(contentsOfFile: $0.appending(path: "scrivania.png").path) }
    static var iniziale: Modello {
        guard let p = ProcessInfo.processInfo.environment["ZAMPINO_FINTO"] else { return Modello() }
        let m = finto; m.riempi()
        if ProcessInfo.processInfo.environment["ZAMPINO_SCADE"] != nil { m.ricorda() }
        UserDefaults.standard.set(false, forKey: "istruzioni"); m.schermo = false
        switch p {
        case "mac": m.pagina = .mac; m.usa("com.apple.Safari")
        case "schermo": m.pagina = .mac; m.usa("com.apple.Photos"); m.schermoMac = scrivania?.size; m.schermo = true
        case "largo": m.pagina = .mac; m.usa("com.apple.Photos"); m.adattato = ProcessInfo.processInfo.environment["ZAMPINO_ADATTO"] != nil; m.largoTroppo = true; m.schermoMac = m.adattato ? CGSize(width: 1280, height: 720) : CGSize(width: 3440, height: 1440); m.schermo = true
        case "app": m.pagina = .app; m.usa("com.apple.Safari")
        case "file": m.pagina = .file; m.usa("com.apple.podcasts")
        case "comesta": m.usa("com.apple.Maps"); Task { try? await Task.sleep(for: .seconds(1)); let p = m.pulizie; m.comeSta = true; m.pulizie = p }
        case "permesso", "password":
            m.usa("com.apple.Safari"); switch ProcessInfo.processInfo.environment["ZAMPINO_PAGINA"] { case "mac": m.pagina = .mac; case "app": m.pagina = .app; case "file": m.pagina = .file; default: break }; let it = Locale.current.language.languageCode?.identifier == "it", w = p == "password"
            Task { try? await Task.sleep(for: .seconds(1)); m.chiede(Domanda(id: "finta", titolo: w ? it ? "“Foto” vuole fare delle modifiche." : "“Photos” wants to make changes." : it ? "“Foto” vorrebbe accedere ai file nella cartella Scrivania." : "“Photos” would like to access files in your Desktop folder.", testo: w ? it ? "Inserisci la password per consentirlo." : "Enter your password to allow this." : it ? "Ti serve per importare le immagini che tieni lì." : "It needs this to import the pictures you keep there.", tasti: it ? ["Non consentire", "Consenti"] : ["Don’t Allow", "Allow"], primo: 1, app: "com.apple.Photos", campi: w)); if ProcessInfo.processInfo.environment["ZAMPINO_IGNORATA"] != nil { m.ignora() } }
        case "spento": m.usa("com.apple.iBooksX"); m.veglia = Veglia(restano: 9_000, tutti: 10_800, chiuso: true, batteria: true, schermo: false, poiSpegni: true); m.vegliaFine = .now + 9_000; Task { try? await Task.sleep(for: .seconds(1)); m.chiediSpegni = true }
        default: m.usa("com.apple.Music")
        }
        return m
    }
    private func usa(_ id: String) { if let a = programmi.first(where: { $0.id == id }) { davanti = a } }
    private func riempi() {
        guard let d = Self.dati else { return }
        let it = Locale.current.language.languageCode?.identifier == "it"
        programmi = []
        for (id, i, e) in [("Safari", "Safari", "Safari"), ("Notes", "Note", "Notes"), ("Music", "Musica", "Music"), ("Photos", "Foto", "Photos"), ("iCal", "Calendario", "Calendar"), ("mail", "Mail", "Mail"), ("Maps", "Mappe", "Maps"), ("finder", "Finder", "Finder"), ("reminders", "Promemoria", "Reminders"), ("freeform", "Freeform", "Freeform"), ("calculator", "Calcolatrice", "Calculator"), ("podcasts", "Podcast", "Podcasts"), ("iBooksX", "Libri", "Books"), ("weather", "Meteo", "Weather"), ("TV", "TV", "TV"), ("clock", "Orologio", "Clock"), ("Home", "Casa", "Home"), ("Preview", "Anteprima", "Preview"), ("Chess", "Scacchi", "Chess"), ("Dictionary", "Dizionario", "Dictionary")] {
            let id = "com.apple." + id
            guard let u = UIImage(contentsOfFile: d.appending(path: "icone/\(id).png").path) else { continue }
            let c = Self.colore(u), r = UIColor(c); var (x, y, z) = (CGFloat(0), CGFloat(0), CGFloat(0)); r.getRed(&x, green: &y, blue: &z, alpha: nil)
            icone[id] = u; tinte[id] = c; programmi.append(AppMac(id: id, nome: it ? i : e, colore: [x, y, z]))
        }
        aperte = ["com.apple.Safari", "com.apple.Notes", "com.apple.Music", "com.apple.finder"]
        salute?.batteria?.livello = 0.86; salute?.gradi = 38; salute?.punta = 44; salute?.memoria = 9_300_000_000; salute?.discoLibero = 212_000_000_000; salute?.custode = 1; salute?.spegnibile = true
        salute?.pesi = [Peso(id: "com.apple.Safari", nome: "Safari", cpu: 0.06, memoria: 1_900_000_000), Peso(id: "com.apple.Photos", nome: it ? "Foto" : "Photos", cpu: 0.03, memoria: 820_000_000), Peso(id: "com.apple.Music", nome: it ? "Musica" : "Music", cpu: 0.02, memoria: 410_000_000)]
        pulizie = .ecco([Pulizia(id: "app", nome: it ? "Avanzi delle app" : "App leftovers", spiega: it ? "Di 14 app chiuse: se servono, li rifanno" : "From 14 closed apps: rebuilt if needed", simbolo: "shippingbox.fill", byte: 2_800_000_000), Pulizia(id: "cestino", nome: it ? "Cestino" : "Trash", spiega: it ? "38 cose che hai già buttato" : "38 things you already threw away", simbolo: "trash.fill", byte: 1_300_000_000)])
        archivio.recita(d, it)
    }
    static var finto: Modello {
        let m = Modello(), it = Locale.current.language.languageCode?.identifier == "it"
        func F(_ i: String, _ e: String) -> String { it ? i : e }
        m.macs = [MacMio(id: "finto", nome: "MacBook Air")]; m.scelto = "finto"; m.stato = .collegato; m.volume = 0.6; m.luce = 0.7; m.pagina = .plancia
        m.davanti = AppMac(id: "com.google.Chrome", nome: "Google Chrome", colore: [0.86, 0.36, 0.22])
        for (id, nome, simbolo, c) in [("com.google.Chrome", "Google Chrome", "globe", UIColor.systemRed), ("com.spotify.client", "Spotify", "music.note", .systemGreen), ("com.apple.finder", "Finder", "face.smiling", .systemBlue)] {
            m.programmi.append(AppMac(id: id, nome: nome))
            let i = UIGraphicsImageRenderer(size: .init(width: 128, height: 128)).image { _ in c.setFill(); UIBezierPath(roundedRect: .init(x: 10, y: 10, width: 108, height: 108), cornerRadius: 26).fill(); UIImage(systemName: simbolo)?.withTintColor(.white).draw(in: .init(x: 34, y: 34, width: 60, height: 60)) }
            m.icone[id] = i; m.tinte[id] = colore(i)
        }
        m.salute = Salute(chip: "Apple M4", acceso: 266_000, cpu: 0.34, nuclei: [], gpu: 0.12, memoria: 12_400_000_000, memoriaTutta: 17_179_869_184, pressione: 1, disco: 494_400_000_000, discoLibero: 133_500_000_000, calore: 0, gradi: 47, punta: 58, giu: 1_240_000, su: 84_000, batteria: Batteria(livello: 0.64, carica: false, corrente: false, minuti: 412, cicli: 47, salute: 0.96, watt: 8.5),
                          pesi: [Peso(id: "com.google.Chrome", nome: "Google Chrome", cpu: 0.11, memoria: 3_400_000_000), Peso(id: "com.spotify.client", nome: "Spotify", cpu: 0.02, memoria: 610_000_000), Peso(id: "com.apple.finder", nome: "Finder", cpu: 0, memoria: 91_000_000)])
        m.storia = (0..<40).map { [0.3 + 0.25 * sin(Double($0) * 0.5) * cos(Double($0) * 0.17), 0.1 + 0.08 * sin(Double($0) * 0.9)] }
        m.pulizie = .ecco([Pulizia(id: "xcode", nome: F("Avanzi di Xcode", "Xcode leftovers"), spiega: F("Li ricrea da solo la prossima volta che costruisci un’app", "Rebuilt on its own the next time you build an app"), simbolo: "hammer.fill", byte: 8_200_000_000), Pulizia(id: "cestino", nome: F("Cestino", "Trash"), spiega: F("42 cose che hai già buttato", "42 things you already threw away"), simbolo: "trash.fill", byte: 2_300_000_000), Pulizia(id: "download", nome: F("Vecchi download", "Old downloads"), spiega: F("17, fermi da più di un mese: vanno nel Cestino", "17, untouched for over a month: they go to the Trash"), simbolo: "arrow.down.circle.fill", byte: 940_000_000, perSempre: false)])
        m.menu[m.davanti.id] = [("File", F("Nuova scheda", "New Tab"), "⌘T"), ("File", F("Nuova finestra", "New Window"), "⌘N"), ("File", F("Nuova finestra di navigazione in incognito", "New Incognito Window"), "⇧⌘N"), ("File", F("Riapri scheda chiusa", "Reopen Closed Tab"), "⇧⌘T"), ("File", F("Apri file…", "Open File…"), "⌘O"), ("File", F("Stampa…", "Print…"), "⌘P"), (F("Modifica", "Edit"), F("Incolla e mantieni stile", "Paste and Match Style"), "⇧⌥⌘V"), (F("Modifica", "Edit"), F("Trova…", "Find…"), "⌘F"), (F("Visualizza", "View"), F("Ricarica questa pagina", "Reload This Page"), "⌘R"), (F("Visualizza", "View"), F("Ingrandisci", "Zoom In"), "⌘+"), (F("Visualizza", "View"), F("Riduci", "Zoom Out"), "⌘-"), (F("Cronologia", "History"), F("Indietro", "Back"), "⌘["), (F("Cronologia", "History"), F("Avanti", "Forward"), "⌘]"), (F("Preferiti", "Bookmarks"), F("Aggiungi scheda ai Preferiti…", "Bookmark This Tab…"), "⌘D"), (F("Scheda", "Tab"), F("Seleziona scheda successiva", "Select Next Tab"), "⌃⇥")].map { VoceMenu(strada: [$0.0, $0.1], segno: $0.2) }
        return m
    }
}
#else
extension Modello { static let recita = false; static let scrivania: UIImage? = nil; static var iniziale: Modello { Modello() } }
#endif
