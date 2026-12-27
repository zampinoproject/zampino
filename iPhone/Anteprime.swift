#if DEBUG
import SwiftUI

private struct Prova: View {
    @Environment(\.verticalSizeClass) private var altezza
    @State private var m = Modello.finto
    @Namespace private var spazio
    var body: some View {
        let largo = altezza == .compact
        TabView(selection: .constant(Pagina.plancia)) {
            ForEach(Pagina.tutte, id: \.self) { p in Tab(p.nome, systemImage: p.simbolo, value: p) { Group { if p == .plancia { Plancia(m: m, spazio: spazio) } else { Color.black } }.strettaPerRotaia(largo, largo, m.tinta) } }
        }.tint(m.tinta.mix(with: .white, by: 0.35)).overlay { if largo { Rotaia(m: m, raccolta: false) } }.preferredColorScheme(.dark)
    }
}

#Preview("In piedi") { Prova() }
#Preview("Di lato", traits: .landscapeLeft) { Prova() }
#Preview("Tutte") { Tutte(m: .finto).preferredColorScheme(.dark) }
#Preview("Tutte di lato", traits: .landscapeLeft) { Tutte(m: .finto).preferredColorScheme(.dark) }
#Preview("Come sta") { ComeSta(m: .finto).preferredColorScheme(.dark) }
#Preview("Come sta di lato", traits: .landscapeLeft) { ComeSta(m: .finto).preferredColorScheme(.dark) }
#Preview("Nuova") { NuovaAzione(m: .finto) { _ in }.preferredColorScheme(.dark) }
#Preview("Modifica") { NavigationStack { SchedaTasto(m: .finto, t: Tasto.iniziali[0]) { _ in } }.preferredColorScheme(.dark) }
#endif
