import CoreImage.CIFilterBuiltins
import ServiceManagement
import SwiftUI

/// Le stanze della finestra: ogni cosa sta in un posto solo.
enum Stanza: String, CaseIterable, Identifiable {
    case mac, telefoni, permessi, riposo, opzioni
    var id: Self { self }
    var nome: LocalizedStringKey { switch self { case .mac: "Il tuo Mac"; case .telefoni: "Telefoni"; case .permessi: "Permessi"; case .riposo: "Sveglio o spento"; case .opzioni: "Opzioni" } }
    var segno: String { switch self { case .mac: "macbook"; case .telefoni: "iphone"; case .permessi: "hand.raised.fill"; case .riposo: "moon.fill"; case .opzioni: "gearshape.fill" } }
    var colore: Color { switch self { case .mac: .brace; case .telefoni: .blue; case .permessi: .green; case .riposo: .indigo; case .opzioni: .gray } }
}

extension Color {
    static let alba = Color(red: 1, green: 0.604, blue: 0.353), brace = Color(red: 0.949, green: 0.329, blue: 0.176), bruno = Color(red: 0.169, green: 0.09, blue: 0.075)
}

/// La finestra di Zampino. Finché non c'è un telefono fa vedere solo come cominciare.
struct Casa: View {
    @Bindable var server: Server
    var body: some View {
        ZStack {
            if server.serveSi { Conferma(chiedo: server.chiedo, negato: server.negato) { server.ritrova() } } else if !server.abbinato { Benvenuto(server: server) } else { stanze }
        }
        .frame(width: 820, height: 560)
        #if DEBUG
        .environment(\.controlActiveState, inProva ? .key : .active)
        .onAppear { if let a = ProcessInfo.processInfo.environment["ZAMPINO_ASPETTO_PROVA"] { NSApp.appearance = NSAppearance(named: a == "chiaro" ? .aqua : .darkAqua); Ritratto.viva() } }
        #endif
        .animation(.smooth, value: server.serveSi).animation(.smooth, value: server.abbinato)
        // Mentre la finestra è aperta Zampino è un'app come le altre, con la sua icona nel Dock. Poi torna solo in alto.
        .onAppear { if !inProva { NSApp.setActivationPolicy(.regular); NSApp.activate() } }
        .onDisappear { server.nascondiCodice(); server.stanza = .mac; if !inProva { NSApp.setActivationPolicy(.accessory) } }
        .onChange(of: server.stanza) { _, s in if s != .telefoni { server.nascondiCodice() } }
    }
    private var stanze: some View {
        NavigationSplitView {
            List(Stanza.allCases, selection: Binding<Stanza?> { server.stanza } set: { if let s = $0 { server.stanza = s } }) { s in
                HStack(spacing: 10) {
                    Tessera(segno: s.segno, colore: s.colore, lato: 26)
                    Text(s.nome).font(.body.weight(.medium))
                    Spacer(minLength: 0)
                    if s == .permessi, !server.maniLibere || !server.occhiAperti { Circle().fill(.orange).frame(width: 9, height: 9).accessibilityLabel(Text("Manca qualcosa")) }
                }.padding(.vertical, 5).tag(s)
            }
            .frame(minWidth: 212).toolbar(removing: .sidebarToggle).navigationSplitViewColumnWidth(min: 212, ideal: 212, max: 212)
        } detail: {
            Group {
                switch server.stanza {
                case .mac: PaginaMac(server: server)
                case .telefoni: PaginaTelefoni(server: server)
                case .permessi: PaginaPermessi(server: server)
                case .riposo: PaginaRiposo(insonne: server.insonne, custode: server.custode)
                case .opzioni: PaginaOpzioni(server: server)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity).navigationTitle(Text(server.stanza.nome)).toggleStyle(SwitchToggleStyle(tint: .brace))
        }
        .navigationSplitViewStyle(.balanced)
    }
}

/// Un disegno bianco su un quadratino colorato, come nelle Impostazioni.
struct Tessera: View {
    let segno: String, colore: Color
    var lato = 34.0
    var body: some View { Image(systemName: segno).font(.system(size: lato * 0.5, weight: .semibold)).foregroundStyle(.white).frame(width: lato, height: lato).background(colore.gradient, in: .rect(cornerRadius: lato * 0.28)).accessibilityHidden(true) }
}

/// Il tappeto di puntini, fermo.
struct Puntini: View {
    var body: some View {
        Canvas { c, s in for x in stride(from: 11.0, to: s.width, by: 22) { for y in stride(from: 11.0, to: s.height, by: 22) { c.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 2.4, height: 2.4)), with: .color(.white.opacity(0.2 + 0.4 * x / s.width))) } } }.accessibilityHidden(true)
    }
}

// MARK: Il tuo Mac

struct PaginaMac: View {
    let server: Server
    @State private var stella = Stella.tocca
    private var mancano: Int { (server.maniLibere ? 0 : 1) + (server.occhiAperti ? 0 : 1) }
    var body: some View {
        VStack(spacing: 14) {
            testa
            Grid(horizontalSpacing: 14, verticalSpacing: 14) {
                GridRow {
                    Riquadro(stanza: .telefoni, titolo: "Telefoni", sotto: server.telefoni.count == 1 ? Text("Uno può comandare questo Mac.") : Text("\(server.telefoni.count) possono comandare questo Mac."), server: server)
                    Riquadro(stanza: .permessi, titolo: "Permessi", sotto: mancano == 0 ? Text("Tutto a posto.") : Text("Manca qualcosa."), server: server)
                }
                GridRow {
                    Riquadro(stanza: .riposo, titolo: "Sveglio o spento", sotto: Text(server.insonne.racconto), server: server)
                    HStack(spacing: 12) {
                        Tessera(segno: "globe", colore: .teal)
                        VStack(alignment: .leading, spacing: 2) { Text("Raggiungibile da fuori casa").font(.headline).fixedSize(horizontal: false, vertical: true); Text(server.fuori.attivo ? "Via internet, cifrato." : "Adesso solo in casa.").font(.callout).foregroundStyle(.secondary) }
                        Spacer(minLength: 0)
                        Toggle("Raggiungibile da fuori casa", isOn: Binding { server.fuori.attivo } set: { server.fuori.metti($0) }).labelsHidden()
                    }.riquadro()
                }
            }
            Spacer(minLength: 0)
        }.padding(22)
    }
    private var testa: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 6) {
                Text(server.nome).font(.callout.weight(.semibold)).opacity(0.8)
                Text(titolo).font(.system(size: 34, weight: .bold, design: .rounded)).lineLimit(2).minimumScaleFactor(0.6)
                Text(sotto).font(.title3).fixedSize(horizontal: false, vertical: true).frame(maxWidth: 330, alignment: .leading)
            }
            Spacer(minLength: 12)
            if server.novita.lavora { ProgressView().controlSize(.regular).tint(Color.bruno).environment(\.colorScheme, .light).frame(height: 38) } else { Button(action: vai) {
                Text(tasto).font(.body.weight(.semibold)).foregroundStyle(.white).padding(.horizontal, 18).frame(height: 38).background(Color.bruno, in: .capsule).contentShape(.capsule)
            }.buttonStyle(.plain) }
        }
        .foregroundStyle(Color.bruno).padding(24).frame(maxWidth: .infinity, alignment: .leading).frame(height: 240, alignment: .bottom)
        .overlay(alignment: .topTrailing) { if stella, mancano == 0, novita == nil { InvitoStella { withAnimation(.smooth) { stella = false } }.padding(16).transition(.opacity) } }
        .background { ZStack { LinearGradient(colors: [.alba, .brace], startPoint: .top, endPoint: .bottom); Puntini() }.clipShape(.rect(cornerRadius: 24)) }
    }
    /// Una versione nuova si fa vedere qui, dove si guarda per primo. Un permesso che manca viene prima.
    private var novita: String? { mancano == 0 || server.novita.lavora ? server.novita.nuova : nil }
    private var guasto: Bool { [.male(.falso), .male(.posto)].contains(server.novita.passo) }
    private var tasto: LocalizedStringKey { novita != nil ? guasto ? "Scaricalo a mano" : server.novita.passo == .male(.rete) ? "Riprova" : "Aggiorna" : mancano > 0 ? "Sistemalo" : "Collega un altro telefono" }
    private func vai() {
        if novita != nil { if guasto { server.novita.apri() } else { server.novita.aggiorna() } } else if mancano > 0 { server.stanza = .permessi } else { server.stanza = .telefoni; server.mostraCodice = true }
    }
    private var racconto: LocalizedStringKey {
        switch server.novita.passo {
        case .fermo: "Ci metto poco. Poi macOS ti chiede la password."
        case .scarico: "Lo scarico…"
        case .installo: "Lo metto al suo posto, poi mi riapro."
        case .male(.rete): "Non riesco a scaricarlo. Guarda se il Mac è su internet."
        case .male(.falso): "Il file scaricato non mi convince: non l’ho installato."
        case .male(.posto): "Qui non riesco a sostituirmi. Mettimi nelle Applicazioni."
        }
    }
    private var titolo: LocalizedStringKey { if let n = novita { return "C’è Zampino \(n)" }; return mancano > 0 ? "Manca un permesso" : server.collegati.first.map { "Comanda: \($0)" } ?? "Tutto pronto" }
    private var sotto: LocalizedStringKey {
        novita != nil ? racconto : !server.maniLibere ? "Il telefono non può ancora muovere il mouse." : !server.occhiAperti ? "Il telefono non può ancora vedere lo schermo."
            : server.collegati.isEmpty ? "Apri Zampino sul telefono: si collega da solo." : "Quello che fai sul telefono succede qui."
    }
}

/// La stella su GitHub si chiede una volta sola, dopo cinque giorni con Zampino. Chi dice di no non la rivede.
enum Stella {
    static let pagina = URL(string: "https://github.com/zampinoproject/zampino")
    static var tocca: Bool {
        guard let primo = memoria.object(forKey: "primoGiorno") as? Date, !memoria.bool(forKey: "stellaChiesta") else { return false }
        return primo.distance(to: .now) > 5 * 86400
    }
    /// Le prove hanno la loro memoria, e non toccano quella vera.
    private static var memoria: UserDefaults { inProva ? UserDefaults(suiteName: "zampino.stella.prova") ?? .standard : .standard }
    /// I giorni si contano da quando Zampino si accende, non da quando si guarda la finestra: molti non la aprono quasi mai.
    static func conta() { if memoria.object(forKey: "primoGiorno") == nil { memoria.set(Date.now, forKey: "primoGiorno") } }
    static func chiesta() { memoria.set(true, forKey: "stellaChiesta") }
    static func apri() { chiesta(); if !inProva, let pagina { NSWorkspace.shared.open(pagina) } }
}
struct InvitoStella: View {
    let via: () -> Void
    var body: some View {
        HStack(spacing: 2) {
            Button { Stella.apri(); via() } label: { Label("Ti piace? Una stella su GitHub", systemImage: "star.fill").font(.callout.weight(.semibold)).padding(.leading, 14).frame(height: 32).contentShape(.rect) }
            Button { Stella.chiesta(); via() } label: { Image(systemName: "xmark").font(.caption.weight(.bold)).opacity(0.7).frame(width: 32, height: 32).contentShape(.rect) }.accessibilityLabel(Text("No, grazie"))
        }.buttonStyle(.plain).foregroundStyle(Color.bruno).background(.white.opacity(0.35), in: .capsule)
    }
}

struct Riquadro: View {
    let stanza: Stanza, titolo: LocalizedStringKey, sotto: Text, server: Server
    var body: some View {
        Button { server.stanza = stanza } label: {
            HStack(spacing: 12) {
                Tessera(segno: stanza.segno, colore: stanza.colore)
                VStack(alignment: .leading, spacing: 2) { Text(titolo).font(.headline); sotto.font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.callout.weight(.semibold)).foregroundStyle(.tertiary).accessibilityHidden(true)
            }.riquadro().contentShape(.rect)
        }.buttonStyle(.plain)
    }
}
extension View {
    func riquadro() -> some View { padding(16).frame(maxWidth: .infinity, minHeight: 100, alignment: .leading).background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 20)) }
}

// MARK: Telefoni

struct PaginaTelefoni: View {
    let server: Server
    @State private var via: Telefono?
    var body: some View {
        Form {
            if server.mostraCodice {
                Section { Codice(server: server).padding(.vertical, 6) } footer: { Button("Nascondi il codice") { withAnimation(.smooth) { server.nascondiCodice() } }.frame(maxWidth: .infinity, alignment: .trailing) }
            }
            Section {
                ForEach(server.telefoni) { t in
                    let qui = server.dentro.contains(t.id)
                    HStack(spacing: 12) {
                        Tessera(segno: t.web == true ? "safari.fill" : "iphone", colore: qui ? .green : .blue)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(t.nome).font(.headline)
                            HStack(spacing: 4) { Text(t.web == true ? "Web app" : "App"); Text(verbatim: "·"); if qui { Text("Collegato adesso") } else { Text("Visto \(t.visto.formatted(.relative(presentation: .named)))") } }.font(.callout).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Scollega…") { via = t }
                    }.padding(.vertical, 4)
                }
            } header: { Text("Possono comandare questo Mac") } footer: {
                if !server.mostraCodice { Button("Collega un altro telefono") { withAnimation(.smooth) { server.mostraCodice = true } }.controlSize(.large).buttonStyle(.borderedProminent).tint(.brace).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8) }
            }
        }
        .formStyle(.grouped)
        .confirmationDialog(Text("Scollegare “\(via?.nome ?? "")”?"), isPresented: Binding { via != nil } set: { if !$0 { via = nil } }, presenting: via) { t in Button("Scollega", role: .destructive) { server.scollega(t) } } message: { _ in Text("Per ricollegarlo dovrai inquadrare di nuovo il codice.") }
    }
}

/// Il codice da inquadrare e come si fa, per l'app e per il browser.
struct Codice: View {
    @Bindable var server: Server
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Picker("Come lo colleghi", selection: $server.dalBrowser) { Text("Ho l’app").tag(false); Text("Senza app, dal browser").tag(true) }.pickerStyle(.segmented).labelsHidden().tint(.brace)
            HStack(alignment: .center, spacing: 26) {
                if let q = qr { Image(nsImage: q).interpolation(.none).resizable().frame(width: 172, height: 172).padding(12).background(.white, in: .rect(cornerRadius: 22)).accessibilityLabel(Text("Codice da inquadrare")) }
                VStack(alignment: .leading, spacing: 13) {
                    if server.dalBrowser { passo(1, "Apri la Fotocamera del telefono."); passo(2, "Inquadra il codice e tocca il link."); passo(3, "Premi “Collega”.") } else { passo(1, "Apri Zampino sull’iPhone."); passo(2, "Premi “Inquadra il codice”."); passo(3, "Punta il telefono qui.") }
                    Text(server.dalBrowser ? "Per trovarsi passano da internet, cifrati. Il codice è come una chiave: non mandarlo a nessuno." : "Il codice è come una chiave: non mandarlo a nessuno.").font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
    private func passo(_ n: Int, _ t: LocalizedStringKey) -> some View {
        HStack(spacing: 11) { Text(verbatim: "\(n)").font(.system(size: 14, weight: .bold, design: .rounded)).foregroundStyle(.white).frame(width: 26, height: 26).background(Color.brace, in: .circle); Text(t).font(.title3).fixedSize(horizontal: false, vertical: true) }
    }
    private var qr: NSImage? {
        let f = CIFilter.qrCodeGenerator(); f.message = Data((server.dalBrowser ? server.codiceWeb : server.codice).utf8); f.correctionLevel = "M"
        guard let o = f.outputImage, let c = CIContext().createCGImage(o, from: o.extent) else { return nil }
        return NSImage(cgImage: c, size: o.extent.size)
    }
}

/// La prima volta: i permessi a destra, il codice a sinistra, niente altro.
struct Benvenuto: View {
    let server: Server
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Metti lo zampino su questo Mac").font(.system(size: 32, weight: .bold, design: .rounded))
                Text("Due cose, una volta sola.").font(.title3).foregroundStyle(.secondary)
            }
            HStack(alignment: .top, spacing: 18) {
                VStack(alignment: .leading, spacing: 14) { titolo(1, "Attiva i permessi"); ForEach(Array(server.permessiPrimi.enumerated()), id: \.offset) { $1 } }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).padding(20).background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 24))
                VStack(alignment: .leading, spacing: 14) { titolo(2, "Collega il telefono"); Codice(server: server) }.frame(width: 430, alignment: .topLeading).padding(20).background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 24))
            }.fixedSize(horizontal: false, vertical: true)
            if let e = server.errore { Text("La rete non risponde: \(e)").font(.caption).foregroundStyle(.red) }
        }.padding(26).padding(.top, 14)
    }
    private func titolo(_ n: Int, _ t: LocalizedStringKey) -> some View { HStack(spacing: 8) { Text(verbatim: "\(n).").foregroundStyle(Color.brace); Text(t) }.font(.system(size: 20, weight: .bold, design: .rounded)) }
}

// MARK: Permessi

struct Permesso: View {
    let ok: Bool, segno: String, colore: Color, titolo: LocalizedStringKey, perche: LocalizedStringKey
    var stretto = false, facoltativo = false
    let chiedi: () -> Void
    var body: some View {
        HStack(spacing: 12) {
            Tessera(segno: segno, colore: colore, lato: stretto ? 30 : 34)
            VStack(alignment: .leading, spacing: 2) { Text(titolo).font(stretto ? .body.weight(.semibold) : .headline).fixedSize(horizontal: false, vertical: true); if stretto, facoltativo, !ok { Text("Facoltativo").font(.caption).foregroundStyle(.secondary) }; if !stretto { Text(perche).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) } }
            Spacer(minLength: 8)
            if ok { Label("Attivo", systemImage: "checkmark.circle.fill").labelStyle(Spunta(sola: stretto)).foregroundStyle(.green) } else { Button("Attiva", action: chiedi).buttonStyle(.borderedProminent).tint(.brace) }
        }.padding(.vertical, stretto ? 0 : 5)
    }
    private struct Spunta: LabelStyle { let sola: Bool; func makeBody(configuration c: Configuration) -> some View { HStack(spacing: 6) { c.icon.font(.title3); if !sola { c.title.font(.callout.weight(.medium)) } } } }
}

extension Server {
    func nascondiCodice() { mostraCodice = false; dalBrowser = false }
    func permessoMani(_ stretto: Bool = false) -> Permesso { Permesso(ok: maniLibere, segno: "cursorarrow", colore: .blue, titolo: "Muovere mouse e tasti", perche: "Serve per comandare il Mac. In macOS si chiama Accessibilità.", stretto: stretto) { AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary) } }
    func permessoOcchi(_ stretto: Bool = false) -> Permesso { Permesso(ok: occhiAperti, segno: "display", colore: .purple, titolo: "Vedere lo schermo dall’iPhone", perche: "Serve per far vedere il Mac sul telefono. In macOS si chiama Registrazione schermo.", stretto: stretto) { CGRequestScreenCaptureAccess() } }
    func permessoFile(_ stretto: Bool = false) -> Permesso { Permesso(ok: fileAperti, segno: "folder.fill", colore: .cyan, titolo: "Aprire i file dall’iPhone", perche: "Per vedere le cartelle senza altre domande. In macOS si chiama Accesso completo al disco.", stretto: stretto, facoltativo: true) { self.chiediFile() } }
    var permessiPrimi: [Permesso] { [permessoMani(true), permessoOcchi(true), permessoFile(true)] }
}

struct PaginaPermessi: View {
    let server: Server
    var body: some View {
        Form {
            Section("Servono") { server.permessoMani(); server.permessoOcchi() }
            Section {
                server.permessoFile()
                Permesso(ok: server.custode.permesso == .si, segno: "power", colore: .red, titolo: "Spegnere il Mac", perche: "Per spegnerlo dal telefono, o da solo quando resta chiuso.") { server.custode.permetti() }
            } header: { Text("Facoltativi") } footer: { Text("Un permesso è acceso ma non funziona? Spegnilo e riaccendilo in Impostazioni di Sistema › Privacy e sicurezza.").font(.callout).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading) }
        }.formStyle(.grouped)
    }
}

// MARK: Sveglio o spento

extension Insonne {
    /// Cosa sta facendo, in una riga.
    var racconto: String {
        guard let v = sessione else { return giaSveglio ? L("Adesso non si addormenta mai.") : L("Si addormenta da solo, come sempre.") }
        if v.pausa { return L("In pausa finché non torna la corrente.") }
        if let f = fine { return L("Sveglio fino alle \(f.formatted(.dateTime.hour().minute())).") }
        return v.app != nil ? L("Sveglio finché è aperta \(v.nomeApp ?? L("l’app")).") : L("Sveglio finché vuoi tu.")
    }
}
extension Custode {
    /// Fa comparire la domanda di macOS o, se si era già detto no, apre il punto giusto delle Impostazioni.
    func permetti() { if permesso == .no, let u = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation") { NSWorkspace.shared.open(u) } else { Task { await controlla(chiedi: true) } } }
}

struct PaginaRiposo: View {
    let insonne: Insonne, custode: Custode
    @State private var come = Veglia()
    var body: some View {
        Form {
            Section("Tienilo sveglio") {
                HStack(spacing: 10) {
                    Text(insonne.racconto).font(.headline).fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    if insonne.sessione != nil { if insonne.fine != nil { Button("Altri 30 minuti") { insonne.ancora(1800) } }; Button("Smetti") { insonne.basta() }.buttonStyle(.borderedProminent).tint(.brace) }
                }.padding(.vertical, 4)
                if insonne.sessione == nil { HStack(spacing: 10) { per("30 minuti", 1800); per("1 ora", 3600); per("3 ore", 10800); per("Finché vuoi", nil) }.controlSize(.large) }
                interruttore("Anche da chiuso", \.chiuso); interruttore("Anche senza corrente", \.batteria); interruttore("Con lo schermo acceso", \.schermo); interruttore("Alla fine spegnilo", \.poiSpegni)
            }
            Section("Spegnilo") {
                Toggle(isOn: Binding { custode.attivo } set: { v in custode.metti(v); if v, custode.permesso != .si { Task { await custode.controlla(chiedi: true) } } }) { Text("Se resta chiuso senza corrente"); Text("Dopo 3 minuti. Nella borsa non consuma più niente.") }
                Toggle(isOn: Binding { custode.perForza } set: { custode.perForza = $0 }) { Text("Anche con cose non salvate"); Text("Quello che non hai salvato si perde.") }
            }
        }.formStyle(.grouped).onAppear { if let v = insonne.sessione { come = v } }
    }
    private func per(_ t: LocalizedStringKey, _ s: Double?) -> some View { Button { var v = come; v.restano = s; v.tutti = nil; v.app = nil; v.nomeApp = nil; insonne.metti(v) } label: { Text(t).frame(maxWidth: .infinity) } }
    /// Se è già sveglio cambia subito, senza ricominciare il conto.
    private func interruttore(_ t: LocalizedStringKey, _ k: WritableKeyPath<Veglia, Bool>) -> some View {
        Toggle(t, isOn: Binding { (insonne.sessione ?? come)[keyPath: k] } set: { n in come[keyPath: k] = n; if var v = insonne.adesso { v[keyPath: k] = n; insonne.metti(v) } })
    }
}

// MARK: Opzioni

struct PaginaOpzioni: View {
    let server: Server
    @State private var allAvvio = SMAppService.mainApp.status == .enabled
    var body: some View {
        Form {
            Section {
                Toggle(isOn: $allAvvio) { Text("Apri all’avvio del Mac"); Text("Così il telefono lo trova sempre.") }.onChange(of: allAvvio) { _, v in if !inProva { try? v ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister() } }
                Toggle(isOn: Binding { server.aloneAttivo } set: { server.aloneAttivo = $0 }) { Text("Aura attorno allo schermo"); Text("Si accende quando lo guardi dal telefono. Lì non si vede.") }
            }
            Section {
                Toggle(isOn: Binding { server.novita.cerca } set: { server.novita.cerca = $0 }) { Text("Cerca aggiornamenti"); Text("Una volta al giorno chiede a getzampino.com se c’è una versione nuova.") }
                LabeledContent { if let n = server.novita.nuova { Button("Aggiorna a Zampino \(n)") { server.stanza = .mac; server.novita.aggiorna() }.buttonStyle(.borderedProminent).tint(.brace).disabled(server.novita.lavora) } else { Text(verbatim: Novita.mia) } } label: { Text(server.novita.nuova == nil ? "Versione" : "C’è una versione nuova") }
            }
            Section {
                LabeledContent { Button("Apri GitHub") { Stella.apri() } } label: { Text("Ti piace Zampino?"); Text("Una stella su GitHub aiuta altri a trovarlo.") }
                LabeledContent("Privacy e note legali") { Button("Leggi") { let it = Bundle.main.preferredLocalizations.first == "it"; if let u = URL(string: "https://getzampino.com/\(it ? "" : "en/")privacy/") { NSWorkspace.shared.open(u) } } }
                LabeledContent { Button("Esci da Zampino") { NSApp.terminate(nil) } } label: { Text("Chiudi tutto"); Text("Il telefono non potrà più comandare questo Mac finché non riapri Zampino.") }
            }
        }.formStyle(.grouped)
    }
}

#if DEBUG
/// Per i ritratti: la finestra di prova sta dietro a tutte, ma si disegna come se fosse quella davanti.
enum Ritratto {
    static func viva() {
        let si: @convention(block) (AnyObject) -> Bool = { _ in true }
        for n in ["_hasActiveAppearance", "_hasActiveControls", "_hasKeyAppearance", "hasKeyAppearance", "hasMainAppearance"] { if let m = class_getInstanceMethod(NSWindow.self, NSSelectorFromString(n)) { method_setImplementation(m, imp_implementationWithBlock(si)) } }
    }
}
#endif
