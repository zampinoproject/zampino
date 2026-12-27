import AppKit
import UniformTypeIdentifiers

/// Com'è fatta la freccia del Mac in questo momento.
enum Freccia {
    struct Forma { var png: Data?, lato = CGSize.zero, punta = CGPoint.zero }
    private static var ultima: (Int, Forma)?
    static func adesso() -> Forma {
        let c = NSCursor.currentSystem ?? .arrow, i = c.image
        // Quando un'app la nasconde, macOS la fa di un punto solo.
        guard i.size.width > 2, i.size.height > 2 else { return Forma() }
        var r = NSRect(x: 0, y: 0, width: i.size.width * 2, height: i.size.height * 2)
        guard let g = i.cgImage(forProposedRect: &r, context: nil, hints: nil), let d = g.dataProvider?.data as Data? else { return Forma() }
        var h = Hasher(); d.withUnsafeBytes { h.combine(bytes: $0) }; h.combine(g.width); h.combine(c.hotSpot.x); h.combine(c.hotSpot.y); let s = h.finalize()
        if let ultima, ultima.0 == s { return ultima.1 }
        let f = Forma(png: Programmi.immagine(g, .png), lato: i.size, punta: c.hotSpot)
        ultima = (s, f); return f
    }
}
