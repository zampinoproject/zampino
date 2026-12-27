import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// Una foto o un video scelto dalla libreria, copiato da parte col suo nome vero.
nonisolated struct Preso: Transferable {
    let file: URL
    static func copia(_ u: URL) throws -> URL {
        let d = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        let a = d.appending(path: u.lastPathComponent); try FileManager.default.copyItem(at: u, to: a); return a
    }
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .movie) { Preso(file: try copia($0.file)) }
        FileRepresentation(importedContentType: .image) { Preso(file: try copia($0.file)) }
    }
}

/// Scegliere foto o file dall'iPhone e mandarli in una cartella del Mac.
struct Manda: ViewModifier {
    let a: Archivio, dentro: String?
    @Binding var foto: Bool
    @Binding var file: Bool
    @State private var scelte: [PhotosPickerItem] = []
    func body(content: Content) -> some View {
        content
            .photosPicker(isPresented: $foto, selection: $scelte, maxSelectionCount: 100, matching: .any(of: [.images, .videos]), preferredItemEncoding: .current)
            .onChange(of: scelte) { _, s in
                guard !s.isEmpty, let dentro else { return }
                scelte = []
                a.invia(s.map { i in (i.supportedContentTypes.contains { $0.conforms(to: .movie) } ? L("Video") : L("Foto"), { guard let p = try await i.loadTransferable(type: Preso.self) else { throw CocoaError(.fileReadUnknown) }; return p.file }) }, in: dentro)
            }
            .fileImporter(isPresented: $file, allowedContentTypes: [.item], allowsMultipleSelection: true) { r in
                guard let dentro, case .success(let l) = r else { return }
                a.invia(l.map { u in (u.lastPathComponent, {
                    try await Task.detached { let mio = u.startAccessingSecurityScopedResource(); defer { if mio { u.stopAccessingSecurityScopedResource() } }; return try Preso.copia(u) }.value
                }) }, in: dentro)
            }
    }
}

/// Dare un nome a una cartella nuova.
struct NuovaCartella: ViewModifier {
    let a: Archivio, dentro: String
    @Binding var chiede: Bool
    @State private var nome = ""
    func body(content: Content) -> some View {
        content.alert("Nuova cartella", isPresented: $chiede) {
            TextField("Nome", text: $nome)
            Button("Annulla", role: .cancel) { nome = "" }
            Button("Crea") { let n = nome.trimmingCharacters(in: .whitespaces); nome = ""; if !n.isEmpty { a.crea(n, in: dentro) } }
        }
    }
}

/// I file in viaggio verso il Mac. Un tocco li ferma.
struct InViaggio: View {
    let a: Archivio, tinta: Color
    var dentro: String?
    var body: some View {
        ForEach(a.invii.filter { dentro == nil || $0.dentro == dentro }) { i in
            Button { a.ferma(i.id) } label: {
                Riga(nome: i.nome, sotto: i.quota == nil ? L("In fila") : i.quota == 1 ? L("Lo metto a posto…") : L("Va sul Mac"), simbolo: simbolo(i.nome), tinta: tinta) { Anello(quota: i.quota ?? 0, tinta: tinta) }
            }.buttonStyle(.plain).accessibilityHint("Ferma l’invio")
        }
    }
}

/// Quanto manca, con il quadratino per fermare.
struct Anello: View {
    let quota: Double, tinta: Color
    var body: some View {
        let luce = tinta.mix(with: .white, by: 0.45)
        ZStack { Circle().stroke(.white.opacity(0.18), lineWidth: 3); Circle().trim(from: 0, to: max(quota, 0.03)).stroke(luce, style: .init(lineWidth: 3, lineCap: .round)).rotationEffect(.degrees(-90)); RoundedRectangle(cornerRadius: 2).fill(luce).frame(width: 8, height: 8) }.frame(width: 25, height: 25)
    }
}

/// Com'è andata, in una riga. Dopo uno spostamento si può tornare indietro.
struct Nota: View {
    let a: Archivio
    var body: some View {
        if let n = a.nota {
            HStack(spacing: 14) {
                Label(n.testo, systemImage: "checkmark").font(.subheadline.weight(.medium)).lineLimit(2)
                if n.annulla { Button("azione.annulla") { a.rimetti() }.font(.subheadline.weight(.bold)).buttonStyle(.plain).padding(.vertical, 8).contentShape(.rect) }
            }
            .foregroundStyle(.white).padding(.horizontal, 20).frame(minHeight: 48).glassEffect(.regular.interactive(), in: .capsule).padding(.horizontal, 20).padding(.bottom, 12)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .task(id: n.id) { try? await Task.sleep(for: .seconds(n.annulla ? 6 : 3)); if !Task.isCancelled { a.scordaNota() } }
        }
    }
}

/// "Dove le metto?": si gira tra le cartelle del Mac e si posa qui.
struct ScegliPosto: View {
    let m: Modello, voci: [Voce]
    let fatto: () -> Void
    @Environment(\.dismiss) private var chiudi
    @State private var strada: [Voce]
    private var a: Archivio { m.archivio }
    /// Si apre dove le cose stanno già: di solito vanno poco lontano. Indietro si risale una cartella alla volta.
    init(m: Modello, voci: [Voce], fatto: @escaping () -> Void) {
        self.m = m; self.voci = voci; self.fatto = fatto
        let qui = ((voci.first?.percorso ?? "") as NSString).deletingLastPathComponent
        var s: [Voce] = []
        if let base = (m.archivio.cartelle[""]?.voci ?? []).filter({ qui == $0.percorso || qui.hasPrefix($0.percorso + "/") }).max(by: { $0.percorso.count < $1.percorso.count }) {
            s = [base]
            for n in qui.dropFirst(base.percorso.count).split(separator: "/") { s.append(Voce(percorso: s[s.count - 1].percorso + "/" + n, nome: String(n), cartella: true)) }
        }
        _strada = State(initialValue: s)
    }
    var body: some View {
        NavigationStack(path: $strada) {
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(a.cartelle[""]?.voci ?? []) { v in
                        NavigationLink(value: v) { Riga(nome: v.nome, sotto: nil, simbolo: v.simbolo ?? "folder.fill", tinta: m.tinta) { freccia } }.buttonStyle(.plain)
                    }
                }.padding(.vertical, 6)
            }
            .background { Fondo(tinta: m.tinta) }
            .navigationTitle(voci.count == 1 ? "Sposta “\(voci[0].titolo)”" : "Sposta \(voci.count) cose").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Chiudi", systemImage: "xmark") { chiudi() } } }
            .navigationDestination(for: Voce.self) { v in Posto(m: m, qui: v, voci: voci, lascia: { chiudi() }) { a.sposta(voci, in: v.percorso); fatto(); chiudi() } }
        }.foregroundStyle(.white).preferredColorScheme(.dark)
    }
    private var freccia: some View { Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary) }

    private struct Posto: View {
        let m: Modello, qui: Voce, voci: [Voce], lascia: () -> Void, posa: () -> Void
        @State private var nuova = false
        private var a: Archivio { m.archivio }
        /// Le cose da spostare stanno già qui: non c'è niente da fare.
        private var gia: Bool { voci.allSatisfy { ($0.percorso as NSString).deletingLastPathComponent == qui.percorso } }
        var body: some View {
            let c = a.cartelle[qui.percorso], v = (c?.voci ?? []).filter { f in f.cartella && !voci.contains { $0.percorso == f.percorso } }
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(v) { f in NavigationLink(value: f) { Riga(nome: f.titolo, sotto: nil, simbolo: "folder.fill", tinta: m.tinta) { Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary) } }.buttonStyle(.plain) }
                }.padding(.vertical, 6)
            }
            .overlay {
                if let p = c?.problema { ContentUnavailableView("Porta chiusa", systemImage: "lock.fill", description: Text(p)) }
                else if c == nil { ProgressView().controlSize(.large) }
                else if v.isEmpty { Text("Nessun’altra cartella qui dentro").font(.subheadline).foregroundStyle(.secondary) }
            }
            .safeAreaInset(edge: .bottom) {
                Button(action: posa) { Text(gia ? "È già qui" : voci.count == 1 ? "Sposta qui “\(voci[0].titolo)”" : "Sposta qui \(voci.count) cose").font(.headline).lineLimit(1).truncationMode(.middle).frame(maxWidth: .infinity).frame(height: 38) }
                    .buttonStyle(.glassProminent).tint(m.tinta.mix(with: .black, by: 0.15)).disabled(gia || c == nil || c?.problema != nil).padding(.horizontal, 24).padding(.bottom, 8)
            }
            .background { Fondo(tinta: m.tinta) }
            .navigationTitle(qui.titolo).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) { Button("Nuova cartella", systemImage: "folder.badge.plus") { nuova = true } }
                ToolbarItem(placement: .cancellationAction) { Button("Chiudi", systemImage: "xmark", action: lascia) }
            }
            .modifier(NuovaCartella(a: a, dentro: qui.percorso, chiede: $nuova))
            .task { a.apriCartella(qui.percorso) }
        }
    }
}
