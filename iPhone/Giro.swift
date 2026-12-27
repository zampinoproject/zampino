import SwiftUI

/// Quando giri l'iPhone, iOS allarga e stringe le pagine a ogni fotogramma e le mostra doppie e tagliate a metà.
/// Qui invece la pagina vecchia si scioglie nel tappeto di puntini, che gira da solo, e quella nuova riaffiora quando è già pronta.
/// Il tappeto è un'immagine sola: gira liscio anche mentre sotto si sta ancora reimpaginando.
struct Giro: UIViewControllerRepresentable {
    let tinta: Color
    func makeUIViewController(context: Context) -> Capo { Capo() }
    func updateUIViewController(_ v: Capo, context: Context) { v.tinta = tinta }

    final class Capo: UIViewController {
        var tinta = Color.orange
        private var telo: UIView?
        /// Le pagine nascoste sotto il telo, com'erano.
        private var sotto: [(UIView, CGFloat)] = []
        override func loadView() { view = UIView(); view.isUserInteractionEnabled = false; view.backgroundColor = .clear }

        override func viewWillTransition(to misura: CGSize, with c: any UIViewControllerTransitionCoordinator) {
            super.viewWillTransition(to: misura, with: c)
            guard let f = view.window, c.targetTransform != .identity else { return }
            // Più grande dello schermo: così a metà giro non restano nemmeno gli angoli neri.
            let lato = (max(f.bounds.width, f.bounds.height) * 1.3 / Tappeto.passo).rounded(.up) * Tappeto.passo
            let t = UIView(frame: CGRect(x: 0, y: 0, width: lato, height: lato)), foto = f.snapshotView(afterScreenUpdates: false)
            t.backgroundColor = UIColor(patternImage: puntini()); t.isUserInteractionEnabled = false
            t.center = CGPoint(x: f.bounds.midX, y: f.bounds.midY)
            if let foto { foto.center = CGPoint(x: lato / 2, y: lato / 2); t.addSubview(foto) }
            scopri(); telo?.removeFromSuperview(); telo = t
            sotto = f.subviews.map { ($0, $0.alpha) }; f.addSubview(t)
            let dura = c.transitionDuration
            c.animate { [weak self] _ in
                t.center = CGPoint(x: misura.width / 2, y: misura.height / 2)
                // Sotto il telo non si vede niente: finché si gira, l'iPhone non deve nemmeno disegnarlo.
                self?.sotto.forEach { v, _ in UIView.performWithoutAnimation { v.alpha = 0 } }
                Task { try? await Task.sleep(for: .seconds(dura + 0.02)); if self?.telo === t { self?.scopri() } }
                // Partono da qui: prima della rotazione iOS le farebbe finire all'istante. E vanno a tempo, senza aspettare avvisi: il telo non deve mai restare su.
                UIView.animate(withDuration: 0.16, delay: 0, options: [.curveEaseOut, .overrideInheritedDuration, .overrideInheritedCurve]) { foto?.alpha = 0 }
                UIView.animate(withDuration: 0.24, delay: dura + 0.08, options: [.curveEaseInOut, .overrideInheritedDuration, .overrideInheritedCurve]) { t.alpha = 0 } completion: { _ in
                    t.removeFromSuperview(); if self?.telo === t { self?.telo = nil }
                }
            }
        }

        private func scopri() { let s = sotto; sotto = []; UIView.performWithoutAnimation { s.forEach { v, a in v.alpha = a } } }

        /// Un quadratino con il suo puntino, da ripetere: gli stessi del trackpad.
        private func puntini() -> UIImage {
            let p = Tappeto.passo
            return UIGraphicsImageRenderer(size: CGSize(width: p, height: p)).image { d in
                UIColor(tinta.mix(with: .black, by: 0.8)).setFill(); d.fill(CGRect(x: 0, y: 0, width: p, height: p))
                UIColor(tinta.mix(with: .white, by: 0.25).opacity(0.42)).setFill()
                d.cgContext.fillEllipse(in: CGRect(x: p / 2 - 1.5, y: p / 2 - 1.5, width: 3, height: 3))
            }
        }
    }
}
