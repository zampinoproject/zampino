import SwiftUI

extension Pagina {
    static let tutte: [Pagina] = [.plancia, .mac, .app, .file]
    var nome: String { switch self { case .plancia: L("Plancia"); case .mac: L("Mac"); case .app: L("App"); case .file: L("File") } }
    var simbolo: String { switch self { case .plancia: "gauge.with.dots.needle.50percent"; case .mac: "pawprint.fill"; case .app: "square.grid.2x2.fill"; case .file: "folder.fill" } }
}

/// Con l'iPhone di lato le pagine si scelgono da qui, a destra. Sulla pagina del Mac si raccoglie in un pulsante, per lasciare libero il trackpad.
struct Rotaia: View {
    /// Lo spazio che occupa, aria compresa.
    static let largo = 76.0
    @Bindable var m: Modello
    let raccolta: Bool
    @Namespace private var spazio
    var body: some View {
        let chiusa = raccolta && !m.menuPagine
        GlassEffectContainer(spacing: 0) {
            if chiusa {
                Button { apri(true) } label: { Image(systemName: "line.3.horizontal").font(.title3).frame(width: Testata.tondo, height: Testata.tondo).contentShape(.circle) }
                    .buttonStyle(.plain).glassEffect(.regular.interactive(), in: .circle).glassEffectID("menu", in: spazio)
                    .accessibilityLabel("Pagine")
            } else {
                VStack(spacing: 2) {
                    ForEach(Pagina.tutte, id: \.self) { voce($0) }
                    if raccolta {
                        Capsule().fill(.white.opacity(0.18)).frame(width: 30, height: 1).padding(.vertical, 3)
                        Button { withAnimation(.smooth(duration: 0.35)) { m.schermo.toggle(); m.menuPagine = false } } label: { etichetta(L("Schermo"), "display").foregroundStyle(m.schermo ? m.tinta.mix(with: .white, by: 0.35) : .white) }.buttonStyle(.plain).accessibilityLabel("Schermo del Mac").accessibilityAddTraits(m.schermo ? .isSelected : [])
                    }
                }
                    .padding(4).glassEffect(.regular.interactive(), in: .rect(cornerRadius: 30, style: .continuous)).glassEffectID("menu", in: spazio)
                    .accessibilityElement(children: .contain).accessibilityLabel("Pagine")
            }
        }
        .foregroundStyle(.white)
        .padding(.trailing, !raccolta ? (Self.largo - 64) / 2 : chiusa ? 0 : (Testata.tondo - 64) / 2).padding(.top, raccolta ? Testata.cima : 0)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: raccolta ? .topTrailing : .trailing)
        .ignoresSafeArea(.container, edges: .vertical).ignoresSafeArea(.keyboard)
        // Aperto e lasciato lì, si richiude da solo.
        .task(id: m.menuPagine) { if m.menuPagine { try? await Task.sleep(for: .seconds(5)); if !Task.isCancelled { apri(false) } } }
    }
    private func apri(_ si: Bool) { withAnimation(.spring(duration: 0.38, bounce: 0.22)) { m.menuPagine = si } }
    private func etichetta(_ nome: String, _ simbolo: String) -> some View {
        VStack(spacing: 3) { Image(systemName: simbolo).font(.system(size: 21)).frame(height: 25); Text(nome).font(.system(size: 10, weight: .semibold)) }.frame(width: 56, height: 62).contentShape(.rect)
    }
    private func voce(_ p: Pagina) -> some View {
        let qui = m.pagina == p
        return Button {
            if !qui { UISelectionFeedbackGenerator().selectionChanged() }
            withAnimation(.spring(duration: 0.38, bounce: 0.22)) { m.pagina = p; m.menuPagine = false }
        } label: {
            etichetta(p.nome, p.simbolo)
                .foregroundStyle(qui ? m.tinta.mix(with: .white, by: 0.35) : .white)
                .background { if qui { RoundedRectangle(cornerRadius: 26, style: .continuous).fill(.white.opacity(0.16)).matchedGeometryEffect(id: "qui", in: spazio) } }
                .contentShape(.rect)
        }
        .buttonStyle(.plain).accessibilityAddTraits(qui ? .isSelected : [])
    }
}

extension View {
    /// Di lato la barra in basso non c'è: c'è quella a destra.
    func senzaBarra(_ largo: Bool) -> some View { toolbarVisibility(largo ? .hidden : .automatic, for: .tabBar) }
    /// Il posto per la barra a destra: il contenuto si sposta, lo sfondo resta intero.
    func conRotaia(_ largo: Bool, _ posto: Bool) -> some View { senzaBarra(largo).safeAreaPadding(.trailing, posto ? Rotaia.largo : 0) }
    /// Per le pagine con il titolo in alto, che dello spazio riservato non si accorgono: si stringono davvero, sul loro sfondo.
    func strettaPerRotaia(_ largo: Bool, _ posto: Bool, _ tinta: Color) -> some View {
        senzaBarra(largo).padding(.trailing, posto ? Rotaia.largo : 0).background { Fondo(tinta: tinta).ignoresSafeArea() }
    }
}
