import SwiftUI

/// Sveglio o spento: tenerlo acceso quanto serve, spegnerlo adesso, o farlo spegnere da solo quando resta chiuso.
struct Spegnimento: View {
    let m: Modello
    @State private var sicuro = false
    @State private var alto = 560.0
    @Environment(\.dismiss) private var chiudi
    @Environment(\.verticalSizeClass) private var altezza
    private var pronto: Bool { m.salute?.spegnibile ?? true }
    private var largo: Bool { altezza == .compact }
    private var sotto: String {
        if m.spegnendo { return L("Chiudo le app, poi si spegne.") }
        guard let v = m.veglia else { return L("Adesso si addormenta da solo, come sempre.") }
        return v.pausa ? L("In pausa finché non torna la corrente.") : L("Lo sto tenendo sveglio io.")
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(m.spegnendo ? "Buonanotte" : "Sveglio o spento").font(.system(size: 34, weight: .heavy, design: .rounded)).lineLimit(1).minimumScaleFactor(0.7).contentTransition(.opacity).accessibilityAddTraits(.isHeader)
                        Text(m.giaSveglio && m.veglia == nil && !m.spegnendo ? L("Adesso non si addormenta mai.") : sotto).font(.subheadline).foregroundStyle(.white.opacity(0.7))
                    }
                    Spacer(minLength: 12)
                    Ics { chiudi() }
                }.padding(.bottom, 4)
                if largo { HStack(alignment: .top, spacing: 14) { TieniSveglio(m: m); VStack(spacing: 14) { spegni; DaChiuso(m: m) } } } else { TieniSveglio(m: m); DaChiuso(m: m); spegni }
            }
            .foregroundStyle(.white).padding(.horizontal, 20).padding(.top, 22).padding(.bottom, 8)
            .frame(maxWidth: largo ? .infinity : 560).frame(maxWidth: .infinity)
            .onGeometryChange(for: Double.self) { $0.size.height } action: { alto = $0 }
        }
        .scrollBounceBehavior(.basedOnSize).scrollIndicators(.hidden)
        .presentationDetents(largo ? [.large] : [.height(alto)]).presentationDragIndicator(.hidden)
        .presentationBackground { Fondo(tinta: m.tinta) }
        .animation(.smooth(duration: 0.3), value: m.veglia)
        .confirmationDialog("Spegnere del tutto il Mac?", isPresented: $sicuro, titleVisibility: .visible) { Button("Spegni", role: .destructive) { m.spegniMac() } } message: { Text(m.salute?.perForza == true ? "Le app si chiudono e quello che non hai salvato si perde. Per riaccenderlo devi andare al Mac." : "Le app si chiudono. Per riaccenderlo devi andare al Mac.") }
        .alert("\(m.restano.first ?? "") ha qualcosa da salvare", isPresented: Binding { !m.restano.isEmpty } set: { if !$0 { m.restano = [] } }) {
            Button("Spegni comunque", role: .destructive) { m.spegniMac(comunque: true) }
            Button("Lascialo acceso", role: .cancel) {}
        } message: { Text("Se lo spegni adesso, quello che non è salvato si perde.") }
    }
    private var spegni: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button { sicuro = true } label: {
                HStack(spacing: 10) { if m.spegnendo { ProgressView().tint(.white) } else { Image(systemName: "power") }; Text(m.spegnendo ? "Si sta spegnendo…" : "Spegni adesso") }.font(.headline).frame(maxWidth: .infinity).frame(height: 44)
            }
            .buttonStyle(.glassProminent).tint(Color(red: 0.8, green: 0.22, blue: 0.16)).disabled(m.spegnendo || !pronto)
            if !pronto { Text("Prima serve un sì sul Mac, una volta sola: zampa in alto, “Permetti a Zampino di spegnere il Mac”.").font(.footnote).foregroundStyle(.white.opacity(0.75)).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4) }
        }
    }
}

/// Si sceglie quanto e parte subito. Le quattro scelte sotto valgono sia prima sia mentre è già sveglio.
struct TieniSveglio: View {
    let m: Modello
    @AppStorage("vegliaChiuso") private var chiuso = true
    @AppStorage("vegliaBatteria") private var batteria = true
    @AppStorage("vegliaSchermo") private var schermo = false
    /// Non si ricorda: vale per una volta sola, se no un giorno il Mac si spegnerebbe a sorpresa.
    @State private var poiSpegni = false
    @State private var scelgo = false
    @State private var ora = Date.now
    private var chiaro: Color { m.tinta.mix(with: .white, by: 0.35) }
    private var aperte: [AppMac] { m.programmi.filter { m.aperte.contains($0.id) && $0.id != "com.apple.finder" && $0.id != Modello.noi } }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Tienilo sveglio", systemImage: "cup.and.saucer.fill").font(.headline).labelStyle(Tinto(colore: chiaro))
            if let v = m.veglia { inCorso(v) } else if scelgo { fino } else { quanto }
            Grid(horizontalSpacing: 8, verticalSpacing: 8) {
                GridRow { scelta(L("Da chiuso"), "laptopcomputer", $chiuso); scelta(L("Senza corrente"), "battery.50percent", $batteria) }
                GridRow { scelta(L("Schermo acceso"), "sun.max.fill", $schermo); scelta(L("Poi spegnilo"), "power", $poiSpegni) }
            }
            if poiSpegni { Text(nota).font(.footnote).foregroundStyle(.white.opacity(0.7)).fixedSize(horizontal: false, vertical: true).transition(.opacity) }
        }
        .padding(16).carta(25).animation(.smooth(duration: 0.25), value: poiSpegni)
        .onChange(of: m.veglia, initial: true) { _, v in if let v { chiuso = v.chiuso; batteria = v.batteria; schermo = v.schermo; poiSpegni = v.poiSpegni; scelgo = false } else { poiSpegni = false } }
    }
    /// Si vede solo se alla fine deve spegnersi.
    private var nota: String { m.salute?.spegnibile == false ? L("Per spegnerlo serve un sì sul Mac: zampa in alto, “Permetti a Zampino di spegnere il Mac”.") : m.salute?.perForza == true ? L("Quello che non hai salvato si perde.") : L("Se c’è qualcosa da salvare, resta acceso.") }

    // MARK: Quanto

    /// Piccoli quadranti: più tempo, più puntini accesi attorno.
    private var quanto: some View {
        HStack(spacing: 0) {
            durata("30", L("min"), 2, 1800, L("30 minuti")); durata("1", L("ora"), 4, 3600, L("1 ora")); durata("3", L("ore"), 8, 10800, L("3 ore")); durata("∞", L("sempre"), 12, nil, L("Sempre"))
            // Il menu sta sopra, trasparente: da iOS 27 un menu si prende il vetro del suo tasto e lo allarga anche sulla scritta.
            Orologino(sotto: L("altro"), accesi: 0, tinta: m.tinta) { Image(systemName: "ellipsis") }.accessibilityHidden(true).frame(maxWidth: .infinity).overlay { SwiftUI.Menu {
                Button("Fino alle…", systemImage: "clock") { ora = .now + 3600; withAnimation(.smooth(duration: 0.3)) { scelgo = true } }
                SwiftUI.Menu("Finché è aperta…", systemImage: "app.badge") { ForEach(aperte) { a in Button { via(Veglia(app: a.id, nomeApp: a.nome)) } label: { if let i = m.icone[a.id] { Label { Text(a.nome) } icon: { Image(uiImage: i) } } else { Text(a.nome) } } } }
                Button("8 ore", systemImage: "moon.stars") { via(Veglia(restano: 8 * 3600)) }
            } label: { Color.clear.contentShape(.rect) }.menuStyle(.button).buttonStyle(.plain).accessibilityLabel("Altro") }
        }
    }
    private func durata(_ n: String, _ sotto: String, _ accesi: Double, _ s: Double?, _ voce: String) -> some View {
        Button { via(Veglia(restano: s)) } label: { Text(n) }.buttonStyle(Quadrante(sotto: sotto, accesi: accesi, tinta: m.tinta)).frame(maxWidth: .infinity).accessibilityLabel(voce)
    }
    private var fino: some View {
        HStack(spacing: 10) {
            DatePicker("Fino alle", selection: $ora, displayedComponents: .hourAndMinute).font(.subheadline.weight(.semibold)).tint(chiaro)
            Button("Via") { var f = ora; if f <= .now { f = Calendar.current.date(byAdding: .day, value: 1, to: f) ?? f }; via(Veglia(restano: f.timeIntervalSinceNow)) }.font(.subheadline.weight(.semibold)).buttonStyle(.glassProminent).tint(m.tinta)
            Button { withAnimation(.smooth(duration: 0.3)) { scelgo = false } } label: { Image(systemName: "xmark").font(.footnote.weight(.bold)).frame(width: 32, height: 44).contentShape(.rect) }.buttonStyle(.plain).foregroundStyle(.white.opacity(0.7)).accessibilityLabel("Lascia stare")
        }
    }

    // MARK: Mentre è sveglio

    private func inCorso(_ v: Veglia) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 0) {
                    if let f = m.vegliaFine, f > .now {
                        Text(timerInterval: .now...f, countsDown: true).font(.system(size: 32, weight: .heavy, design: .rounded)).monospacedDigit().lineLimit(1)
                        Text(v.poiSpegni ? "si spegne alle \(f.formatted(.dateTime.hour().minute()))" : "fino alle \(f.formatted(.dateTime.hour().minute()))").font(.footnote).foregroundStyle(.white.opacity(0.7))
                    } else { Text(v.app == nil ? "Finché vuoi tu" : "Finché è aperta \(v.nomeApp ?? L("l’app"))").font(.system(size: 22, weight: .heavy, design: .rounded)).lineLimit(2).minimumScaleFactor(0.8) }
                }
                Spacer(minLength: 4)
                if m.vegliaFine != nil { tasto("+30", L("min"), L("Altri 30 minuti")) { var n = v; n.restano = max(0, m.vegliaFine?.timeIntervalSinceNow ?? 0) + 1800; m.manda(.veglia(n)) } }
                Button { UIImpactFeedbackGenerator(style: .medium).impactOccurred(); m.manda(.veglia(nil)) } label: { Image(systemName: "stop.fill") }.buttonStyle(Quadrante(sotto: L("basta"), accesi: 0, tinta: m.tinta)).accessibilityLabel("Basta")
            }
            TimelineView(.periodic(from: .now, by: 5)) { t in Puntini(quota: m.vegliaQuota(t.date), righe: 2, colore: v.pausa ? .white.opacity(0.4) : chiaro, scorre: false) }.frame(height: 18).accessibilityHidden(true)
        }
    }
    private func tasto(_ t: String, _ sotto: String, _ voce: String, _ fai: @escaping () -> Void) -> some View {
        Button { UIImpactFeedbackGenerator(style: .medium).impactOccurred(); fai() } label: { Text(t).font(.system(size: 16, weight: .bold, design: .rounded)) }.buttonStyle(Quadrante(sotto: sotto, accesi: 2, tinta: m.tinta)).accessibilityLabel(voce)
    }

    // MARK: Come

    private func scelta(_ t: String, _ i: String, _ v: Binding<Bool>) -> some View {
        Button { v.wrappedValue.toggle(); UISelectionFeedbackGenerator().selectionChanged(); if m.veglia != nil { riaggiusta() } } label: {
            HStack(spacing: 6) { Image(systemName: i).frame(width: 20); Text(t).lineLimit(1).fixedSize(); Spacer(minLength: 0) }
                .font(.caption.weight(.semibold)).foregroundStyle(v.wrappedValue ? .white : .white.opacity(0.6)).padding(.leading, 11).padding(.trailing, 6).frame(height: 44).frame(maxWidth: .infinity)
                .background(v.wrappedValue ? m.tinta.mix(with: .white, by: 0.12).opacity(0.75) : .white.opacity(0.06), in: .rect(cornerRadius: 14)).contentShape(.rect)
        }.buttonStyle(.plain).accessibilityAddTraits(v.wrappedValue ? .isSelected : [])
    }
    private func vestita(_ v: Veglia) -> Veglia { var v = v; v.chiuso = chiuso; v.batteria = batteria; v.schermo = schermo; v.poiSpegni = poiSpegni; return v }
    private func via(_ v: Veglia) { UIImpactFeedbackGenerator(style: .medium).impactOccurred(); m.manda(.veglia(vestita(v))) }
    private func riaggiusta() { guard var v = m.veglia else { return }; v.restano = m.vegliaFine.map { max(5, $0.timeIntervalSinceNow) }; m.manda(.veglia(vestita(v))) }
}
/// Un orologino: vetro tondo, il numero dentro e una corona di dodici puntini. Premendo si accendono tutti.
struct Orologino<Dentro: View>: View {
    let sotto: String
    let accesi: Double
    let tinta: Color
    @ViewBuilder let dentro: Dentro
    var body: some View {
        VStack(spacing: 4) {
            dentro.font(.system(size: 20, weight: .bold, design: .rounded)).lineLimit(1).frame(width: 40, height: 40)
                .glassEffect(.regular.tint(tinta.opacity(0.35)).interactive(), in: .circle)
                .frame(width: 56, height: 56)
                .background { Corona(accesi: accesi, colore: tinta.mix(with: .white, by: 0.35)) }
            Text(sotto).font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.75)).lineLimit(1)
        }.contentShape(.rect)
    }
}
struct Quadrante: ButtonStyle {
    let sotto: String
    let accesi: Double
    let tinta: Color
    func makeBody(configuration c: Configuration) -> some View { Orologino(sotto: sotto, accesi: c.isPressed ? 12 : accesi, tinta: tinta) { c.label }.animation(.smooth(duration: 0.25), value: c.isPressed) }
}
private struct Corona: View, Animatable {
    var accesi: Double
    let colore: Color
    var animatableData: Double { get { accesi } set { accesi = newValue } }
    var body: some View {
        Canvas { c, s in
            let raggio = min(s.width, s.height) / 2 - 2.6
            for i in 0..<12 {
                let a = Double(i) / 12 * 2 * .pi - .pi / 2, k = min(max(accesi - Double(i), 0), 1), r = 1.3 + 1.1 * k
                c.fill(Path(ellipseIn: CGRect(x: s.width / 2 + cos(a) * raggio - r, y: s.height / 2 + sin(a) * raggio - r, width: r * 2, height: r * 2)), with: .color(k > 0 ? colore.opacity(0.3 + 0.7 * k) : .white.opacity(0.25)))
            }
        }.accessibilityHidden(true)
    }
}
private struct Tinto: LabelStyle { let colore: Color; func makeBody(configuration c: Configuration) -> some View { HStack(spacing: 10) { c.icon.foregroundStyle(colore); c.title } } }

/// L'interruttore: chiuso e senza corrente per tre minuti, si spegne da solo.
struct DaChiuso: View {
    let m: Modello
    var body: some View {
        if let c = m.salute?.custode {
            Toggle(isOn: Binding { m.custode ?? (c > 0) } set: { m.metti(custode: $0) }) {
                HStack(spacing: 10) {
                    Image(systemName: "laptopcomputer").foregroundStyle(m.tinta.mix(with: .white, by: 0.35)).frame(width: 24)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Spegnilo se resta chiuso").font(.subheadline.weight(.semibold))
                        Text(c == 2 ? "Manca un sì sul Mac: zampa in alto, “Permetti a Zampino di spegnere il Mac”." : c == 1 && m.vegliaCopre ? "Aspetta: adesso lo stai tenendo sveglio." : m.salute?.perForza == true ? "Dopo 3 minuti senza corrente. Quello che non è salvato si perde." : "Dopo 3 minuti senza corrente, se non c’è niente da salvare.").font(.footnote).foregroundStyle(.white.opacity(0.7)).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }.tint(m.tinta.mix(with: .white, by: 0.15)).padding(.horizontal, 16).padding(.vertical, 12).carta(25)
        }
    }
}

extension View {
    func chiediSpegni(_ m: Modello, _ qui: Bool) -> some View {
        sheet(isPresented: Binding { m.chiediSpegni && qui } set: { if !$0, qui { m.chiediSpegni = false } }) { Spegnimento(m: m) }
    }
}
