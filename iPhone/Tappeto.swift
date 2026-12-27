import SwiftUI
import UIKit

struct Impronta: Identifiable { let id = UUID(); let punto: CGPoint; let quando = Date.now; let angolo = Double.random(in: -0.45...0.45); let destro: Bool }

@Observable final class Pelo {
    var dita: [CGPoint] = []
    var ultimo: CGPoint?
    var alzato = Date.distantPast
    var impronte: [Impronta] = []
    var sveglio = false
    @ObservationIgnored private var sonno: Task<Void, Never>?
    func tocca(_ d: [CGPoint]) {
        if d.isEmpty, !dita.isEmpty { ultimo = dita.first; alzato = .now }
        dita = d; agita()
    }
    func impronta(_ p: CGPoint, destro: Bool) { impronte.append(.init(punto: p, destro: destro)); if impronte.count > 6 { impronte.removeFirst() }; agita() }
    private func agita() {
        if !sveglio { sveglio = true }
        sonno?.cancel()
        sonno = Task { try? await Task.sleep(for: .seconds(1.2)); if !Task.isCancelled, dita.isEmpty { sveglio = false; impronte = [] } }
    }
}

/// Un tappeto di puntini che si sposta sotto le dita, del colore del programma aperto sul Mac. Vicino ai bordi i puntini ballano col volume e si accendono con la luminosità.
struct Tappeto: View {
    static let passo = 27.0
    let pelo: Pelo, presa: Presa, tinta: Color
    @Environment(\.accessibilityReduceMotion) private var fermo
    var body: some View {
        TimelineView(.animation(paused: !pelo.sveglio && !presa.vivo)) { t in
            let _ = presa.passa(t.date, fermo: fermo)
            Canvas { c, s in
                let passo = Self.passo, ora = t.date
                let resto = max(0, 1 - ora.timeIntervalSince(pelo.alzato) / 0.45)
                let punti: [(CGPoint, Double)] = pelo.dita.isEmpty ? (pelo.ultimo.map { [($0, resto * resto)] } ?? []) : pelo.dita.map { ($0, 1) }
                let nx = Int(s.width / passo) + 1, ny = Int(s.height / passo) + 1
                let ox = (s.width - Double(nx - 1) * passo) / 2, oy = (s.height - Double(ny - 1) * passo) / 2
                let fili = presa.vivo ? Lato.allCases.compactMap { l in presa.fili[l].flatMap { $0.forza > 0.01 ? (l, $0, l.colore(tinta)) : nil } } : []
                // I puntini fermi sono quasi tutti: un disegno solo per tutti, il colore si calcola una volta.
                var fermi = Path()
                for i in 0..<nx { for j in 0..<ny {
                    var x = ox + Double(i) * passo, y = oy + Double(j) * passo, f = 0.0
                    for (p, forza) in punti {
                        let dx = x - p.x, dy = y - p.y, d = max(hypot(dx, dy), 1)
                        let k = pow(max(0, 1 - d / 130), 2) * forza
                        if !fermo { x += dx / d * k * 20; y += dy / d * k * 20 }
                        f = max(f, k)
                    }
                    var accesi: [(Color, Double)] = [], balla = 0.0
                    for (l, filo, suo) in fili {
                        let dal = l.destra ? s.width - ox - Double(i) * passo : ox + Double(i) * passo, yy = oy + Double(j) * passo
                        let (k, sposta) = Self.balla(l, filo, da: dal, y: yy, riga: Double(j), zona: presa.zona, ora: fermo ? 0 : ora.timeIntervalSinceReferenceDate)
                        guard k > 0.01 else { continue }
                        if !fermo { x += l.dentro * sposta }
                        accesi.append((suo, min(k * 1.6, 1))); balla = max(balla, k)
                    }
                    if f < 0.004, balla == 0 { fermi.addEllipse(in: CGRect(x: x - 1.5, y: y - 1.5, width: 3, height: 3)); continue }
                    var colore = tinta.mix(with: .white, by: 0.25 + 0.5 * f)
                    for (suo, k) in accesi { colore = colore.mix(with: suo, by: k) }
                    let r = 1.5 + max(3.4 * f, 3.1 * balla)
                    c.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(colore.opacity(0.42 + 0.58 * max(f, balla))))
                } }
                c.fill(fermi, with: .color(tinta.mix(with: .white, by: 0.25).opacity(0.42)))
                for m in pelo.impronte {
                    let e = ora.timeIntervalSince(m.quando), a = max(0, 1 - e / 0.9)
                    guard a > 0 else { continue }
                    var z = c; z.translateBy(x: m.punto.x, y: m.punto.y); z.rotate(by: .radians(m.angolo))
                    let g = fermo ? 1 : 0.8 + 0.2 * min(1, e / 0.12); z.scaleBy(x: g, y: g)
                    z.fill(Self.zampa(m.destro ? 74 : 58), with: .color(.white.opacity(a * 0.92)))
                }
            }
        }
        .background { RadialGradient(colors: [tinta.mix(with: .black, by: 0.62), tinta.mix(with: .black, by: 0.88)], center: .top, startRadius: 0, endRadius: 760) }
        .accessibilityHidden(true)
    }
    /// Quanto si accende un puntino vicino a un bordo, e di quanto lo scosta la goccia.
    private static func balla(_ l: Lato, _ f: Filo, da: Double, y: Double, riga: Double, zona: ClosedRange<Double>, ora: Double) -> (Double, Double) {
        guard da < 150, zona.contains(y) else { return (0, 0) }
        let v = min(max(f.valore, 0), 1), testa = zona.upperBound - (zona.upperBound - zona.lowerBound) * v, sotto = min(max((y - testa + 6) / 18, 0), 1)
        let q = (y - testa) / 36, goccia = exp(-q * q - da / 50)
        let acceso: Double
        if l.destra {
            // Un equalizzatore: ogni riga arriva dentro quanto le pare, di più se il volume è alto.
            let salto = 0.5 + 0.5 * sin(riga * 2.1 + ora * 6.3) * cos(riga * 0.8 - ora * 3.7)
            acceso = min(max((24 + 105 * salto * (0.3 + 0.7 * v) - da) / 30, 0), 1) * (1 - da / 210)
        } else {
            // Luce che parte dal bordo e si allarga a onde.
            acceso = exp(-da / (30 + 50 * v)) * (0.72 + 0.28 * sin(da * 0.06 - ora * 4.2 + y * 0.012))
        }
        return (f.forza * max(sotto * acceso, goccia), f.forza * goccia * (13 + 10 * abs(f.oltre)))
    }
    static func zampa(_ l: Double) -> Path {
        var p = Path()
        p.addEllipse(in: CGRect(x: -0.27 * l, y: -0.04 * l, width: 0.54 * l, height: 0.44 * l))
        for (x, y, a) in [(-0.38, -0.12, -0.42), (-0.14, -0.35, -0.13), (0.14, -0.35, 0.13), (0.38, -0.12, 0.42)] {
            p.addPath(Path(ellipseIn: CGRect(x: -0.1 * l, y: -0.14 * l, width: 0.2 * l, height: 0.28 * l)).applying(.init(rotationAngle: a).concatenating(.init(translationX: x * l, y: y * l))))
        }
        return p
    }
}

/// Trasforma le dita in mouse: 1 dito muove, tocco = clic, 2 dita scorrono o clic destro, 3 dita cambiano scrivania. Con l'iPhone in piedi, un dito su e giù lungo un bordo regola volume o luminosità.
struct Dita: UIViewRepresentable {
    let pelo: Pelo, presa: Presa, m: Modello
    func makeUIView(context: Context) -> Vista { let v = Vista(); v.isMultipleTouchEnabled = true; v.backgroundColor = .clear; v.pelo = pelo; v.presa = presa; v.m = m
        v.isAccessibilityElement = true; v.accessibilityLabel = L("Trackpad"); v.accessibilityTraits = .allowsDirectInteraction; return v }
    func updateUIView(_ v: Vista, context: Context) {}

    final class Vista: UIView {
        var pelo: Pelo?, presa: Presa?, m: Modello?
        private func manda(_ c: Comando) { m?.manda(c) }
        /// Il dito partito da un bordo: finché non si capisce se va su e giù o di lato, può essere ancora un clic o il mouse.
        private var bordo: (lato: Lato, dito: UITouch, da: CGPoint, valore: Double, preso: Bool)?
        private let tacca = UISelectionFeedbackGenerator()
        private var attive: Set<UITouch> = [], massimo = 0, inizio = 0.0, strada = 0.0, totale = CGPoint.zero
        private var ultimoTocco = 0.0, clicDiFila = 0, trascina = false, fatto3 = false
        private var spinta = CGPoint.zero, orologio: CADisplayLink?
        private let botta = UIImpactFeedbackGenerator(style: .rigid), morbida = UIImpactFeedbackGenerator(style: .soft)

        override func touchesBegan(_ t: Set<UITouch>, with e: UIEvent?) {
            ferma()
            if m?.menuPagine == true { withAnimation(.smooth(duration: 0.25)) { m?.menuPagine = false } }
            if attive.isEmpty { massimo = 0; strada = 0; totale = .zero; inizio = t.first!.timestamp; fatto3 = false; botta.prepare() }
            if attive.isEmpty, t.count == 1, let d = t.first, !(clicDiFila > 0 && inizio - ultimoTocco < 0.28), let l = lato(d.location(in: self)), let v = m?.livello(l) { bordo = (l, d, d.location(in: self), v, false) }
            else if bordo?.preso == false { bordo = nil }
            attive.formUnion(t); massimo = max(massimo, attive.count); mostra()
        }
        private func lato(_ p: CGPoint) -> Lato? {
            guard bounds.height > bounds.width, let presa, presa.lunga > 60, presa.zona.contains(p.y) else { return nil }
            return p.x < 34 ? .luce : p.x > bounds.width - 34 ? .volume : nil
        }
        /// Vero se il dito sta regolando un bordo, o potrebbe farlo.
        private func regola() -> Bool {
            guard var b = bordo else { return false }
            let p = b.dito.location(in: self)
            if !b.preso {
                let dx = p.x - b.da.x, dy = p.y - b.da.y
                guard hypot(dx, dy) > 7 else { return true }
                guard abs(dy) > abs(dx) * 1.3 else { bordo = nil; return false }
                b.preso = true; b.da = p; clicDiFila = 0; presa?.prendi(b.lato, b.valore); morbida.impactOccurred(); tacca.prepare()
            }
            // Conta quanto ti sposti, non dove tocchi: niente salti. Arrivati in fondo, tornando indietro risponde subito.
            let corsa = min(max((presa?.lunga ?? 0) * 0.7, 170), 380), cerca = b.valore + (b.da.y - p.y) / corsa, v = min(max(cerca, 0), 1), prima = m?.livello(b.lato) ?? v
            presa?.vai(v, oltre: min(max((cerca - v) * 5, -1), 1))
            if abs(cerca - v) > 0.2 { b.valore = v + (cerca > v ? 0.2 : -0.2); b.da = p }
            bordo = b
            guard v != prima else { return true }
            if v == 0 || v == 1 { botta.impactOccurred() } else if Int(v * 16) != Int(prima * 16) { tacca.selectionChanged() }
            m?.regola(b.lato, v)
            return true
        }
        override func touchesMoved(_ t: Set<UITouch>, with e: UIEvent?) {
            guard !attive.isEmpty else { return }
            if regola() { mostra(); return }
            var dx = 0.0, dy = 0.0
            for u in attive where t.contains(u) { let a = u.location(in: self), b = u.previousLocation(in: self); dx += a.x - b.x; dy += a.y - b.y }
            dx /= Double(attive.count); dy /= Double(attive.count)
            strada += hypot(dx, dy); totale.x += dx; totale.y += dy
            mostra()
            let ora = t.first!.timestamp
            switch massimo {
            case 1:
                guard strada > 3 else { return }
                if !trascina, clicDiFila > 0, inizio - ultimoTocco < 0.28 { trascina = true; clicDiFila = 0; morbida.impactOccurred(); manda(.tieni(true)) }
                let v = hypot(dx, dy), g = 1.25 + min(v / 9, 2.6)
                manda(.muovi(x: dx * g, y: dy * g))
            case 2:
                guard strada > 5 else { return }
                spinta = CGPoint(x: dx, y: dy); manda(.scorri(x: dx * 2.1, y: dy * 2.1))
            default:
                guard !fatto3, hypot(totale.x, totale.y) > 45 else { return }
                fatto3 = true; morbida.impactOccurred()
                if abs(totale.x) > abs(totale.y) { manda(.azione(totale.x < 0 ? .spazioDestra : .spazioSinistra)) } else { manda(.azione(.missionControl)) }
            }
            _ = ora
        }
        override func touchesEnded(_ t: Set<UITouch>, with e: UIEvent?) { alza(t, annullato: false) }
        override func touchesCancelled(_ t: Set<UITouch>, with e: UIEvent?) { alza(t, annullato: true) }

        private func alza(_ t: Set<UITouch>, annullato: Bool) {
            let p = t.first?.location(in: nil) ?? .zero, ora = t.first?.timestamp ?? 0
            attive.subtract(t); mostra()
            if let b = bordo, t.contains(b.dito) || attive.isEmpty { bordo = nil; if b.preso { presa?.lascia(); massimo = 9; fatto3 = true } }
            guard attive.isEmpty else { return }
            if trascina { trascina = false; manda(.tieni(false)); return }
            if annullato { return }
            if ora - inizio < 0.26, strada < 9 {
                if massimo == 1 {
                    clicDiFila = inizio - ultimoTocco < 0.32 ? min(clicDiFila + 1, 3) : 1
                    ultimoTocco = ora; botta.impactOccurred(); pelo?.impronta(p, destro: false); manda(.clic(destro: false, volte: clicDiFila))
                } else if massimo == 2 { botta.impactOccurred(); pelo?.impronta(p, destro: true); manda(.clic(destro: true, volte: 1)) }
            } else if massimo == 2, hypot(spinta.x, spinta.y) > 3 {
                let o = CADisplayLink(target: self, selector: #selector(scivola)); o.add(to: .main, forMode: .common); orologio = o
            }
        }
        @objc private func scivola() {
            spinta.x *= 0.94; spinta.y *= 0.94
            if hypot(spinta.x, spinta.y) < 0.4 { ferma() } else { manda(.scorri(x: spinta.x * 2.1, y: spinta.y * 2.1)) }
        }
        private func ferma() { orologio?.invalidate(); orologio = nil; spinta = .zero }
        private func mostra() { pelo?.tocca(attive.map { $0.location(in: nil) }) }
        override func willMove(toWindow w: UIWindow?) { if w == nil { ferma(); if trascina { trascina = false; manda(.tieni(false)) }; if bordo?.preso == true { presa?.lascia() }; bordo = nil; attive = [] } }
    }
}
