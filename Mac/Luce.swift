import CoreGraphics
import Foundation

/// La luminosità dello schermo. macOS non ha una strada pubblica per regolarla: usa la stessa dei tasti ☀︎ della tastiera.
nonisolated enum Luce {
    private typealias Leggi = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias Scrivi = @convention(c) (CGDirectDisplayID, Float) -> Int32
    private typealias Puo = @convention(c) (CGDirectDisplayID) -> Bool
    private static let funzioni: (leggi: Leggi, scrivi: Scrivi, puo: Puo)? = {
        guard let h = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_NOW),
              let l = dlsym(h, "DisplayServicesGetBrightness"), let s = dlsym(h, "DisplayServicesSetBrightness"), let p = dlsym(h, "DisplayServicesCanChangeBrightness") else { return nil }
        return (unsafeBitCast(l, to: Leggi.self), unsafeBitCast(s, to: Scrivi.self), unsafeBitCast(p, to: Puo.self))
    }()
    /// Lo schermo principale, o il primo che si può regolare.
    private static var schermo: CGDirectDisplayID? {
        guard let f = funzioni else { return nil }
        var v = [CGDirectDisplayID](repeating: 0, count: 8), n: UInt32 = 0
        guard CGGetActiveDisplayList(8, &v, &n) == .success else { return nil }
        return ([CGMainDisplayID()] + v.prefix(Int(n))).first { f.puo($0) }
    }
    static var adesso: Double? {
        guard let f = funzioni, let s = schermo else { return nil }
        var x: Float = 0
        return f.leggi(s, &x) == 0 ? Double(x) : nil
    }
    /// Mai proprio a zero: lo schermo si spegnerebbe e sembrerebbe rotto. Per quello c'è "Spegni lo schermo".
    static func metti(_ v: Double) { if let f = funzioni, let s = schermo { _ = f.scrivi(s, Float(min(max(v, 0.02), 1))) } }
}
