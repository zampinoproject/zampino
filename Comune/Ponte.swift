import CryptoKit
import Foundation
import Network

/// Il ponte: fa incontrare iPhone e Mac quando non sono sulla stessa rete. Il codice che gira dall'altra parte è in Ponte/ponte.js.
/// Ci passa la stessa connessione cifrata di casa, chiusa dentro un tubo: il ponte vede pacchetti, non quello che c'è dentro.
nonisolated enum Ponte {
    /// Come si chiama questa strada tra quelle che il Mac dice all'iPhone.
    static let strada = "ponte"
    static var dove: String {
        #if DEBUG
        if let p = ProcessInfo.processInfo.environment["ZAMPINO_PONTE"] { return p }
        #endif
        return "wss://ponte.getzampino.com"
    }
    /// La stanza dove si trovano: la sa solo chi ha la chiave, e dalla stanza non si torna alla chiave.
    static func stanza(_ chiave: Data) -> String {
        HMAC<SHA256>.authenticationCode(for: Data("zampino ponte".utf8), using: SymmetricKey(data: chiave)).prefix(20).map { String(format: "%02x", $0) }.joined()
    }
}

/// Una linea verso il ponte, uguale sui due lati. Quando dall'altra parte c'è qualcuno, porta avanti e indietro i byte di un filo locale.
nonisolated final class Linea: @unchecked Sendable {
    enum Lato: Sendable { case iphone, mac(porta: UInt16) }
    enum Evento: Sendable {
        /// Il ponte ha risposto.
        case aperta
        /// Il Mac non c'è: si resta in attesa.
        case solo
        /// Per oggi questa coppia ha fatto passare troppa roba.
        case pieno
        /// L'iPhone può collegarsi al Mac bussando qui.
        case pronta(NWEndpoint)
        /// Troppi pacchetti persi per strada: conviene richiamare da un'altra parte.
        case brutta
        case finita
    }
    private enum Tipo { static let dati: UInt8 = 0, visto: UInt8 = 1, ciSei: UInt8 = 2, ciSono: UInt8 = 3, basta: UInt8 = 4 }

    private let lato: Lato, rete: NWConnection, su: @Sendable (Evento) -> Void
    private let coda = DispatchQueue(label: "zampino.ponte", qos: .userInteractive)
    // Tutto quello che segue si tocca solo sulla coda.
    private var numero: UInt8?, filo: NWConnection?, porta: NWListener?
    private var inVolo = 0, presi = 0, fermo = false, finita = false
    private var sentito = DispatchTime.now(), risposto = DispatchTime.now()
    private var conto: NWConnection.PendingDataTransferReport?
    /// Quanto si manda senza che dall'altra parte abbiano detto "preso": così un file grosso non si accumula sul ponte.
    private static let finestra = 1 << 20

    init(chiave: Data, lato: Lato, ip: NWProtocolIP.Options.Version = .any, su: @escaping @Sendable (Evento) -> Void) {
        self.lato = lato; self.su = su
        let chi = if case .mac = lato { "mac" } else { "iphone" }
        let u = URL(string: "\(Ponte.dove)/v1/\(Ponte.stanza(chiave))/\(chi)")!
        let tcp = NWProtocolTCP.Options(); tcp.noDelay = true; tcp.connectionTimeout = 8
        let p = u.scheme == "wss" ? NWParameters(tls: .init(), tcp: tcp) : NWParameters(tls: nil, tcp: tcp)
        let w = NWProtocolWebSocket.Options(); w.autoReplyPing = true; w.maximumMessageSize = 1 << 17
        p.defaultProtocolStack.applicationProtocols.insert(w, at: 0)
        (p.defaultProtocolStack.internetProtocol as? NWProtocolIP.Options)?.version = ip
        p.serviceClass = .interactiveVideo
        rete = NWConnection(to: .url(u), using: p)
    }
    func avvia() {
        rete.stateUpdateHandler = { [weak self] s in
            guard let self else { return }
            switch s {
            case .ready: su(.aperta); risposto = .now(); conto = rete.startDataTransferReport(); leggi(); batti(0)
            case .waiting, .failed, .cancelled: basta()
            default: break
            }
        }
        rete.start(queue: coda)
    }
    func chiudi() { coda.async { self.basta() } }

    // MARK: Dal ponte

    private func leggi() {
        rete.receiveMessage { [weak self] d, c, _, e in
            guard let self, !finita else { return }
            guard e == nil, let m = c?.protocolMetadata(definition: NWProtocolWebSocket.definition) as? NWProtocolWebSocket.Metadata else { basta(); return }
            switch m.opcode {
            case .text: ordine(String(decoding: d ?? Data(), as: UTF8.self))
            case .binary: if let d { arriva(d) }
            case .close: basta()
            default: break
            }
            if !finita { leggi() }
        }
    }
    private func ordine(_ t: String) {
        let p = t.split(separator: " ")
        switch p.first {
        case "su": if p.count == 2, let n = UInt8(p[1]) { comincia(n) }
        case "giu": if p.count == 2, UInt8(p[1]) == numero { lascia() }
        // Se il Mac se ne va a metà, l'iPhone ricomincia da capo.
        case "solo": if numero != nil { basta() } else { su(.solo) }
        case "pieno": su(.pieno); basta()
        default: break
        }
    }
    private func arriva(_ d: Data) {
        guard d.count >= 2, let numero, d[d.startIndex] == numero else { return }
        sentito = .now()
        let r = d.dropFirst(2)
        switch d[d.startIndex + 1] {
        case Tipo.dati:
            guard let filo, !r.isEmpty else { return }
            let n = r.count
            filo.send(content: r, completion: .contentProcessed { [weak self] e in
                guard let self, self.numero == numero, e == nil else { return }
                presi += n
                if presi >= Self.finestra / 4 { var k = UInt32(presi).bigEndian; presi = 0; manda(Tipo.visto, Data(bytes: &k, count: 4)) }
            })
        case Tipo.visto: if r.count == 4 { inVolo = max(0, inVolo - r.reduce(0) { $0 << 8 | Int($1) }); if fermo { pesca() } }
        case Tipo.ciSei: manda(Tipo.ciSono)
        case Tipo.basta: if case .iphone = lato { basta() } else { lascia() }
        default: break
        }
    }
    private func manda(_ t: UInt8, _ d: Data = Data()) {
        guard let numero, !finita else { return }
        rete.send(content: Data([numero, t]) + d, contentContext: .init(identifier: "dati", metadata: [NWProtocolWebSocket.Metadata(opcode: .binary)]), completion: .contentProcessed { [weak self] e in if e != nil { self?.basta() } })
    }

    // MARK: Dal filo locale

    private func comincia(_ n: UInt8) {
        lascia(); numero = n; inVolo = 0; presi = 0; fermo = false; sentito = .now()
        let tcp = NWProtocolTCP.Options(); tcp.noDelay = true
        let p = NWParameters(tls: nil, tcp: tcp)
        switch lato {
        case .mac(let porta):
            guard let porta = NWEndpoint.Port(rawValue: porta) else { return }
            attacca(NWConnection(host: "127.0.0.1", port: porta, using: p))
        case .iphone:
            // Una porta che vede solo questo iPhone, per un collegamento solo.
            p.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
            guard let l = try? NWListener(using: p) else { basta(); return }
            porta = l
            l.newConnectionHandler = { [weak self, weak l] c in
                guard let self, filo == nil, numero == n else { c.cancel(); return }
                l?.cancel(); attacca(c)
            }
            l.stateUpdateHandler = { [weak self, weak l] s in
                guard let self, let l, l === porta else { return }
                if case .ready = s, let q = l.port { su(.pronta(.hostPort(host: "127.0.0.1", port: q))) } else if case .failed = s { basta() }
            }
            l.start(queue: coda)
        }
    }
    private func attacca(_ c: NWConnection) {
        filo = c
        c.stateUpdateHandler = { [weak self, weak c] s in
            guard let self, let c, c === filo else { return }
            switch s {
            case .ready: pesca()
            case .waiting, .failed, .cancelled: filoRotto()
            default: break
            }
        }
        c.start(queue: coda)
    }
    private func pesca() {
        guard let filo else { return }
        guard inVolo < Self.finestra else { fermo = true; return }
        fermo = false
        filo.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { [weak self, weak filo] d, _, fine, e in
            guard let self, let filo, filo === self.filo else { return }
            if let d, !d.isEmpty { inVolo += d.count; manda(Tipo.dati, d) }
            if fine || e != nil { filoRotto(); return }
            // Le cose piccole si raccolgono per un attimo: meno pacchetti, stessa prontezza. Un file, invece, non aspetta mai.
            if let d, d.count > 8_192 { pesca() } else { coda.asyncAfter(deadline: .now() + 0.006) { [weak self, weak filo] in if let self, let filo, filo === self.filo { pesca() } } }
        }
    }
    private func filoRotto() { manda(Tipo.basta); if case .iphone = lato { basta() } else { lascia() } }
    private func lascia() { let f = filo; filo = nil; numero = nil; f?.cancel(); porta?.cancel(); porta = nil }

    // MARK: Chi non risponde più

    private func batti(_ giro: Int) {
        coda.asyncAfter(deadline: .now() + 4) { [weak self] in
            guard let self, !finita else { return }
            if numero != nil {
                // L'iPhone chiede "ci sei?", il Mac risponde. Se il silenzio dura, quella chiamata è finita.
                let zitto = Double(DispatchTime.now().uptimeNanoseconds - sentito.uptimeNanoseconds) / 1e9
                if case .iphone = lato { if zitto > 11 { basta(); return }; manda(Tipo.ciSei) } else if zitto > 16 { lascia() }
            }
            pesa()
            if giro % 6 == 5 {
                if Double(DispatchTime.now().uptimeNanoseconds - risposto.uptimeNanoseconds) / 1e9 > 55 { basta(); return }
                let m = NWProtocolWebSocket.Metadata(opcode: .ping); m.setPongHandler(coda) { [weak self] e in if e == nil { self?.risposto = .now() } }
                rete.send(content: Data(), contentContext: .init(identifier: "ping", metadata: [m]), completion: .idempotent)
            }
            batti(giro + 1)
        }
    }
    /// Certe strade di internet perdono un pacchetto ogni dieci, e a ognuno perso l'immagine si ferma. Una linea sana sta intorno al 2%.
    private func pesa() {
        guard let c = conto else { return }
        conto = nil
        c.collect(queue: coda) { [weak self] r in
            guard let self, !finita else { return }
            let p = r.aggregatePathReport, mandati = p.sentTransportByteCount, ripetuti = p.retransmittedTransportByteCount
            #if DEBUG
            if ProcessInfo.processInfo.environment["ZAMPINO_CONTI"] != nil { print("linea:", mandati, "mandati,", ripetuti, "ripetuti"); fflush(stdout) }
            #endif
            conto = rete.startDataTransferReport()
            if mandati > 150_000, ripetuti * 100 > mandati * 6 { su(.brutta) }
        }
    }
    private func basta() {
        guard !finita else { return }
        finita = true; lascia(); rete.cancel(); su(.finita)
    }
}
