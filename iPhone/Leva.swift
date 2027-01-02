import SwiftUI

/// Con un monitor larghissimo, vicino al suo schermo compare questa levetta: lo adatta al telefono. Dopo un po' si raccoglie, per non stare in mezzo.
struct Leva: View {
    let m: Modello
    /// In piedi il nome si raccoglie da solo. Di lato c'è sempre, se la levetta sta sopra lo schermo, e mai, se sta sotto ai pulsanti.
    var nome: Bool?
    @State private var corta = false
    private var muta: Bool { nome.map { !$0 } ?? corta }
    var body: some View {
        Button { m.adatta() } label: {
            HStack(spacing: 12) {
                if !muta { Text("Adatta al telefono").font(.subheadline.weight(.semibold)).lineLimit(1).fixedSize().transition(.opacity.combined(with: .scale(scale: 0.8, anchor: .trailing))) }
                binario
            }
            .padding(.leading, muta ? 6 : 16).padding(.trailing, 6).frame(height: 40).contentShape(.capsule)
        }
        .buttonStyle(.plain).foregroundStyle(.white).glassEffect(.regular.interactive(), in: .capsule)
        .accessibilityElement(children: .ignore).accessibilityLabel("Adatta al telefono").accessibilityAddTraits(.isToggle).accessibilityValue(m.adattato ? L("Acceso") : L("Spento"))
        .animation(.spring(duration: 0.38, bounce: 0.22), value: muta).animation(.spring(duration: 0.38, bounce: 0.22), value: m.adattato)
        .task(id: m.adattato) { corta = false; try? await Task.sleep(for: .seconds(5)); if !Task.isCancelled { corta = true } }
    }
    /// Il tappeto di puntini, e sopra lo schermo: spento è una striscia, acceso ha le proporzioni giuste.
    private var binario: some View {
        Capsule().fill(m.adattato ? AnyShapeStyle(m.tinta.mix(with: .white, by: 0.12)) : AnyShapeStyle(.black.opacity(0.34)))
            .overlay { Canvas { g, s in
                for x in stride(from: 3.5, to: s.width, by: 7) { for y in stride(from: 3.5, to: s.height, by: 7) { g.fill(Path(ellipseIn: CGRect(x: x - 1.1, y: y - 1.1, width: 2.2, height: 2.2)), with: .color(.white.opacity(0.34))) } }
            }.clipShape(.capsule) }
            .overlay(alignment: m.adattato ? .trailing : .leading) { RoundedRectangle(cornerRadius: m.adattato ? 7 : 5, style: .continuous).fill(.white).frame(width: m.adattato ? 28 : 30, height: m.adattato ? 20 : 14).padding(.horizontal, 3) }
            .frame(width: 54, height: 28)
    }
}
