import AppKit
import ScreenCaptureKit
import UniformTypeIdentifiers

/// Le cartelle del Mac viste dall'iPhone: la tua cartella Inizio, iCloud Drive e i dischi collegati. Mai i file nascosti o di sistema.
nonisolated enum Cartelle {
    struct Errore: Error { let testo: String }
    static let casa = FileManager.default.homeDirectoryForCurrentUser.standardizedFileURL
    static let nuvola = casa.appending(path: "Library/Mobile Documents/com~apple~CloudDocs")

    /// "Accesso completo al disco": un permesso solo, dato una volta sul Mac, vale per ogni cartella.
    /// Si capisce provando ad aprire un file che macOS riserva a chi ce l'ha: se manca dice di no in silenzio, senza domande.
    static var tutto: Bool {
        #if DEBUG
        if let p = ProcessInfo.processInfo.environment["ZAMPINO_DISCO"] { return p == "1" }
        #endif
        for p in ["/Library/Preferences/com.apple.TimeMachine.plist", "/Library/Application Support/com.apple.TCC/TCC.db"] {
            let f = open(p, O_RDONLY)
            if f >= 0 { close(f); return true }
            if errno != ENOENT { return false }
        }
        return false
    }
    /// I posti dove macOS si metterebbe a fare domande. Senza il permesso unico non li tocchiamo nemmeno:
    /// chi è al telefono non può rispondere a una finestra sul Mac. Guarda solo il nome, mai il disco.
    static func chiusa(_ p: String) -> Bool {
        if tutto { return false }
        let u = URL(fileURLWithPath: p).standardizedFileURL.path.lowercased(), c = casa.path.lowercased()
        if u.hasPrefix("/volumes/") { return true }
        guard u.hasPrefix(c + "/") else { return false }
        let r = u.dropFirst(c.count + 1).split(separator: "/").map(String.init)
        return ["desktop", "documents", "downloads", "music", "library"].contains(r.first ?? "") || r.contains { $0.hasSuffix("library") && $0.contains(".") }
    }
    private static let nomi = ["Desktop": L("Scrivania"), "Documents": L("Documenti"), "Downloads": L("Download"), "Music": L("Musica")]

    /// Dove macOS mette di solito le foto dello schermo.
    static var foto: URL {
        #if DEBUG
        if let p = ProcessInfo.processInfo.environment["ZAMPINO_FOTO_PROVA"] { return URL(fileURLWithPath: p) }
        #endif
        let d = UserDefaults(suiteName: "com.apple.screencapture")
        if let p = d?.string(forKey: "location-screenshot") ?? d?.string(forKey: "location") {
            let u = URL(fileURLWithPath: (p as NSString).expandingTildeInPath)
            var cartella: ObjCBool = false
            if !chiusa(u.path), FileManager.default.fileExists(atPath: u.path, isDirectory: &cartella), cartella.boolValue { return u }
        }
        let s = casa.appending(path: "Desktop")
        guard chiusa(s.path) else { return s }
        let r = casa.appending(path: "Pictures/Zampino"); try? FileManager.default.createDirectory(at: r, withIntermediateDirectories: true); return r
    }

    static func luoghi() -> Cartella {
        var v: [Voce] = []
        func metti(_ u: URL, _ n: String, _ s: String) { if FileManager.default.fileExists(atPath: u.path) { v.append(Voce(percorso: u.path, nome: n, cartella: true, simbolo: s)) } }
        metti(casa.appending(path: "Desktop"), L("Scrivania"), "menubar.dock.rectangle")
        metti(casa.appending(path: "Documents"), L("Documenti"), "doc.text.fill")
        metti(casa.appending(path: "Downloads"), L("Download"), "arrow.down.circle.fill")
        metti(casa.appending(path: "Pictures"), L("Immagini"), "photo.fill")
        metti(casa.appending(path: "Movies"), L("Filmati"), "film.fill")
        metti(casa.appending(path: "Music"), L("Musica"), "music.note")
        if FileManager.default.fileExists(atPath: nuvola.deletingLastPathComponent().path) { v.append(Voce(percorso: nuvola.path, nome: "iCloud Drive", cartella: true, simbolo: "icloud.fill")) }
        metti(casa, L("Inizio"), "house.fill")
        for d in FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: [.volumeNameKey], options: .skipHiddenVolumes) ?? [] where d.path.hasPrefix("/Volumes/") {
            metti(d, (try? d.resourceValues(forKeys: [.volumeNameKey]).volumeName) ?? d.lastPathComponent, "externaldrive.fill")
        }
        return Cartella(percorso: "", voci: v, bloccata: !tutto)
    }

    /// Un percorso chiesto dal telefono vale solo se, seguiti i collegamenti, resta dentro i posti che mostriamo.
    static func lecito(_ p: String) -> URL? {
        let u = URL(fileURLWithPath: p).resolvingSymlinksInPath().standardizedFileURL
        func dentro(_ b: String) -> Bool { u.path == b || u.path.hasPrefix(b + "/") }
        guard dentro(casa.path) || u.path.hasPrefix("/Volumes/"), !u.pathComponents.contains(where: { $0.hasPrefix(".") }) else { return nil }
        if dentro(casa.appending(path: "Library").path), !dentro(nuvola.path) { return nil }
        return u
    }

    static func spiega(_ e: any Error) -> String {
        let n = e as NSError
        if n.code == NSFileReadNoPermissionError || (n.userInfo[NSUnderlyingErrorKey] as? NSError)?.code == Int(EPERM) {
            return L("Il Mac tiene chiusa questa cartella anche a me.")
        }
        return n.localizedDescription
    }

    static func elenco(_ p: String) -> Cartella {
        if chiusa(p) { return Cartella(percorso: p, voci: [], bloccata: true) }
        guard let u = lecito(p) else { return Cartella(percorso: p, voci: [], problema: L("Questa cartella non si può aprire dall’iPhone.")) }
        if chiusa(u.path) { return Cartella(percorso: p, voci: [], bloccata: true) }
        let k: Set<URLResourceKey> = [.isDirectoryKey, .isPackageKey, .fileSizeKey, .contentModificationDateKey]
        do {
            let l = try FileManager.default.contentsOfDirectory(at: u, includingPropertiesForKeys: Array(k), options: .skipsHiddenFiles)
            var v = l.compactMap { f -> Voce? in
                if chiusa(f.path) { return nomi[f.lastPathComponent].map { Voce(percorso: f.path, nome: $0, cartella: true) } }
                guard lecito(f.path) != nil else { return nil }
                let r = try? f.resourceValues(forKeys: k), cartella = r?.isDirectory == true && r?.isPackage != true
                let nome = cartella ? (try? f.resourceValues(forKeys: [.localizedNameKey]).localizedName) ?? f.lastPathComponent : f.lastPathComponent
                return Voce(percorso: f.path, nome: nome, cartella: cartella, byte: r?.fileSize ?? 0, data: r?.contentModificationDate)
            }
            v.sort { $0.cartella != $1.cartella ? $0.cartella : $0.nome.localizedStandardCompare($1.nome) == .orderedAscending }
            return Cartella(percorso: p, voci: Array(v.prefix(4000)))
        } catch { return Cartella(percorso: p, voci: [], problema: spiega(error)) }
    }

    /// Un file così com'è; le cartelle travestite da file (.app, .pages…) diventano uno zip. `via` = da buttare dopo.
    static func pronto(_ p: String) throws -> (file: URL, nome: String, via: Bool) {
        let serve = Errore(testo: L("Prima serve il permesso per i file: sul Mac apri Zampino e premi Attiva. Una volta sola."))
        if chiusa(p) { throw serve }
        guard let u = lecito(p) else { throw Errore(testo: L("Questo file non si può prendere dall’iPhone.")) }
        if chiusa(u.path) { throw serve }
        do {
            guard try u.resourceValues(forKeys: [.isDirectoryKey]).isDirectory == true else { return (u, u.lastPathComponent, false) }
            var esito: Result<URL, any Error> = .failure(Errore(testo: L("Non sono riuscito a preparare il file."))), e: NSError?
            NSFileCoordinator().coordinate(readingItemAt: u, options: .forUploading, error: &e) { z in
                esito = Result { let t = temporaneo("zip"); try FileManager.default.moveItem(at: z, to: t); return t }
            }
            if let e { throw e }
            return (try esito.get(), u.lastPathComponent + ".zip", true)
        } catch let e as Errore { throw e } catch { throw Errore(testo: spiega(error)) }
    }
    static func temporaneo(_ est: String) -> URL { FileManager.default.temporaryDirectory.appending(path: "zampino-\(UUID().uuidString).\(est)") }
}

/// La foto dello schermo intero, senza riquadri e senza la freccia.
enum Scatto {
    static func fai(senza: Set<CGWindowID>) async throws -> (file: URL, nome: String, via: Bool) {
        guard CGPreflightScreenCaptureAccess() else { throw Cartelle.Errore(testo: L("Sul Mac apri Zampino e attiva “Vedere lo schermo dall’iPhone”.")) }
        let c = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
        let q = CGEvent(source: nil)?.location ?? .zero
        guard let d = c.displays.first(where: { $0.frame.contains(q) }) ?? c.displays.first else { throw Cartelle.Errore(testo: L("Non vedo nessuno schermo acceso.")) }
        let f = Schermo.filtro(d, c, senza), k = SCStreamConfiguration()
        k.width = Int(Double(d.width) * Double(f.pointPixelScale)); k.height = Int(Double(d.height) * Double(f.pointPixelScale))
        k.showsCursor = false; k.captureResolution = .best
        let i = try await SCScreenshotManager.captureImage(contentFilter: f, configuration: k)
        let o = DateFormatter(), adesso = Date.now; o.locale = Locale(identifier: "en_US_POSIX"); o.dateFormat = "yyyy-MM-dd"
        let giorno = o.string(from: adesso); o.dateFormat = "HH.mm.ss"
        let nome = L("Schermata \(giorno) alle \(o.string(from: adesso))") + ".png", t = Cartelle.temporaneo("png")
        let riuscita = await Task.detached {
            guard let s = CGImageDestinationCreateWithURL(t as CFURL, UTType.png.identifier as CFString, 1, nil) else { return false }
            CGImageDestinationAddImage(s, i, nil); return CGImageDestinationFinalize(s)
        }.value
        guard riuscita else { throw Cartelle.Errore(testo: L("La foto non è riuscita.")) }
        // Una copia resta sul Mac, dove finiscono sempre (o in Immagini › Zampino, se lì macOS farebbe domande).
        let copia = Cartelle.temporaneo("png"); try? FileManager.default.copyItem(at: t, to: copia)
        Task.detached { try? FileManager.default.moveItem(at: copia, to: Cartelle.foto.appending(path: nome)); try? FileManager.default.removeItem(at: copia) }
        return (t, nome, true)
    }
}

extension Cliente {
    /// Manda un file a pezzi: il prossimo parte solo quando il precedente è uscito, così anche un film non riempie la memoria.
    func spedisci(_ id: Int, _ prepara: @escaping () async throws -> (file: URL, nome: String, via: Bool)) {
        spedizioni[id] = Task { [weak self, canale] in
            var buttare: URL?
            defer { if let buttare { try? FileManager.default.removeItem(at: buttare) }; self?.spedizioni[id] = nil }
            do {
                let p = try await prepara(); if p.via { buttare = p.file }
                let h = try FileHandle(forReadingFrom: p.file); defer { try? h.close() }
                let byte = Int(try h.seekToEnd()); try h.seek(toOffset: 0)
                canale.manda(Notizia.arriva(id: id, nome: p.nome, byte: byte))
                while !Task.isCancelled, let d = try await Task.detached(operation: { try h.read(upToCount: 262_144) }).value, !d.isEmpty {
                    guard await canale.mandaPezzo(id, d) else { return }
                }
                if !Task.isCancelled { canale.manda(Notizia.arrivato(id: id, problema: nil)) }
            } catch { canale.manda(Notizia.arrivato(id: id, problema: (error as? Cartelle.Errore)?.testo ?? error.localizedDescription)) }
        }
    }
}
