import CryptoKit
import Foundation
import Network
import os
import Security

/// Lo sportello per chi non installa niente e apre Zampino dal browser del telefono.
/// Un browser non sa parlare come l'app: qui si traduce. Da una parte c'è la pagina web, dall'altra la stessa porta cifrata che usa l'app,
/// quindi per il resto di Zampino un telefono dal browser è un telefono come gli altri.
///
/// Le strade verso la pagina sono due:
/// - dal ponte, cifrata qui e sul telefono con un segreto nuovo a ogni collegamento: serve per trovarsi, e quando si è fuori casa;
/// - diretta, dentro la rete di casa (WebTransport): la pagina accetta solo il certificato di cui ha avuto l'impronta dal ponte.
nonisolated final class Sportello: @unchecked Sendable {
    /// Oltre ai messaggi dell'app (0–3) la pagina e lo sportello se ne dicono altri, che non vanno oltre.
    enum Tipo { static let immagine: UInt8 = 1, chiede: UInt8 = 7, dice: UInt8 = 8, ciSei: UInt8 = 9, prova: UInt8 = 10, dentro: UInt8 = 11 }
    struct Codice { let chiave: Data, per: Data, fino: Date }

    fileprivate let coda = DispatchQueue(label: "zampino.sportello", qos: .userInteractive)
    // Si toccano solo sulla coda.
    fileprivate var chiavi: [Data: Data] = [:], codici: [Data: Codice] = [:]
    fileprivate var portaApp: UInt16 = 0, nome = ""
    fileprivate var ospiti: [ObjectIdentifier: Ospite] = [:]
    private var locale: NWListener?, diretto: NWListener?, portaDiretta: UInt16 = 0, daRifare: DispatchWorkItem?
    fileprivate var certificato = Data()
    private let fuori = OSAllocatedUnfairLock(initialState: (porta: UInt16(0), dati: Set<String>()))
    /// Dove il ponte porta chi arriva dal browser. Zero finché non è pronta.
    var porta: UInt16 { fuori.withLock { $0.porta } }
    /// Vero se quella chiave è stata consegnata a un browser.
    func haDato(_ chi: String) -> Bool { fuori.withLock { $0.dati.contains(chi) } }
    private let desiderata: UInt16
    /// Sempre lo stesso per questo Mac: chi lo ricollega ne trova uno solo nella lista, e due Mac con lo stesso nome restano due.
    fileprivate let quale = { let k = "questoMac"; if let v = UserDefaults.standard.string(forKey: k) { return v }; let v = caso(9).base64EncodedString(); UserDefaults.standard.set(v, forKey: k); return v }()
    init(portaDiretta: UInt16) { desiderata = portaDiretta }

    /// Chi può entrare: le chiavi dei telefoni collegati dal browser e, mentre si vede il codice, quella nuova che gli verrà data.
    func aggiorna(chiavi k: [Data], codice: Data?, nuova: Data?, portaApp p: UInt16, nome n: String, pronta: @escaping @MainActor @Sendable () -> Void) {
        coda.async { [self] in
            let prima = chiavi
            chiavi = Dictionary(uniqueKeysWithValues: (k + [codice == nil ? nil : nuova].compactMap { $0 }).map { (Self.sigla($0), $0) }); portaApp = p; nome = n
            codici = codici.filter { $0.value.fino > .now && $0.value.fino != .distantFuture && chiavi[Self.sigla($0.value.per)] != nil }
            if let codice, let nuova { codici[Self.sigla(codice)] = Codice(chiave: codice, per: nuova, fino: .distantFuture) }
            // Chi è stato scollegato esce subito.
            for (s, _) in prima where chiavi[s] == nil { ospiti.values.filter { $0.chi == s }.forEach { $0.fine() } }
            if chiavi.isEmpty { chiudi() } else { if locale == nil { apriLocale(pronta) }; if diretto == nil { apriDiretta() } }
        }
    }
    static func sigla(_ k: Data) -> Data { Data(SHA256.hash(data: k).prefix(8)) }
    static func timbro(_ k: Data, _ cosa: String, _ resto: Data) -> Data { Data(HMAC<SHA256>.authenticationCode(for: Data(cosa.utf8) + resto, using: SymmetricKey(data: k))) }
    static func vale(_ t: Data, _ k: Data, _ cosa: String, _ resto: Data) -> Bool { HMAC<SHA256>.isValidAuthenticationCode(t, authenticating: Data(cosa.utf8) + resto, using: SymmetricKey(data: k)) }
    static func caso(_ n: Int) -> Data { var b = [UInt8](repeating: 0, count: n); _ = SecRandomCopyBytes(kSecRandomDefault, n, &b); return Data(b) }

    private func chiudi() {
        locale?.cancel(); locale = nil; diretto?.cancel(); diretto = nil; daRifare?.cancel(); fuori.withLock { $0.porta = 0 }
        ospiti.values.forEach { $0.fine() }
    }
    /// Solo da dentro il Mac: ci arriva la linea del ponte.
    private func apriLocale(_ pronta: @escaping @MainActor @Sendable () -> Void) {
        let tcp = NWProtocolTCP.Options(); tcp.noDelay = true
        let p = NWParameters(tls: nil, tcp: tcp); p.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        guard let l = try? NWListener(using: p) else { return }
        locale = l
        l.newConnectionHandler = { [weak self] c in guard let self, ospiti.count < 24 else { c.cancel(); return }; Ospite(self) { DalPonte(c, $0) }.entra() }
        l.stateUpdateHandler = { [weak self, weak l] s in
            guard let self, let l, l === locale else { return }
            if case .ready = s, let q = l.port?.rawValue { fuori.withLock { $0.porta = q }; DispatchQueue.main.async { MainActor.assumeIsolated { pronta() } } }
            if case .failed = s { locale = nil }
        }
        l.start(queue: coda)
    }
    private func apriDiretta(fissa: Bool = true) {
        guard let (id, sigla) = Certificato.nuovo() else { return }
        let o = NWProtocolQUIC.Options(alpn: ["h3"])
        sec_protocol_options_set_local_identity(o.securityProtocolOptions, id)
        sec_protocol_options_set_min_tls_protocol_version(o.securityProtocolOptions, .TLSv13)
        o.initialMaxData = 1 << 23; o.initialMaxStreamDataBidirectionalLocal = 1 << 21; o.initialMaxStreamDataBidirectionalRemote = 1 << 21; o.initialMaxStreamDataUnidirectional = 1 << 18
        o.initialMaxStreamsBidirectional = 8; o.initialMaxStreamsUnidirectional = 8; o.idleTimeout = 15_000; o.maxDatagramFrameSize = 65_535
        let p = NWParameters(quic: o); p.allowLocalEndpointReuse = true; p.serviceClass = .interactiveVideo
        guard let l = try? NWListener(using: p, on: fissa ? NWEndpoint.Port(rawValue: desiderata)! : .any) else { return }
        diretto = l; certificato = sigla
        l.newConnectionGroupHandler = { [weak self] g in guard let self, ospiti.count < 24 else { g.cancel(); return }; Ospite(self) { Diretta(g, $0) }.entra() }
        l.stateUpdateHandler = { [weak self, weak l] s in
            guard let self, let l, l === diretto else { return }
            switch s {
            case .ready: portaDiretta = l.port?.rawValue ?? 0
            case .failed, .waiting: l.cancel(); diretto = nil; portaDiretta = 0; if fissa { apriDiretta(fissa: false) }
            default: break
            }
        }
        l.start(queue: coda)
        // Il certificato vale pochi giorni, come vogliono i browser: si cambia molto prima. Chi è già dentro non se ne accorge.
        daRifare?.cancel(); let w = DispatchWorkItem { [weak self] in guard let self, diretto != nil else { return }; diretto?.cancel(); diretto = nil; coda.asyncAfter(deadline: .now() + 1) { self.apriDiretta() } }
        daRifare = w; coda.asyncAfter(deadline: .now() + 5 * 86_400, execute: w)
    }
    /// Come trovare questo Mac senza uscire di casa.
    fileprivate var strada: [String: Any] {
        ["diretta": portaDiretta == 0 ? NSNull() : ["dove": Self.indirizzi(), "porta": portaDiretta, "impronta": certificato.testoURL] as [String: Any]]
    }
    fileprivate func consegnata(_ k: Data) { fuori.withLock { _ = $0.dati.insert(impronta(k)) } }
    /// Per portarsi Zampino dalla pagina all'icona sulla schermata Home, che per il telefono è un'altra casa: vale un'ora.
    fileprivate func trasloco(_ k: Data) -> Data { let t = Self.caso(32); codici[Self.sigla(t)] = Codice(chiave: t, per: k, fino: .now + 3600); return t }

    private static func indirizzi() -> [String] {
        #if DEBUG
        if let p = ProcessInfo.processInfo.environment["ZAMPINO_WEB_DOVE"] { return p.isEmpty ? [] : p.components(separatedBy: ",") }
        #endif
        var l: UnsafeMutablePointer<ifaddrs>?; guard getifaddrs(&l) == 0 else { return [] }; defer { freeifaddrs(l) }
        var r: [String] = [], p = l
        while let q = p {
            p = q.pointee.ifa_next
            guard let a = q.pointee.ifa_addr, a.pointee.sa_family == UInt8(AF_INET), q.pointee.ifa_flags & UInt32(IFF_UP | IFF_RUNNING) == UInt32(IFF_UP | IFF_RUNNING) else { continue }
            let n = String(cString: q.pointee.ifa_name), v = UInt32(bigEndian: UnsafeRawPointer(a).assumingMemoryBound(to: sockaddr_in.self).pointee.sin_addr.s_addr)
            // Solo indirizzi di casa: gli altri dalla pagina non si raggiungono, e non c'è motivo di raccontarli.
            let casa = v >> 24 == 10 || v >> 20 == 0xAC1 || v >> 16 == 0xC0A8 || (n.hasPrefix("utun") && v >> 22 == 0x6440_0000 >> 22)
            if casa, n.hasPrefix("en") || n.hasPrefix("bridge") || n.hasPrefix("utun") { r.append("\(v >> 24).\(v >> 16 & 255).\(v >> 8 & 255).\(v & 255)") }
        }
        return Array(r.prefix(4))
    }
}

/// Una strada verso la pagina: porta buste intere in tutti e due i versi.
nonisolated protocol Via: AnyObject {
    func parti()
    func manda(_ busta: Data, tipo: UInt8, fatto: @escaping @Sendable (Bool) -> Void)
    func chiudi()
}

/// Un telefono allo sportello. Tutto sulla coda dello sportello.
nonisolated final class Ospite: @unchecked Sendable {
    fileprivate let casa: Sportello
    private var via: (any Via)?, app: NWConnection?
    /// Chi è, una volta che l'ha dimostrato.
    fileprivate private(set) var chi = Data()
    private var chiave = Data(), avanzo = Data(), finito = false, sentito = DispatchTime.now()
    private var inVolo = 0, fermo = false
    private static let tanto = 1 << 19

    init(_ s: Sportello, _ come: (Ospite) -> any Via) { casa = s; via = come(self) }
    func entra() {
        casa.ospiti[ObjectIdentifier(self)] = self; via?.parti()
        casa.coda.asyncAfter(deadline: .now() + 6) { [weak self] in if let self, chi.isEmpty { fine() } }
        batti()
    }
    func fine() { guard !finito else { return }; finito = true; via?.chiudi(); via = nil; app?.cancel(); app = nil; casa.ospiti[ObjectIdentifier(self)] = nil }

    fileprivate static func busta(_ t: UInt8, _ d: Data) -> Data { var n = UInt32(d.count).bigEndian; var b = Data(capacity: d.count + 5); b.append(Data(bytes: &n, count: 4)); b.append(t); b.append(d); return b }
    fileprivate func di(_ t: UInt8, _ d: Data) { via?.manda(Self.busta(t, d), tipo: t) { _ in } }
    private func di(_ o: [String: Any]) { if let d = try? JSONSerialization.data(withJSONObject: o) { di(Sportello.Tipo.dice, d) } }

    /// Ha dimostrato di avere una chiave. Con un codice appena inquadrato riceve la sua, e poi torna con quella.
    fileprivate func riconosciuto(_ sigla: Data) {
        if let c = casa.codici[sigla] {
            chi = sigla; casa.consegnata(c.per); di(["chiave": c.per.testoURL, "mac": casa.nome, "id": casa.quale].merging(casa.strada) { a, _ in a }); return
        }
        guard let k = casa.chiavi[sigla] else { fine(); return }
        chi = sigla; chiave = k; di(casa.strada)
        guard let q = NWEndpoint.Port(rawValue: casa.portaApp), casa.portaApp != 0 else { fine(); return }
        let c = NWConnection(host: "127.0.0.1", port: q, using: parametri(chiavi: [k], soloNuova: true, vicino: false)); app = c
        c.stateUpdateHandler = { [weak self] s in
            switch s {
            case .ready: self?.leggiApp()
            case .waiting, .failed, .cancelled: self?.fine()
            default: break
            }
        }
        c.start(queue: casa.coda)
    }

    // MARK: Dalla pagina al Mac

    /// `poi` si chiama quando c'è posto per altra roba: un file grosso va al passo di chi lo scrive su disco.
    fileprivate func arriva(_ d: Data, poi: @escaping @Sendable () -> Void) {
        guard !finito else { return }
        sentito = .now(); avanzo.append(d)
        var da = avanzo.startIndex, passa = Data()
        while avanzo.endIndex - da >= 5 {
            let n = avanzo[da..<da + 4].reduce(0) { $0 << 8 | Int($1) }, tipo = avanzo[da + 4]
            guard n < 8_000_000 else { fine(); return }
            guard avanzo.endIndex - da >= 5 + n else { break }
            if tipo < 4 { passa.append(avanzo[da..<da + 5 + n]) } else { chiesto(tipo, avanzo.subdata(in: da + 5..<da + 5 + n)) }
            if finito { return }
            da += 5 + n
        }
        avanzo = da == avanzo.endIndex ? Data() : avanzo.subdata(in: da..<avanzo.endIndex)
        guard !passa.isEmpty else { poi(); return }
        guard let app else { fine(); return }
        app.send(content: passa, completion: .contentProcessed { e in if e == nil { poi() } })
    }
    private func chiesto(_ t: UInt8, _ d: Data) {
        switch t {
        case Sportello.Tipo.ciSei: di(Sportello.Tipo.ciSei, d)
        case Sportello.Tipo.chiede where !chiave.isEmpty:
            switch String(decoding: d, as: UTF8.self) {
            case "trasloco": di(["trasloco": casa.trasloco(chiave).testoURL])
            case "diretta": di(casa.strada)
            default: break
            }
        default: break
        }
    }

    // MARK: Dal Mac alla pagina

    private func leggiApp() {
        guard !finito, let app else { return }
        guard inVolo < Self.tanto else { fermo = true; return }
        fermo = false
        app.receive(minimumIncompleteLength: 5, maximumLength: 5) { [weak self] t, _, _, e in
            guard let self, let t, t.count == 5, e == nil else { self?.fine(); return }
            let n = t.prefix(4).reduce(0) { $0 << 8 | Int($1) }, tipo = t[t.startIndex + 4]
            app.receive(minimumIncompleteLength: n, maximumLength: n) { [weak self] c, _, _, e in
                guard let self, let c, c.count == n, e == nil else { self?.fine(); return }
                inVolo += n
                via?.manda(t + c, tipo: tipo) { [weak self] bene in
                    guard let self else { return }
                    guard bene else { fine(); return }
                    inVolo -= n; if fermo { leggiApp() }
                }
                leggiApp()
            }
        }
    }
    /// La pagina dice "ci sei?" ogni tre secondi. Se tace, il telefono è stato messo via.
    private func batti() {
        casa.coda.asyncAfter(deadline: .now() + 4) { [weak self] in
            guard let self, !finito else { return }
            if Double(DispatchTime.now().uptimeNanoseconds - sentito.uptimeNanoseconds) / 1e9 > 12 { fine() } else { batti() }
        }
    }
}

/// Dal ponte: ogni busta viaggia chiusa con chiavi nate per questo collegamento. Il ponte vede solo pacchetti.
/// Chi rubasse domani la chiave del telefono non potrebbe leggere quello che è passato oggi.
nonisolated private final class DalPonte: Via, @unchecked Sendable {
    private let rete: NWConnection
    private weak var u: Ospite?
    private var apre: SymmetricKey?, chiude: SymmetricKey?, letti: UInt64 = 0, scritti: UInt64 = 0
    init(_ c: NWConnection, _ o: Ospite) { rete = c; u = o }
    func chiudi() { rete.cancel() }
    func parti() {
        rete.stateUpdateHandler = { [weak self] s in switch s { case .ready: self?.saluta(); case .failed, .cancelled, .waiting: self?.u?.fine(); default: break } }
        rete.start(queue: u!.casa.coda)
    }
    private func prendi(_ n: Int, _ f: @escaping @Sendable (Data) -> Void) {
        rete.receive(minimumIncompleteLength: n, maximumLength: n) { [weak self] d, _, _, e in if let d, d.count == n, e == nil { f(Data(d)) } else { self?.u?.fine() } }
    }
    /// "ZW1", chi sono, metà del segreto e la prova che ho la chiave. Lo sportello risponde con l'altra metà e la sua prova.
    private func saluta() {
        prendi(108) { [weak self] d in
            guard let self, let u else { return }
            let chi = d.subdata(in: 3..<11), sua = d.subdata(in: 11..<76), prova = d.subdata(in: 76..<108)
            guard d.prefix(3) == Data("ZW1".utf8), let k = u.casa.codici[chi].flatMap({ $0.fino > .now ? $0.chiave : nil }) ?? u.casa.chiavi[chi], Sportello.vale(prova, k, "zampino web telefono", chi + sua),
                  let pubblica = try? P256.KeyAgreement.PublicKey(x963Representation: sua) else { u.fine(); return }
            let mia = P256.KeyAgreement.PrivateKey(), nostra = mia.publicKey.x963Representation, tutt = sua + nostra
            guard let z = try? mia.sharedSecretFromKeyAgreement(with: pubblica) else { u.fine(); return }
            let sale = Sportello.timbro(k, "zampino web sale", tutt)
            apre = z.hkdfDerivedSymmetricKey(using: SHA256.self, salt: sale, sharedInfo: Data("telefono".utf8), outputByteCount: 32)
            chiude = z.hkdfDerivedSymmetricKey(using: SHA256.self, salt: sale, sharedInfo: Data("mac".utf8), outputByteCount: 32)
            rete.send(content: nostra + Sportello.timbro(k, "zampino web mac", tutt), completion: .idempotent)
            // Chi ha solo registrato un vecchio saluto si ferma qui: senza la sua metà del segreto non sa chiudere la prima busta.
            busta { [weak self] in self?.u?.riconosciuto(chi) }
        }
    }
    private static func conto(_ n: UInt64) -> AES.GCM.Nonce { var b = Data(count: 4); withUnsafeBytes(of: n.bigEndian) { b.append(contentsOf: $0) }; return try! AES.GCM.Nonce(data: b) }
    private func busta(prima: (@Sendable () -> Void)? = nil) {
        prendi(4) { [weak self] t in
            let n = t.reduce(0) { $0 << 8 | Int($1) }
            guard let self, n >= 16, n < 1 << 20 else { self?.u?.fine(); return }
            prendi(n) { [weak self] d in
                guard let self, let u, let apre, let s = try? AES.GCM.SealedBox(nonce: Self.conto(letti), ciphertext: d.prefix(n - 16), tag: d.suffix(16)), let c = try? AES.GCM.open(s, using: apre) else { self?.u?.fine(); return }
                letti += 1; prima?()
                u.arriva(c) { [weak self] in self?.busta() }
            }
        }
    }
    func manda(_ b: Data, tipo: UInt8, fatto: @escaping @Sendable (Bool) -> Void) {
        guard let chiude else { fatto(false); return }
        var tutto = Data(capacity: b.count + 64), i = b.startIndex
        while i < b.endIndex {
            let j = min(i + 60_000, b.endIndex)
            guard let s = try? AES.GCM.seal(b[i..<j], using: chiude, nonce: Self.conto(scritti)) else { fatto(false); return }
            scritti += 1; var n = UInt32(s.ciphertext.count + 16).bigEndian
            tutto.append(Data(bytes: &n, count: 4)); tutto.append(s.ciphertext); tutto.append(s.tag); i = j
        }
        rete.send(content: tutto, completion: .contentProcessed { e in fatto(e == nil) })
    }
}

/// Diretta, in casa: WebTransport su HTTP/3. Qui c'è solo il pezzetto che serve a un browser per aprire una sessione e due fili:
/// uno per i comandi e uno, tutto suo, per le immagini. Così un pacchetto perso nel video non fa aspettare il mouse.
nonisolated private final class Diretta: Via, @unchecked Sendable {
    private let gruppo: NWConnectionGroup
    private weak var u: Ospite?
    private var vivi: [NWConnection] = [], sessione: UInt64?, comandi: NWConnection?, video: NWConnection?, sfida: Data?, chi: Data?
    init(_ g: NWConnectionGroup, _ o: Ospite) { gruppo = g; u = o }
    func chiudi() { vivi.forEach { $0.cancel() }; gruppo.cancel() }
    func parti() {
        gruppo.newConnectionHandler = { [weak self] c in guard let self, vivi.count < 24 else { c.cancel(); return }; vivi.append(c); c.start(queue: u!.casa.coda); leggi(c, Data()) }
        gruppo.stateUpdateHandler = { [weak self] s in switch s { case .ready: self?.regole(); case .failed, .cancelled: self?.u?.fine(); default: break } }
        gruppo.start(queue: u!.casa.coda)
    }
    private func esce() -> NWConnection? {
        let o = NWProtocolQUIC.Options(); o.direction = .unidirectional
        guard let u, let c = NWConnection(from: gruppo, using: o) else { return nil }
        vivi.append(c); c.start(queue: u.casa.coda); return c
    }
    /// Le prime parole di HTTP/3: "so fare WebTransport".
    private func regole() {
        guard let c = esce() else { u?.fine(); return }
        let r = [(0x08, 1), (0x33, 1), (0x2B60_3742, 1), (0x2B60_3743, 1), (0xC671_706A, 1), (0x2C7C_F000, 1)].reduce(Data()) { $0 + Self.scrivi(UInt64($1.0)) + Self.scrivi(UInt64($1.1)) }
        c.send(content: Data([0, 4]) + Self.scrivi(UInt64(r.count)) + r, completion: .idempotent)
    }
    private func leggi(_ c: NWConnection, _ prima: Data) {
        c.receive(minimumIncompleteLength: 1, maximumLength: 1 << 17) { [weak self] d, _, fine, e in
            guard let self, e == nil else { return }
            let b = prima + (d ?? Data()), id = (c.metadata(definition: NWProtocolQUIC.definition) as? NWProtocolQUIC.Metadata)?.streamIdentifier ?? 0
            var i = 0
            // I fili a senso unico del browser sono di servizio: si ascoltano e basta.
            guard id % 4 == 0, let tipo = Self.apri(b, &i) else { if !fine { leggi(c, id % 4 == 0 ? b : Data()) }; return }
            if tipo == 0x41 {
                guard let s = Self.apri(b, &i) else { if !fine { leggi(c, b) }; return }
                guard comandi == nil, s == sessione else { c.cancel(); return }
                comandi = c; dentro(b.subdata(in: b.startIndex + i..<b.endIndex)); return
            }
            guard tipo == 1, sessione == nil, let n = Self.apri(b, &i), n < 1 << 14 else { c.cancel(); return }
            guard b.count >= i + Int(n) else { if !fine { leggi(c, b) }; return }
            // Una pagina sola, e si dice sempre di sì: chi è davvero lo dimostra subito dopo.
            sessione = id; c.send(content: Data([1, 3, 0, 0, 0xD9]), completion: .idempotent); if !fine { ascolta(c) }
        }
    }
    /// Il filo della sessione: quando il browser lo chiude, se n'è andato.
    private func ascolta(_ c: NWConnection) {
        c.receive(minimumIncompleteLength: 1, maximumLength: 4096) { [weak self] _, _, fine, e in if fine || e != nil { self?.u?.fine() } else { self?.ascolta(c) } }
    }
    private func dentro(_ d: Data) {
        guard let u else { return }
        if d.isEmpty { segue(); return }
        if chi == nil || sfida != nil { presenta(d) } else { u.arriva(d) { [weak self] in self?.segue() } }
    }
    private func segue() {
        comandi?.receive(minimumIncompleteLength: 1, maximumLength: 1 << 18) { [weak self] d, _, fine, e in
            if let d, !d.isEmpty { self?.dentro(d) } else if fine || e != nil { self?.u?.fine() } else { self?.segue() }
        }
    }
    /// "Sono io" → un numero a caso → la prova di avere la chiave, legata a questo certificato.
    private var primo = Data()
    private func presenta(_ d: Data) {
        primo.append(d)
        guard let u, primo.count >= 5 else { segue(); return }
        let n = primo.prefix(4).reduce(0) { $0 << 8 | Int($1) }
        guard primo[4] == Sportello.Tipo.prova, n == (chi == nil ? 8 : 32) else { u.fine(); return }
        guard primo.count >= 5 + n else { segue(); return }
        let c = primo.subdata(in: 5..<5 + n); primo = Data()
        if chi == nil { chi = c; let s = Sportello.caso(32); sfida = s; u.di(Sportello.Tipo.prova, s); segue(); return }
        guard let chi, let s = sfida, let k = u.casa.chiavi[chi], Sportello.vale(c, k, "zampino diretta", s + u.casa.certificato), let v = esce(), let sessione else { u.fine(); return }
        sfida = nil; video = v; v.send(content: Self.scrivi(0x54) + Self.scrivi(sessione), completion: .idempotent)
        u.di(Sportello.Tipo.dentro, Data([1])); u.riconosciuto(chi); segue()
    }
    func manda(_ b: Data, tipo: UInt8, fatto: @escaping @Sendable (Bool) -> Void) {
        guard let f = tipo == Sportello.Tipo.immagine ? video : comandi else { fatto(false); return }
        f.send(content: b, completion: .contentProcessed { e in fatto(e == nil) })
    }

    // I numeri di QUIC: i primi due bit dicono quanto sono lunghi.
    static func scrivi(_ v: UInt64) -> Data {
        let l = v < 64 ? 0 : v < 1 << 14 ? 1 : v < 1 << 30 ? 2 : 3, n = 1 << l
        return Data((0..<n).map { UInt8(v >> UInt64(8 * (n - 1 - $0)) & 255) | ($0 == 0 ? UInt8(l << 6) : 0) })
    }
    static func apri(_ d: Data, _ i: inout Int) -> UInt64? {
        guard i < d.count else { return nil }
        let b = d[d.startIndex + i], n = 1 << Int(b >> 6); guard i + n <= d.count else { return nil }
        var v = UInt64(b & 63); for j in 1..<8 where j < n { v = v << 8 | UInt64(d[d.startIndex + i + j]) }
        i += n; return v
    }
}

/// Un certificato fatto in casa, che vive solo nella memoria di Zampino: niente portachiavi, niente autorità.
/// Il browser lo accetta perché ne conosce l'impronta, arrivata già cifrata.
nonisolated private enum Certificato {
    private static func der(_ t: UInt8, _ c: Data) -> Data {
        let n = c.count, l: [UInt8] = n < 128 ? [UInt8(n)] : n < 256 ? [0x81, UInt8(n)] : [0x82, UInt8(n >> 8), UInt8(n & 255)]
        return Data([t]) + l + c
    }
    private static func fila(_ p: Data...) -> Data { der(0x30, p.reduce(Data(), +)) }
    static func nuovo() -> (sec_identity_t, Data)? {
        guard let k = SecKeyCreateRandomKey([kSecAttrKeyType: kSecAttrKeyTypeECSECPrimeRandom, kSecAttrKeySizeInBits: 256, kSecPrivateKeyAttrs: [kSecAttrIsPermanent: false]] as CFDictionary, nil),
              let pub = SecKeyCopyPublicKey(k), let punto = SecKeyCopyExternalRepresentation(pub, nil) as Data? else { return nil }
        let ecdsa = fila(Data([0x06, 0x08, 0x2A, 0x86, 0x48, 0xCE, 0x3D, 0x04, 0x03, 0x02]))
        let nome = fila(der(0x31, fila(Data([0x06, 0x03, 0x55, 0x04, 0x03]), der(0x0C, Data("Zampino".utf8)))))
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = TimeZone(identifier: "UTC"); f.dateFormat = "yyMMddHHmmss'Z'"
        // I browser non accettano più di 14 giorni.
        let vale = fila(der(0x17, Data(f.string(from: .now - 3600).utf8)), der(0x17, Data(f.string(from: .now + 12 * 86_400).utf8)))
        var n = Sportello.caso(8); n[0] = n[0] & 0x7F | 1
        let chiave = fila(fila(Data([0x06, 0x07, 0x2A, 0x86, 0x48, 0xCE, 0x3D, 0x02, 0x01]), Data([0x06, 0x08, 0x2A, 0x86, 0x48, 0xCE, 0x3D, 0x03, 0x01, 0x07])), der(0x03, Data([0]) + punto))
        let corpo = fila(der(0xA0, der(0x02, Data([2]))), der(0x02, n), ecdsa, nome, vale, nome, chiave)
        guard let firma = SecKeyCreateSignature(k, .ecdsaSignatureMessageX962SHA256, corpo as CFData, nil) as Data? else { return nil }
        let c = fila(corpo, ecdsa, der(0x03, Data([0]) + firma))
        guard let cert = SecCertificateCreateWithData(nil, c as CFData), let id = SecIdentityCreate(nil, cert, k), let s = sec_identity_create(id) else { return nil }
        return (s, Data(SHA256.hash(data: c)))
    }
}
