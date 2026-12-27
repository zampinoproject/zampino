import SwiftUI
import UIKit

/// La prima pagina: come sta il Mac, cosa suona, e le azioni che servono sempre. Il resto è dietro un tocco.
struct Plancia: View {
    @Bindable var m: Modello
    let spazio: Namespace.ID
    @State private var tutte: Apertura?
    @Environment(\.verticalSizeClass) private var altezza
    private struct Apertura: Identifiable { let id = UUID(); var posto: Mazzo.Posto?; var da = "tutte" }
    private var colore: Color { m.tinta.mix(with: .white, by: 0.35) }
    private var largo: Bool { altezza == .compact }

    var body: some View {
        GeometryReader { g in
            ScrollView {
                Group {
                    if largo {
                        HStack(alignment: .top, spacing: 18) {
                            VStack(spacing: 0) { titolo.frame(maxHeight: .infinity).overlay(alignment: .topTrailing) { spegni }; sopra }.frame(width: g.size.width * 0.48)
                            azioni
                        }.padding(.leading, 12).padding(.trailing, 6).padding(.top, 14).padding(.bottom, 6)
                    } else {
                        // La frase prende lo spazio che avanza: le azioni si sistemano per prime.
                        VStack(spacing: 14) { titolo.frame(minHeight: 88, maxHeight: 150).overlay(alignment: .topTrailing) { spegni }; sopra.layoutPriority(1); azioni.padding(.top, 6).layoutPriority(1) }.padding(.horizontal, 16).padding(.bottom, 14)
                    }
                }.frame(minHeight: g.size.height, alignment: .top)
            }.scrollBounceBehavior(.basedOnSize).scrollIndicators(.hidden).scrollClipDisabled()
        }
        .foregroundStyle(.white)
        .sheet(item: $tutte) { a in Tutte(m: m, posto: a.posto).navigationTransition(.zoom(sourceID: a.da, in: spazio)) }
        .chiediStop(m, tutte == nil).chiediSpegni(m, tutte == nil)
    }

    private var titolo: some View {
        let (f, sotto) = m.verdetto
        return VStack(spacing: 3) {
            Text(f).font(.system(size: 40, weight: .heavy, design: .rounded)).lineLimit(1).minimumScaleFactor(0.6).contentTransition(.opacity).accessibilityAddTraits(.isHeader)
            Text(m.riprendo ? L("Cambio strada…") : f == Modello.bene ? m.nomeMac + (m.lontano ? L(" · da fuori casa") : "") : sotto).font(.subheadline.weight(.medium)).foregroundStyle(.white.opacity(0.75)).lineLimit(1).minimumScaleFactor(0.8)
        }
        // Con più Mac, da qui si passa dall'uno all'altro.
        .overlay { if m.macs.count > 1 { SwiftUI.Menu { SceltaMac(m: m) } label: { Color.clear.contentShape(.rect) }.menuStyle(.button).buttonStyle(.plain).accessibilityLabel("Cambia Mac") } }
        .padding(.horizontal, 44).frame(maxWidth: .infinity).accessibilityElement(children: .combine)
        .background { Respiro(tinta: m.tinta, quieto: tutte != nil || m.comeSta).padding(.horizontal, -40).padding(.vertical, -95) }
    }

    private var spegni: some View {
        Button { m.chiediSpegni = true } label: { Image(systemName: "power").font(.body.weight(.semibold)).frame(width: 42, height: 42).contentShape(.circle) }
            .buttonStyle(.plain).glassEffect(.regular.interactive(), in: .circle).accessibilityLabel("Spegnimento").accessibilityValue(m.veglia == nil ? "" : "Lo sto tenendo sveglio")
            .overlay { if m.veglia != nil { TimelineView(.periodic(from: .now, by: 5)) { t in Circle().trim(from: 0, to: m.vegliaQuota(t.date)).stroke(m.tinta.mix(with: .white, by: 0.35), style: .init(lineWidth: 3, lineCap: .round)).rotationEffect(.degrees(-90)) }.allowsHitTesting(false).transition(.opacity) } }
    }

    /// Stato, app davanti, musica, volume e luce.
    private var sopra: some View {
        VStack(spacing: 12) {
            Button { m.comeSta = true } label: { Cruscotto(m: m, colore: colore) }.buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 28)).matchedTransitionSource(id: "comesta", in: spazio)
                .accessibilityHint("Apre Come sta il Mac")
            HStack(spacing: 12) { davanti; musica }.frame(height: largo ? 58 : 66)
            HStack(spacing: 12) {
                Regola(m: m, lato: .volume, colore: colore)
                if m.luce != nil { Regola(m: m, lato: .luce, colore: Lato.luce.colore(m.tinta)) }
            }.frame(height: largo ? 52 : 60)
        }
    }
    private var davanti: some View {
        SwiftUI.Menu { SullApp(m: m) } label: {
            HStack(spacing: 10) {
                if let i = m.icone[m.davanti.id] { Image(uiImage: i).resizable().frame(width: 36, height: 36) } else { Image(systemName: "macwindow").font(.title3).frame(width: 36, height: 36) }
                Text(m.davanti.nome).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                Image(systemName: "ellipsis").font(.footnote.weight(.bold)).foregroundStyle(.white.opacity(0.5))
            }.padding(.leading, 12).padding(.trailing, 14).frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(.rect)
        }.buttonStyle(.plain).glassEffect(.regular.interactive(), in: .rect(cornerRadius: 24)).accessibilityLabel("Davanti c’è \(m.davanti.nome)")
    }
    private var musica: some View {
        HStack(spacing: 0) { nota("backward.fill", L("Brano prima"), 18); nota("playpause.fill", L("Play e pausa"), 16); nota("forward.fill", L("Brano dopo"), 17) }
            .padding(.horizontal, 6).frame(maxWidth: .infinity, maxHeight: .infinity).glassEffect(.regular.interactive(), in: .rect(cornerRadius: 24))
    }
    private func nota(_ i: String, _ n: String, _ k: Int) -> some View {
        Button { m.manda(.media(k)); UIImpactFeedbackGenerator(style: .medium).impactOccurred() } label: { Image(systemName: i).font(.title3).frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(.rect) }.buttonStyle(.plain).accessibilityLabel(n)
    }

    // MARK: Le azioni

    private var azioni: some View {
        let t = m.mazzo.tasti, posti = min(max(t.count, Mazzo.giusti), Mazzo.massimi), righe = (posti + 3) / 4
        return VStack(spacing: 12) {
            HStack {
                Text("Azioni").font(.headline).foregroundStyle(.white.opacity(0.75))
                Spacer()
                Button { tutte = Apertura() } label: { Label("Tutte", systemImage: "arrow.up.left.and.arrow.down.right").font(.subheadline.weight(.semibold)).padding(.horizontal, 14).frame(height: 36).contentShape(.capsule) }
                    .buttonStyle(.plain).glassEffect(.regular.interactive()).matchedTransitionSource(id: "tutte", in: spazio).accessibilityLabel("Tutte le azioni")
            }.padding(.leading, 4)
            VStack(spacing: 10) {
                ForEach(0..<righe, id: \.self) { r in
                    HStack(spacing: 10) {
                        ForEach(0..<4, id: \.self) { c in
                            let i = r * 4 + c
                            Group { if i < t.count { mia(t[i]) } else if i == t.count { piu } else { Color.clear } }.frame(maxWidth: .infinity, minHeight: 84, maxHeight: 128)
                        }
                    }
                }
            }
        }
    }
    private func mia(_ t: Tasto) -> some View {
        Mattonella(m: m, t: t) { m.premi(t) }
            .matchedTransitionSource(id: t.id.uuidString, in: spazio)
            .contextMenu {
                Button("Cambia", systemImage: "arrow.triangle.2.circlepath") { tutte = Apertura(posto: .alPosto(t.id), da: t.id.uuidString) }
                Button("Porta all’inizio", systemImage: "arrow.up.to.line") { _ = m.mazzo.sposta(t.id.uuidString, su: m.mazzo.tasti.first) }
                Divider()
                Button("Togli dalla plancia", systemImage: "minus.circle", role: .destructive) { m.mazzo.togli(t) }
            }
            .draggable(t.id.uuidString) { Mattonella(m: m, t: t) {}.frame(width: 84, height: 92) }
            .dropDestination(for: String.self) { d, _ in m.mazzo.sposta(d.first, su: t) }
    }
    private var piu: some View {
        Button { tutte = Apertura(posto: .inFondo, da: "piu") } label: { Posto() }.buttonStyle(.plain).matchedTransitionSource(id: "piu", in: spazio).accessibilityLabel("Aggiungi un’azione")
    }
}

/// I puntini del trackpad dietro la frase: ogni tanto un respiro parte dal centro e si allarga. È il Mac che sta lì.
struct Respiro: View {
    let tinta: Color, quieto: Bool
    @Environment(\.accessibilityReduceMotion) private var fermo
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: fermo || quieto)) { t in
            Canvas { c, s in
                let passo = Tappeto.passo, cx = s.width / 2, cy = s.height / 2, nx = Int(cx / passo) + 1, ny = Int(cy / passo) + 1
                let fase = fermo ? 0.34 : t.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 5) / 3.4, onda = fase * 250, viva = max(0, 1 - fase)
                let base = tinta.mix(with: .white, by: 0.25), acceso = tinta.mix(with: .white, by: 0.6)
                for i in -nx...nx { for j in -ny...ny {
                    let x = (Double(i) + 0.5) * passo, y = (Double(j) + 0.5) * passo, d = hypot(x, y * 1.45), fuori = max(0, 1 - d / 230)
                    // Dove c'è la frase il tappeto si apre: i puntini non toccano le lettere.
                    guard fuori > 0.02, abs(x) > 132 || abs(y) > 34 else { continue }
                    let k = exp(-pow((d - onda) / 26, 2)) * viva, r = 1.5 + 1.9 * k
                    c.fill(Path(ellipseIn: CGRect(x: cx + x - r, y: cy + y - r, width: 2 * r, height: 2 * r)), with: .color((k > 0.02 ? base.mix(with: acceso, by: k) : base).opacity((0.5 + 0.5 * k) * min(1, fuori * 1.5))))
                } }
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// Un posto vuoto dove mettere qualcosa.
struct Posto: View {
    var body: some View {
        Image(systemName: "plus").font(.title3.weight(.medium)).foregroundStyle(.white.opacity(0.55)).frame(maxWidth: .infinity, maxHeight: .infinity)
            .background { RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(.white.opacity(0.22), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [0.1, 6])) }.contentShape(.rect(cornerRadius: 24))
    }
}

/// Un'azione: il suo disco colorato e il nome. Tutte uguali, dappertutto.
struct Mattonella: View {
    let m: Modello, t: Tasto, azione: () -> Void
    @State private var colpi = 0
    private var forma: RoundedRectangle { RoundedRectangle(cornerRadius: 24, style: .continuous) }
    var body: some View {
        Button { colpi += 1; UIImpactFeedbackGenerator(style: .medium).impactOccurred(); azione() } label: {
            VStack(spacing: 7) {
                Group {
                    if let a = t.app { if let i = m.icone[a] { Image(uiImage: i).resizable().scaledToFit() } else { Image(systemName: "app.dashed").font(.title) } }
                    else {
                        Circle().fill(t.tinta.gradient).overlay {
                            if let s = t.segno { Text(s).font(.system(size: 14, weight: .bold, design: .rounded)).lineLimit(1).minimumScaleFactor(0.5).padding(.horizontal, 4) }
                            else { Image(systemName: t.simbolo).font(.system(size: 17, weight: .semibold)).symbolEffect(.bounce, value: colpi) }
                        }
                    }
                }.frame(width: 40, height: 40)
                Text(t.nome).font(.system(size: 12, weight: .semibold)).multilineTextAlignment(.center).lineLimit(2, reservesSpace: true).minimumScaleFactor(0.85)
            }.padding(.horizontal, 5).padding(.top, 8).padding(.bottom, 2).frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(forma)
        }
        .buttonStyle(.plain).foregroundStyle(.white)
        .glassEffect(.regular.interactive(), in: forma).contentShape(.contextMenuPreview, forma)
        .accessibilityLabel(t.nome)
    }
}

/// Volume e luminosità: i puntini si accendono fin dove arriva il livello. Si trascina di lato, da dove sei.
struct Regola: View {
    let m: Modello, lato: Lato, colore: Color
    @State private var da: Double?
    @State private var largo = 1.0
    private var valore: Double { min(max(m.livello(lato) ?? 0, 0), 1) }
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: simbolo).font(.body.weight(.semibold)).foregroundStyle(colore).contentTransition(.symbolEffect(.replace)).frame(width: 26)
            Punti(valore: valore, colore: colore, preso: da != nil).onGeometryChange(for: Double.self) { $0.size.width } action: { largo = max($0, 1) }
        }
        .animation(.smooth(duration: 0.22), value: valore).animation(.smooth(duration: 0.25), value: da != nil)
        .padding(.leading, 14).padding(.trailing, 18).frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(.capsule)
        .glassEffect(.regular.interactive(), in: .capsule)
        .gesture(DragGesture(minimumDistance: 4).onChanged { g in
            let p = da ?? valore
            if da == nil { da = p; UISelectionFeedbackGenerator().selectionChanged() }
            let v = min(max(p + g.translation.width / largo, 0), 1)
            if v != valore { if v == 0 || v == 1 { UIImpactFeedbackGenerator(style: .rigid).impactOccurred() }; m.regola(lato, v) }
        }.onEnded { _ in da = nil })
        .accessibilityElement().accessibilityLabel(lato == .volume ? "Volume" : "Luminosità").accessibilityValue("\(Int((valore * 100).rounded())) per cento")
        .accessibilityAdjustableAction { d in m.regola(lato, min(max(valore + (d == .increment ? 0.1 : -0.1), 0), 1)) }
    }
    private var simbolo: String {
        lato == .luce ? (valore < 0.4 ? "sun.min.fill" : "sun.max.fill") : valore <= 0.001 ? "speaker.slash.fill" : valore < 0.34 ? "speaker.wave.1.fill" : valore < 0.67 ? "speaker.wave.2.fill" : "speaker.wave.3.fill"
    }

    private struct Punti: View, Animatable {
        var valore: Double
        let colore: Color, preso: Bool
        var animatableData: Double { get { valore } set { valore = newValue } }
        var body: some View {
            Canvas { c, s in
                let n = max(Int(s.width / 9), 2), passo = (s.width - 7) / Double(n - 1), arrivo = valore * Double(n)
                for i in 0..<n { for j in 0..<3 {
                    let k = min(max(arrivo - Double(i), 0), 1), vicino = preso ? max(0, 1 - abs(Double(i) + 0.5 - arrivo) / 2.5) : 0
                    let r = 1.4 + 1.5 * k + 0.9 * vicino, p = CGPoint(x: 3.5 + Double(i) * passo, y: s.height / 2 + Double(j - 1) * 9)
                    c.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)), with: .color(k > 0 ? colore.mix(with: .white, by: 0.5 * vicino).opacity(0.35 + 0.65 * k) : .white.opacity(0.24)))
                } }
            }.frame(height: 30)
        }
    }
}

/// Quello che si può fare all'app davanti. Sta sulla plancia e sopra il trackpad.
struct SullApp: View {
    let m: Modello
    private static let schede: Set<String> = ["com.apple.Safari", "com.google.Chrome", "com.microsoft.edgemac", "org.mozilla.firefox", "company.thebrowser.Browser", "com.brave.Browser", "com.operasoftware.Opera", "com.vivaldi.Vivaldi"]
    var body: some View {
        let a = m.davanti, noi = a.id == Modello.noi
        if Self.schede.contains(a.id) { voce(L("Chiudi scheda"), "xmark.square", .scheda, a) }
        voce(L("Chiudi finestra"), "xmark", .chiudi, a)
        if !noi { voce(L("Nuova finestra"), "plus", .nuova, a); voce(L("A tutto schermo"), "arrow.up.left.and.arrow.down.right", .tuttoSchermo, a) }
        voce(L("Nascondi"), "eye.slash", .nascondi, a)
        if !noi, a.id != "com.apple.finder" { Divider(); voce(L("Esci da \(a.nome)"), "power", .esci, a) }
    }
    private func voce(_ n: String, _ i: String, _ z: AzioneApp, _ a: AppMac) -> some View {
        Button(n, systemImage: i, role: z == .esci ? .destructive : nil) { m.manda(.suApp(z, id: a.id)); UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
    }
}

extension View {
    func chiediStop(_ m: Modello, _ qui: Bool) -> some View {
        confirmationDialog("Mettere in stop il Mac?", isPresented: Binding { m.chiediStop && qui } set: { if !$0, qui { m.chiediStop = false } }, titleVisibility: .visible) { Button("Metti in stop") { m.manda(.azione(.stop)) } } message: { Text("Dall’iPhone puoi provare a svegliarlo, ma non tutti i Mac rispondono.") }
    }
}

// MARK: Tutte le azioni

/// La plancia ingrandita: ogni cosa che sa fare, a gruppi. Con un posto da riempire, toccare vuol dire scegliere.
struct Tutte: View {
    @Bindable var m: Modello
    var posto: Mazzo.Posto?
    @State private var foglio: Foglio?
    @Environment(\.dismiss) private var chiudi
    @Environment(\.verticalSizeClass) private var altezza
    private enum Foglio: Identifiable { case nuova, menu, modifica(Tasto); var id: String { switch self { case .nuova: "nuova"; case .menu: "menu"; case .modifica(let t): t.id.uuidString } } }
    private var scelgo: Bool { posto != nil }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    Text(scelgo ? "Tocca quella che vuoi nella plancia." : "Tieni premuta un’azione per metterla nella plancia.").font(.subheadline).foregroundStyle(.white.opacity(0.7)).padding(.leading, 4).padding(.bottom, -8)
                    // Finché non ne hai fatte, le tue stanno in fondo: lassù ci sarebbe solo un posto vuoto.
                    if !m.mazzo.miei.isEmpty { leTue }
                    if conApp {
                        gruppo(m.davanti.nome, nil) {
                            ForEach(suoi) { v in tessera(Tasto(v, di: m.davanti.id), mia: false) }
                            Button { foglio = .menu } label: { VStack(spacing: 7) { Image(systemName: "ellipsis").font(.title3.weight(.bold)).frame(width: 40, height: 40); Text("Tutti i comandi").font(.system(size: 12, weight: .semibold)).multilineTextAlignment(.center).lineLimit(2, reservesSpace: true) }.padding(.top, 6).frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(.rect) }
                                .buttonStyle(.plain).glassEffect(.regular.interactive(), in: .rect(cornerRadius: 24)).frame(height: 98)
                        }
                    }
                    ForEach(Tasto.catalogo, id: \.gruppo) { g in gruppo(g.gruppo, nil) { ForEach(g.tasti) { t in tessera(t, mia: false) } } }
                    if m.mazzo.miei.isEmpty { leTue }
                }.padding(.horizontal, 16).padding(.top, 6).padding(.bottom, 24)
            }
            .navigationTitle(scelgo ? "Cosa ci metto?" : "Tutte le azioni").toolbarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Chiudi", systemImage: "xmark") { chiudi() } } }
        }
        .foregroundStyle(.white).presentationBackground { Fondo(tinta: m.tinta) }
        .overlay(alignment: .top) { Avviso(m: m).padding(.top, 60) }
        .chiediStop(m, true).chiediSpegni(m, true)
        .onChange(of: m.pagina) { chiudi() }
        .onAppear { m.chiediMenu() }
        .sheet(item: $foglio) { f in
            switch f {
            case .nuova: NuovaAzione(m: m) { t in m.mazzo.crea(t); if let posto { m.mazzo.metti(t, posto); chiudi() } }
            case .modifica(let t): NavigationStack { SchedaTasto(m: m, t: t) { m.mazzo.cambia($0); foglio = nil }.toolbar { ToolbarItem(placement: .cancellationAction) { Button("Chiudi", systemImage: "xmark") { foglio = nil } } } }
            case .menu: NavigationStack { VociMenu(m: m, app: m.davanti, titolo: m.davanti.nome) { v in let t = Tasto(v, di: m.davanti.id); foglio = nil; if let posto { m.mazzo.metti(t, posto); chiudi() } else { m.premi(t) } }.toolbar { ToolbarItem(placement: .cancellationAction) { Button("Chiudi", systemImage: "xmark") { foglio = nil } } } }
            }
        }
    }

    private var leTue: some View {
        gruppo(L("Le tue"), m.mazzo.miei.isEmpty ? L("Un testo già pronto, un sito, una scorciatoia: falle tu.") : nil) {
            ForEach(m.mazzo.miei) { t in tessera(t, mia: true) }
            Button { foglio = .nuova } label: { Posto() }.buttonStyle(.plain).frame(height: 98).accessibilityLabel("Crea un’azione")
        }
    }
    private func gruppo<V: View>(_ n: String, _ sotto: String?, @ViewBuilder _ v: () -> V) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) { Text(n).font(.headline).accessibilityAddTraits(.isHeader); if let sotto { Text(sotto).font(.footnote).foregroundStyle(.white.opacity(0.7)) } }.padding(.leading, 4)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: altezza == .compact ? 8 : 4), spacing: 10, content: v)
        }
    }
    private func tessera(_ t: Tasto, mia: Bool) -> some View {
        let giaMessa = m.mazzo.tasti.first { $0.cosa == t.cosa }
        return Mattonella(m: m, t: t) {
            if let posto { m.mazzo.metti(t, posto); chiudi() } else { m.premi(t); if case .foto = t.cosa.first { chiudi() } }
        }
        .overlay(alignment: .topTrailing) { if giaMessa != nil { Circle().fill(m.tinta.mix(with: .white, by: 0.35)).frame(width: 7, height: 7).padding(11).accessibilityLabel("È nella plancia") } }
        .frame(height: 98)
        .contextMenu {
            if let giaMessa { Button("Togli dalla plancia", systemImage: "minus.circle") { m.mazzo.togli(giaMessa) } }
            else { Button(m.mazzo.piena ? "La plancia è piena" : "Metti nella plancia", systemImage: "plus.circle") { m.mazzo.metti(t) }.disabled(m.mazzo.piena) }
            if mia {
                Button("Modifica", systemImage: "slider.horizontal.3") { foglio = .modifica(t) }
                Divider(); Button("Elimina", systemImage: "trash", role: .destructive) { m.mazzo.elimina(t) }
            }
        }
    }

    private var conApp: Bool { !m.davanti.id.isEmpty && m.davanti.id != Modello.noi && !suoi.isEmpty }
    private var suoi: [VoceMenu] { Self.scelte(m.menu[m.davanti.id] ?? [], app: m.davanti.nome, tetto: 7) }
    /// Un po' da ogni menu, lasciando fuori i comandi uguali dappertutto; poi in ordine, come nella barra del Mac.
    static func scelte(_ v: [VoceMenu], app: String, tetto: Int) -> [VoceMenu] {
        let ovvi: Set<String> = ["⌘Q", "⌥⌘Q", "⌘H", "⌥⌘H", "⌘M", "⌥⌘M", "⌥⌘W", "⇧⌘W", "⌘,", "⌘C", "⌘V", "⌘X", "⌘Z", "⇧⌘Z", "⌘A", "⌃⌘F", "⇧⌘P", "⌘?"]
        let buone = v.filter { !$0.segno.isEmpty && $0.strada.first != app && !ovvi.contains($0.segno) }
        var gruppi: [[VoceMenu]] = []
        for x in buone { if gruppi.last?.first?.strada.first == x.strada.first { gruppi[gruppi.count - 1].append(x) } else { gruppi.append([x]) } }
        var scelti = Set<VoceMenu>()
        for giro in 0..<9 { for g in gruppi { for x in g.dropFirst(giro * 2).prefix(2) where scelti.count < tetto { scelti.insert(x) } } }
        return buone.filter(scelti.contains)
    }
}
