import SwiftUI
import UIKit

/// I due bordi del trackpad, con l'iPhone in piedi: a destra il volume, a sinistra la luminosità.
enum Lato: CaseIterable {
    case luce, volume
    var destra: Bool { self == .volume }
    /// Da che parte sta l'interno dello schermo.
    var dentro: Double { destra ? -1 : 1 }
    func colore(_ tinta: Color) -> Color { destra ? tinta.mix(with: .white, by: 0.45) : Color(red: 1, green: 0.84, blue: 0.42) }
}

/// Il filo teso su un bordo: quanto è acceso e dove arriva.
struct Filo {
    var prova = false, forza = 0.0, valore = 0.5, spinta = 0.0, meta = 0.5, oltre = 0.0, metaOltre = 0.0
}

/// Quale bordo si sta muovendo, sotto il dito o nella dimostrazione, e come si muove.
@Observable final class Presa {
    private(set) var lato: Lato?
    private(set) var prova: Lato?
    /// Vero finché c'è qualcosa da animare.
    private(set) var vivo = false
    /// Il pezzo di bordo libero, tra i pulsanti in alto e la barra in basso, nelle misure dello schermo.
    var zona = 0.0...0.0
    var lunga: Double { zona.upperBound - zona.lowerBound }
    @ObservationIgnored private(set) var fili: [Lato: Filo] = [.luce: .init(), .volume: .init()]
    @ObservationIgnored private var prima = Date.distantPast
    @ObservationIgnored private var via: Task<Void, Never>?

    func prendi(_ l: Lato, _ v: Double) { parti(l, v); prova = nil; lato = l }
    func vai(_ v: Double, oltre: Double) { guard let lato else { return }; fili[lato]!.meta = v; fili[lato]!.metaOltre = oltre }
    func lascia() {
        if let lato { fili[lato]!.metaOltre = 0 }
        via = Task { try? await Task.sleep(for: .seconds(0.7)); if !Task.isCancelled { lato = nil; await dormi() } }
    }
    func mostra(_ l: Lato, _ v: Double) { parti(l, v); fili[l]!.prova = true; lato = nil; prova = l }
    func porta(_ v: Double) { if let prova { fili[prova]!.meta = v } }
    /// Di lato i bordi non ci sono: il trackpad è solo trackpad.
    func chiudi() { via?.cancel(); lato = nil; prova = nil; vivo = false; zona = 0...0; fili = [.luce: .init(), .volume: .init()] }
    func smetti() { guard prova != nil else { return }; prova = nil; via = Task { await dormi() } }

    private func parti(_ l: Lato, _ v: Double) {
        via?.cancel(); vivo = true; fili[l]!.prova = false
        if fili[l]!.forza < 0.05 { fili[l]!.valore = v; fili[l]!.spinta = 0 }
        fili[l]!.meta = v; fili[l]!.metaOltre = 0
    }
    private func dormi() async { try? await Task.sleep(for: .seconds(1.2)); if !Task.isCancelled, lato == nil, prova == nil { vivo = false } }

    /// Un attimo di movimento. Lo chiamano sia il tappeto sia il filo: il secondo, nello stesso istante, non fa niente.
    func passa(_ ora: Date, fermo: Bool) {
        let dt = min(max(ora.timeIntervalSince(prima), 0), 0.05); prima = ora
        guard dt > 0, vivo else { return }
        for l in Lato.allCases {
            var f = fili[l]!
            let acceso = lato == l || prova == l
            f.forza += ((acceso ? 1 : 0) - f.forza) * (1 - exp(-dt * (acceso ? 11 : 5)))
            f.oltre += (f.metaOltre - f.oltre) * (1 - exp(-dt * 16))
            if fermo { f.valore = f.meta } else {
                // Sotto il dito è una molla svelta che rimbalza appena; nella dimostrazione va piano.
                let k = prova == l ? 24.0 : 420, c = prova == l ? 9.5 : 28, h = dt / 5
                for _ in 0..<5 { f.spinta += ((f.meta - f.valore) * k - f.spinta * c) * h; f.valore += f.spinta * h }
            }
            fili[l] = f
        }
    }
}

/// Un filo sottile al limite dello schermo, a filo del trackpad. A riposo si vede appena; quando lo tiri si gonfia come una goccia dove arriva il livello, e i puntini del tappeto gli vanno dietro.
struct Bordi: View {
    let m: Modello, pelo: Pelo, presa: Presa
    /// Da che altezza cominciano: sotto lo schermo del Mac, quando c'è.
    let cima: Double
    /// Falso quando c'è altro da guardare: la tastiera, le istruzioni.
    let suggerisci: Bool
    @Environment(\.accessibilityReduceMotion) private var fermo

    var body: some View {
        GeometryReader { g in
            let r = g.frame(in: .global), su = max(r.minY, cima) + 4, giu = max(r.maxY - 12, su)
            let riposa = suggerisci && !pelo.sveglio && presa.lato == nil && giu - su > 150
            TimelineView(.animation(paused: !presa.vivo)) { t in
                let _ = presa.passa(t.date, fermo: fermo)
                Canvas { c, s in
                    c.translateBy(x: 0, y: -r.minY)
                    guard giu - su > 60 else { return }
                    for l in Lato.allCases { if let v = m.livello(l) { disegna(&c, s.width, l, presa.fili[l]!, v, su, giu, t.date) } }
                }
            }
            .onChange(of: [su, giu], initial: true) { presa.zona = su...giu }
            .onDisappear { presa.chiudi() }
            .task(id: riposa) {
                guard riposa else { presa.smetti(); return }
                try? await Task.sleep(for: .seconds(4))
                while !Task.isCancelled {
                    for l in [Lato.volume, .luce] { if let v = m.livello(l) { await dimostra(l, v) } }
                    try? await Task.sleep(for: .seconds(25))
                }
            }
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }

    /// Il filo sale, scende e torna dov'era. Sul Mac non cambia niente.
    private func dimostra(_ l: Lato, _ v: Double) async {
        func pausa(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
        guard !Task.isCancelled else { return }
        presa.mostra(l, v)
        await pausa(0.5)
        let su = min(v + 0.3, 1), giu = max(v - 0.35, 0.1)
        for x in fermo ? [] : v > 0.75 ? [giu, v] : [su, giu, v] {
            guard !Task.isCancelled else { return }
            presa.porta(x)
            await pausa(1.15)
        }
        await pausa(fermo ? 2.5 : 0.2)
        guard !Task.isCancelled else { return }
        presa.smetti()
        await pausa(0.5)
    }

    private func disegna(_ c: inout GraphicsContext, _ w: Double, _ l: Lato, _ f: Filo, _ livello: Double, _ su: Double, _ giu: Double, _ data: Date) {
        let forza = presa.vivo ? f.forza : 0, v = min(max(forza > 0.02 ? f.valore : livello, 0), 1), ora = data.timeIntervalSinceReferenceDate
        let testa = giu - (giu - su) * v, colore = l.colore(m.tinta), bordo = l.destra ? w : 0

        // La sagoma: sottile dappertutto, una goccia dove arriva il livello, a punta alle due estremità.
        func spessa(_ y: Double) -> Double {
            let punta = min(1, (y - su) / 22, (giu - y) / 22), q = (y - testa - 7) / (20 + 8 * abs(f.oltre))
            let onda = fermo ? 0 : 1.3 * sin(y * 0.055 + ora * 7) * min(max((y - testa) / 40, 0), 1)
            return max((1.6 + 2.2 * forza + (6 + 5 * abs(f.oltre)) * forza * exp(-q * q) + onda * forza) * sqrt(max(punta, 0)), 0)
        }
        var p = Path(); p.move(to: CGPoint(x: bordo, y: su))
        for y in stride(from: su, through: giu, by: 2.5) { p.addLine(to: CGPoint(x: bordo + l.dentro * spessa(y), y: y)) }
        p.addLine(to: CGPoint(x: bordo, y: giu)); p.closeSubpath()
        c.fill(p, with: .color(.white.opacity(0.1 + 0.08 * forza)))
        let sfuma = GraphicsContext.Shading.linearGradient(Gradient(stops: [.init(color: colore.opacity(0), location: 0), .init(color: colore.mix(with: .white, by: 0.45 * forza), location: min(0.999, 14 / max(giu - testa + 12, 15))), .init(color: colore, location: 1)]),
                                                           startPoint: CGPoint(x: 0, y: testa - 12), endPoint: CGPoint(x: 0, y: giu))
        c.drawLayer { k in
            k.opacity = 0.4 + 0.6 * forza
            if forza > 0.02 { k.addFilter(.shadow(color: colore.opacity(0.85 * forza), radius: 9)) }
            k.fill(p, with: sfuma)
        }

        guard forza > 0.03 else { return }
        let prova = f.prova
        let icona = l.destra ? Image(systemName: v < 0.005 ? "speaker.slash.fill" : "speaker.wave.3.fill", variableValue: v) : Image(systemName: v < 0.35 ? "sun.min.fill" : "sun.max.fill")
        let scritta = c.resolve((prova ? Text("\(Image(systemName: "chevron.up.chevron.down"))  \(l.destra ? L("Volume") : L("Luminosità"))") : Text("\(icona) \(Int((v * 100).rounded()))%").monospacedDigit()).font(.system(.subheadline, design: .rounded, weight: .bold)).foregroundStyle(.white))
        // Accanto al dito, non sotto.
        let d = scritta.measure(in: CGSize(width: 300, height: 60)), lontano = (prova ? 34.0 : 60) - 14 * (1 - forza)
        let r = CGRect(x: l.destra ? w - lontano - d.width : lontano, y: min(max(testa, su + 14), giu - 14) - d.height / 2, width: d.width, height: d.height)
        c.drawLayer { k in
            k.opacity = min(1, forza * 1.2)
            k.addFilter(.shadow(color: .black.opacity(0.6), radius: 5))
            k.draw(scritta, in: r)
        }
    }
}
