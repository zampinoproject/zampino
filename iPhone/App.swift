import AVFoundation
import QuickLook
import SwiftUI
import UserNotifications
import VisionKit

@main struct Zampino: App {
    @State private var m = Modello.iniziale
    @Environment(\.scenePhase) private var fase
    init() { UNUserNotificationCenter.current().delegate = Promemoria.uno }
    var body: some Scene {
        WindowGroup {
            Radice(m: m).preferredColorScheme(.dark).onOpenURL { m.proponi($0) }
                .alert("Collegare “\(m.propostaNome)”?", isPresented: Binding { m.proposta != nil } set: { if !$0 { m.proposta = nil } }, presenting: m.proposta) { u in
                    Button("Collega") { m.abbina(u) }
                    Button("Annulla", role: .cancel) {}
                } message: { _ in Text("Fallo solo se è il tuo Mac e il codice è sul suo schermo.") }
                .onChange(of: fase, initial: true) { _, f in
                    if f == .active { if !Modello.recita { m.accendi() }; Task { await Promemoria.uno.rimetti() }; UIApplication.shared.isIdleTimerDisabled = true } else if f == .background { m.vaiDietro() }
                }
        }
    }
}

struct Radice: View {
    @Bindable var m: Modello
    @Environment(\.verticalSizeClass) private var altezza
    private var largo: Bool { altezza == .compact }
    @Namespace private var spazio
    /// Di lato la barra sta al fianco; quando scrivi si toglie, che lo spazio serve alla tastiera.
    private var fianco: Bool { largo && !m.tastiera }
    var body: some View {
        @Bindable var a = m.archivio
        Group { pagina(a) }
            .onChange(of: m.daVedere, initial: true) { Chiede.aggiorna(m) }
            .sheet(isPresented: $m.comeSta) { ComeSta(m: m).navigationTransition(.zoom(sourceID: "comesta", in: spazio)) }
            .fullScreenCover(item: $a.guardata) { VediFoto(a: a, scatto: $0, tinta: m.tinta) }
            .quickLookPreview($a.aperto)
            .sheet(isPresented: $m.inquadro) { Inquadra(m: m) }
            .alert("Non ci sono riuscito", isPresented: Binding { a.problema != nil } set: { if !$0 { a.problema = nil } }) { Button("Va bene") {} } message: { Text(a.problema ?? "") }
    }
    @ViewBuilder private func pagina(_ a: Archivio) -> some View {
        switch m.stato {
        case .collegato:
            TabView(selection: $m.pagina) {
                Tab(Pagina.plancia.nome, systemImage: Pagina.plancia.simbolo, value: .plancia) { Plancia(m: m, spazio: spazio).strettaPerRotaia(largo, fianco, m.tinta) }
                Tab(Pagina.mac.nome, systemImage: Pagina.mac.simbolo, value: .mac) { PaginaMac(m: m).conRotaia(largo, false) }
                Tab(Pagina.app.nome, systemImage: Pagina.app.simbolo, value: .app) { PaginaApp(m: m).strettaPerRotaia(largo, fianco, m.tinta) }
                Tab(Pagina.file.nome, systemImage: Pagina.file.simbolo, value: .file) { PaginaFile(m: m).strettaPerRotaia(largo, fianco, m.tinta) }
            }
            .tint(m.tinta.mix(with: .white, by: 0.35))
            .background { Giro(tinta: m.tinta).ignoresSafeArea() }
            .overlay { if fianco { Rotaia(m: m, raccolta: m.pagina == .mac).transition(.move(edge: .trailing).combined(with: .opacity)) } }
            .animation(.smooth(duration: 0.28), value: fianco)
            .overlay(alignment: .top) { if m.riprendo, m.pagina != .plancia { Riprendo() } else if !m.comeSta { VStack(spacing: 10) { if m.pagina != .mac { InAttesa(m: m) }; Avviso(m: m).padding(.top, m.domanda != nil && m.pagina != .mac ? 0 : 60) } } }
            .overlay(alignment: .bottom) { if m.pagina == .mac, !m.tastiera { InAttesa(m: m).padding(.bottom, largo ? 16 : 92) } }
            .animation(.smooth(duration: 0.3), value: m.riprendo)
            .overlay(alignment: .bottomLeading) { if let s = a.ultima { Cartolina(a: a, scatto: s, tinta: m.tinta).padding(.leading, 26).padding(.bottom, largo ? 16 : 92).transition(.move(edge: .leading).combined(with: .opacity)) } }
            .overlay(alignment: .center) {
                if !m.mani { Label("Sul Mac apri Zampino e attiva “Muovere mouse e tasti”.", systemImage: "hand.raised.fill").font(.callout).padding(18).glassEffect(.regular.tint(.orange.opacity(0.5)), in: .rect(cornerRadius: 24)).padding(30) }
            }
        case .daAbbinare: Benvenuto(m: m, titolo: "Metti lo zampino\nsul tuo Mac", testo: "Apri Zampino sul Mac e inquadra il codice che vedi.")
        case .codiceCambiato: Benvenuto(m: m, titolo: "Il Mac ti\nha scollegato", testo: "Sul Mac apri Zampino, fai comparire il codice e inquadralo di nuovo.")
        case .cerco, .nonTrovato: Attesa(m: m)
        }
    }
}

/// La linea è caduta un attimo, per esempio uscendo di casa: la pagina resta e lui cerca un'altra strada.
struct Riprendo: View {
    @State private var visibile = false
    var body: some View {
        HStack(spacing: 10) { ProgressView().tint(.white); Text("Cambio strada…").font(.subheadline.weight(.semibold)) }
            .foregroundStyle(.white).padding(.horizontal, 18).frame(height: 44).glassEffect(.regular, in: .capsule).padding(.top, 6)
            .opacity(visibile ? 1 : 0).task { try? await Task.sleep(for: .seconds(0.4)); withAnimation(.smooth) { visibile = true } }
    }
}

/// Quello che il Mac ha da dirti. Toccandolo vai a vedere il suo schermo.
struct Avviso: View {
    let m: Modello
    var body: some View {
        if let t = m.avviso {
            Button { m.leggiAvviso() } label: {
                HStack(spacing: 12) { Tappeto.zampa(24).offsetBy(dx: 14, dy: 14).fill(.white).frame(width: 28, height: 28); Text(t).font(.subheadline.weight(.medium)).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true) }.padding(.horizontal, 18).padding(.vertical, 13).contentShape(.rect)
            }.buttonStyle(.plain).foregroundStyle(.white).glassEffect(.regular.tint(m.tinta.opacity(0.55)).interactive(), in: .rect(cornerRadius: 26)).padding(.horizontal, 18).transition(.move(edge: .top).combined(with: .opacity))
        }
    }
}

struct Sfondo: View {
    var body: some View { LinearGradient(colors: [Color(red: 1, green: 0.6, blue: 0.35), Color(red: 0.95, green: 0.33, blue: 0.18)], startPoint: .top, endPoint: .bottom).ignoresSafeArea() }
}

/// La zampa della nostra icona, viva.
struct Zampa: View {
    var addormentata = false
    @Environment(\.accessibilityReduceMotion) private var fermo
    @State private var su = false
    var body: some View {
        ZStack(alignment: .top) {
            UnevenRoundedRectangle(topLeadingRadius: 90, topTrailingRadius: 90).fill(Color(red: 1, green: 0.965, blue: 0.925)).frame(width: 180, height: 900)
            Tappeto.zampa(150).offsetBy(dx: 90, dy: 112).fill(Color(red: 0.17, green: 0.09, blue: 0.075)).frame(width: 180, height: 240)
        }
        .rotationEffect(.degrees(fermo ? 0 : su ? 2.2 : -2.2), anchor: .bottom)
        .offset(y: addormentata ? 90 : 0)
        .onAppear { if !fermo { withAnimation(.easeInOut(duration: addormentata ? 2.4 : 1.1).repeatForever()) { su = true } } }
        .accessibilityHidden(true)
    }
}

struct Benvenuto: View {
    let m: Modello, titolo: LocalizedStringKey, testo: LocalizedStringKey
    var body: some View {
        ZStack(alignment: .top) {
            Sfondo()
            GeometryReader { g in Zampa().frame(width: g.size.width).offset(y: g.size.height * 0.52) }.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 14) {
                Text(titolo).font(.system(size: 42, weight: .heavy, design: .rounded)).fixedSize(horizontal: false, vertical: true)
                Text(testo).font(.title3).opacity(0.95)
                ViewThatFits(in: .horizontal) { HStack(spacing: 22) { tasti }; VStack(alignment: .leading, spacing: 18) { tasti } }.padding(.top, 8)
            }.foregroundStyle(.white).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 28).padding(.top, 40)
        }
    }
    @ViewBuilder private var tasti: some View {
        Button { m.inquadro = true } label: { Label("Inquadra il codice", systemImage: "qrcode.viewfinder").font(.headline).fixedSize().padding(.horizontal, 10).frame(height: 40) }
            .buttonStyle(.glassProminent).tint(.black.opacity(0.82))
        if m.mio != nil { SwiftUI.Menu { SceltaMac(m: m) } label: { Text("Cambia Mac").fixedSize() }.font(.headline) }
    }
}

/// La fotocamera, per leggere il codice che si vede sul Mac.
struct Inquadra: View {
    let m: Modello
    @State private var chiesto = false
    @State private var errore = false
    var body: some View {
        Group {
            if !chiesto { Color.black.ignoresSafeArea() } else if DataScannerViewController.isSupported, DataScannerViewController.isAvailable {
                Mirino { t in if let u = URL(string: t), m.abbina(u) {} else { errore = true } }.ignoresSafeArea()
            } else { ContentUnavailableView("Fotocamera non disponibile", systemImage: "camera", description: Text("Controlla il permesso della fotocamera in Impostazioni.")) }
        }
        .overlay(alignment: .bottom) { Text(errore ? "Questo non è il codice di Zampino." : "Inquadra il codice sul Mac").font(.headline).padding(.horizontal, 20).padding(.vertical, 12).glassEffect().padding(.bottom, 40) }
        .task { _ = await AVCaptureDevice.requestAccess(for: .video); chiesto = true }
    }
}

struct Mirino: UIViewControllerRepresentable {
    let letto: (String) -> Void
    func makeCoordinator() -> Capo { Capo(letto) }
    func makeUIViewController(context: Context) -> DataScannerViewController {
        let v = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.qr])], isHighlightingEnabled: true)
        v.delegate = context.coordinator; try? v.startScanning(); return v
    }
    func updateUIViewController(_ v: DataScannerViewController, context: Context) {}
    final class Capo: NSObject, DataScannerViewControllerDelegate {
        let letto: (String) -> Void
        init(_ l: @escaping (String) -> Void) { letto = l }
        func dataScanner(_ d: DataScannerViewController, didAdd a: [RecognizedItem], allItems: [RecognizedItem]) { for case .barcode(let b) in a { if let t = b.payloadStringValue { letto(t) } } }
    }
}

struct Attesa: View {
    let m: Modello
    private var dorme: Bool { m.stato == .nonTrovato }
    private var titolo: String { m.spento != nil ? L("Il Mac\nè spento") : dorme ? L("Il Mac non\nrisponde") : L("Cerco\n\(m.nomeMac)") }
    private var testo: String {
        if let s = m.spento {
            let c = Calendar.current, giorno = c.isDateInToday(s.quando) ? "" : L("il \(s.quando.formatted(.dateTime.day().month(.wide))) ")
            let ora = giorno + (c.component(.hour, from: s.quando) == 1 ? L("all’") : L("alle ")) + s.quando.formatted(.dateTime.hour().minute())
            return (s.daSolo ? L("Si è spento da solo \(ora): era chiuso e senza corrente.") : L("L’hai spento tu \(ora).")) + L(" Riaccendilo dal Mac e mi ricollego da solo.")
        }
        if m.pontePieno { return L("Per oggi hai fatto passare tantissima roba da fuori casa. Sul Wi-Fi di casa funziona sempre.") }
        if m.senzaWifi { return m.strade.isEmpty ? L("Da fuori casa è spento. Si accende dal Mac: zampa nella barra dei menu › Raggiungibile da fuori casa.") : L("Da fuori lo raggiungo solo se è acceso, sveglio e collegato a internet.") }
        let forse = m.spegneDaSolo ? L(" Se l’hai lasciato chiuso senza corrente, si è spento da solo.") : ""
        return m.sordo ? L("L’ho chiamato ma niente: è spento o lontano da qui. Riaccendilo dal Mac e mi ricollego da solo.") : L("Se è in stop posso provare a svegliarlo. Se è spento devi riaccenderlo tu.\(forse)")
    }
    var body: some View {
        ZStack(alignment: .top) {
            Sfondo()
            GeometryReader { g in Zampa(addormentata: dorme || m.spento != nil).frame(width: g.size.width).offset(y: g.size.height * 0.52) }.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 14) {
                Text(titolo).font(.system(size: 42, weight: .heavy, design: .rounded)).fixedSize(horizontal: false, vertical: true)
                if dorme || m.spento != nil {
                    Text(testo).font(.title3).fixedSize(horizontal: false, vertical: true)
                    HStack {
                        if !m.senzaWifi, m.spento == nil {
                            Button { m.sveglia() } label: {
                                HStack(spacing: 8) { if m.svegliando { ProgressView().tint(.white) } else { Image(systemName: "sun.max.fill") }; Text(m.svegliando ? "Lo chiamo…" : m.sordo ? "Riprova" : "Sveglialo") }.font(.headline).padding(.horizontal, 10).frame(height: 40)
                            }.buttonStyle(.glassProminent).tint(.black.opacity(0.82)).allowsHitTesting(!m.svegliando)
                        }
                        SwiftUI.Menu("Cambia Mac") { SceltaMac(m: m) }.font(.headline).buttonStyle(.plain).padding(.horizontal, m.senzaWifi || m.spento != nil ? 0 : 14)
                    }.padding(.top, 8)
                } else { ProgressView().tint(.white).controlSize(.large).padding(.top, 8) }
            }.foregroundStyle(.white).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 28).padding(.top, 40)
        }
    }
}
