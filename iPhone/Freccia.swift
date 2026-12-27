import UIKit

/// La freccia del Mac, disegnata qui sopra allo schermo: parte insieme al dito, senza aspettare che il video vada e torni.
/// Il Mac dice dov'è e quanti movimenti ha già contato; quelli ancora per strada li aggiungiamo noi, così il conto torna sempre.
final class Freccia {
    private let vista = UIImageView(), su: (CGPoint) -> Void
    private weak var telo: Telo?
    private var base: CGPoint?, area = CGSize.zero, mosse = 0
    private var perStrada: [(n: Int, x: Double, y: Double, salto: Bool)] = []
    private var lato = CGSize.zero, punta = CGPoint.zero

    init(su telo: Telo, dove: @escaping (CGPoint) -> Void) {
        self.telo = telo; su = dove
        vista.isHidden = true; vista.contentMode = .scaleToFill; telo.addSubview(vista)
        telo.suMisura = { [weak self] in self?.posa() }
    }
    /// Un collegamento nuovo: si ricomincia a contare.
    func daCapo() { mosse = 0; via() }
    /// Non si guarda più lo schermo.
    func via() { base = nil; perStrada = []; lato = .zero; vista.image = nil; vista.isHidden = true }

    func mossa(_ x: Double, _ y: Double, salto: Bool) {
        mosse += 1
        guard base != nil else { return }
        perStrada.append((mosse, x, y, salto)); posa()
    }
    func vera(_ p: CGPoint, _ a: CGSize, contate: Int) {
        base = p; area = a; perStrada.removeAll { $0.n <= contate }; posa()
    }
    func veste(_ d: Data?, _ l: CGSize, _ p: CGPoint) { vista.image = d.flatMap(UIImage.init); lato = l; punta = p; posa() }

    private var dove: CGPoint? {
        guard var p = base, area.width > 0 else { return nil }
        for m in perStrada {
            p = m.salto ? CGPoint(x: m.x * area.width, y: m.y * area.height) : CGPoint(x: p.x + m.x, y: p.y + m.y)
            p = CGPoint(x: min(max(p.x, 0), area.width - 1), y: min(max(p.y, 0), area.height - 1))
        }
        // Su un altro schermo del Mac: qui non si vede.
        return CGRect(origin: .zero, size: area).insetBy(dx: -1, dy: -1).contains(p) ? p : nil
    }
    private func posa() {
        guard let telo, telo.bounds.width > 0, vista.image != nil, let p = dove else { vista.isHidden = true; return }
        // Grande come sul Mac, ma mai così piccola da perderla.
        let k = telo.bounds.width / area.width, s = max(k, 0.8)
        vista.frame = CGRect(x: p.x * k - punta.x * s, y: p.y * k - punta.y * s, width: lato.width * s, height: lato.height * s)
        vista.isHidden = false
        su(CGPoint(x: p.x / area.width, y: p.y / area.height))
    }
}
