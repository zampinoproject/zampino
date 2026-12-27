import SwiftUI

/// Come sta il Mac: una frase che lo dice subito, poi tre parti separate. Ogni riquadro è fatto uguale: icona, nome, numero, dieci puntini.
struct ComeSta: View {
    enum Parte: CaseIterable { case stato, app, pulizia; var nome: String { switch self { case .stato: L("Stato"); case .app: L("App"); case .pulizia: L("Pulizia") } } }
    let m: Modello
    @State var parte = Parte.stato
    @State private var aperta: Cosa?
    @State private var daChiudere: Peso?
    @State private var daButtare: Pulizia?
    @State private var muto = false
    @Namespace private var spazio
    @Environment(\.verticalSizeClass) private var altezza
    @Environment(\.dismiss) private var chiudi
    private var colore: Color { m.tinta.mix(with: .white, by: 0.35) }
    private var largo: Bool { altezza == .compact }

    var body: some View {
        Group {
            if largo {
                HStack(alignment: .top, spacing: 28) {
                    VStack(alignment: .leading, spacing: 16) { Ics { chiudi() }; Spacer(minLength: 0); titolo; Spacer(minLength: 0); scelta }.frame(width: 220).padding(.vertical, 18)
                    foglio
                }
            } else {
                VStack(spacing: 0) {
                    HStack(alignment: .top) { titolo; Spacer(minLength: 12); Ics { chiudi() } }.padding(.horizontal, 20).padding(.top, 22)
                    scelta.padding(.horizontal, 20).padding(.top, 18).padding(.bottom, 4)
                    foglio
                }
            }
        }
        .foregroundStyle(.white)
        .overlay(alignment: .top) { Avviso(m: m).padding(.top, 14) }
        .presentationBackground { Fondo(tinta: m.tinta) }
        .presentationDragIndicator(.hidden)
        .task { try? await Task.sleep(for: .seconds(6)); muto = true }
        .sheet(item: $aperta) { c in
            Dettaglio(m: m, cosa: c, colore: colore) { p in aperta = nil; withAnimation(.smooth(duration: 0.3)) { parte = p } }.navigationTransition(.zoom(sourceID: c, in: spazio))
        }
        .confirmationDialog("Chiudere \(daChiudere?.nome ?? "")?", isPresented: Binding { daChiudere != nil } set: { if !$0 { daChiudere = nil } }, titleVisibility: .visible, presenting: daChiudere) { p in
            Button("Chiudi \(p.nome)", role: .destructive) { m.manda(.suApp(.esci, id: p.id)) }
        } message: { _ in Text("Se c’è qualcosa da salvare, il Mac te lo chiede.") }
        .confirmationDialog(domanda, isPresented: Binding { daButtare != nil } set: { if !$0 { daButtare = nil } }, titleVisibility: .visible, presenting: daButtare) { p in
            Button(p.perSempre ? "Butta \(Dire.peso(p.byte))" : "Sposta nel Cestino", role: .destructive) { m.pulisci(p) }
        } message: { p in Text(p.perSempre ? "\(p.spiega). Non si torna indietro." : "Li ritrovi nel Cestino del Mac finché non lo svuoti.") }
    }
    private var domanda: String { daButtare.map { $0.id == "cestino" ? L("Svuotare il Cestino?") : $0.perSempre ? L("Buttare “\($0.nome)”?") : L("Spostare i vecchi download?") } ?? "" }

    private var scelta: some View {
        Picker("Cosa guardare", selection: $parte.animation(.smooth(duration: 0.3))) { ForEach(Parte.allCases, id: \.self) { Text($0.nome).tag($0) } }.pickerStyle(.segmented).controlSize(.large)
    }

    // MARK: La frase

    /// Sempre una riga e una riga: quello che c'è sotto non deve saltare quando cambia.
    private var titolo: some View {
        let (f, sotto) = m.verdetto
        return VStack(alignment: .leading, spacing: 4) {
            Text(f).font(.system(size: 34, weight: .heavy, design: .rounded)).lineLimit(1).minimumScaleFactor(0.6).contentTransition(.opacity).accessibilityAddTraits(.isHeader)
            Text(sotto).font(.subheadline).foregroundStyle(.white.opacity(0.7)).lineLimit(largo ? 3 : 1).minimumScaleFactor(0.8)
        }.accessibilityElement(children: .combine)
    }
    // MARK: Le tre parti

    private var foglio: some View {
        ScrollView {
            Group {
                if let s = m.salute {
                    switch parte {
                    case .stato: stato(s)
                    case .app: app(s)
                    case .pulizia: pulizia
                    }
                } else if muto {
                    Text("Il Mac non risponde. Controlla che sul Mac ci sia l’ultima versione di Zampino.").foregroundStyle(.white.opacity(0.7)).frame(maxWidth: .infinity, alignment: .leading)
                } else { ProgressView().controlSize(.large).tint(.white).frame(maxWidth: .infinity).padding(.top, 80) }
            }
            .padding(.horizontal, largo ? 0 : 20).padding(.top, largo ? 18 : 14).padding(.bottom, 24)
        }
        .scrollIndicators(.hidden).scrollBounceBehavior(.basedOnSize).id(parte)
    }

    private func stato(_ s: Salute) -> some View {
        VStack(spacing: 12) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: largo ? 3 : 2), spacing: 12) {
                ForEach(Cosa.allCases) { c in
                    if let f = c.faccia(s) {
                        Button { aperta = c } label: { Riquadro(f: f, colore: colore, alto: largo ? 132 : 150) }.buttonStyle(.plain)
                            .glassEffect(f.allarme.map { .regular.tint($0.colore.opacity(0.24)).interactive() } ?? .regular.interactive(), in: .rect(cornerRadius: 26))
                            .matchedTransitionSource(id: c, in: spazio)
                            .accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton).accessibilityLabel(f.nome).accessibilityValue("\(f.numero), \(f.sotto)").accessibilityHint("Mostra i dettagli")
                    }
                }
            }
            HStack(spacing: 8) {
                Image(systemName: "wifi").foregroundStyle(colore).frame(width: 22); Text("Rete").fontWeight(.semibold)
                Spacer()
                Text("\(Image(systemName: "arrow.down")) \(Dire.peso(Int64(s.giu)))/s").accessibilityLabel("Riceve \(Dire.peso(Int64(s.giu))) al secondo")
                Text("\(Image(systemName: "arrow.up")) \(Dire.peso(Int64(s.su)))/s").padding(.leading, 8).accessibilityLabel("Manda \(Dire.peso(Int64(s.su))) al secondo")
            }.font(.subheadline).monospacedDigit().contentTransition(.numericText()).padding(.horizontal, 16).frame(height: 50).carta(25)
            DaChiuso(m: m)
        }
    }

    private func app(_ s: Salute) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(s.cpu - s.pesi.reduce(0) { $0 + $1.cpu } > 0.3 ? "Adesso lavora macOS, dietro le quinte." : "Le app aperte, la più pesante in cima.").font(.subheadline).foregroundStyle(.white.opacity(0.7)).frame(minHeight: 24).padding(.leading, 4)
            elenco(s)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
    private func elenco(_ s: Salute) -> some View {
        colonne {
            ForEach(s.pesi) { p in
                HStack(spacing: 12) {
                    if let i = m.icone[p.id] { Image(uiImage: i).resizable().frame(width: 44, height: 44) } else { Image(systemName: "app.fill").font(.system(size: 32)).frame(width: 44, height: 44).foregroundStyle(.white.opacity(0.4)) }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(p.nome).font(.body.weight(.semibold)).lineLimit(1)
                        Text("Memoria \(Dire.memoria(p.memoria)), CPU \(Dire.percento(p.cpu))").font(.footnote).foregroundStyle(.white.opacity(0.7)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.8)
                    }
                    Spacer(minLength: 0)
                    if p.id != "com.apple.finder", p.id != Modello.noi { Button("Chiudi") { daChiudere = p }.buttonStyle(.glass).accessibilityLabel("Chiudi \(p.nome)") }
                }.padding(.leading, 12).padding(.trailing, 14).frame(height: 72).carta(24)
            }
        }
    }

    @ViewBuilder private var pulizia: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch m.pulizie {
            case .cerco: HStack(spacing: 12) { ProgressView().tint(.white); Text("Guardo cosa si può buttare…").foregroundStyle(.white.opacity(0.7)) }.padding(.top, 10)
            case .vietate: Text("Per guardare cosa si può buttare, sul Mac apri Zampino e attiva “Aprire i file dall’iPhone”. Si fa una volta sola.").foregroundStyle(.white.opacity(0.7)).padding(.top, 10)
            case .ecco(let v):
                Group {
                    if let e = m.esito, !e.isEmpty { Label(e, systemImage: "sparkles").fontWeight(.semibold) } else { Text(v.isEmpty ? "Niente da buttare: è già pulito." : "In tutto \(Dire.peso(v.reduce(0) { $0 + $1.byte })). Decidi tu cosa buttare.").foregroundStyle(.white.opacity(0.7)) }
                }.font(.subheadline).frame(minHeight: 24).padding(.leading, 4).transition(.opacity)
                colonne {
                    ForEach(v) { p in
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 8) { Image(systemName: p.simbolo).foregroundStyle(colore).frame(width: 22); Text(p.nome).fontWeight(.semibold).lineLimit(1) }.font(.subheadline)
                            HStack(spacing: 8) {
                                Text(Dire.peso(p.byte)).font(.system(.title, design: .rounded, weight: .heavy)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
                                Spacer(minLength: 0)
                                if m.pulendo == p.id { ProgressView().tint(.white).frame(width: 70, height: 34) } else { Button(p.id == "cestino" ? "Svuota" : p.perSempre ? "Butta" : "Sposta") { daButtare = p }.buttonStyle(.glass).fixedSize().disabled(m.pulendo != nil).accessibilityLabel("\(p.nome): \(p.perSempre ? L("butta") : L("sposta nel Cestino"))") }
                            }
                            Text(p.spiega).font(.footnote).foregroundStyle(.white.opacity(0.7)).lineLimit(largo ? 1 : 2).minimumScaleFactor(0.75)
                        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).carta(26)
                    }
                }
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
    private func colonne<V: View>(@ViewBuilder _ v: () -> V) -> some View { LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: largo ? 2 : 1), spacing: 12, content: v) }
}

extension Modello {
    static let bene = L("Sta benone")
    /// Quello che conta di più, per primo.
    var verdetto: (String, String) {
        guard stato == .collegato else { return (L("L’ho perso"), L("Aspetto che il Mac torni")) }
        guard let s = salute else { return (L("Come sta?"), L("Lo guardo un attimo…")) }
        let b = s.batteria, sola = b.map { !$0.corrente } ?? false, libero = Double(s.discoLibero) / Double(max(s.disco, 1))
        let ultimi = storia.suffix(6).map(\.x), sforzo = ultimi.reduce(0, +) / Double(max(ultimi.count, 1))
        if let b, sola, b.livello <= 0.1 { return (L("Ha fame"), L("Batteria al \(Dire.percento(b.livello)): attaccalo alla corrente")) }
        if Caldo(s) >= .scotta {
            // Se c'è un'app che da sola fa sudare tutto il Mac, si dice chi è.
            let chi = s.pesi.first { $0.cpu > 0.2 && $0.id != Modello.noi }?.nome
            return (Caldo(s) == .bolle ? L("Bolle") : L("Scotta"), [s.gradi.map { L("Dentro è a \(Int($0.rounded()))°") } ?? L("Rallenta per raffreddarsi"), chi.map { L("colpa di \($0)") } ?? L("fagli prendere aria")].joined(separator: ": "))
        }
        if libero < 0.05 { return (L("Sta scoppiando"), L("Restano \(Dire.peso(s.discoLibero)): guarda in Pulizia")) }
        if s.pressione >= 4 { return (L("Ha il fiato corto"), L("Memoria finita: chiudi qualche app")) }
        if sforzo > 0.85, ultimi.count >= 6 { return (L("Sta sudando"), L("Il processore è a tutta da un po’")) }
        if let b, sola, b.livello <= 0.2 { return (L("Ha quasi fame"), L("Batteria al \(Dire.percento(b.livello))\(b.minuti.map { L(", ancora \(Dire.tempo($0))") } ?? "")")) }
        if libero < 0.1 { return (L("È quasi pieno"), L("Restano \(Dire.peso(s.discoLibero)): guarda in Pulizia")) }
        if s.pressione >= 2 { return (L("Ha il fiatone"), L("La memoria comincia a stare stretta")) }
        if case .ecco(let p) = pulizie, p.reduce(0, { $0 + $1.byte }) > 5_000_000_000 { return (L("Vuole una pulita"), L("\(Dire.peso(p.reduce(0) { $0 + $1.byte })) da buttare: guarda in Pulizia")) }
        return (Self.bene, [s.chip, L("acceso da \(Dire.tempo(Int(s.acceso / 60)))")].filter { !$0.isEmpty }.joined(separator: ", "))
    }
}

/// Lo stato in una riga, per la plancia: quattro cose, un numero ciascuna.
struct Cruscotto: View {
    let m: Modello, colore: Color
    var body: some View {
        HStack(spacing: 6) { ForEach(cose) { c in quadrante(c, m.salute.flatMap(c.faccia)) } }
            .padding(.horizontal, 12).padding(.vertical, 13).frame(maxWidth: .infinity).contentShape(.rect(cornerRadius: 28))
    }
    /// Senza batteria (un Mac da scrivania) al suo posto c'è il processore.
    private var cose: [Cosa] { [m.salute != nil && m.salute?.batteria == nil ? .cpu : .batteria, .calore, .memoria, .spazio] }
    private func quadrante(_ c: Cosa, _ f: Occhiata?) -> some View {
        VStack(spacing: 4) {
            Image(systemName: f?.simbolo ?? "circle.dotted").font(.subheadline.weight(.semibold)).foregroundStyle(f?.allarme?.colore ?? colore).frame(height: 20)
            Text(f?.numero ?? "–").font(.system(size: 20, weight: .heavy, design: .rounded)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6).contentTransition(.numericText())
            Text(c.nome).font(.caption).foregroundStyle(.white.opacity(0.7)).lineLimit(1).minimumScaleFactor(0.8)
        }.frame(maxWidth: .infinity).accessibilityElement(children: .ignore).accessibilityLabel(c.nome).accessibilityValue(f.map { "\($0.numero), \($0.sotto)" } ?? "Un attimo")
    }
}

struct Ics: View {
    let fai: () -> Void
    var body: some View {
        Button(action: fai) { Image(systemName: "xmark").font(.headline).frame(width: 44, height: 44).contentShape(.circle) }
            .buttonStyle(.plain).glassEffect(.regular.interactive(), in: .circle).accessibilityLabel("Chiudi")
    }
}

extension View {
    /// Il fondo di quello che si legge soltanto; il vetro resta a quello che si tocca.
    func carta(_ r: Double) -> some View { background(.white.opacity(0.07), in: .rect(cornerRadius: r)) }
}

// MARK: I riquadri

private enum Allarme {
    case attento, grave
    var colore: Color { self == .grave ? Color(red: 1, green: 0.42, blue: 0.38) : Color(red: 1, green: 0.78, blue: 0.3) }
    var simbolo: String { self == .grave ? "exclamationmark.triangle.fill" : "exclamationmark.circle.fill" }
}

/// Quello che si vede di ogni cosa a prima vista. I puntini dicono sempre la stessa cosa del numero.
private struct Occhiata { var simbolo: String, nome: String, numero: String, sotto: String, quota: Double, puntini = 10, allarme: Allarme?, scorre = false }

/// Quanto è caldo, detto come lo sentono le mani: i gradi sono quelli dentro, il guscio ne ha di meno.
private enum Caldo: Int, Comparable {
    case fresco, tiepido, caldo, scotta, bolle
    static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
    init(_ s: Salute) {
        let macOS: Caldo = s.calore >= 3 ? .bolle : s.calore == 2 ? .scotta : s.calore == 1 ? .caldo : .fresco
        let g = s.gradi ?? 0
        self = max(macOS, g >= 85 ? .bolle : g >= 65 ? .scotta : g >= 52 ? .caldo : g >= 42 ? .tiepido : .fresco)
    }
    var nome: String { [L("Fresco"), L("Tiepido"), L("Caldo"), L("Scotta"), L("Bollente")][rawValue] }
    var consiglio: String { [L("Tutto normale"), L("Tutto normale"), L("Si dà da fare"), L("Fagli prendere aria"), L("Fallo riposare")][rawValue] }
}

private enum Cosa: String, CaseIterable, Identifiable {
    case batteria, spazio, memoria, calore, cpu, gpu
    var id: String { rawValue }
    var nome: String { switch self { case .batteria: L("Batteria"); case .spazio: L("Spazio"); case .memoria: L("Memoria"); case .calore: L("Calore"); case .cpu: "CPU"; case .gpu: "GPU" } }
    func faccia(_ s: Salute) -> Occhiata? {
        switch self {
        case .batteria:
            guard let b = s.batteria else { return nil }
            let l = b.livello, basso = !b.corrente && l <= 0.2
            return Occhiata(simbolo: b.carica ? "battery.100percent.bolt" : l < 0.13 ? "battery.0percent" : l < 0.38 ? "battery.25percent" : l < 0.63 ? "battery.50percent" : l < 0.88 ? "battery.75percent" : "battery.100percent", nome: L("Batteria"), numero: Dire.percento(l),
                          sotto: b.carica ? b.minuti.map { L("Piena tra \(Dire.tempo($0))") } ?? L("In carica") : b.corrente ? L("Attaccato") : b.minuti.map { L("Ancora \(Dire.tempo($0))") } ?? L("Senza corrente"), quota: l, allarme: basso ? l <= 0.1 ? .grave : .attento : nil, scorre: b.carica)
        case .spazio:
            let q = Double(s.discoLibero) / Double(max(s.disco, 1))
            return Occhiata(simbolo: "internaldrive.fill", nome: L("Spazio"), numero: Dire.peso(s.discoLibero), sotto: L("Liberi su \(Dire.peso(s.disco))"), quota: q, allarme: q < 0.05 ? .grave : q < 0.1 ? .attento : nil)
        case .memoria:
            let q = Double(s.memoria) / Double(max(s.memoriaTutta, 1))
            return Occhiata(simbolo: "memorychip.fill", nome: L("Memoria"), numero: Dire.percento(q), sotto: s.pressione >= 4 ? L("Agli sgoccioli") : s.pressione >= 2 ? L("Comincia a stringere") : L("Ci sta comodo"), quota: q, allarme: s.pressione >= 4 ? .grave : s.pressione >= 2 ? .attento : nil)
        case .calore:
            let c = Caldo(s), a: Allarme? = c == .bolle ? .grave : c == .scotta ? .attento : nil, t = "thermometer." + (c <= .tiepido ? "low" : c == .caldo ? "medium" : "high")
            guard let g = s.gradi else { return Occhiata(simbolo: t, nome: L("Calore"), numero: c.nome, sotto: c.consiglio, quota: Double(c.rawValue + 1) / 5, puntini: 5, allarme: a) }
            return Occhiata(simbolo: t, nome: L("Calore"), numero: "\(Int(g.rounded()))°", sotto: c.nome, quota: (g - 30) / 70, allarme: a)
        case .cpu: return Occhiata(simbolo: "cpu.fill", nome: L("CPU"), numero: Dire.percento(s.cpu), sotto: Dire.fatica(s.cpu), quota: s.cpu, allarme: nil)
        case .gpu: return s.gpu.map { Occhiata(simbolo: "cube.fill", nome: L("GPU"), numero: Dire.percento($0), sotto: Dire.fatica($0), quota: $0, allarme: nil) }
        }
    }
}

private struct Riquadro: View {
    let f: Occhiata, colore: Color, alto: Double
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: f.simbolo).foregroundStyle(f.allarme?.colore ?? colore).frame(width: 24)
                Text(f.nome).fontWeight(.semibold)
                Spacer(minLength: 0)
                if let a = f.allarme { Image(systemName: a.simbolo).foregroundStyle(a.colore) }
            }.font(.subheadline)
            Spacer(minLength: 4)
            Text(f.numero).font(.system(size: 32, weight: .heavy, design: .rounded)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6).contentTransition(.numericText())
            Text(f.sotto).font(.footnote).foregroundStyle(.white.opacity(0.7)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.8)
            Puntini(quota: f.quota, righe: 1, colonne: f.puntini, colore: f.allarme?.colore ?? colore, scorre: f.scorre, grandi: true).padding(.top, 12)
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).frame(height: alto).contentShape(.rect(cornerRadius: 26))
    }
}

/// Un riquadro visto da vicino: qui stanno i numeri per chi è curioso.
private struct Dettaglio: View {
    let m: Modello, cosa: Cosa, colore: Color, vai: (ComeSta.Parte) -> Void
    @Environment(\.dismiss) private var chiudi
    var body: some View {
        ScrollView {
            if let s = m.salute, let f = cosa.faccia(s) {
                VStack(alignment: .leading, spacing: 22) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 8) { Image(systemName: f.simbolo).foregroundStyle(f.allarme?.colore ?? colore); Text(f.nome) }.font(.headline)
                            Text(f.numero).font(.system(size: 40, weight: .heavy, design: .rounded)).monospacedDigit().contentTransition(.numericText())
                        }
                        Spacer()
                        Ics { chiudi() }
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        switch cosa {
                        case .cpu: Storia(valori: m.storia.map(\.x), colore: colore)
                        case .gpu: Storia(valori: m.storia.map(\.y), colore: colore)
                        case .calore: Puntini(quota: f.quota, righe: 4, colonne: f.puntini == 10 ? nil : f.puntini, colore: f.allarme?.colore ?? colore)
                        default: Puntini(quota: f.quota, righe: 4, colore: f.allarme?.colore ?? colore, scorre: f.scorre)
                        }
                        if cosa == .calore, s.gradi != nil { Text("Tutti accesi vuol dire 100 gradi").font(.footnote).foregroundStyle(.white.opacity(0.7)) }
                        if cosa == .cpu || cosa == .gpu { Text("L’ultimo mezzo minuto, adesso è a destra").font(.footnote).foregroundStyle(.white.opacity(0.7)) }
                    }
                    VStack(spacing: 0) {
                        ForEach(righe(s), id: \.0) { r in
                            HStack { Text(r.0).foregroundStyle(.white.opacity(0.7)); Spacer(); Text(r.1).fontWeight(.semibold).monospacedDigit().multilineTextAlignment(.trailing) }.padding(.vertical, 11).accessibilityElement(children: .combine)
                            if r.0 != righe(s).last?.0 { Divider() }
                        }
                    }
                    if cosa == .spazio { Button("Guarda cosa buttare") { vai(.pulizia) }.buttonStyle(.glass).controlSize(.large).frame(maxWidth: .infinity) }
                    if cosa == .memoria || cosa == .cpu || cosa == .calore { Button("Guarda chi pesa di più") { vai(.app) }.buttonStyle(.glass).controlSize(.large).frame(maxWidth: .infinity) }
                }.padding(24)
            }
        }
        .scrollBounceBehavior(.basedOnSize).scrollIndicators(.hidden).foregroundStyle(.white)
        .presentationDetents([.medium, .large]).presentationDragIndicator(.visible).presentationBackground { Fondo(tinta: m.tinta) }
    }
    private func righe(_ s: Salute) -> [(String, String)] {
        switch cosa {
        case .batteria:
            guard let b = s.batteria else { return [] }
            return [b.minuti.map { (b.carica ? L("Piena tra") : L("Dura ancora"), Dire.tempo($0)) }, b.salute.map { (L("Salute"), Dire.percento($0)) }, b.cicli.map { (L("Cicli di carica"), "\($0)") }, b.watt.map { (b.carica ? L("Sta prendendo") : L("Sta consumando"), "\($0.formatted(.number.precision(.fractionLength(0...1)))) W") }].compactMap { $0 }
        case .spazio: return [(L("Liberi"), Dire.peso(s.discoLibero)), (L("Occupati"), Dire.peso(s.disco - s.discoLibero)), (L("In tutto"), Dire.peso(s.disco))]
        case .memoria: return [(L("In uso"), Dire.memoria(s.memoria)), (L("In tutto"), Dire.memoria(s.memoriaTutta))]
        case .calore: return [(L("Adesso"), Caldo(s).consiglio), s.punta.map { (L("Punto più caldo"), "\(Int($0.rounded()))°") }, s.batteria?.gradi.map { (L("Batteria"), "\(Int($0.rounded()))°") }, (L("Rallenta per il caldo"), s.calore >= 2 ? L("Sì") : L("No"))].compactMap { $0 }
        case .cpu: return [(L("Adesso"), Dire.fatica(s.cpu)), ("Chip", s.chip), (L("Nuclei"), "\(s.nuclei.count)")]
        case .gpu: return [(L("Adesso"), Dire.fatica(s.gpu ?? 0)), ("Chip", s.chip)]
        }
    }
}

// MARK: Come si dicono i numeri

private enum Dire {
    static func percento(_ v: Double) -> String { "\(Int((v * 100).rounded()))%" }
    static func peso(_ b: Int64) -> String { b < 1000 ? "0 kB" : b >= 10_000_000_000 && b < 999_500_000_000 ? "\(Int((Double(b) / 1e9).rounded())) GB" : b.formatted(.byteCount(style: .file, allowedUnits: [.kb, .mb, .gb, .tb], spellsOutZero: false)) }
    static func memoria(_ b: Int64) -> String {
        let g = Double(b) / 1_073_741_824
        return g < 1 ? "\(Int(Double(b) / 1_048_576)) MB" : g.formatted(.number.precision(.fractionLength(g == g.rounded() ? 0 : 1))) + " GB"
    }
    static func tempo(_ minuti: Int) -> String {
        let h = minuti / 60, g = h / 24
        if g > 0 { return g == 1 ? L("un giorno") : L("\(g) giorni") }
        if h > 0 { return minuti % 60 == 0 || h > 9 ? (h == 1 ? L("un’ora") : L("\(h) ore")) : L("\(h) h e \(minuti % 60) min") }
        return L("\(max(minuti, 1)) min")
    }
    static func fatica(_ v: Double) -> String { v < 0.12 ? L("Si riposa") : v < 0.45 ? L("Lavora tranquillo") : v < 0.8 ? L("Lavora sodo") : L("A tutta") }
}

/// Quanto c'è di qualcosa: i puntini del tappeto, accesi da sinistra. L'ultimo si accende a metà, così anche l'uno per cento si vede.
struct Puntini: View, Animatable {
    var quota: Double
    let righe: Int
    var colonne: Int?
    let colore: Color
    /// In carica, una luce corre lungo i puntini accesi.
    var scorre = false
    /// Nei riquadri: dieci per riga, belli tondi, uno ogni dieci per cento.
    var grandi = false
    @Environment(\.accessibilityReduceMotion) private var fermo
    var animatableData: Double { get { quota } set { quota = newValue } }
    static let passo = 13.0
    var body: some View {
        let R = grandi ? 4.4 : 3.3, r0 = grandi ? 2.4 : 1.6
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !scorre || fermo)) { t in
            Canvas { c, s in
                let fila = grandi ? 10 : max(Int((s.width + 6) / Self.passo), 1), n = colonne ?? fila, passo = min((s.width - 2 * R) / Double(max(fila - 1, 1)), grandi ? 18 : 99), accesi = min(max(quota, 0), 1) * Double(n * righe)
                let onda = scorre && !fermo ? t.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 2.2) / 2.2 * 1.3 * Double(n) : -99
                for i in 0..<n { for j in 0..<righe {
                    let k = min(max(accesi - Double(i * righe + (righe - 1 - j)), 0), 1), luce = max(0, 1 - abs(Double(i) - onda) / (grandi ? 1.6 : 3)) * k, r = r0 + (R - r0) * k
                    let p = CGPoint(x: R + Double(i) * passo, y: R + Double(j) * Self.passo)
                    c.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)), with: .color(k > 0 ? colore.mix(with: .white, by: 0.7 * luce).opacity(0.3 + 0.7 * k) : .white.opacity(0.22)))
                } }
            }
        }.frame(height: Double(righe - 1) * Self.passo + 2 * R)
    }
}

/// Gli ultimi momenti, una colonna di puntini ciascuno: adesso è a destra, più chiaro.
private struct Storia: View {
    let valori: [Double], colore: Color
    private let righe = 7
    var body: some View {
        Canvas { c, s in
            let n = 20, passo = min((s.width - 7) / Double(n - 1), 26), v = Array(valori.suffix(n))
            for i in 0..<n {
                let q = i - (n - v.count), x = q >= 0 ? min(max(v[q], 0), 1) * Double(righe) : 0, ora = i == n - 1
                for j in 0..<righe {
                    // Il primo in basso resta sempre un po' acceso: "ho guardato, non faceva niente".
                    let k = q < 0 ? 0 : max(min(max(x - Double(righe - 1 - j), 0), 1), j == righe - 1 ? 0.35 : 0), r = 1.6 + 1.7 * k
                    c.fill(Path(ellipseIn: CGRect(x: 3.5 + Double(i) * passo - r, y: 3.5 + Double(j) * Puntini.passo - r, width: r * 2, height: r * 2)), with: .color(k > 0 ? (ora ? colore.mix(with: .white, by: 0.6) : colore).opacity(0.25 + 0.75 * k) : .white.opacity(0.16)))
                }
            }
        }.frame(height: Double(righe - 1) * Puntini.passo + 7)
    }
}
