import Foundation

/// Cosa è cambiato tra due versioni di un testo, sapendo dov'è finito il cursore.
nonisolated struct Modifica: Equatable {
    var via: NSRange
    var nuovo: String
    init(da vecchio: String, a testo: String, cursore: Int) {
        let v = vecchio as NSString, t = testo as NSString
        var coda = t.length - min(max(cursore, 0), t.length)
        if coda > v.length || v.substring(from: v.length - coda) != t.substring(from: t.length - coda) {
            coda = 0
            while coda < min(v.length, t.length), v.character(at: v.length - 1 - coda) == t.character(at: t.length - 1 - coda) { coda += 1 }
        }
        let massimo = min(v.length, t.length) - coda
        var testa = 0
        while testa < massimo, v.character(at: testa) == t.character(at: testa) { testa += 1 }
        // Mai tagliare a metà un'emoji o una lettera accentata.
        for s in [v, t] where testa > 0 && testa < s.length { testa = min(testa, s.rangeOfComposedCharacterSequence(at: testa).location) }
        via = NSRange(location: testa, length: v.length - coda - testa)
        nuovo = t.substring(with: NSRange(location: testa, length: t.length - coda - testa))
    }
}
