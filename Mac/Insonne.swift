import AppKit
import IOKit.ps
import IOKit.pwr_mgt
import os
import SwiftUI

/// Tiene sveglio il Mac: per un po', finché un'app è aperta, o finché non lo dici tu. Anche chiuso e anche senza corrente, se vuoi.
/// Alla fine lo lascia dormire come sempre, oppure lo spegne.
@Observable final class Insonne {
    private(set) var sessione: Veglia?
    private(set) var fine: Date?
    /// Qualcun altro (non Zampino) ha detto a macOS di non dormire mai.
    private(set) var giaSveglio = false
    var suCambio: () -> Void = {}
    var suAvviso: (String) -> Void = { _ in }
    var suSpegni: () -> Void = {}
    /// Chiuso e senza corrente deve restare acceso: chi lo spegne dopo tre minuti intanto aspetta.
    var copre: Bool { sessione.map { $0.chiuso && $0.batteria && !$0.pausa } ?? false }
    @ObservationIgnored private var sistema: IOPMAssertionID = 0
    @ObservationIgnored private var video: IOPMAssertionID = 0
    @ObservationIgnored private var filo: io_connect_t = 0
    @ObservationIgnored private var coperchio = false
    @ObservationIgnored private var conto: NSPanel?
    @ObservationIgnored private let d = UserDefaults.standard
    @ObservationIgnored private let diario = Logger(subsystem: firma, category: "insonne")
    static let minimo = 0.15

    /// Da come lo vede l'iPhone: quanto manca, non a che ora, perché i due orologi possono non andare d'accordo.
    var adesso: Veglia? { sessione.map { var v = $0; v.restano = fine.map { max(0, $0.timeIntervalSinceNow) }; return v } }

    init() {
        if !inProva {
            // Ripreso dopo un aggiornamento o un riavvio, se il tempo non è già finito.
            if let b = d.data(forKey: "veglia"), let v = try? JSONDecoder().decode(Veglia.self, from: b) {
                let f = d.object(forKey: "vegliaFine") as? Date
                if f.map({ $0 > .now }) ?? (v.restano == nil) { sessione = v; fine = f } else { dimentica() }
            }
            if sessione == nil, d.bool(forKey: "coperchioTenuto") { tieniCoperchio(false, sempre: true) }
        }
        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.molla() } }
        Task { [weak self] in while let self { self.batti(); try? await Task.sleep(for: .seconds(self.sessione == nil ? 5 : 1)) } }
    }

    func metti(_ v: Veglia?) {
        guard var v else { basta(); return }
        if let r = v.restano { let s = min(max(r, 5), 7 * 86400); fine = .now + s; v.restano = s; v.tutti = max(v.tutti ?? s, s) } else { fine = nil; v.tutti = nil }
        v.pausa = false; sessione = v
        if !inProva { d.set(try? JSONEncoder().encode(v), forKey: "veglia"); d.set(fine, forKey: "vegliaFine") }
        diario.notice("sveglio: \(v.restano ?? -1, privacy: .public) s, chiuso \(v.chiuso, privacy: .public), batteria \(v.batteria, privacy: .public), schermo \(v.schermo, privacy: .public), poi spegni \(v.poiSpegni, privacy: .public)")
        batti(); suCambio()
    }
    func basta() { guard sessione != nil else { return }; sessione = nil; fine = nil; dimentica(); molla(); suCambio() }
    func ancora(_ s: Double) { if var v = adesso { v.restano = (v.restano ?? 0) + s; metti(v) } }
    private func dimentica() { if !inProva { d.removeObject(forKey: "veglia"); d.removeObject(forKey: "vegliaFine") } }

    private func batti() {
        let g = Custode.leggi("SleepDisabled") as? Bool ?? false
        if g != giaSveglio { giaSveglio = g; suCambio() }
        guard var v = sessione else { return }
        if let a = v.app, !NSWorkspace.shared.runningApplications.contains(where: { $0.bundleIdentifier == a }) {
            // L'app è stata chiusa: se poi va spento, un minuto per ripensarci.
            guard v.poiSpegni else { finita(); return }
            v.app = nil; v.restano = 60; v.tutti = 60; metti(v); return
        }
        if let fine, fine <= .now { finita(spegni: v.poiSpegni); return }
        let batteria = Custode.aBatteria()
        if batteria, v.batteria, let l = Custode.carica(), l <= Self.minimo { suAvviso(L("Batteria al \(Int(l * 100))%: non lo tengo più sveglio.")); finita(); return }
        if v.pausa != (batteria && !v.batteria) { v.pausa.toggle(); sessione = v; suCambio() }
        tieni(&sistema, !v.pausa, kIOPMAssertionTypePreventUserIdleSystemSleep); tieni(&video, !v.pausa && v.schermo, kIOPMAssertionTypePreventUserIdleDisplaySleep)
        tieniCoperchio(!v.pausa && v.chiuso)
        if v.poiSpegni, let fine, fine.timeIntervalSinceNow <= 60 { mostraConto(fine) } else { chiudiConto() }
    }
    private func finita(spegni: Bool = false) { diario.notice("finito, spengo: \(spegni, privacy: .public)"); basta(); if spegni { suSpegni() } }
    private func molla() { tieni(&sistema, false, ""); tieni(&video, false, ""); tieniCoperchio(false); chiudiConto() }

    private func tieni(_ id: inout IOPMAssertionID, _ si: Bool, _ tipo: String) {
        if si, id == 0 { IOPMAssertionCreateWithName(tipo as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn), L("Zampino lo tiene sveglio") as CFString, &id) } else if !si, id != 0 { IOPMAssertionRelease(id); id = 0 }
    }
    /// Chiudere il coperchio non lo addormenta. È lo stesso comando che usano le altre app di questo tipo; va ripetuto, perché macOS ogni tanto se lo dimentica.
    private func tieniCoperchio(_ si: Bool, sempre: Bool = false) {
        guard si || coperchio || sempre else { return }
        if filo == 0 { let r = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain")); IOServiceOpen(r, mach_task_self_, 0, &filo); IOObjectRelease(r) }
        var v: UInt64 = si ? 1 : 0
        let e = IOConnectCallScalarMethod(filo, UInt32(kPMSetClamshellSleepState), &v, 1, nil, nil)
        if e != KERN_SUCCESS, si, !coperchio { diario.error("coperchio: \(e, privacy: .public)") }
        coperchio = si; if !inProva { d.set(si, forKey: "coperchioTenuto") }
    }

    // MARK: L'ultimo minuto

    private func mostraConto(_ f: Date) {
        if conto == nil {
            suAvviso(L("Tra un minuto spengo il Mac."))
            let p = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            p.level = .statusBar; p.isOpaque = false; p.backgroundColor = .clear; p.hasShadow = false; p.hidesOnDeactivate = false; p.isReleasedWhenClosed = false; p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            p.contentView = Pronta(rootView: Conto(insonne: self)); p.setContentSize(p.contentView!.fittingSize)
            if let s = NSScreen.main?.visibleFrame { p.setFrameTopLeftPoint(NSPoint(x: s.midX - p.frame.width / 2, y: s.maxY - 12)) }
            p.orderFrontRegardless(); conto = p
        }
    }
    private func chiudiConto() { conto?.orderOut(nil); conto = nil }
}

/// Risponde al primo clic anche quando davanti c'è un'altra app.
final class Pronta<V: View>: NSHostingView<V> { override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true } }

extension View {
    /// Liquid Glass dove c'è, altrimenti il vetro dei macOS di prima.
    @ViewBuilder func vetro() -> some View { if #available(macOS 26, *) { glassEffect(.regular, in: .capsule) } else { background(.ultraThickMaterial, in: .capsule).overlay { Capsule().strokeBorder(.white.opacity(0.16)) } } }
}

/// Sul Mac, nell'ultimo minuto: chi ci sta lavorando deve poterlo fermare.
struct Conto: View {
    let insonne: Insonne
    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: "power").font(.title2.weight(.semibold)).foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text("Tra poco mi spengo").font(.headline)
                if let f = insonne.fine, f > .now { Text(timerInterval: .now...f, countsDown: true).font(.title3.weight(.bold).monospacedDigit()) }
            }.frame(width: 150, alignment: .leading)
            tasto(L("Altri 30 minuti"), .white.opacity(0.14), .white) { insonne.ancora(1800) }
            tasto(L("Non spegnere"), .orange, .black) { insonne.basta() }
        }
        .padding(.horizontal, 20).padding(.vertical, 14).vetro().padding(12).fixedSize().environment(\.colorScheme, .dark)
    }
    /// Disegnati a mano: la finestrella non è mai quella attiva, e i pulsanti di sistema lì sembrano spenti.
    private func tasto(_ t: String, _ fondo: Color, _ testo: Color, _ fai: @escaping () -> Void) -> some View {
        Button(action: fai) { Text(t).font(.body.weight(.semibold)).foregroundStyle(testo).padding(.horizontal, 16).frame(height: 34).background(fondo, in: .capsule).contentShape(.capsule) }.buttonStyle(.plain)
    }
}
