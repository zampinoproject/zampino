import AppKit
import CoreImage.CIFilterBuiltins
import ServiceManagement
import SwiftUI

@main struct ZampinoMac: App {
    @State private var server = Server()
    @NSApplicationDelegateAdaptor(Delegato.self) private var delegato
    var body: some Scene {
        MenuBarExtra("Zampino", systemImage: server.collegati.isEmpty ? "pawprint" : "pawprint.fill") { Menu(server: server) }
        Window("Zampino", id: "abbina") { Abbina(server: server) }
            .windowResizability(.contentSize).windowStyle(.hiddenTitleBar).zitta(inProva || server.tuttoPronto || server.aspettaPermessi)
    }
}

extension Scene {
    /// La finestra si apre da sola solo se c'è qualcosa da sistemare. Prima di macOS 15 non si può dire: ci pensa il Delegato a chiuderla.
    func zitta(_ si: Bool) -> some Scene { if #available(macOS 15, *) { return defaultLaunchBehavior(si ? .suppressed : .presented).restorationBehavior(.disabled) } else { return self } }
}

final class Delegato: NSObject, NSApplicationDelegate {
    /// All'avvio si fa avanti solo se c'è ancora qualcosa da sistemare.
    func applicationDidFinishLaunching(_ n: Notification) {
        let zitta = inProva || Server.pronto || Server.aspetta
        if !zitta { NSApp.activate() } else if #unavailable(macOS 15) { NSApp.windows.filter { $0.identifier?.rawValue.hasPrefix("abbina") == true }.forEach { $0.close() } }
    }
}

/// Le copie di prova lavorano in silenzio: una loro finestra sembrerebbe quella vera a cui mancano i permessi.
var inProva: Bool {
    #if DEBUG
    ProcessInfo.processInfo.environment["ZAMPINO_CHIAVE_PROVA"] != nil
    #else
    false
    #endif
}

struct Menu: View {
    let server: Server
    @Environment(\.openWindow) private var apri
    @State private var allAvvio = SMAppService.mainApp.status == .enabled
    var body: some View {
        if server.collegati.isEmpty { Text("Nessun iPhone collegato") } else { ForEach(server.collegati, id: \.self) { Text("Comanda: \($0)") } }
        Divider()
        if server.serveSi { Button("Ritrova il tuo iPhone…") { apri(id: "abbina"); NSApp.activate() } } else {
            Button(server.abbinato ? "Collega un altro iPhone…" : "Collega un iPhone…") { server.mostraCodice = true; apri(id: "abbina"); NSApp.activate() }
        }
        if !server.telefoni.isEmpty {
            SwiftUI.Menu("I tuoi iPhone") {
                ForEach(server.telefoni) { t in Button("Scollega \(t.nome) (\(t.visto.formatted(.relative(presentation: .named))))") { server.scollega(t) } }
                if server.telefoni.count > 1 { Divider(); Button("Scollega tutti") { server.scollegaTutti() } }
            }
        }
        Toggle("Raggiungibile da fuori casa", isOn: Binding { server.fuori.attivo } set: { server.fuori.metti($0) })
        Toggle("Aura attorno allo schermo", isOn: Binding { server.aloneAttivo } set: { server.aloneAttivo = $0 })
        if let v = server.insonne.sessione {
            Button(v.app != nil ? "Smetti di tenerlo sveglio (finché è aperta \(v.nomeApp ?? L("l’app")))" : server.insonne.fine.map { "Smetti di tenerlo sveglio (fino alle \($0.formatted(.dateTime.hour().minute())))" } ?? "Smetti di tenerlo sveglio") { server.insonne.basta() }
        } else {
            SwiftUI.Menu("Tieni sveglio") { ForEach([(L("30 minuti"), 1800.0), (L("1 ora"), 3600), (L("3 ore"), 10800), (L("Finché non lo fermo"), 0)], id: \.0) { n, s in Button(n) { server.insonne.metti(Veglia(restano: s == 0 ? nil : s)) } } }
        }
        Toggle("Spegni se resta chiuso senza corrente", isOn: Binding { server.custode.attivo } set: { v in server.custode.metti(v); if v { Task { await server.custode.controlla(chiedi: true) } } })
        Toggle("Spegni anche con cose non salvate", isOn: Binding { server.custode.perForza } set: { server.custode.perForza = $0 })
        if server.custode.permesso != .si {
            Button("Permetti a Zampino di spegnere il Mac…") {
                if server.custode.permesso == .no, let u = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation") { NSWorkspace.shared.open(u) } else { Task { await server.custode.controlla(chiedi: true) } }
            }
        }
        Toggle("Apri all’avvio del Mac", isOn: $allAvvio).onChange(of: allAvvio) { _, v in try? v ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister() }
        Toggle("Cerca aggiornamenti", isOn: Binding { server.novita.cerca } set: { server.novita.cerca = $0 })
        if let n = server.novita.nuova { Button("C’è Zampino \(n): scaricalo…") { server.novita.apri() } }
        Button("Privacy e note legali") { let it = Bundle.main.preferredLocalizations.first == "it"; if let u = URL(string: "https://getzampino.com/\(it ? "" : "en/")privacy/") { NSWorkspace.shared.open(u) } }
        Divider()
        Button("Esci da Zampino") { NSApp.terminate(nil) }.keyboardShortcut("q")
    }
}

struct Abbina: View {
    let server: Server
    @Environment(\.dismissWindow) private var chiudi
    @State private var allAvvio = SMAppService.mainApp.status == .enabled
    private var codice: Bool { !server.abbinato || server.mostraCodice }
    private var collegato: Bool { !server.collegati.isEmpty }
    var body: some View {
        ZStack { if server.serveSi { Conferma(chiedo: server.chiedo, negato: server.negato) { server.ritrova() } } else { tutto } }
        .padding(36).padding(.top, 6)
        .animation(.smooth, value: codice).animation(.smooth, value: server.serveSi)
        // Appena l'iPhone si collega il codice sparisce e, se non manca niente, la finestra si toglie di mezzo da sola.
        .onChange(of: server.collegati.count) { prima, ora in if ora > prima { salutami() } }
        .onChange(of: server.serveSi) { _, ora in if !ora { salutami() } }
        // Il codice serve solo mentre lo si guarda.
        .onDisappear { server.mostraCodice = false; server.dalBrowser = false }
    }
    private func salutami() {
        guard server.tuttoPronto else { return }
        Task { try? await Task.sleep(for: .seconds(3)); if server.tuttoPronto, !server.mostraCodice { chiudi(id: "abbina") } }
    }
    private var tutto: some View {
        HStack(alignment: .center, spacing: 34) {
            VStack(spacing: 14) {
                if codice {
                    if let q = qr { Image(nsImage: q).interpolation(.none).resizable().frame(width: 210, height: 210).padding(16).background(.white, in: .rect(cornerRadius: 28)) }
                    Text("Il codice è come una chiave: non mandarlo a nessuno.").font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(width: 240)
                    Button(server.dalBrowser ? "Ho l’app sull’iPhone" : "Senza app, dal browser") { withAnimation(.smooth) { server.dalBrowser.toggle() } }.buttonStyle(.link)
                } else {
                    Image(systemName: collegato ? "iphone.radiowaves.left.and.right" : "iphone").font(.system(size: 76, weight: .light)).symbolEffect(.variableColor.iterative, options: .nonRepeating, value: collegato).foregroundStyle(collegato ? .primary : .secondary).frame(width: 242, height: 150)
                    Button("Collega un altro iPhone") { withAnimation(.smooth) { server.mostraCodice = true } }
                }
            }.frame(width: 242)
            VStack(alignment: .leading, spacing: 18) {
                Text(codice ? "Metti lo zampino\nsu questo Mac" : collegato ? "Collegato" : "Già abbinato").font(.system(size: 30, weight: .bold, design: .rounded))
                Text(codice ? (server.dalBrowser ? "Inquadra il codice con la Fotocamera del telefono e tocca il link. Per trovarsi passano da internet, cifrati." : "Apri Zampino sull’iPhone e inquadra il codice.") : collegato ? (server.aloneAttivo ? "Quando guardi lo schermo dall’iPhone, qui attorno c’è un’aura. Dal telefono non si vede." : "L’iPhone sta comandando questo Mac.") : "Apri Zampino sull’iPhone: si collega da solo.").foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                Permesso(ok: server.maniLibere, titolo: "Muovere mouse e tasti", dove: "Accessibilità") {
                    AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
                }
                Permesso(ok: server.occhiAperti, titolo: "Vedere lo schermo dall’iPhone", dove: "Registrazione schermo") { CGRequestScreenCaptureAccess() }
                Permesso(ok: server.fileAperti, titolo: "Aprire i file dall’iPhone", dove: "Accesso completo al disco", facoltativo: true) { server.chiediFile() }
                Permesso(ok: server.fuori.attivo, titolo: "Comandarlo da fuori casa", dove: "via internet, cifrato", facoltativo: true) { server.fuori.metti(true) }
                if server.abbinato, !allAvvio { Toggle("Apri all’avvio del Mac", isOn: $allAvvio).onChange(of: allAvvio) { _, v in if v { try? SMAppService.mainApp.register() } } }
                if let e = server.errore { Text("La rete non risponde: \(e)").font(.caption).foregroundStyle(.red) }
            }.frame(width: 290, alignment: .leading)
        }
    }
    private var qr: NSImage? {
        let f = CIFilter.qrCodeGenerator(); f.message = Data((server.dalBrowser ? server.codiceWeb : server.codice).utf8); f.correctionLevel = "M"
        guard let o = f.outputImage, let c = CIContext().createCGImage(o, from: o.extent) else { return nil }
        return NSImage(cgImage: c, size: o.extent.size)
    }
}

/// Dopo un aggiornamento: prima si spiega, poi compare la domanda di macOS.
struct Conferma: View {
    let chiedo: Bool, negato: Bool
    let vai: () -> Void
    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "lock.iphone").font(.system(size: 64, weight: .light)).foregroundStyle(.orange)
            Text("Mi serve un sì").font(.system(size: 30, weight: .bold, design: .rounded))
            Text("Dopo un aggiornamento, per ritrovare il tuo iPhone, macOS ti chiede la password di questo Mac: scrivila e premi “Consenti sempre”.").multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            Button(negato ? "Riprova" : "Continua", action: vai).buttonStyle(.borderedProminent).tint(.orange).controlSize(.large).keyboardShortcut(.defaultAction).disabled(chiedo)
            Text(chiedo ? "Rispondi nella finestra di macOS." : negato ? "Senza il tuo sì l’iPhone non può collegarsi." : "Te lo chiede una volta per aggiornamento.").font(.caption).foregroundStyle(.secondary)
        }.frame(width: 340)
    }
}

struct Permesso: View {
    let ok: Bool, titolo: LocalizedStringKey, dove: LocalizedStringKey
    var facoltativo = false
    let chiedi: () -> Void
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: ok ? "checkmark.circle.fill" : "circle.dashed").font(.title2).foregroundStyle(ok ? .green : facoltativo ? .secondary : .orange)
            VStack(alignment: .leading, spacing: 2) {
                Text(titolo).fontWeight(.medium)
                Group { if ok { Text("Attivo") } else if facoltativo { Text("Facoltativo: ") + Text(dove) } else { Text("Manca: ") + Text(dove) } }.font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if !ok { Button("Attiva", action: chiedi) }
        }
    }
}

#if DEBUG
/// Per provare: la finestra per abbinare, disegnata in un file senza farla comparire sullo schermo.
enum Ritratto {
    static func fai(_ s: Server, _ dove: String) {
        let v = NSHostingView(rootView: Abbina(server: s).background(Color(nsColor: .windowBackgroundColor))); v.frame.size = v.fittingSize
        let w = NSWindow(contentRect: v.frame, styleMask: .borderless, backing: .buffered, defer: false); w.isReleasedWhenClosed = false; w.contentView = v
        Task { try? await Task.sleep(for: .seconds(1)); v.frame.size = v.fittingSize; v.layoutSubtreeIfNeeded()
            if let b = v.bitmapImageRepForCachingDisplay(in: v.bounds) { v.cacheDisplay(in: v.bounds, to: b); try? b.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: dove)) }; w.close() }
    }
}
#endif
