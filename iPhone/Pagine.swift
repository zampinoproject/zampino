import SwiftUI
import UIKit

/// Il Mac in mano: il trackpad e, quando vuoi, sopra lo schermo dal vivo. Di lato quando giri l'iPhone.
struct PaginaMac: View {
    @Bindable var m: Modello
    @State private var pelo = Pelo()
    @State private var presa = Presa()
    /// Fin dove arriva lo schermo del Mac: con l'iPhone in piedi i bordi cominciano sotto.
    @State private var finoA = 0.0
    /// Di lato: se sopra lo schermo del Mac resta posto.
    @State private var striscia = false
    private var cima: Double { m.schermo ? finoA + 10 : 0 }
    @AppStorage("istruzioni") private var istruzioni = true
    /// Conta come tieni l'iPhone, non lo spazio rimasto: la tastiera aperta non deve spostare lo schermo di lato.
    @Environment(\.verticalSizeClass) private var altezza
    var body: some View {
        GeometryReader { g in
            let largo = altezza == .compact
            let forma = m.schermoMac.map { $0.width / max($0.height, 1) } ?? 1.54
            // Di lato lo schermo del Mac prende tutta l'altezza; accanto resta il trackpad, con lo spazio giusto per tre pulsanti.
            let w = largo ? min(g.size.height * forma, g.size.width - Testata.stretta - 16) : min(g.size.width - 20, g.size.height * forma)
            let resto = largo ? g.size.width - w : g.size.height - w / forma
            let vuoto = largo && m.schermo && (g.size.height - w / forma) / 2 >= 26
            let disposizione = largo ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
            disposizione {
                if m.schermo {
                    schermo.frame(width: w, height: w / forma).onGeometryChange(for: Double.self) { $0.frame(in: .global).maxY } action: { finoA = $0 }.clipShape(.rect(cornerRadius: 16)).shadow(color: .black.opacity(0.5), radius: 18, y: 8)
                        .frame(maxWidth: largo ? nil : .infinity, maxHeight: largo || resto < 70 ? .infinity : nil)
                        .opacity(w / forma < 60 ? 0 : 1) // di lato, con la tastiera aperta, resterebbe un francobollo
                        .transition(.move(edge: largo ? .leading : .top).combined(with: .opacity))
                }
                if !m.schermo || resto >= 70 {
                    ZStack { if impara { lezione } }.frame(maxWidth: .infinity, maxHeight: .infinity)
                        .overlay(alignment: .top) { if m.levaServe, !largo { Leva(m: m).padding(.vertical, 12).transition(.scale(scale: 0.7).combined(with: .opacity)) } }
                        .animation(.spring(duration: 0.38, bounce: 0.22), value: m.levaServe)
                }
            }
            .onChange(of: vuoto, initial: true) { striscia = vuoto }
        }
        .padding(.top, affianca ? Testata.cima : 10)
        // Il trackpad è tutto lo schermo dell'iPhone, fin contro i bordi: con l'iPhone in piedi è lì che si regolano volume e luminosità.
        .background { ZStack { Tappeto(pelo: pelo, presa: presa, tinta: m.tinta); Dita(pelo: pelo, presa: presa, m: m) }.ignoresSafeArea() }
        .overlay { if altezza != .compact { Bordi(m: m, pelo: pelo, presa: presa, cima: cima, suggerisci: !m.tastiera && !impara).ignoresSafeArea(.container, edges: .horizontal) } }
        .safeAreaInset(edge: .top, spacing: 0) { if !affianca { Testata(m: m) } }
        .overlay(alignment: .topTrailing) { if affianca { Testata(m: m, stretta: true) } }
        // Di lato un monitor larghissimo lascia una striscia vuota sopra: la levetta sta lì, accanto ai pulsanti. Adattato la riempie, e la levetta scende sotto.
        .overlay(alignment: .topTrailing) {
            if affianca, m.levaServe, striscia || !m.menuPagine {
                Leva(m: m, nome: striscia).padding(.top, Testata.cima + (striscia ? 2 : Testata.tondo + Testata.aria)).padding(.trailing, striscia ? Testata.stretta + Testata.aria : Testata.stretta - 66)
                    .animation(.spring(duration: 0.38, bounce: 0.22), value: striscia).transition(.scale(scale: 0.8, anchor: .top).combined(with: .opacity))
            }
        }
        .safeAreaInset(edge: .bottom) { if m.tastiera { StrisciaTastiera(m: m).transition(.move(edge: .bottom).combined(with: .opacity)) } }
        .animation(.smooth(duration: 0.28), value: m.tastiera)
    }
    /// iPhone di lato: in alto niente, i pulsanti piccoli stanno a destra insieme al menu raccolto.
    private var affianca: Bool { altezza == .compact }
    private var impara: Bool { istruzioni && !m.schermo && !m.tastiera && altezza != .compact }
    private var lezione: some View {
        VStack(alignment: .leading, spacing: 16) {
            riga("hand.point.up.left.fill", L("Un dito muove, un tocco è un clic"))
            riga("hand.raised.fingers.spread.fill", L("Due dita scorrono, un tocco con due è il clic destro"))
            riga("hand.draw.fill", L("Tocca e poi trascina per spostare le cose"))
            riga("rectangle.3.group.fill", L("Tre dita cambiano scrivania"))
            riga("arrow.up.and.down", L("Su e giù sui bordi: a destra il volume, a sinistra la luminosità"))
            riga("display", L("In alto a destra fai comparire lo schermo del Mac"))
            Button("Ho capito") { withAnimation { istruzioni = false } }.buttonStyle(.glassProminent).tint(m.tinta).padding(.top, 4)
        }.padding(24).frame(maxWidth: 340, alignment: .leading).glassEffect(.regular, in: .rect(cornerRadius: 32)).padding(20)
    }
    private func riga(_ i: String, _ t: String) -> some View { HStack(spacing: 14) { Image(systemName: i).font(.title3).frame(width: 30); Text(t).font(.callout) } }
    @ViewBuilder private var schermo: some View {
        if Modello.recita, let i = Modello.scrivania { Image(uiImage: i).resizable().scaledToFill() } else if m.occhi {
            Finestra(m: m, misura: m.schermoMac ?? .zero) { p, destro, volte in if m.menuPagine { withAnimation(.smooth(duration: 0.25)) { m.menuPagine = false } }; m.manda(.punta(x: p.x, y: p.y)); m.manda(.clic(destro: destro, volte: volte)) }
            .overlay { if m.schermoMac == nil { ZStack { Color.black.opacity(0.5); ProgressView("Aspetto lo schermo del Mac").tint(.white) } } }
        } else {
            ZStack { Color.black.opacity(0.5); VStack(spacing: 8) { Image(systemName: "eye.slash").font(.title); Text("Sul Mac apri Zampino e attiva “Vedere lo schermo dall’iPhone”.").multilineTextAlignment(.center) }.padding(24) }
        }
    }
}

/// In alto: il programma davanti, e i gesti che servono sempre.
struct Testata: View {
    @Bindable var m: Modello
    /// Con l'iPhone di lato: solo pulsanti tondi, piccoli, sopra il trackpad. Il terzo è il menu, che sta nella Rotaia.
    var stretta = false
    static let tondo = 44.0, aria = 8.0, cima = 12.0
    static let stretta = tondo * 3 + aria * 2
    private var lato: Double { stretta ? Self.tondo : 48 }
    var body: some View {
        GlassEffectContainer(spacing: stretta ? 0 : 10) {
            HStack(spacing: stretta ? Self.aria : 10) {
                SwiftUI.Menu {
                    SullApp(m: m)
                    Divider()
                    Button("Come sta il Mac", systemImage: "waveform.path.ecg") { m.comeSta = true }
                    SwiftUI.Menu(m.nomeMac, systemImage: "desktopcomputer") { SceltaMac(m: m) }
                } label: {
                    HStack(spacing: 10) {
                        if let i = m.icone[m.davanti.id] { Image(uiImage: i).resizable().frame(width: 30, height: 30) } else { Image(systemName: "macwindow").frame(width: 30, height: 30) }
                        if !stretta { Text(m.davanti.nome).font(.headline).lineLimit(1) }
                    }.padding(.leading, stretta ? 7 : 9).padding(.trailing, stretta ? 7 : 18).frame(height: lato).contentShape(.capsule)
                }.glassEffect(.regular.interactive()).buttonStyle(.plain).accessibilityLabel(m.davanti.nome)
                if !stretta { Spacer(minLength: 0) }
                if !stretta { Button { withAnimation(.smooth(duration: 0.35)) { m.schermo.toggle() } } label: { Image(systemName: "display").font(.title3).frame(width: 48, height: 48).contentShape(.circle) }
                    .buttonStyle(.plain).glassEffect(m.schermo ? .regular.tint(m.tinta).interactive() : .regular.interactive(), in: .circle)
                    .accessibilityLabel("Schermo del Mac").accessibilityAddTraits(m.schermo ? .isSelected : []) }
                Button { m.tastiera.toggle() } label: { Image(systemName: "keyboard").font(.title3).frame(width: lato, height: lato).contentShape(.circle) }
                    .buttonStyle(.plain).glassEffect(m.fuoco != nil ? .regular.tint(m.tinta).interactive() : .regular.interactive(), in: .circle).accessibilityLabel("Tastiera")
            }
        }.padding(.horizontal, stretta ? 0 : 16).padding(.top, stretta ? Self.cima : 4).foregroundStyle(.white)
        .padding(.trailing, stretta && !m.tastiera ? Self.tondo + Self.aria : 0) // accanto c'è il menu raccolto
    }
}

/// Lo schermo del Mac: si ingrandisce con due dita, si tocca come fosse l'iPhone.
struct Finestra: UIViewRepresentable {
    let m: Modello, misura: CGSize, tocco: (CGPoint, Bool, Int) -> Void
    func makeCoordinator() -> Capo { Capo() }
    func makeUIView(context: Context) -> Scorri {
        let s = Scorri(foto: m.proiettore.telo); s.delegate = context.coordinator; s.maximumZoomScale = 5; s.showsVerticalScrollIndicator = false; s.showsHorizontalScrollIndicator = false; s.contentInsetAdjustmentBehavior = .never
        s.foto.gestureRecognizers?.forEach(s.foto.removeGestureRecognizer); s.foto.transform = .identity; s.addSubview(s.foto)
        m.suPuntatore = { [weak s] in s?.segui($0) }
        let c = context.coordinator
        let uno = UITapGestureRecognizer(target: c, action: #selector(Capo.uno)), due = UITapGestureRecognizer(target: c, action: #selector(Capo.due)), lungo = UILongPressGestureRecognizer(target: c, action: #selector(Capo.lungo))
        due.numberOfTapsRequired = 2; uno.require(toFail: due); [uno, due, lungo].forEach(s.foto.addGestureRecognizer)
        return s
    }
    func updateUIView(_ s: Scorri, context: Context) { context.coordinator.tocco = tocco; if misura != .zero, s.misura != misura { s.misura = misura; s.setNeedsLayout() } }

    final class Scorri: UIScrollView {
        let foto: Telo
        init(foto: Telo) { self.foto = foto; super.init(frame: .zero) }
        required init?(coder: NSCoder) { nil }
        var misura = CGSize.zero; private var prima = CGSize.zero, primaFoto = CGSize.zero
        private var seguito: CGPoint?
        /// Con lo schermo ingrandito, l'immagine scorre per non perdere di vista la freccia.
        func segui(_ p: CGPoint) {
            guard p != seguito else { return }
            seguito = p
            guard zoomScale > 1.01, !isDragging, !isZooming else { return }
            let c = CGPoint(x: p.x * contentSize.width, y: p.y * contentSize.height), b = min(bounds.width, bounds.height) * 0.22
            scrollRectToVisible(CGRect(x: c.x - b, y: c.y - b, width: b * 2, height: b * 2), animated: false)
        }
        override func layoutSubviews() {
            super.layoutSubviews()
            guard misura.width > 0, bounds.width > 0 else { return }
            if prima != bounds.size || primaFoto != misura {
                prima = bounds.size; primaFoto = misura; zoomScale = 1
                let k = min(bounds.width / misura.width, bounds.height / misura.height)
                foto.frame = CGRect(x: 0, y: 0, width: misura.width * k, height: misura.height * k); contentSize = foto.frame.size
            }
            foto.center = CGPoint(x: max(contentSize.width, bounds.width) / 2, y: max(contentSize.height, bounds.height) / 2)
        }
    }
    final class Capo: NSObject, UIScrollViewDelegate {
        var tocco: (CGPoint, Bool, Int) -> Void = { _, _, _ in }
        private let botta = UIImpactFeedbackGenerator(style: .rigid)
        func viewForZooming(in s: UIScrollView) -> UIView? { (s as? Scorri)?.foto }
        private func manda(_ g: UIGestureRecognizer, _ destro: Bool, _ n: Int) { guard let v = g.view, v.bounds.width > 0 else { return }; let p = g.location(in: v); botta.impactOccurred(); tocco(CGPoint(x: p.x / v.bounds.width, y: p.y / v.bounds.height), destro, n) }
        @objc func uno(_ g: UIGestureRecognizer) { manda(g, false, 1) }
        @objc func due(_ g: UIGestureRecognizer) { manda(g, false, 1); manda(g, false, 2) }
        @objc func lungo(_ g: UIGestureRecognizer) { if g.state == .began { manda(g, true, 1) } }
    }
}

struct PaginaApp: View {
    @Bindable var m: Modello
    @State private var cerca = ""
    var body: some View {
        NavigationStack {
            ScrollView {
                if cerca.isEmpty, !aperte.isEmpty { titolo(L("Aperte adesso")); griglia(aperte) ; titolo(L("Tutte")) }
                griglia(m.programmi.filter { cerca.isEmpty || $0.nome.localizedStandardContains(cerca) })
            }
            .background { LinearGradient(colors: [m.tinta.mix(with: .black, by: 0.7), .black], startPoint: .top, endPoint: .bottom).ignoresSafeArea() }
            .navigationTitle("Apri sul Mac").searchable(text: $cerca, prompt: "Cerca un’app")
            .overlay { if m.programmi.isEmpty { ProgressView() } }
        }
    }
    private var aperte: [AppMac] { m.programmi.filter { m.aperte.contains($0.id) } }
    private func titolo(_ t: String) -> some View { Text(t).font(.headline).foregroundStyle(.white.opacity(0.75)).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 22).padding(.top, 14) }
    private func fai(_ a: AzioneApp, _ p: AppMac) { m.manda(.suApp(a, id: p.id)) }
    /// Tenendo premuta un'app.
    @ViewBuilder private func azioni(_ p: AppMac) -> some View {
        let messa = m.mazzo.tasti.first { $0.cosa == [.apri(p.id)] }
        if m.aperte.contains(p.id), p.id != Modello.noi {
            Button("Nuova finestra", systemImage: "plus") { fai(.nuova, p); m.pagina = .mac }
            Button("Nascondi le altre", systemImage: "rectangle.on.rectangle.slash") { fai(.solo, p) }
            Button("Nascondi", systemImage: "eye.slash") { fai(.nascondi, p) }
            Button("Chiudi finestra", systemImage: "xmark") { fai(.chiudi, p) }
        } else { Button("Apri e resta qui", systemImage: "arrow.up.forward.app") { m.manda(.apri(p.id)) } }
        Divider()
        if let messa { Button("Togli dalla plancia", systemImage: "minus.circle") { m.mazzo.togli(messa) } } else { Button(m.mazzo.piena ? "La plancia è piena" : "Metti nella plancia", systemImage: "plus.circle") { m.mazzo.metti(Tasto(p)) }.disabled(m.mazzo.piena) }
        if m.aperte.contains(p.id), p.id != Modello.noi, p.id != "com.apple.finder" { Divider(); Button("Esci da \(p.nome)", systemImage: "power", role: .destructive) { fai(.esci, p) } }
    }
    private func griglia(_ a: [AppMac]) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 78), spacing: 8)], spacing: 18) {
            ForEach(a) { p in
                Button { m.manda(.apri(p.id)); UIImpactFeedbackGenerator(style: .medium).impactOccurred(); m.pagina = .mac } label: {
                    VStack(spacing: 6) {
                        Group { if let i = m.icone[p.id] { Image(uiImage: i).resizable() } else { RoundedRectangle(cornerRadius: 15).fill(.white.opacity(0.1)).padding(5) } }.frame(width: 66, height: 66)
                        Text(p.nome).font(.caption).lineLimit(1).foregroundStyle(.white)
                    }.frame(maxWidth: .infinity).contentShape(.rect)
                }.buttonStyle(.plain).accessibilityLabel("Apri \(p.nome)").contextMenu { azioni(p) }
            }
        }.padding(.horizontal, 14).padding(.top, 10).padding(.bottom, 10)
    }
}
