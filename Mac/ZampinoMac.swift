import AppKit
import ServiceManagement
import SwiftUI

@main struct ZampinoMac: App {
    @State private var server = Server()
    @NSApplicationDelegateAdaptor(Delegato.self) private var delegato
    var body: some Scene {
        MenuBarExtra { Menu(server: server) } label: { Zampa(server: server) }
        Window("Zampino", id: "casa") { Casa(server: server) }
            .windowResizability(.contentSize).zitta()
            .commands { CommandGroup(replacing: .appTermination) { Button("Esci da Zampino") { Delegato.esco() }.keyboardShortcut("q") } }
    }
}

extension Scene {
    /// La finestra la apre il Delegato, quando serve. Prima di macOS 15 si apre da sola: ci pensa lui a chiuderla.
    func zitta() -> some Scene { if #available(macOS 15, *) { return defaultLaunchBehavior(.suppressed).restorationBehavior(.disabled) } else { return self } }
}

/// La zampa in alto. È sempre lì, quindi è lei che sa aprire la finestra.
struct Zampa: View {
    let server: Server
    @Environment(\.openWindow) private var apri
    var body: some View {
        Image(systemName: server.collegati.isEmpty ? "pawprint" : "pawprint.fill").accessibilityLabel(Text(verbatim: "Zampino"))
            .onAppear { Delegato.apri = { apri(id: "casa"); if !inProva { NSApp.activate() } }; Delegato.primaVolta() }
    }
}

final class Delegato: NSObject, NSApplicationDelegate {
    static var apri: (() -> Void)?
    private static var voglio: Bool?
    /// Chi apre Zampino con un doppio clic vuole vederla. All'accensione del Mac, invece, si fa avanti solo se c'è qualcosa da sistemare.
    func applicationDidFinishLaunching(_ n: Notification) {
        Stella.conta()
        let e = NSAppleEventManager.shared().currentAppleEvent
        let conIlMac = e?.eventID == kAEOpenApplication && e?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem || ProcessInfo.processInfo.systemUptime < 180 && SMAppService.mainApp.status == .enabled
        let daSe = Ripresa.riaperto() || conIlMac
        Self.voglio = !inProva && !Server.aspetta && (!daSe || !Server.pronto)
        #if DEBUG
        if ProcessInfo.processInfo.environment["ZAMPINO_APRI_PROVA"] != nil { Self.voglio = !conIlMac; print("con il Mac:", conIlMac) }
        #endif
        if Self.voglio == false, #unavailable(macOS 15) { NSApp.windows.filter { $0.identifier?.rawValue.hasPrefix("casa") == true }.forEach { $0.close() } }
        Self.primaVolta()
    }
    /// Servono tutte e due: sapere se aprirla e chi la apre. Non si sa quale arriva prima.
    static func primaVolta() { guard let v = voglio, let apri else { return }; voglio = nil; if v { apri() } }
    /// Doppio clic sull'app, o clic nel Dock, quando è già accesa.
    func applicationShouldHandleReopen(_ a: NSApplication, hasVisibleWindows: Bool) -> Bool { Self.apri?(); return false }
    /// Con ⌘Q molti vogliono solo togliere la finestra: ma se Zampino si chiude, il telefono non trova più il Mac.
    static func esco() {
        let a = NSAlert(); a.messageText = L("Chiudo tutto o solo la finestra?"); a.informativeText = L("Se esci, il telefono non può più comandare questo Mac.")
        a.addButton(withTitle: L("Solo la finestra")); a.addButton(withTitle: L("Esci da Zampino"))
        if a.runModal() == .alertFirstButtonReturn { NSApp.windows.first { $0.identifier?.rawValue.hasPrefix("casa") == true }?.close() } else { NSApp.terminate(nil) }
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

/// Il menu della zampa: solo le cose veloci. Il resto sta nella finestra.
struct Menu: View {
    let server: Server
    private func vai(_ s: Stanza) { server.stanza = s; Delegato.apri?() }
    var body: some View {
        if server.collegati.isEmpty { Text("Nessun telefono collegato") } else { ForEach(server.collegati, id: \.self) { Text("Comanda: \($0)") } }
        Divider()
        Button("Apri Zampino…") { vai(.mac) }.keyboardShortcut("o")
        if server.serveSi { Button("Ritrova il tuo iPhone…") { vai(.mac) } } else { Button("Collega un iPhone…") { vai(.telefoni); server.mostraCodice = true } }
        Divider()
        Toggle("Raggiungibile da fuori casa", isOn: Binding { server.fuori.attivo } set: { server.fuori.metti($0) })
        if let v = server.insonne.sessione {
            Button(v.app != nil ? "Smetti di tenerlo sveglio (finché è aperta \(v.nomeApp ?? L("l’app")))" : server.insonne.fine.map { "Smetti di tenerlo sveglio (fino alle \($0.formatted(.dateTime.hour().minute())))" } ?? "Smetti di tenerlo sveglio") { server.insonne.basta() }
        } else {
            SwiftUI.Menu("Tieni sveglio") { ForEach([(L("30 minuti"), 1800.0), (L("1 ora"), 3600), (L("3 ore"), 10800), (L("Finché non lo fermo"), 0)], id: \.0) { n, s in Button(n) { server.insonne.metti(Veglia(restano: s == 0 ? nil : s)) } } }
        }
        // Il telefono manda qui chi non l'ha ancora dato.
        if server.custode.permesso != .si { Button("Permetti a Zampino di spegnere il Mac…") { server.custode.permetti() } }
        if let n = server.novita.nuova { Button("Aggiorna a Zampino \(n)…") { vai(.mac); server.novita.aggiorna() }.disabled(server.novita.lavora) }
        Divider()
        Button("Esci da Zampino") { NSApp.terminate(nil) }.keyboardShortcut("q")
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
