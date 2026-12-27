import SwiftUI
import UIKit

/// Campo invisibile al Mac: ogni lettera, correzione, emoji o dettatura arriva subito nel programma aperto.
struct CampoVivo: UIViewRepresentable {
    @Binding var attivo: Bool
    let segreto: Bool, chi: UInt, modificatori: Set<Mod>, manda: (Comando) -> Void, usati: () -> Void

    func makeCoordinator() -> Capo { Capo(self) }
    func makeUIView(context: Context) -> Campo {
        let f = Campo(); f.delegate = context.coordinator; f.capo = context.coordinator
        f.font = .preferredFont(forTextStyle: .title3); f.textColor = .white; f.returnKeyType = .go; f.placeholder = L("Scrivi qui, appare sul Mac")
        f.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        f.addTarget(context.coordinator, action: #selector(Capo.cambiato), for: .editingChanged)
        return f
    }
    func updateUIView(_ f: Campo, context: Context) {
        let c = context.coordinator
        if c.padre.chi != chi { f.text = ""; c.prima = "" }
        c.padre = self
        if f.isSecureTextEntry != segreto { f.isSecureTextEntry = segreto; f.textContentType = segreto ? .password : nil }
        if attivo != f.isFirstResponder { Task { _ = attivo ? f.becomeFirstResponder() : f.resignFirstResponder() } }
    }

    final class Campo: UITextField {
        weak var capo: Capo?
        override func deleteBackward() { if (text ?? "").isEmpty { capo?.padre.manda(.cancella(1)) }; super.deleteBackward() }
    }
    final class Capo: NSObject, UITextFieldDelegate {
        var padre: CampoVivo, prima = ""
        init(_ p: CampoVivo) { padre = p }
        @objc func cambiato(_ f: UITextField) {
            guard f.markedTextRange == nil else { return }
            let ora = f.text ?? "", comune = prima.commonPrefix(with: ora, options: .literal).count
            let via = prima.count - comune, nuovo = String(ora.dropFirst(comune))
            if !padre.modificatori.isEmpty, nuovo.count == 1 {
                padre.manda(.scorciatoia(nuovo, Array(padre.modificatori))); f.text = prima; padre.usati(); return
            }
            prima = ora
            if via > 0 { padre.manda(.cancella(via)) }
            if !nuovo.isEmpty { padre.manda(.testo(nuovo)) }
        }
        func textFieldShouldReturn(_ f: UITextField) -> Bool { padre.manda(.tasto(36, Array(padre.modificatori))); padre.usati(); f.text = ""; prima = ""; return false }
        func textFieldDidBeginEditing(_ f: UITextField) { if !padre.attivo { padre.attivo = true } }
        func textFieldDidEndEditing(_ f: UITextField) { f.text = ""; prima = ""; if padre.attivo { padre.attivo = false } }
    }
}

/// Lo specchio del campo sul Mac: stesso testo, stesso cursore, chiunque dei due scriva.
struct CampoSpecchio: UIViewRepresentable {
    @Bindable var m: Modello
    let fuoco: Fuoco?, visto: Int, attivo: Bool, modificatori: Set<Mod>, usati: () -> Void

    func makeCoordinator() -> Capo { Capo(self) }
    func makeUIView(context: Context) -> Vista {
        let v = Vista(); v.delegate = context.coordinator; v.capo = context.coordinator
        v.font = .preferredFont(forTextStyle: .title3); v.textColor = .white; v.backgroundColor = .clear; v.returnKeyType = .go
        v.textContainerInset = .init(top: 2, left: 0, bottom: 2, right: 0); v.textContainer.lineFragmentPadding = 0
        v.inlinePredictionType = .no; v.smartQuotesType = .no; v.smartDashesType = .no; v.smartInsertDeleteType = .no
        v.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        v.vuoto.text = L("Scrivi qui, appare sul Mac"); v.vuoto.font = v.font; v.vuoto.textColor = .white.withAlphaComponent(0.45); v.addSubview(v.vuoto)
        v.accessibilityLabel = L("Testo sul Mac")
        return v
    }
    func updateUIView(_ v: Vista, context: Context) {
        let c = context.coordinator, nuovoCampo = c.padre.fuoco?.id != fuoco?.id
        c.padre = self; c.allinea(v, nuovoCampo: nuovoCampo)
        if attivo != v.isFirstResponder { Task { _ = attivo ? v.becomeFirstResponder() : v.resignFirstResponder() } }
    }
    func sizeThatFits(_ p: ProposedViewSize, uiView v: Vista, context: Context) -> CGSize? {
        let w = p.width ?? 200
        return CGSize(width: w, height: min(max(v.sizeThatFits(CGSize(width: w, height: .greatestFiniteMagnitude)).height, 28), 104))
    }

    final class Vista: UITextView {
        weak var capo: Capo?
        let vuoto = UILabel()
        override func layoutSubviews() { super.layoutSubviews(); vuoto.frame = CGRect(x: 0, y: 2, width: bounds.width, height: vuoto.intrinsicContentSize.height) }
        override func deleteBackward() { if text.isEmpty, let m = capo?.padre.m { m.manda(.cancella(1)); m.scritto() }; super.deleteBackward() }
    }
    final class Capo: NSObject, UITextViewDelegate {
        var padre: CampoSpecchio
        private var prima = "", primaSel = NSRange(location: 0, length: 0), applico = false
        private var m: Modello { padre.m }
        private var specchio: Bool { padre.fuoco?.testo != nil }
        init(_ p: CampoSpecchio) { padre = p }

        /// Dal Mac all'iPhone.
        func allinea(_ v: Vista, nuovoCampo: Bool) {
            defer { v.vuoto.isHidden = !v.text.isEmpty }
            guard let f = padre.fuoco, let t = f.testo else { if nuovoCampo { metti(v, "", NSRange(location: 0, length: 0)) }; return }
            guard nuovoCampo || (m.inPari && v.markedTextRange == nil) else { return }
            metti(v, t, NSRange(location: f.sel[0], length: f.sel[1]))
        }
        private func metti(_ v: Vista, _ t: String, _ r: NSRange) {
            guard v.text != t || v.selectedRange != r else { return }
            applico = true
            if v.text != t { v.text = t; v.invalidateIntrinsicContentSize() }
            v.selectedRange = r; prima = t; primaSel = r; v.scrollRangeToVisible(r)
            applico = false
        }

        /// Dall'iPhone al Mac.
        func textView(_ v: UITextView, shouldChangeTextIn r: NSRange, replacementText t: String) -> Bool {
            if t == "\n" {
                m.manda(.tasto(36, Array(padre.modificatori))); m.scritto(); padre.usati()
                if !specchio { metti(v as! Vista, "", NSRange(location: 0, length: 0)) }
                return false
            }
            if !padre.modificatori.isEmpty, t.count == 1 { m.manda(.scorciatoia(t, Array(padre.modificatori))); m.scritto(); padre.usati(); return false }
            return true
        }
        func textViewDidChange(_ v: UITextView) {
            (v as? Vista)?.vuoto.isHidden = !v.text.isEmpty
            guard !applico, v.markedTextRange == nil, v.text != prima else { return }
            let e = Modifica(da: prima, a: v.text, cursore: v.selectedRange.location)
            let tolto = (prima as NSString).substring(with: e.via)
            if e.via.length > 0, e.via == primaSel { // era selezionato: basta scriverci sopra
                if e.nuovo.isEmpty { m.manda(.cancella(1)) }
            } else if primaSel.length == 0, NSMaxRange(e.via) == primaSel.location {
                if !tolto.isEmpty { m.manda(.cancella(tolto.count)) }
            } else if specchio {
                m.manda(.cursore((padre.fuoco?.da ?? 0) + e.via.location, e.via.length))
                if e.nuovo.isEmpty, e.via.length > 0 { m.manda(.cancella(1)) }
            } else if !tolto.isEmpty { m.manda(.cancella(tolto.count)) }
            if !e.nuovo.isEmpty { m.manda(.testo(e.nuovo)) }
            prima = v.text; primaSel = v.selectedRange; m.scritto()
        }
        func textViewDidChangeSelection(_ v: UITextView) {
            // Se è cambiato anche il testo ci pensa textViewDidChange.
            guard !applico, v.text == prima, v.selectedRange != primaSel, v.markedTextRange == nil else { return }
            primaSel = v.selectedRange
            if specchio { m.manda(.cursore((padre.fuoco?.da ?? 0) + primaSel.location, primaSel.length)); m.scritto() }
        }
        func textViewDidBeginEditing(_ v: UITextView) { if !m.tastiera { m.tastiera = true } }
        func textViewDidEndEditing(_ v: UITextView) { if m.tastiera { m.tastiera = false } }
    }
}

/// La striscia sopra la tastiera: cosa stai scrivendo, dove, e i tasti che l'iPhone non ha.
struct StrisciaTastiera: View {
    @Bindable var m: Modello
    @State private var premuti: Set<Mod> = []
    var body: some View {
        GlassEffectContainer(spacing: 10) {
            VStack(spacing: 10) {
                HStack(spacing: 12) {
                    if let i = m.icone[m.davanti.id] { Image(uiImage: i).resizable().frame(width: 30, height: 30) }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(dove).font(.caption2.weight(.medium)).foregroundStyle(.white.opacity(0.7)).lineLimit(1)
                        if m.fuoco?.segreto == true {
                            CampoVivo(attivo: $m.tastiera, segreto: true, chi: m.fuoco?.id ?? 0, modificatori: premuti, manda: m.manda) { premuti = [] }.frame(height: 28)
                        } else {
                            CampoSpecchio(m: m, fuoco: m.fuoco, visto: m.visto, attivo: m.tastiera, modificatori: premuti) { premuti = [] }
                        }
                    }
                    Button { m.tastiera = false } label: { Image(systemName: "keyboard.chevron.compact.down").font(.body.weight(.semibold)).frame(width: 44, height: 44).contentShape(.rect) }.accessibilityLabel("Chiudi la tastiera")
                }
                .padding(.leading, 14).padding(.trailing, 6).padding(.vertical, 5)
                .glassEffect(.regular.tint(m.tinta.opacity(0.28)), in: .rect(cornerRadius: 26))
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        tasto("esc", 53); tasto("tab", 48)
                        ForEach([(Mod.cmd, "⌘"), (.opt, "⌥"), (.ctrl, "⌃"), (.shift, "⇧")], id: \.0) { k, s in
                            Button { premuti.formSymmetricDifference([k]) } label: { Text(s).font(.title3.weight(.medium)).frame(minWidth: 26, minHeight: 28) }
                                .buttonStyle(.glass(premuti.contains(k) ? .regular.tint(m.tinta) : .regular))
                                .accessibilityLabel(["⌘": "Comando", "⌥": "Opzione", "⌃": "Control", "⇧": "Maiuscole"][s]!).accessibilityAddTraits(premuti.contains(k) ? .isSelected : [])
                        }
                        freccia("arrow.left", 123, L("Sinistra")); freccia("arrow.down", 125, L("Giù")); freccia("arrow.up", 126, L("Su")); freccia("arrow.right", 124, L("Destra"))
                    }.padding(.horizontal, 14).padding(.vertical, 2)
                }.scrollIndicators(.hidden).padding(.horizontal, -14)
            }
        }
        .padding(.horizontal, 14).padding(.bottom, 8).foregroundStyle(.white)
    }
    private var dove: String { [m.davanti.nome, m.fuoco?.segreto == true ? "password" : m.fuoco?.suggerimento ?? ""].filter { !$0.isEmpty }.joined(separator: " · ") }
    private func tasto(_ n: String, _ k: UInt16) -> some View { Button { m.manda(.tasto(k, Array(premuti))); premuti = [] } label: { Text(n).font(.callout.weight(.medium)).frame(minWidth: 28, minHeight: 28) }.buttonStyle(.glass) }
    private func freccia(_ i: String, _ k: UInt16, _ n: String) -> some View { Button { m.manda(.tasto(k, Array(premuti))) } label: { Image(systemName: i).font(.callout.weight(.semibold)).frame(minWidth: 24, minHeight: 28) }.buttonStyle(.glass).buttonRepeatBehavior(.enabled).accessibilityLabel(n) }
}
