import SwiftUI

/// Quando il Mac chiede un permesso, la sua finestra arriva qui com'è là. Sta sopra a tutto, anche ai fogli aperti:
/// finché non si risponde non si tocca altro. La X la mette da parte, ma sul Mac resta lì ad aspettare.
struct Chiede: View {
    let m: Modello
    @State private var d: Domanda?
    /// Compare quando vuole lei, magari proprio sotto il dito: per un attimo non ascolta.
    @State private var pronta = false
    @Environment(\.accessibilityReduceMotion) private var fermo

    private static var finestra: UIWindow?
    static func aggiorna(_ m: Modello) {
        if m.daVedere != nil {
            guard finestra == nil, let s = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first(where: { $0.activationState != .background }) else { return }
            let f = UIWindow(windowScene: s), c = UIHostingController(rootView: Chiede(m: m).preferredColorScheme(.dark))
            c.view.backgroundColor = .clear; f.windowLevel = .alert; f.rootViewController = c; f.accessibilityViewIsModal = true; f.isHidden = false; finestra = f
        } else if let f = finestra {
            finestra = nil; f.isUserInteractionEnabled = false
            Task { try? await Task.sleep(for: .seconds(0.3)); f.isHidden = true }
        }
    }

    var body: some View {
        ZStack {
            Color.black.opacity(d == nil ? 0 : 0.55).ignoresSafeArea()
            if let d { scheda(d).id(d.id).transition(fermo ? .opacity : .scale(scale: 0.9).combined(with: .opacity)) }
        }
        .onChange(of: m.daVedere, initial: true) { prima, ora in
            withAnimation(ora == nil ? .smooth(duration: 0.22) : .spring(duration: 0.38, bounce: 0.25)) { d = ora }
        }
        .task(id: d?.id) { pronta = false; try? await Task.sleep(for: .seconds(0.6)); if !Task.isCancelled { pronta = true } }
    }

    private func scheda(_ d: Domanda) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                icona(d).frame(width: 58, height: 58)
                Spacer()
                Button { m.ignora() } label: { Image(systemName: "xmark").font(.system(size: 14, weight: .bold)).foregroundStyle(.white.opacity(0.8)).frame(width: 44, height: 44).contentShape(.circle) }
                    .buttonStyle(.plain).glassEffect(.regular.interactive(), in: .circle).accessibilityLabel("Ignora per ora")
            }
            ViewThatFits(in: .vertical) { parole(d); ScrollView { parole(d) }.scrollBounceBehavior(.basedOnSize) }
            tasti(d)
        }
        .padding(20)
        .frame(maxWidth: 340)
        .background(Color(white: 0.125), in: .rect(cornerRadius: 34, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 34, style: .continuous).strokeBorder(.white.opacity(0.16), lineWidth: 0.7) }
        .shadow(color: .black.opacity(0.5), radius: 40, y: 18)
        .padding(.horizontal, 24).padding(.vertical, 12)
        .accessibilityElement(children: .contain).accessibilityAddTraits(.isModal)
    }
    @ViewBuilder private func icona(_ d: Domanda) -> some View {
        if let a = d.app, let i = m.icone[a] { Image(uiImage: i).resizable().scaledToFit().accessibilityHidden(true) }
        else { Image(systemName: d.campi ? "lock.fill" : "exclamationmark.bubble.fill").font(.system(size: 42)).foregroundStyle(.white.opacity(0.92)).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading).accessibilityHidden(true) }
    }
    private func parole(_ d: Domanda) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: d.titolo).font(.headline)
            if !d.testo.isEmpty { Text(verbatim: d.testo).font(.subheadline).foregroundStyle(.white.opacity(0.85)) }
            if d.campi || d.dura { Text(d.campi ? "Qui c’è da scrivere: fallo sullo schermo del Mac." : "Da qui non si lascia premere: fallo sullo schermo del Mac.").font(.subheadline.weight(.medium)).foregroundStyle(m.tinta.mix(with: .white, by: 0.55)).padding(.top, 2) }
        }.foregroundStyle(.white).frame(maxWidth: .infinity, alignment: .leading)
    }
    @ViewBuilder private func tasti(_ d: Domanda) -> some View {
        if d.campi || d.dura { Button { m.domandaSulloSchermo() } label: { etichetta(Text("Vai allo schermo"), true, false) }.buttonStyle(.plain).disabled(!pronta) }
        else {
            let n = Array(d.tasti.indices), sotto = d.colonna ? n : n.sorted { ($0 == d.primo ? 0 : 1) < ($1 == d.primo ? 0 : 1) }
            if d.colonna || n.count > 2 { VStack(spacing: 9) { ForEach(sotto, id: \.self) { tasto(d, $0) } } }
            else { ViewThatFits(in: .horizontal) { HStack(spacing: 9) { ForEach(n, id: \.self) { tasto(d, $0).fixedSize(horizontal: false, vertical: true) } }; VStack(spacing: 9) { ForEach(sotto, id: \.self) { tasto(d, $0) } } } }
        }
    }
    private func tasto(_ d: Domanda, _ i: Int) -> some View {
        Button { m.rispondi(i) } label: { etichetta(Text(verbatim: d.tasti[i]).fontWeight(.medium), i == d.primo, m.rispondo == i) }
            .buttonStyle(.plain).disabled(!pronta || m.rispondo != nil).opacity(m.rispondo != nil && m.rispondo != i ? 0.5 : 1)
    }
    private func etichetta(_ t: Text, _ primo: Bool, _ gira: Bool) -> some View {
        t.font(.callout).lineLimit(1).padding(.horizontal, 12).opacity(gira ? 0 : 1)
            .overlay { if gira { ProgressView().tint(.white) } }
            .frame(maxWidth: .infinity, minHeight: 46).foregroundStyle(.white)
            .background(primo ? Color(red: 0.2, green: 0.42, blue: 0.96) : Color(white: 0.23), in: .capsule).contentShape(.capsule)
    }
}

/// Messa da parte con la X, resta in un angolo: un tocco e torna.
struct InAttesa: View {
    let m: Modello
    var body: some View {
        if m.domanda != nil, m.daVedere == nil {
            Button { m.riprendiDomanda() } label: { Label("Il Mac aspetta una risposta", systemImage: "exclamationmark.bubble.fill").font(.caption.weight(.semibold)).padding(.horizontal, 13).frame(height: 34).contentShape(.rect.inset(by: -8)) }
                .buttonStyle(.plain).foregroundStyle(.white).glassEffect(.regular.tint(m.tinta.opacity(0.5)).interactive(), in: .capsule).transition(.move(edge: .top).combined(with: .opacity))
        }
    }
}
