import AppKit

/// Un filo di luce attorno allo schermo del Mac finché un iPhone lo comanda, dello stesso colore che ha il telefono.
/// Si vede solo sul Mac: dal vivo e nelle foto dello schermo non c'è. Si muove quando arriva e quando va via, poi sta fermo: da acceso non costa niente.
final class Alone {
    private static let spesso = 48.0
    private final class Striscia { let livello = CALayer(), dove: CGRect, maschera: CGImage?, asse: String; init(_ d: CGRect, _ m: CGImage?, _ a: String, _ ancora: CGPoint) { dove = d; maschera = m; asse = a; livello.anchorPoint = ancora; livello.frame = d; livello.opacity = 0 } }
    private var finestre: [(NSPanel, [Striscia])] = []
    private var acceso = false, colore = [0.9, 0.5, 0.3]
    /// Le finestre dell'alone, da lasciare fuori quando si guarda o si fotografa lo schermo.
    var numeri: Set<CGWindowID> { visibileATutti ? [] : Set(finestre.map { CGWindowID($0.0.windowNumber) }) }
    /// Quando le finestre cambiano, chi sta trasmettendo lo schermo deve rifare i conti.
    var suCambio: () -> Void = {}
    private var visibileATutti: Bool {
        #if DEBUG
        ProcessInfo.processInfo.environment["ZAMPINO_ALONE_PROVA"] == "visibile"
        #else
        false
        #endif
    }

    init() {
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { guard let self, !self.finestre.isEmpty else { return }; self.costruisci(); if self.acceso { self.finestre.flatMap(\.1).forEach { $0.livello.opacity = 1 } } }
        }
    }

    func accendi(_ si: Bool) {
        guard si != acceso else { return }
        acceso = si
        if si, finestre.isEmpty { costruisci() }
        let fermo = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        for s in finestre.flatMap(\.1) {
            let l = s.livello, prima = l.presentation()?.opacity ?? l.opacity
            CATransaction.begin(); CATransaction.setDisableActions(true); l.opacity = si ? 1 : 0; CATransaction.commit()
            l.removeAllAnimations()
            let o = CABasicAnimation(keyPath: "opacity"); o.fromValue = prima; o.toValue = l.opacity; o.duration = si ? 0.35 : 0.7; o.fillMode = .backwards
            guard si, !fermo else { l.add(o, forKey: "luce"); continue }
            // La luce parte dal centro in basso, sale ai lati e si chiude in alto.
            let ritardo = s.asse == "sotto" ? 0 : s.asse == "lato" ? 0.28 : 0.62, t = CACurrentMediaTime() + ritardo
            let c = CABasicAnimation(keyPath: s.asse == "lato" ? "transform.scale.y" : "transform.scale.x"); c.fromValue = 0.001; c.toValue = 1; c.duration = 0.42; c.beginTime = t; c.fillMode = .backwards
            c.timingFunction = CAMediaTimingFunction(name: s.asse == "sopra" ? .easeOut : s.asse == "sotto" ? .easeIn : .linear)
            o.beginTime = t; o.duration = 0.12; l.add(o, forKey: "luce"); l.add(c, forKey: "corsa")
        }
    }

    func tingi(_ c: [Double]) {
        guard c.count == 3, c != colore else { return }
        colore = c
        for s in finestre.flatMap(\.1) {
            let nuovo = dipingi(s), a = CABasicAnimation(keyPath: "contents"); a.fromValue = s.livello.contents; a.toValue = nuovo; a.duration = 0.6
            CATransaction.begin(); CATransaction.setDisableActions(true); s.livello.contents = nuovo; CATransaction.commit()
            if acceso { s.livello.add(a, forKey: "tinta") }
        }
    }

    private func costruisci() {
        finestre.forEach { $0.0.orderOut(nil) }
        finestre = NSScreen.screens.map { schermo in
            let f = NSPanel(contentRect: schermo.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            f.isOpaque = false; f.backgroundColor = .clear; f.hasShadow = false; f.ignoresMouseEvents = true; f.hidesOnDeactivate = false; f.isReleasedWhenClosed = false; f.animationBehavior = .none
            f.level = .screenSaver; f.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
            f.sharingType = visibileATutti ? .readOnly : .none
            f.setAccessibilityElement(false)
            let v = NSView(frame: CGRect(origin: .zero, size: schermo.frame.size)), radice = CALayer(); v.layer = radice; v.wantsLayer = true; f.contentView = v
            let w = schermo.frame.width, h = schermo.frame.height, k = Self.spesso, scala = schermo.backingScaleFactor
            let pezzi: [(CGRect, String, CGPoint)] = [
                (CGRect(x: 0, y: 0, width: w, height: k), "sotto", CGPoint(x: 0.5, y: 0)),
                (CGRect(x: 0, y: k, width: k, height: h - 2 * k), "lato", CGPoint(x: 0, y: 0)), (CGRect(x: w - k, y: k, width: k, height: h - 2 * k), "lato", CGPoint(x: 1, y: 0)),
                (CGRect(x: 0, y: h - k, width: w / 2, height: k), "sopra", CGPoint(x: 0, y: 1)), (CGRect(x: w / 2, y: h - k, width: w / 2, height: k), "sopra", CGPoint(x: 1, y: 1))]
            let s = pezzi.map { Striscia($0.0, Self.maschera($0.0, w, h, scala), $0.1, $0.2) }
            for x in s { x.livello.contentsScale = scala; x.livello.contents = dipingi(x); radice.addSublayer(x.livello) }
            f.orderFrontRegardless()
            return (f, s)
        }
        suCambio()
    }

    /// Quanto è forte la luce in ogni punto: un filo sul bordo e un respiro che sfuma verso l'interno, tondo negli angoli.
    private static func maschera(_ r: CGRect, _ w: Double, _ h: Double, _ scala: Double) -> CGImage? {
        let pw = Int((r.width * scala).rounded()), ph = Int((r.height * scala).rounded()), raggio = 18.0
        guard pw > 0, ph > 0 else { return nil }
        var p = [UInt8](repeating: 0, count: pw * ph)
        p.withUnsafeMutableBufferPointer { b in
            for j in 0..<ph {
                let y = r.minY + (Double(ph - 1 - j) + 0.5) / scala, dy = min(y, h - y)
                for i in 0..<pw {
                    let x = r.minX + (Double(i) + 0.5) / scala, dx = min(x, w - x)
                    let d = dx < raggio && dy < raggio ? max(raggio - ((raggio - dx) * (raggio - dx) + (raggio - dy) * (raggio - dy)).squareRoot(), 0) : min(dx, dy)
                    let sfuma = max(1 - d / spesso, 0), v = 0.7 * exp(-d / 12) * sfuma + 0.3 * max(0, 1 - d / 3)
                    b[j * pw + i] = UInt8(min(max(v, 0), 1) * 255)
                }
            }
        }
        guard let dati = CGDataProvider(data: Data(p) as CFData) else { return nil }
        return CGImage(width: pw, height: ph, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: pw, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue), provider: dati, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
    private func dipingi(_ s: Striscia) -> CGImage? {
        guard let m = s.maschera, let c = CGContext(data: nil, width: m.width, height: m.height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let r = CGRect(x: 0, y: 0, width: m.width, height: m.height), k = colore.map { $0 + (1 - $0) * 0.2 }
        c.clip(to: r, mask: m); c.setFillColor(red: k[0], green: k[1], blue: k[2], alpha: 1); c.fill(r)
        return c.makeImage()
    }
}
