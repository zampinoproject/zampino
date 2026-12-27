import SwiftUI
import UIKit

/// Un'azione: una faccia e i comandi da mandare al Mac.
struct Tasto: Codable, Identifiable, Equatable {
    var id = UUID()
    var nome: String
    var simbolo = "pawprint.fill"
    /// Al posto del simbolo, la scorciatoia scritta in grande.
    var segno: String?
    var colore = 0
    var cosa: [Comando]

    init(_ nome: String, _ simbolo: String, _ colore: Int, _ cosa: Comando...) { self.nome = nome; self.simbolo = simbolo; self.colore = colore; self.cosa = cosa }
    init(_ a: AppMac) { nome = a.nome; cosa = [.apri(a.id)] }
    init(_ v: VoceMenu, di app: String, colore c: Int = 1) {
        nome = v.nome.trimmingCharacters(in: CharacterSet(charactersIn: "….")); colore = c; cosa = [.premi(id: app, strada: v.strada, segno: v.segno)]
        let n = v.nome.lowercased()
        if let i = Self.disegni.first(where: { $0.0.contains { n.contains($0) } })?.1 { simbolo = i } else { simbolo = "filemenu.and.selection"; segno = v.segno.isEmpty ? nil : v.segno }
    }
    /// I comandi che si riconoscono dal nome prendono un disegno; gli altri mostrano la loro scorciatoia.
    private static let disegni: [([String], String)] = [
        (["incognito", "privata", "private"], "eyeglasses"), (["riapri", "reopen"], "arrow.uturn.backward.square.fill"), (["nuova scheda", "nuovo pannello", "new tab"], "plus.square.on.square.fill"), (["nuova finestra", "new window"], "macwindow.badge.plus"), (["nuova cartella", "new folder"], "folder.fill.badge.plus"),
        (["ricarica", "aggiorna", "reload", "refresh"], "arrow.clockwise"), (["indietro", "back"], "chevron.backward"), (["avanti", "forward"], "chevron.forward"), (["ingrandisci", "zoom avanti", "zoom in"], "plus.magnifyingglass"), (["riduci", "zoom indietro", "zoom out"], "minus.magnifyingglass"),
        (["cerca", "trova", "find", "search"], "magnifyingglass"), (["salva", "save"], "square.and.arrow.down.fill"), (["download", "scarica"], "arrow.down.circle.fill"), (["cronologia", "history"], "clock.arrow.circlepath"), (["preferit", "bookmark", "segnalibr"], "bookmark.fill"), (["condividi", "share"], "square.and.arrow.up.fill"),
        (["barra laterale", "sidebar"], "sidebar.left"), (["aiuto", "help"], "questionmark.circle.fill"), (["cestino", "trash"], "trash.fill"), (["duplica", "duplicate"], "plus.square.on.square"), (["nuovo messaggio", "nuova email", "new message"], "square.and.pencil"), (["apri", "open"], "folder.fill"),
    ]
    var app: String? { if case .apri(let i)? = cosa.first { i } else { nil } }

    static let colori: [(nome: String, colore: Color)] = [
        (L("Arancione"), Color(red: 0.95, green: 0.42, blue: 0.2)), (L("Grigio"), Color(red: 0.4, green: 0.42, blue: 0.48)), (L("Blu"), Color(red: 0.16, green: 0.42, blue: 0.95)), (L("Viola"), Color(red: 0.5, green: 0.3, blue: 0.9)),
        (L("Rosa"), Color(red: 0.9, green: 0.27, blue: 0.55)), (L("Verde"), Color(red: 0.13, green: 0.6, blue: 0.36)), (L("Ambra"), Color(red: 0.78, green: 0.53, blue: 0.08)), (L("Nero"), Color(red: 0.08, green: 0.08, blue: 0.1)),
    ]
    var tinta: Color { Self.colori[min(max(colore, 0), Self.colori.count - 1)].colore }

    static let simboli = ["pawprint.fill", "star.fill", "heart.fill", "bolt.fill", "flame.fill", "house.fill", "briefcase.fill", "gamecontroller.fill", "music.note", "film.fill", "camera.fill", "mic.fill", "video.fill", "envelope.fill", "bubble.left.fill", "text.quote", "globe", "cart.fill", "book.fill", "graduationcap.fill", "folder.fill", "doc.fill", "terminal.fill", "hammer.fill", "paintbrush.fill", "scissors", "calendar", "clock.fill", "bell.fill", "lock.fill", "eye.fill", "command", "moon.fill", "sun.max.fill", "cup.and.saucer.fill", "airplane"]

    static let catalogo: [(gruppo: String, tasti: [Tasto])] = [
        (L("Finestre"), [Tasto(L("Cerca sul Mac"), "magnifyingglass", 2, .azione(.spotlight)), Tasto(L("Tutte le finestre"), "rectangle.3.group.fill", 2, .azione(.missionControl)), Tasto(L("Scrivania a sinistra"), "arrow.left.square.fill", 2, .azione(.spazioSinistra)), Tasto(L("Scrivania a destra"), "arrow.right.square.fill", 2, .azione(.spazioDestra))]),
        (L("Testo"), [Tasto(L("Copia"), "doc.on.doc.fill", 1, .scorciatoia("c", [.cmd])), Tasto(L("Incolla"), "doc.on.clipboard.fill", 1, .scorciatoia("v", [.cmd])), Tasto(L("Taglia"), "scissors", 1, .scorciatoia("x", [.cmd])), Tasto(L("azione.annulla"), "arrow.uturn.backward", 1, .scorciatoia("z", [.cmd])), Tasto(L("Ripeti"), "arrow.uturn.forward", 1, .scorciatoia("z", [.cmd, .shift])), Tasto(L("Seleziona tutto"), "selection.pin.in.out", 1, .scorciatoia("a", [.cmd])), Tasto(L("Salva"), "square.and.arrow.down.fill", 1, .scorciatoia("s", [.cmd]))]),
        (L("Schermo"), [Tasto(L("Foto dello schermo"), "camera.viewfinder", 0, .foto(id: 0)), Tasto(L("Più luce"), "sun.max.fill", 6, .media(2)), Tasto(L("Meno luce"), "sun.min.fill", 6, .media(3)), Tasto(L("Spegni lo schermo"), "display", 3, .azione(.spegniSchermo)), Tasto(L("Accendi lo schermo"), "sparkles.tv.fill", 3, .azione(.sveglia))]),
        (L("Suono"), [Tasto(L("Muto"), "speaker.slash.fill", 4, .media(7)), Tasto(L("Volume giù"), "speaker.minus.fill", 4, .media(1)), Tasto(L("Volume su"), "speaker.plus.fill", 4, .media(0)), Tasto(L("Play e pausa"), "playpause.fill", 4, .media(16)), Tasto(L("Brano prima"), "backward.fill", 4, .media(18)), Tasto(L("Brano dopo"), "forward.fill", 4, .media(17))]),
        (L("Mac"), [Tasto(L("Blocca il Mac"), "lock.fill", 3, .azione(.blocca)), Tasto(L("Metti in stop"), "moon.fill", 3, .azione(.stop)), Tasto(L("Spegni il Mac"), "power", 0, .azione(.spegni))]),
    ]
    static var iniziali: [Tasto] {
        let tutti = catalogo.flatMap(\.tasti)
        return [L("Cerca sul Mac"), L("Tutte le finestre"), L("Foto dello schermo"), L("Muto"), L("Copia"), L("Incolla"), L("Blocca il Mac"), L("Metti in stop")].compactMap { n in tutti.first { $0.nome == n } }
    }
}

/// Le azioni sulla plancia e quelle che ti sei fatto tu, salvate sull'iPhone.
@Observable final class Mazzo {
    static let giusti = 8, massimi = 12
    /// Quelle in prima pagina.
    private(set) var tasti: [Tasto] = [] { didSet { salva("plancia", tasti) } }
    /// Quelle create da te: restano anche se le togli dalla plancia.
    private(set) var miei: [Tasto] = [] { didSet { salva("miei", miei) } }
    var piena: Bool { tasti.count >= Self.massimi }
    /// Se un giorno un'azione vecchia non si legge più, si perde solo lei.
    private struct Forse: Decodable { let t: Tasto?; init(from d: Decoder) throws { t = try? Tasto(from: d) } }
    private static func leggi(_ k: String) -> [Tasto]? { UserDefaults.standard.data(forKey: k).flatMap { try? JSONDecoder().decode([Forse].self, from: $0) }?.compactMap(\.t) }
    init() {
        if let v = Self.leggi("plancia") { tasti = v.map(Self.tradotto); miei = Self.leggi("miei") ?? []; return }
        // La prima volta: i tasti fatti da te nella vecchia pagina restano, i primi quattro già in vista.
        let noti = Tasto.catalogo.flatMap(\.tasti).map(\.cosa), suoi = (Self.leggi("tasti") ?? []).filter { !noti.contains($0.cosa) }
        let davanti = Array(suoi.prefix(4))
        miei = suoi; tasti = Array(Tasto.iniziali.prefix(Self.giusti - davanti.count)) + davanti
        salva("miei", miei); salva("plancia", tasti)
    }
    /// Quelli già pronti seguono la lingua dell'iPhone, anche se sono stati salvati in un'altra.
    private static func tradotto(_ t: Tasto) -> Tasto { var n = t; if let c = Tasto.catalogo.flatMap(\.tasti).first(where: { $0.cosa == t.cosa }) { n.nome = c.nome }; return n }
    private func salva(_ k: String, _ v: [Tasto]) { if let d = try? JSONEncoder().encode(v) { UserDefaults.standard.set(d, forKey: k) } }

    func crea(_ t: Tasto) { withAnimation(.spring(duration: 0.4)) { miei.append(t) } }
    func cambia(_ t: Tasto) {
        guard let i = miei.firstIndex(where: { $0.id == t.id }) else { return }
        let prima = miei[i]; miei[i] = t
        for k in tasti.indices where tasti[k].cosa == prima.cosa { var n = t; n.id = tasti[k].id; tasti[k] = n }
    }
    func elimina(_ t: Tasto) { withAnimation(.spring(duration: 0.4)) { miei.removeAll { $0.id == t.id }; tasti.removeAll { $0.cosa == t.cosa } } }

    enum Posto: Equatable { case alPosto(UUID), inFondo }
    func metti(_ nuova: Tasto, _ p: Posto = .inFondo) {
        var t = nuova; t.id = UUID()
        // La stessa azione due volte non serve: se c'è già, si sposta.
        if let c = tasti.first(where: { $0.cosa == t.cosa }) { if case .alPosto(let id) = p, id == c.id { return }; tasti.removeAll { $0.id == c.id } }
        withAnimation(.spring(duration: 0.4, bounce: 0.25)) {
            switch p {
            case .alPosto(let id): if let i = tasti.firstIndex(where: { $0.id == id }) { tasti[i] = t } else { tasti.append(t) }
            case .inFondo: tasti.append(t)
            }
        }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
    func togli(_ t: Tasto) { withAnimation(.spring(duration: 0.4)) { tasti.removeAll { $0.id == t.id } } }
    /// `meta` vuota = in fondo.
    func sposta(_ id: String?, su meta: Tasto?) -> Bool {
        guard let da = tasti.firstIndex(where: { $0.id.uuidString == id }) else { return false }
        let a = meta.flatMap { m in tasti.firstIndex { $0.id == m.id } } ?? tasti.count - 1
        guard da != a else { return false }
        withAnimation(.spring(duration: 0.4, bounce: 0.2)) { var v = tasti; let t = v.remove(at: da); v.insert(t, at: a); tasti = v }
        return true
    }
}

// MARK: Creare un’azione

struct NuovaAzione: View {
    @Bindable var m: Modello
    let salva: (Tasto) -> Void
    @Environment(\.dismiss) private var chiudi
    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink { SceltaApp(m: m) { fatto(Tasto($0)) } } label: { riga(L("Apri un’app"), L("Con la sua icona"), "square.grid.2x2.fill", 2) }
                    if !(m.menu[m.davanti.id] ?? []).isEmpty {
                        NavigationLink { VociMenu(m: m, app: m.davanti, titolo: m.davanti.nome) { fatto(Tasto($0, di: m.davanti.id)) } } label: { riga(L("Un comando di \(m.davanti.nome)"), L("Tutto quello che c’è nei suoi menu"), "filemenu.and.selection", 5) }
                    }
                }
                Section {
                    NavigationLink { SchedaTasto(m: m, t: Tasto("", "text.quote", 4, .testo("")), fine: fatto) } label: { riga(L("Un testo già pronto"), L("La mail, l’indirizzo, una firma"), "text.quote", 4) }
                    NavigationLink { SchedaTasto(m: m, t: Tasto("", "globe", 2, .sito("https://")), fine: fatto) } label: { riga(L("Un sito"), L("Si apre nel browser del Mac"), "globe", 2) }
                    NavigationLink { SchedaTasto(m: m, t: Tasto("", "command", 3, .scorciatoia("", [.cmd])), fine: fatto) } label: { riga(L("Una scorciatoia"), L("I tasti che vuoi tu, per esempio ⇧⌘N"), "command", 3) }
                }
            }
            .scrollContentBackground(.hidden).background { Fondo(tinta: m.tinta) }
            .navigationTitle("Nuova azione").toolbarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Chiudi", systemImage: "xmark") { chiudi() } } }
        }.onAppear { m.chiediMenu() }
    }
    private func fatto(_ t: Tasto) { var n = t; n.id = UUID(); salva(n); chiudi() }
    private func riga(_ t: String, _ s: String, _ i: String, _ c: Int) -> some View {
        HStack(spacing: 14) {
            Image(systemName: i).font(.body.weight(.semibold)).frame(width: 40, height: 40).background(Tasto.colori[c].colore, in: .rect(cornerRadius: 12)).foregroundStyle(.white)
            VStack(alignment: .leading, spacing: 2) { Text(t).font(.body.weight(.medium)); Text(s).font(.footnote).foregroundStyle(.secondary) }
        }.padding(.vertical, 4)
    }
}

struct SceltaApp: View {
    let m: Modello, scegli: (AppMac) -> Void
    @State private var cerca = ""
    var body: some View {
        List(m.programmi.filter { cerca.isEmpty || $0.nome.localizedStandardContains(cerca) }) { a in
            Button { scegli(a) } label: { HStack(spacing: 14) { if let i = m.icone[a.id] { Image(uiImage: i).resizable().frame(width: 38, height: 38) }; Text(a.nome); Spacer(minLength: 0) }.contentShape(.rect) }.buttonStyle(.plain)
        }.scrollContentBackground(.hidden).background { Fondo(tinta: m.tinta) }.searchable(text: $cerca, placement: .navigationBarDrawer(displayMode: .always), prompt: "Cerca un’app").navigationTitle("Quale app?").toolbarTitleDisplayMode(.inline)
    }
}

/// Tutte le voci dei menu di un'app del Mac, come le vedi lassù in alto.
struct VociMenu: View {
    let m: Modello, app: AppMac, titolo: String, usa: (VoceMenu) -> Void
    @State private var cerca = ""
    private var gruppi: [(String, [VoceMenu])] {
        var f: [(String, [VoceMenu])] = []
        for v in m.menu[app.id] ?? [] where cerca.isEmpty || v.nome.localizedStandardContains(cerca) { let s = v.strada.first ?? ""; if f.last?.0 == s { f[f.count - 1].1.append(v) } else { f.append((s, [v])) } }
        return f
    }
    var body: some View {
        List { ForEach(gruppi, id: \.0) { g in Section(g.0) { ForEach(g.1) { v in
            Button { usa(v) } label: { HStack { Text(v.nome); Spacer(minLength: 12); Text(v.segno).foregroundStyle(.secondary) }.contentShape(.rect) }.buttonStyle(.plain)
        } } } }
        .scrollContentBackground(.hidden).background { Fondo(tinta: m.tinta) }
        .overlay { if gruppi.isEmpty, !cerca.isEmpty { ContentUnavailableView.search(text: cerca) } }
        .searchable(text: $cerca, placement: .navigationBarDrawer(displayMode: .always), prompt: "Cerca un comando").navigationTitle(titolo).toolbarTitleDisplayMode(.inline)
    }
}

/// Nome, colore e simbolo; per testi, siti e scorciatoie anche cosa fanno.
struct SchedaTasto: View {
    let m: Modello
    @State var t: Tasto
    let fine: (Tasto) -> Void
    @State private var testo = ""
    @State private var invio = false
    @State private var lettera = ""
    @State private var mod: Set<Mod> = []
    private enum Tipo { case testo, sito, scorciatoia, altro }
    private var tipo: Tipo { switch t.cosa.first { case .testo: .testo; case .sito: .sito; case .scorciatoia: .scorciatoia; default: .altro } }
    private var sito: String? {
        let s = testo.trimmingCharacters(in: .whitespacesAndNewlines), c = s.contains("://") ? s : "https://" + s
        guard let u = URL(string: c), ["http", "https"].contains(u.scheme?.lowercased()), let h = u.host(), h.contains(".") || h == "localhost" else { return nil }
        return c
    }
    private var pronto: Bool { switch tipo { case .testo: !testo.isEmpty; case .sito: sito != nil; case .scorciatoia: !lettera.isEmpty; case .altro: !t.nome.isEmpty } }
    private var segno: String { [(Mod.ctrl, "⌃"), (.opt, "⌥"), (.shift, "⇧"), (.cmd, "⌘")].filter { mod.contains($0.0) }.map(\.1).joined() + lettera.uppercased() }
    var body: some View {
        Form {
            Section {
                Mattonella(m: m, t: anteprima) {}.frame(width: 96, height: 100).frame(maxWidth: .infinity)
            }.listRowBackground(Color.clear)
            switch tipo {
            case .testo: Section { TextField("Testo da scrivere", text: $testo, axis: .vertical).lineLimit(2...6); Toggle("Poi premi Invio", isOn: $invio) } footer: { Text("Finisce dove c’è il cursore sul Mac. Non metterci password.") }
            case .sito: Section { TextField("apple.com", text: $testo).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled() }
            case .scorciatoia:
                Section {
                    HStack { ForEach([(Mod.cmd, "⌘", L("Comando")), (.shift, "⇧", L("Maiuscole")), (.opt, "⌥", L("Opzione")), (.ctrl, "⌃", L("Control"))], id: \.0) { k, s, n in
                        Button { mod.formSymmetricDifference([k]) } label: { Text(s).font(.title2).frame(maxWidth: .infinity, minHeight: 34) }.buttonStyle(.glass(mod.contains(k) ? .regular.tint(t.tinta) : .regular)).accessibilityLabel(n).accessibilityAddTraits(mod.contains(k) ? .isSelected : [])
                    } }
                    TextField("Lettera o numero", text: $lettera).textInputAutocapitalization(.characters).autocorrectionDisabled().onChange(of: lettera) { _, n in if n.count > 1 { lettera = String(n.suffix(1)) } }
                }
            case .altro: EmptyView()
            }
            Section("Nome") { TextField(nomeAutomatico.isEmpty ? L("Nome") : nomeAutomatico, text: $t.nome) }
            if t.app == nil {
                Section("Colore") { HStack(spacing: 0) { ForEach(Tasto.colori.indices, id: \.self) { i in
                    Button { t.colore = i } label: { Circle().fill(Tasto.colori[i].colore).frame(width: 30, height: 30).overlay { Circle().strokeBorder(.white, lineWidth: t.colore == i ? 3 : 0.5) }.frame(maxWidth: .infinity, minHeight: 44).contentShape(.rect) }.buttonStyle(.plain).accessibilityLabel(Tasto.colori[i].nome).accessibilityAddTraits(t.colore == i ? .isSelected : [])
                } } }
                if tipo != .scorciatoia, t.segno == nil {
                    Section("Simbolo") { LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 6) { ForEach(Tasto.simboli, id: \.self) { s in
                        Button { t.simbolo = s } label: { Image(systemName: s).font(.title3).frame(maxWidth: .infinity, minHeight: 44).background(t.simbolo == s ? t.tinta : .clear, in: .rect(cornerRadius: 12)).contentShape(.rect) }.buttonStyle(.plain).accessibilityAddTraits(t.simbolo == s ? .isSelected : [])
                    } } }
                }
            }
        }
        .scrollContentBackground(.hidden).background { Fondo(tinta: m.tinta) }
        .navigationTitle(m.mazzo.miei.contains { $0.id == t.id } ? "Modifica" : "Nuova azione").toolbarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fatto", systemImage: "checkmark") { fine(anteprima) }.disabled(!pronto) } }
        .onAppear {
            switch t.cosa.first {
            case .testo(let s): testo = s; invio = t.cosa.count > 1
            case .sito(let s): testo = s == "https://" ? "" : s
            case .scorciatoia(let c, let k): lettera = c.uppercased(); mod = Set(k)
            default: break
            }
        }
    }
    private var nomeAutomatico: String {
        switch tipo {
        case .testo: String(testo.prefix(18))
        case .sito: sito.flatMap { URL(string: $0)?.host() }?.replacingOccurrences(of: "www.", with: "") ?? ""
        case .scorciatoia: lettera.isEmpty ? "" : L("Scorciatoia")
        case .altro: ""
        }
    }
    private var anteprima: Tasto {
        var n = t
        switch tipo {
        case .testo: n.cosa = [.testo(testo)] + (invio ? [.tasto(36, [])] : [])
        case .sito: n.cosa = [.sito(sito ?? "https://")]
        case .scorciatoia: n.cosa = [.scorciatoia(lettera.lowercased(), Mod.allCases.filter(mod.contains))]; n.segno = segno
        case .altro: break
        }
        if n.nome.isEmpty { n.nome = nomeAutomatico }
        return n
    }
}
