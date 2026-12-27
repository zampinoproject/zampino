import AppKit
import Network

/// Tiene aperta una linea sul ponte per ogni iPhone collegato, così lo si raggiunge anche con i dati del telefono.
/// Di partenza è spento: lo accende chi vuole, dal Mac.
@Observable final class FuoriCasa {
    private(set) var attivo = inProva ? ProcessInfo.processInfo.environment["ZAMPINO_FUORI"] == "1" : UserDefaults.standard.bool(forKey: "fuoriCasa")
    /// Il ponte risponde.
    private(set) var inPiedi = false
    @ObservationIgnored var suCambio: () -> Void = {}
    /// C'è un file in viaggio: non è il momento di cambiare strada.
    @ObservationIgnored var occupato: () -> Bool = { false }
    /// La chiave da cui nasce la stanza, e la porta del Mac dove va chi ci arriva: l'app e il browser entrano da due parti diverse.
    struct Meta: Equatable { var chiave: Data, porta: UInt16 }
    private final class Posto { let meta: Meta; var linea: Linea?, su = false, prove = 0, riprovo: Task<Void, Never>?
        /// Di partenza IPv4: le strade IPv6 verso il ponte a volte perdono pacchetti. Se va male si prova l'altra.
        var ip = NWProtocolIP.Options.Version.v4, cambiato = Date.distantPast
        init(_ m: Meta) { meta = m }
        func altra() { ip = ip == .v4 ? .any : .v4; cambiato = .now }
    }
    @ObservationIgnored private var posti: [String: Posto] = [:]
    @ObservationIgnored private let rete = NWPathMonitor()
    @ObservationIgnored private var strada = ""

    init() {
        rete.pathUpdateHandler = { [weak self] p in
            let s = p.status == .satisfied ? p.availableInterfaces.map(\.name).joined(separator: ",") + "\(p.gateways)" : ""
            MainActor.assumeIsolated { if let self, s != self.strada { self.strada = s; self.daCapo() } }
        }
        rete.start(queue: .main)
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.daCapo() } }
    }
    func metti(_ si: Bool) {
        guard si != attivo else { return }
        attivo = si; if !inProva { UserDefaults.standard.set(si, forKey: "fuoriCasa") }
        sistema(); suCambio()
    }
    /// Le chiavi dei telefoni di adesso: chi viene scollegato perde anche la sua stanza.
    func aggiorna(_ metas: [String: Meta]) {
        for (chi, x) in posti where metas[chi] != x.meta { chiudi(x); posti[chi] = nil }
        for (chi, m) in metas where posti[chi] == nil && m.porta != 0 { posti[chi] = Posto(m) }
        sistema()
    }
    private func sistema() {
        for x in posti.values { if attivo { if x.linea == nil, x.riprovo == nil { apri(x) } } else { chiudi(x) } }
        guardaSeRegge()
    }
    private func guardaSeRegge() { let s = posti.values.contains(where: \.su); if s != inPiedi { inPiedi = s } }
    /// Rete cambiata o Mac appena sveglio: le linee di prima non valgono più.
    private func daCapo() { posti.values.forEach { chiudi($0); $0.prove = 0 }; sistema() }
    private func chiudi(_ x: Posto) { x.riprovo?.cancel(); x.riprovo = nil; let l = x.linea; x.linea = nil; x.su = false; l?.chiudi() }

    private func apri(_ x: Posto) {
        final class Io: Sendable { nonisolated(unsafe) weak var linea: Linea? }
        let io = Io()
        let l = Linea(chiave: x.meta.chiave, lato: .mac(porta: x.meta.porta), ip: x.ip) { [weak self, weak x] e in DispatchQueue.main.async { MainActor.assumeIsolated {
            guard let self, let x, let mia = x.linea, mia === io.linea else { return }
            switch e {
            case .aperta: x.su = true; self.guardaSeRegge(); Task { [weak x] in try? await Task.sleep(for: .seconds(30)); if let x, x.linea === mia { x.prove = 0 } }
            case .brutta: if Date.now.timeIntervalSince(x.cambiato) > 600, !self.occupato() { x.altra(); self.chiudi(x); self.sistema() }
            case .finita:
                if !x.su { x.altra() }
                x.linea = nil; x.su = false; self.guardaSeRegge()
                // Sempre più piano: se il ponte è giù non serve insistere.
                let dopo = [2.0, 5, 15, 60, 300][min(x.prove, 4)] * Double.random(in: 0.8...1.3); x.prove += 1
                x.riprovo = Task { [weak self, weak x] in try? await Task.sleep(for: .seconds(dopo)); guard !Task.isCancelled, let x else { return }; x.riprovo = nil; self?.sistema() }
            default: break
            }
        } } }
        io.linea = l; x.linea = l; l.avvia()
    }
}
