import CryptoKit
import Foundation
import Network
import os

/// Il nome con cui Zampino firma le sue cose sul Mac e sull'iPhone.
nonisolated let firma = "com.getzampino"
nonisolated let sito = "https://getzampino.com"
/// Cresce quando Mac e iPhone cambiano modo di parlarsi: se non è uguale, uno dei due va aggiornato.
nonisolated let protocollo = 2
nonisolated let servizioBonjour = "_zampino._tcp"
/// Sempre la stessa: fuori casa non c'è Bonjour che la dica.
nonisolated let portaFissa: UInt16 = 47147
/// Dice quale chiave si sta usando, senza rivelarla.
nonisolated func impronta(_ chiave: Data) -> String { SHA256.hash(data: chiave).prefix(8).map { String(format: "%02x", $0) }.joined() }
/// Quattro caratteri che il Mac annuncia in rete per ogni chiave che accetta: bastano a un iPhone scollegato per accorgersene, non a ricavarci qualcosa.
nonisolated func segnetto(_ chiave: Data) -> String { SHA256.hash(data: Data("zampino rete".utf8) + chiave).prefix(2).map { String(format: "%02x", $0) }.joined() }
/// Dimostra di avere davvero quella chiave: un iPhone già collegato non può spacciarsi per un altro.
nonisolated func sigillo(_ chiave: Data) -> Data { Data(HMAC<SHA256>.authenticationCode(for: Data("zampino ciao".utf8), using: SymmetricKey(data: chiave))) }

nonisolated enum Mod: String, Codable, Sendable, CaseIterable { case cmd, opt, ctrl, shift }

nonisolated enum Azione: String, Codable, Sendable {
    case missionControl, spotlight, blocca, spegniSchermo, stop, spegni, sveglia, spazioSinistra, spazioDestra
}

nonisolated enum AzioneApp: String, Codable, Sendable { case chiudi, scheda, nuova, tuttoSchermo, nascondi, solo, esci }

/// Una voce dei menu di un'app del Mac, con la sua scorciatoia già scritta (⇧⌘T).
nonisolated struct VoceMenu: Codable, Sendable, Hashable, Identifiable {
    var strada: [String]
    var segno: String
    var id: String { strada.joined(separator: "›") + segno }
    var nome: String { strada.last ?? "" }
}

/// Dall'iPhone al Mac.
nonisolated enum Comando: Codable, Sendable, Equatable {
    case ciao(nome: String, chi: String, sigillo: Data, protocollo: Int)
    case muovi(x: Double, y: Double)
    case punta(x: Double, y: Double)
    case clic(destro: Bool, volte: Int)
    case tieni(Bool)
    case scorri(x: Double, y: Double)
    case testo(String)
    case cancella(Int)
    case cursore(Int, Int)
    /// Numero progressivo dell'ultima modifica: il Mac lo rimanda indietro quando l'ha vista.
    case scritto(Int)
    case tasto(UInt16, [Mod])
    case scorciatoia(String, [Mod])
    case elencoApp
    case apri(String)
    case suApp(AzioneApp, id: String)
    /// Le voci dei menu di un'app aperta, e premerne una.
    case menu(String)
    case premi(id: String, strada: [String], segno: String)
    case sito(String)
    case media(Int)
    case volume(Double)
    case luce(Double)
    case azione(Azione)
    case schermo(Bool)
    case foto(id: Int)
    /// Il contenuto di una cartella; vuoto = i posti da cui partire.
    case cartella(String)
    case prendi(String, id: Int)
    case lascia(Int)
    /// Apre sul Mac la pagina delle Impostazioni con il permesso per i file. Non lo concede: quello lo fai tu.
    case mostraPermesso
    /// Finché è vero, il Mac racconta come sta ogni attimo.
    case salute(Bool)
    /// Cosa si potrebbe buttare, e buttarlo: solo quello che è appena stato mostrato.
    case pulizie
    case pulisci(String)
    /// L'iPhone è fuori casa e passa da internet: lo schermo va mandato leggero.
    case lontano
    /// La freccia la disegna l'iPhone, senza aspettare il video: nel video non serve.
    case frecciaMia
    /// Arriva da un browser: dice cosa non sa aprire (`avc`: vuole il video in H.264; `png`: niente icone HEIC).
    case browser(avc: Bool, png: Bool)
    /// Le icone che l'iPhone ha già, con la loro sigla. Va detto prima di `elencoApp`: arrivano solo quelle che mancano.
    case icone([String: String])
    case creaCartella(String, dentro: String)
    case sposta([String], dentro: String)
    /// Annulla l'ultimo spostamento.
    case rimetti
    /// Un file dall'iPhone al Mac: prima questa, poi i pezzi, poi `mandato`.
    case manda(id: Int, nome: String, byte: Int, dentro: String)
    case mandato(id: Int)
    /// Spegnersi se resta chiuso e senza corrente.
    case custode(Bool)
    /// Spegnersi anche se qualche app ha cose non salvate: lo si è chiesto sapendolo.
    case spegniComunque
    /// Tenerlo sveglio; vuoto = basta.
    case veglia(Veglia?)
    /// So far vedere le domande del Mac: mandamele intere, non solo l'avviso.
    case domande
    /// Il tasto scelto, contando da zero, in quella domanda e in nessun'altra.
    case rispondi(id: String, tasto: Int)
    /// Lo schermo del Mac in un formato che sul telefono si legge, o com'è di suo.
    case formato(Bool)
}

nonisolated struct Voce: Codable, Sendable, Identifiable, Hashable {
    var percorso: String
    var nome: String
    var cartella: Bool
    var byte = 0
    var data: Date?
    var simbolo: String?
    var id: String { percorso }
    var titolo: String { nome.allSatisfy(\.isWhitespace) ? "Senza nome" : nome }
}
nonisolated struct Cartella: Codable, Sendable { var percorso: String, voci: [Voce], problema: String? = nil, bloccata = false }

nonisolated struct AppMac: Codable, Sendable, Identifiable, Hashable {
    var id: String
    var nome: String
    var colore: [Double] = [0.55, 0.55, 0.6]
}

nonisolated struct Fuoco: Codable, Sendable, Equatable {
    var id: UInt
    var segreto: Bool
    var suggerimento: String
    /// Il testo che c'è adesso nel campo. Vuoto (nil) per le password e dove il Mac non lo sa dire.
    var testo: String?
    /// Nei documenti lunghi mandiamo solo il pezzo intorno al cursore, che comincia qui.
    var da = 0
    var sel = [0, 0]
}

/// Come sta il Mac adesso. Le quote vanno da 0 a 1.
nonisolated struct Salute: Codable, Sendable, Equatable {
    var chip = "", acceso = 0.0
    var cpu = 0.0, nuclei: [Double] = [], gpu: Double?
    var memoria: Int64 = 0, memoriaTutta: Int64 = 1
    /// 1 comoda, 2 stretta, 4 agli sgoccioli: è il giudizio di macOS, non il nostro.
    var pressione = 1
    var disco: Int64 = 0, discoLibero: Int64 = 0
    /// Quanto macOS sta già rallentando per il caldo: da 0 (per niente) a 3. Si sveglia tardi: per il caldo vero ci sono i gradi.
    var calore = 0
    /// Gradi dentro il Mac, e nel punto più caldo del chip. `nil` se quel Mac non li dice.
    var gradi: Double?, punta: Double?
    var giu = 0.0, su = 0.0
    var batteria: Batteria?
    var pesi: [Peso] = []
    /// Spegnersi se resta chiuso e senza corrente: 0 no, 1 sì, 2 sì ma manca il permesso sul Mac.
    var custode: Int?
    /// macOS ha già detto sì: Zampino può spegnere il Mac.
    var spegnibile: Bool?
    /// Sul Mac si è scelto di spegnere anche con cose non salvate.
    var perForza: Bool?
}
/// Tenere sveglio il Mac.
nonisolated struct Veglia: Codable, Sendable, Equatable {
    /// I secondi che mancano, e quanti erano all'inizio. Vuoto = finché non lo fermi tu.
    var restano: Double?, tutti: Double?
    /// Finché quest'app è aperta.
    var app: String?, nomeApp: String?
    var chiuso = true, batteria = true, schermo = false, poiSpegni = false
    /// È staccato dalla corrente, e senza corrente non lo si voleva sveglio.
    var pausa = false
}
/// Una finestra di macOS che aspetta una risposta, com'è sul Mac.
nonisolated struct Domanda: Codable, Sendable, Equatable {
    var id: String, titolo: String, testo: String
    /// Nell'ordine in cui si vedono, e quale è quello messo in risalto.
    var tasti: [String], primo: Int?, colonna = false
    /// L'app di cui parla.
    var app: String?
    /// C'è da scrivere qualcosa, di solito la password: da qui non si può.
    var campi = false
    /// Si è provato a premere e non è servito.
    var dura = false
}
nonisolated struct Batteria: Codable, Sendable, Equatable {
    var livello = 0.0, carica = false, corrente = false
    var minuti: Int?, cicli: Int?, salute: Double?, watt: Double?, gradi: Double?
}
/// Un'app aperta e quanto pesa sul Mac, con tutti i suoi aiutanti.
nonisolated struct Peso: Codable, Sendable, Equatable, Identifiable { var id: String, nome: String, cpu: Double, memoria: Int64 }
nonisolated struct Pulizia: Codable, Sendable, Equatable, Identifiable {
    var id: String, nome: String, spiega: String, simbolo: String, byte: Int64
    /// Falso se poi si può ancora ripescare.
    var perSempre = true
}

/// Dal Mac all'iPhone.
nonisolated enum Notizia: Codable, Sendable {
    case benvenuto(nome: String, indirizzi: [String], mani: Bool, occhi: Bool, protocollo: Int)
    case davanti(AppMac)
    case fuoco(Fuoco?, visto: Int)
    case app([AppMac])
    /// `segno` cambia quando cambia il disegno.
    case icona(id: String, png: Data, segno: String?)
    case aperte([String])
    case volume(Double)
    /// Quanto è luminoso lo schermo. Non arriva mai se quel Mac non lo può regolare.
    case luce(Double)
    case puntatore(x: Double, y: Double)
    /// Dov'è la freccia, in punti, su uno schermo grande così, contati i primi `mosse` movimenti arrivati da questo iPhone.
    case freccia(x: Double, y: Double, largo: Double, alto: Double, mosse: Int)
    /// Com'è fatta adesso (freccia, manina, cursore del testo) e quale suo punto indica. Senza disegno: non si vede.
    case forma(png: Data?, largo: Double, alto: Double, x: Double, y: Double)
    case cartella(Cartella)
    case avviso(String)
    case menu(id: String, [VoceMenu])
    /// Un file in arrivo: prima questa, poi i pezzi, poi `arrivato`.
    case arriva(id: Int, nome: String, byte: Int)
    case arrivato(id: Int, problema: String?)
    case salute(Salute)
    /// `nil` se il Mac non può guardare nelle cartelle.
    case pulizie([Pulizia]?)
    case pulito(id: String, byte: Int64, problema: String?)
    /// Dove ritrovare questo Mac da fuori casa.
    case strade([String])
    case consegnato(id: Int, problema: String?)
    /// Com'è andata una cosa fatta sui file.
    case esito(String, annulla: Bool, guaio: Bool)
    /// L'ultima cosa che dice prima di spegnersi, così l'iPhone sa che non è solo lontano.
    case spengo(daSolo: Bool)
    /// Queste app hanno cose da salvare: non si è spento.
    case nonSpengo([String])
    /// `gia`: un altro programma non lo fa dormire mai, qualunque cosa si scelga qui.
    case veglia(Veglia?, gia: Bool)
    /// Se il Mac può far vedere il suo schermo.
    case occhi(Bool)
    /// Qualcuno ha fermato lo schermo dal Mac.
    case schermoFermato
    /// La finestra con cui macOS sta chiedendo qualcosa. Vuoto = non c'è più.
    case domanda(Domanda?)
    /// Se lo schermo è troppo largo per il telefono, e se adesso è adattato. Chi non lo conosce lo ignora.
    case formato(serve: Bool, acceso: Bool)
}

/// Sul Mac ci sono le chiavi di tutti gli iPhone collegati, sull'iPhone solo la sua.
/// La prima cifratura fa nascere un segreto nuovo a ogni collegamento: chi registrasse tutto oggi e rubasse la chiave domani non leggerebbe niente.
/// La seconda resta per gli Zampino 1.0 in casa; da fuori (`soloNuova`) non si usa.
/// `vicino`: anche senza rete, da dispositivo a dispositivo. Tiene accesa una radio che ogni secondo fa inciampare il Wi-Fi: solo quando serve.
nonisolated func parametri(chiavi: [Data], soloNuova: Bool = false, vicino: Bool = true) -> NWParameters {
    func dd(_ d: Data) -> __DispatchData { d.withUnsafeBytes { DispatchData(bytes: $0) } as __DispatchData }
    let tls = NWProtocolTLS.Options(), o = tls.securityProtocolOptions
    for k in chiavi { sec_protocol_options_add_pre_shared_key(o, dd(k), dd(Data(impronta(k).utf8))) }
    sec_protocol_options_append_tls_ciphersuite(o, tls_ciphersuite_t(rawValue: 0xCCAC)!) // ECDHE_PSK_WITH_CHACHA20_POLY1305_SHA256
    if !soloNuova { sec_protocol_options_append_tls_ciphersuite(o, tls_ciphersuite_t(rawValue: UInt16(TLS_PSK_WITH_AES_128_GCM_SHA256))!) }
    sec_protocol_options_set_min_tls_protocol_version(o, .TLSv12)
    sec_protocol_options_set_max_tls_protocol_version(o, .TLSv12)
    // Niente scorciatoie da una volta all'altra: chi viene scollegato non deve poter rientrare.
    sec_protocol_options_set_tls_resumption_enabled(o, false); sec_protocol_options_set_tls_tickets_enabled(o, false)
    let tcp = NWProtocolTCP.Options()
    tcp.noDelay = true
    tcp.enableKeepalive = true
    tcp.keepaliveIdle = 3; tcp.keepaliveInterval = 2; tcp.keepaliveCount = 3
    tcp.connectionTimeout = 6
    let p = NWParameters(tls: tls, tcp: tcp)
    p.includePeerToPeer = vicino
    p.serviceClass = .interactiveVideo
    return p
}

/// Messaggi con lunghezza davanti: 4 byte di misura, 1 di tipo (0 = comando, 1 = immagine dello schermo, 2 = pezzo di file, 3 = immagine arrivata).
/// La rete ha una sua corsia: le immagini ci passano dritte, tutto il resto arriva sul filo principale nell'ordine in cui è partito.
final class Canale {
    let rete: NWConnection
    var suMessaggio: (Data) -> Void = { _ in }
    var suPezzo: (Int, Data) -> Void = { _, _ in }
    var suStato: (NWConnection.State) -> Void = { _ in }
    /// Chiamati sulla corsia della rete.
    nonisolated struct Corsia: Sendable { var immagine: @Sendable (Data) -> Void = { _ in }, arrivata: @Sendable () -> Void = {} }
    nonisolated let corsia = OSAllocatedUnfairLock(initialState: Corsia())
    private nonisolated let coda = DispatchQueue(label: "zampino.rete", qos: .userInteractive)
    private var chiuso = false
    private var senzaRete: Task<Void, Never>?

    init(_ rete: NWConnection) { self.rete = rete }

    private nonisolated func suPrincipale(_ f: @escaping @MainActor (Canale) -> Void) {
        DispatchQueue.main.async { [weak self] in MainActor.assumeIsolated { if let self, !self.chiuso { f(self) } } }
    }

    func avvia() {
        rete.stateUpdateHandler = { [weak self] s in
            if case .ready = s { self?.suPrincipale { $0.suStato(s); $0.leggi() } } else { self?.suPrincipale { $0.suStato(s) } }
        }
        // Il Wi-Fi è sparito sotto i piedi: inutile aspettare che la linea muoia da sola.
        rete.viabilityUpdateHandler = { [weak self] viva in self?.suPrincipale { c in
            c.senzaRete?.cancel(); c.senzaRete = nil
            if !viva { c.senzaRete = Task { [weak c] in try? await Task.sleep(for: .seconds(1.2)); if !Task.isCancelled { c?.finita() } } }
        } }
        rete.start(queue: coda)
    }

    func chiudi() { chiuso = true; suStato = { _ in }; corsia.withLock { $0 = Corsia() }; senzaRete?.cancel(); rete.cancel() }

    private nonisolated static func busta(_ tipo: UInt8, _ d: Data) -> Data {
        var n = UInt32(d.count).bigEndian
        var b = Data(capacity: d.count + 5); b.append(Data(bytes: &n, count: 4)); b.append(tipo); b.append(d); return b
    }

    func manda<T: Encodable>(_ m: T) {
        guard let d = try? JSONEncoder().encode(m) else { return }
        rete.send(content: Self.busta(0, d), completion: .idempotent)
    }
    nonisolated func mandaImmagine(_ d: Data) { rete.send(content: Self.busta(1, d), completion: .idempotent) }

    /// Torna quando il pezzo è partito; falso se la linea è caduta.
    func mandaPezzo(_ id: Int, _ d: Data) async -> Bool {
        var n = UInt32(id).bigEndian; var b = Data(bytes: &n, count: 4); b.append(d)
        let tutto = Self.busta(2, b), rete = rete
        return await withCheckedContinuation { k in rete.send(content: tutto, completion: .contentProcessed { e in k.resume(returning: e == nil) }) }
    }

    private nonisolated func leggi() {
        rete.receive(minimumIncompleteLength: 5, maximumLength: 5) { [weak self] d, _, _, e in
            guard let self else { return }
            guard let d, d.count == 5, e == nil else { self.caduta(); return }
            let b = [UInt8](d)
            let n = Int(b[0]) << 24 | Int(b[1]) << 16 | Int(b[2]) << 8 | Int(b[3])
            guard n > 0, n < 8_000_000 else { self.caduta(); return }
            self.rete.receive(minimumIncompleteLength: n, maximumLength: n) { [weak self] c, _, _, e in
                guard let self else { return }
                guard let c, c.count == n, e == nil else { self.caduta(); return }
                switch b[4] {
                case 0: self.suPrincipale { $0.suMessaggio(c) }
                case 1: self.corsia.withLock { $0.immagine }(c); self.rete.send(content: Self.busta(3, Data([1])), completion: .idempotent)
                // I file si leggono al passo di chi li scrive su disco, se no un video grosso riempirebbe la memoria.
                case 2 where n > 4: self.suPrincipale { $0.suPezzo(c.prefix(4).reduce(0) { $0 << 8 | Int($1) }, c.dropFirst(4)); $0.leggi() }; return
                case 3: self.corsia.withLock { $0.arrivata }()
                default: break
                }
                self.leggi()
            }
        }
    }

    private nonisolated func caduta() { suPrincipale { $0.finita() } }
    private func finita() { let s = suStato; chiudi(); s(.cancelled) }
}

nonisolated extension Data {
    var testoURL: String { base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "") }
    init?(testoURL t: String) {
        var s = t.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while s.count % 4 != 0 { s += "=" }
        self.init(base64Encoded: s)
    }
}

/// Piccola cassaforte sul portachiavi, uguale su Mac e iPhone.
nonisolated enum Portachiavi {
    private static func base(_ n: String) -> [CFString: Any] { [kSecClass: kSecClassGenericPassword, kSecAttrService: firma, kSecAttrAccount: n] }
    static func leggi(_ n: String) -> Data? {
        var q = base(n); q[kSecReturnData] = true
        var r: CFTypeRef?
        return SecItemCopyMatching(q as CFDictionary, &r) == errSecSuccess ? r as? Data : nil
    }
    static func scrivi(_ n: String, _ d: Data?) {
        SecItemDelete(base(n) as CFDictionary)
        guard let d else { return }
        var q = base(n); q[kSecValueData] = d; q[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(q as CFDictionary, nil)
    }
}
