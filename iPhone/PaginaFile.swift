import QuickLook
import SwiftUI
import UniformTypeIdentifiers

struct PaginaFile: View {
    @Bindable var m: Modello
    @State private var foto = false
    @State private var file = false
    private var a: Archivio { m.archivio }
    /// Da questa pagina si manda in Download, come fa AirDrop. Per un altro posto basta entrare nella cartella.
    private var download: String? { a.cartelle[""]?.voci.first { $0.percorso.hasSuffix("/Downloads") }?.percorso }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    titolo(L("Foto dello schermo"))
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            Button { a.scatta() } label: {
                                VStack(spacing: 8) { if a.scattando { ProgressView().frame(height: 28) } else { Image(systemName: "camera.viewfinder").font(.title2).frame(height: 28) }; Text("Scatta").font(.subheadline.weight(.medium)) }.frame(width: 104, height: 92).contentShape(.rect)
                            }.buttonStyle(.plain).glassEffect(.regular.tint(m.tinta.opacity(0.5)).interactive(), in: .rect(cornerRadius: 20))
                            ForEach(a.foto, id: \.self) { u in
                                Button { a.guardata = .init(url: u) } label: { Miniatura(url: u).frame(width: 142, height: 92).clipShape(.rect(cornerRadius: 20)) }.buttonStyle(.plain)
                                    .accessibilityLabel(u.deletingPathExtension().lastPathComponent)
                                    .contextMenu { ShareLink(item: u); Button("Elimina", systemImage: "trash", role: .destructive) { a.elimina(u) } }
                            }
                        }.padding(.horizontal, 18)
                    }.scrollClipDisabled()
                    titolo(L("Dentro il Mac")).padding(.top, 14)
                    if a.cartelle[""]?.bloccata == true { UnaVolta(m: m).padding(.horizontal, 18) }
                    GlassEffectContainer(spacing: 12) {
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                            ForEach(a.cartelle[""]?.voci ?? []) { v in
                                NavigationLink(value: v) {
                                    HStack(spacing: 10) { Image(systemName: v.simbolo ?? "folder.fill").font(.title3).foregroundStyle(m.tinta.mix(with: .white, by: 0.45)).frame(width: 28); Text(v.nome).font(.subheadline.weight(.medium)).lineLimit(1); Spacer(minLength: 0) }.padding(.horizontal, 14).frame(height: 62).contentShape(.rect)
                                }.buttonStyle(.plain).glassEffect(.regular.interactive(), in: .rect(cornerRadius: 22))
                            }
                        }
                    }.padding(.horizontal, 18)
                    if !a.invii.isEmpty { titolo(L("In viaggio verso il Mac")).padding(.top, 14); LazyVStack(spacing: 0) { InViaggio(a: a, tinta: m.tinta) } }
                    if !a.file.isEmpty {
                        titolo(L("Scaricati sull’iPhone")).padding(.top, 14)
                        LazyVStack(spacing: 0) {
                            ForEach(a.file, id: \.self) { u in
                                Button { a.aperto = u } label: { Riga(nome: u.lastPathComponent, sotto: peso(u), simbolo: simbolo(u.lastPathComponent), tinta: m.tinta) { Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary) } }.buttonStyle(.plain)
                                    .contextMenu { ShareLink(item: u); Button("Elimina", systemImage: "trash", role: .destructive) { a.elimina(u) } }
                            }
                        }
                    }
                }.padding(.vertical, 10)
            }
            .background { Fondo(tinta: m.tinta) }
            .navigationTitle("File")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    SwiftUI.Menu("Manda al Mac", systemImage: "plus") {
                        Section("Manda in Download") {
                            Button("Foto e video", systemImage: "photo.on.rectangle") { foto = true }
                            Button("File", systemImage: "doc.badge.arrow.up") { file = true }
                        }
                    }.disabled(download == nil || a.cartelle[""]?.bloccata == true)
                }
            }
            .modifier(Manda(a: a, dentro: download, foto: $foto, file: $file))
            .navigationDestination(for: Voce.self) { PaginaCartella(m: m, voce: $0) }
            .task(id: a.cartelle[""] == nil) { a.apriCartella(""); a.ricarica() }
        }.foregroundStyle(.white).overlay(alignment: .bottom) { Nota(a: a) }
    }
    private func titolo(_ t: String) -> some View { Text(t).font(.headline).foregroundStyle(.white.opacity(0.75)).padding(.horizontal, 22) }
    private func peso(_ u: URL) -> String { ((try? u.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0).formatted(.byteCount(style: .file)) }
}

/// Finché sul Mac manca il permesso unico: niente domande a sorpresa, solo la strada per darlo.
struct UnaVolta: View {
    let m: Modello
    @State private var aperto = false
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Serve un tuo sì, una volta sola", systemImage: "lock.open.fill").font(.headline)
            Text("Sul Mac, in “Accesso completo al disco”, accendi Zampino e fallo riaprire. Da lì in poi apri tutto senza che il Mac chieda niente.").font(.subheadline).foregroundStyle(.white.opacity(0.8)).fixedSize(horizontal: false, vertical: true)
            Button { m.manda(.mostraPermesso); aperto = true } label: { Label(aperto ? "Aperta sul Mac" : "Apri quella pagina sul Mac", systemImage: aperto ? "checkmark" : "macwindow").font(.subheadline.weight(.semibold)).padding(.horizontal, 6).frame(height: 32) }
                .buttonStyle(.glassProminent).tint(m.tinta.mix(with: .black, by: 0.15))
        }.padding(18).frame(maxWidth: .infinity, alignment: .leading).glassEffect(.regular, in: .rect(cornerRadius: 26))
    }
}

struct Fondo: View { let tinta: Color; var body: some View { LinearGradient(colors: [tinta.mix(with: .black, by: 0.7), .black], startPoint: .top, endPoint: .bottom).ignoresSafeArea() } }

struct PaginaCartella: View {
    let m: Modello, voce: Voce
    @State private var cerca = ""
    @State private var foto = false
    @State private var file = false
    @State private var nuova = false
    /// Le cose scelte, quando se ne scelgono tante insieme.
    @State private var scelte: Set<String>?
    @State private var viaggio: Trasloco?
    private struct Trasloco: Identifiable { let id = UUID(); let voci: [Voce] }
    private var a: Archivio { m.archivio }
    var body: some View {
        let c = a.cartelle[voce.percorso], v = (c?.voci ?? []).filter { cerca.isEmpty || $0.nome.localizedStandardContains(cerca) }
        ScrollView {
            LazyVStack(spacing: 0) {
                InViaggio(a: a, tinta: m.tinta, dentro: voce.percorso)
                ForEach(v) { f in
                    if let s = scelte {
                        Button { if s.contains(f.percorso) { scelte?.remove(f.percorso) } else { scelte?.insert(f.percorso) } } label: {
                            Riga(nome: f.titolo, sotto: f.cartella ? nil : dettagli(f), simbolo: f.cartella ? "folder.fill" : simbolo(f.nome), tinta: m.tinta) {
                                Image(systemName: s.contains(f.percorso) ? "checkmark.circle.fill" : "circle").font(.title2).foregroundStyle(s.contains(f.percorso) ? m.tinta.mix(with: .white, by: 0.45) : .white.opacity(0.35)).contentTransition(.symbolEffect(.replace))
                            }
                        }.buttonStyle(.plain).accessibilityAddTraits(s.contains(f.percorso) ? .isSelected : [])
                    } else if f.cartella {
                        NavigationLink(value: f) { Riga(nome: f.titolo, sotto: nil, simbolo: "folder.fill", tinta: m.tinta) { Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary) } }.buttonStyle(.plain)
                            .contextMenu { Button("Sposta…", systemImage: "folder") { viaggio = .init(voci: [f]) } }
                    } else {
                        Button { a.tocca(f) } label: { Riga(nome: f.nome, sotto: dettagli(f), simbolo: simbolo(f.nome), tinta: m.tinta) { stato(f) } }.buttonStyle(.plain)
                            .accessibilityHint(a.gia(f) != nil ? "Apre il file" : a.corso[f.percorso] != nil ? "Ferma" : "Scarica sull’iPhone")
                            .contextMenu {
                                Button(a.gia(f) != nil ? "Apri" : "Scarica sull’iPhone", systemImage: a.gia(f) != nil ? "eye" : "arrow.down.circle") { a.tocca(f) }
                                Button("Sposta…", systemImage: "folder") { viaggio = .init(voci: [f]) }
                            }
                    }
                }
            }.padding(.vertical, 6)
        }
        .overlay {
            if c?.bloccata == true { UnaVolta(m: m).padding(.horizontal, 18) }
            else if let p = c?.problema { ContentUnavailableView("Porta chiusa", systemImage: "lock.fill", description: Text(p)) }
            else if c == nil { ProgressView().controlSize(.large) }
            else if v.isEmpty, !a.invii.contains(where: { $0.dentro == voce.percorso }) { ContentUnavailableView(cerca.isEmpty ? "Qui non c’è niente" : "Nessun file con questo nome", systemImage: cerca.isEmpty ? "tray" : "magnifyingglass") }
        }
        .safeAreaInset(edge: .bottom) {
            if let s = scelte, !s.isEmpty {
                Button { viaggio = .init(voci: (c?.voci ?? []).filter { s.contains($0.percorso) }) } label: { Text(s.count == 1 ? "Sposta una cosa…" : "Sposta \(s.count) cose…").font(.headline).contentTransition(.numericText()).frame(maxWidth: .infinity).frame(height: 38) }
                    .buttonStyle(.glassProminent).tint(m.tinta.mix(with: .black, by: 0.15)).padding(.horizontal, 24).padding(.bottom, 10).transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.smooth(duration: 0.25), value: scelte)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                if scelte != nil { Button("Fine") { scelte = nil }.fontWeight(.semibold) } else {
                    SwiftUI.Menu("Aggiungi", systemImage: "plus") {
                        Section("Manda qui dall’iPhone") {
                            Button("Foto e video", systemImage: "photo.on.rectangle") { foto = true }
                            Button("File", systemImage: "doc.badge.arrow.up") { file = true }
                        }
                        Section {
                            Button("Nuova cartella", systemImage: "folder.badge.plus") { nuova = true }
                            if c?.voci.isEmpty == false { Button("Seleziona", systemImage: "checkmark.circle") { scelte = [] } }
                        }
                    }.disabled(c == nil || c?.bloccata == true || c?.problema != nil)
                }
            }
        }
        .modifier(Manda(a: a, dentro: voce.percorso, foto: $foto, file: $file))
        .modifier(NuovaCartella(a: a, dentro: voce.percorso, chiede: $nuova))
        .sheet(item: $viaggio) { t in ScegliPosto(m: m, voci: t.voci) { scelte = nil } }
        .background { Fondo(tinta: m.tinta) }
        .navigationTitle(voce.titolo).navigationBarTitleDisplayMode(.inline)
        .searchable(text: $cerca, placement: .navigationBarDrawer(displayMode: .always), prompt: "Cerca in \(voce.titolo)")
        .refreshable { a.apriCartella(voce.percorso); try? await Task.sleep(for: .milliseconds(500)) }
        .task(id: a.cartelle[""]?.bloccata) { a.apriCartella(voce.percorso) }
    }
    private func dettagli(_ f: Voce) -> String { [f.byte > 0 ? f.byte.formatted(.byteCount(style: .file)) : nil, f.data?.formatted(.dateTime.day().month().year())].compactMap { $0 }.joined(separator: " · ") }
    @ViewBuilder private func stato(_ f: Voce) -> some View {
        let luce = m.tinta.mix(with: .white, by: 0.45)
        if a.gia(f) != nil { Text("Apri").font(.subheadline.weight(.semibold)).foregroundStyle(luce) }
        else if let p = a.corso[f.percorso] {
            Anello(quota: p, tinta: m.tinta)
        } else { Image(systemName: "arrow.down.circle").font(.title2).foregroundStyle(luce) }
    }
}

struct Riga<Fine: View>: View {
    let nome: String, sotto: String?, simbolo: String, tinta: Color
    @ViewBuilder let fine: Fine
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: simbolo).font(.title3).foregroundStyle(tinta.mix(with: .white, by: 0.45)).frame(width: 32)
            VStack(alignment: .leading, spacing: 2) { Text(nome).lineLimit(1).truncationMode(.middle); if let sotto, !sotto.isEmpty { Text(sotto).font(.caption).foregroundStyle(.secondary) } }
            Spacer(minLength: 8); fine
        }.padding(.horizontal, 22).frame(minHeight: 58).contentShape(.rect)
        .overlay(alignment: .bottom) { Rectangle().fill(.white.opacity(0.08)).frame(height: 0.5).padding(.leading, 68) }
    }
}

func simbolo(_ nome: String) -> String {
    guard let t = UTType(filenameExtension: (nome as NSString).pathExtension.lowercased()) else { return "doc.fill" }
    let l: [(UTType, String)] = [(.image, "photo.fill"), (.movie, "film.fill"), (.audio, "waveform"), (.pdf, "text.document.fill"), (.archive, "doc.zipper"), (.diskImage, "externaldrive.fill"), (.spreadsheet, "tablecells.fill"), (.presentation, "rectangle.on.rectangle.fill"), (.application, "app.fill"), (.sourceCode, "curlybraces"), (.text, "doc.text.fill")]
    return l.first { t.conforms(to: $0.0) }?.1 ?? "doc.fill"
}

struct Miniatura: View {
    let url: URL
    @State private var i: UIImage?
    var body: some View {
        Color.white.opacity(0.08).overlay { if let i { Image(uiImage: i).resizable().scaledToFill() } }
            .task(id: url) { i = await UIImage(contentsOfFile: url.path)?.byPreparingThumbnail(ofSize: CGSize(width: 480, height: 312)) }
    }
}

/// La foto appena scattata si posa in basso, storta, con l'impronta di chi l'ha fatta. Se non la tocchi se ne va.
struct Cartolina: View {
    let a: Archivio, scatto: Archivio.Scatto, tinta: Color
    var body: some View {
        Button { a.guardata = scatto; via() } label: {
            Miniatura(url: scatto.url).frame(width: 150, height: 97).clipShape(.rect(cornerRadius: 14))
                .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(.white, lineWidth: 3) }
                .overlay(alignment: .topTrailing) { ZStack { Circle().fill(tinta.mix(with: .black, by: 0.15)); Tappeto.zampa(20).offsetBy(dx: 17, dy: 17).fill(.white) }.frame(width: 34, height: 34).offset(x: 12, y: -12) }
                .shadow(color: .black.opacity(0.5), radius: 16, y: 8).rotationEffect(.degrees(-4))
        }
        .buttonStyle(.plain).accessibilityLabel("Foto dello schermo appena scattata")
        .task(id: scatto.id) { try? await Task.sleep(for: .seconds(6)); if !Task.isCancelled { via() } }
    }
    private func via() { withAnimation(.smooth) { a.ultima = nil } }
}

struct VediFoto: View {
    let a: Archivio, scatto: Archivio.Scatto, tinta: Color
    @Environment(\.dismiss) private var chiudi
    @State private var salvata: Bool?
    @Environment(\.verticalSizeClass) private var altezza
    private var largo: Bool { altezza == .compact }
    @State private var i: UIImage?
    @State private var vicino = false
    var body: some View {
        NavigationStack {
            // Due dita o due tocchi per ingrandire; da vicino i pulsanti si tolgono di mezzo.
            ZStack { Color.clear; if let i { Lente(immagine: i, vicino: $vicino) } }.frame(maxWidth: .infinity, maxHeight: .infinity).ignoresSafeArea()
                .background { Fondo(tinta: tinta) }
                .task { let p = scatto.url.path; i = await Task.detached { UIImage(contentsOfFile: p)?.preparingForDisplay() }.value }
                // Di lato i pulsanti stanno al fianco, dove la foto non arriva.
                .overlay(alignment: largo ? .bottomTrailing : .bottom) {
                    VStack(spacing: 10) {
                        if salvata == false { Text("Non posso salvarla: in Impostazioni › App › Zampino › Foto scegli “Aggiungi soltanto”.").font(.footnote).multilineTextAlignment(.center).frame(maxWidth: 340) }
                        GlassEffectContainer(spacing: 12) {
                            HStack(spacing: 12) {
                                Button { Task { salvata = await a.salvaInFoto(scatto.url) } } label: {
                                    let s = Image(systemName: salvata == true ? "checkmark" : "arrow.down.to.line")
                                    Group { if largo { s.frame(width: 36, height: 36) } else { Label { Text(salvata == true ? "Salvata" : "Salva in Foto") } icon: { s }.frame(maxWidth: .infinity).frame(height: 36) } }.font(.headline)
                                }.buttonStyle(.glassProminent).tint(tinta.mix(with: .black, by: 0.15)).disabled(salvata == true).accessibilityLabel(salvata == true ? "Salvata in Foto" : "Salva in Foto")
                                ShareLink(item: scatto.url) { Image(systemName: "square.and.arrow.up").font(.headline).frame(width: 36, height: 36) }.buttonStyle(.glass).accessibilityLabel("Condividi")
                            }
                        }
                    }.padding(18).opacity(vicino ? 0 : 1).allowsHitTesting(!vicino).animation(.smooth(duration: 0.25), value: vicino)
                }
                .navigationTitle("Foto dello schermo").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Chiudi", systemImage: "xmark") { chiudi() } }
                    ToolbarItem(placement: .destructiveAction) { Button("Elimina", systemImage: "trash") { chiudi(); a.elimina(scatto.url) } }
                }
        }
    }
}

/// Una foto da guardare da vicino: si allarga con due dita, due tocchi ingrandiscono proprio lì.
struct Lente: UIViewRepresentable {
    let immagine: UIImage
    @Binding var vicino: Bool
    func makeCoordinator() -> Capo { Capo() }
    func makeUIView(context: Context) -> Vetro {
        let v = Vetro(); v.delegate = context.coordinator; v.foto.image = immagine; v.addSubview(v.foto)
        v.showsVerticalScrollIndicator = false; v.showsHorizontalScrollIndicator = false; v.contentInsetAdjustmentBehavior = .never; v.decelerationRate = .fast
        v.isAccessibilityElement = true; v.accessibilityLabel = L("Foto dello schermo"); v.accessibilityTraits = .image
        let due = UITapGestureRecognizer(target: context.coordinator, action: #selector(Capo.due)); due.numberOfTapsRequired = 2; v.addGestureRecognizer(due)
        return v
    }
    func updateUIView(_ v: Vetro, context: Context) { context.coordinator.dici = { si in if vicino != si { vicino = si } } }

    final class Vetro: UIScrollView {
        let foto = UIImageView(); private var prima = CGSize.zero
        override func layoutSubviews() {
            super.layoutSubviews()
            guard let m = foto.image?.size, m.width > 0, bounds.width > 0 else { return }
            if prima != bounds.size {
                prima = bounds.size; zoomScale = 1
                // Da lontano sta tutta tra i pulsanti, con un po' d'aria; da vicino arriva a due punti veri della foto per ogni punto dell'iPhone.
                let a = safeAreaInsets, spazio = CGSize(width: bounds.width - a.left - a.right - 24, height: bounds.height - a.top - a.bottom - 24), k = min(spazio.width / m.width, spazio.height / m.height)
                foto.bounds = CGRect(x: 0, y: 0, width: m.width * k, height: m.height * k); foto.layer.cornerRadius = 10; foto.clipsToBounds = true
                contentSize = foto.bounds.size; maximumZoomScale = max(4, 2 / (k * (window?.screen.scale ?? 3)) * 1.5)
            }
            let a = zoomScale > 1.01 ? .zero : safeAreaInsets
            foto.center = CGPoint(x: contentSize.width < bounds.width ? (bounds.width + a.left - a.right) / 2 : contentSize.width / 2, y: contentSize.height < bounds.height ? (bounds.height + a.top - a.bottom) / 2 : contentSize.height / 2)
        }
        override func safeAreaInsetsDidChange() { super.safeAreaInsetsDidChange(); if zoomScale <= 1.01 { prima = .zero; setNeedsLayout() } }
    }
    final class Capo: NSObject, UIScrollViewDelegate {
        var dici: (Bool) -> Void = { _ in }
        func viewForZooming(in s: UIScrollView) -> UIView? { (s as? Vetro)?.foto }
        func scrollViewDidZoom(_ s: UIScrollView) { dici(s.zoomScale > 1.02); s.setNeedsLayout() }
        @objc func due(_ g: UITapGestureRecognizer) {
            guard let v = g.view as? Vetro else { return }
            if v.zoomScale > 1.02 { v.setZoomScale(1, animated: true); return }
            // Una schermata del Mac è larga: due tocchi la portano almeno a riempire l'altezza.
            let k = min(v.maximumZoomScale, max(2.5, v.bounds.height / max(v.foto.bounds.height, 1) * 0.8)), p = g.location(in: v.foto), w = v.bounds.width / k, h = v.bounds.height / k
            v.zoom(to: CGRect(x: p.x - w / 2, y: p.y - h / 2, width: w, height: h), animated: true)
        }
    }
}
