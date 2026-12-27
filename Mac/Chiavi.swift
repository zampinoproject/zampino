import Foundation
import Security

/// Le chiavi degli iPhone, tutte in una voce sola del portachiavi.
/// macOS lega la voce alla versione dell'app che l'ha scritta: dopo un aggiornamento, per leggerla, vuole un sì da chi sta al Mac.
/// Con una voce sola basta un sì. Riscrivendola subito diventa di questa versione, e fino al prossimo aggiornamento non lo richiede,
/// nemmeno a chi ha premuto "Consenti" invece di "Consenti sempre".
nonisolated struct Chiavi: Sendable {
    enum Esito: Equatable, Sendable { case ecco([String: Data]), serve }
    private enum Voce { case dati(Data), manca, chiusa }
    var servizio = firma
    /// Le copie di prova non fanno mai comparire domande sul Mac.
    var finestre = true
    private static let tutte = "telefoni"

    /// Non apre mai finestre: o le chiavi ci sono, o serve un sì.
    func guarda(_ chi: [String]) -> Esito {
        SecKeychainSetUserInteractionAllowed(false); defer { SecKeychainSetUserInteractionAllowed(true) }
        return prendi(chi, risalva: false)
    }
    /// Fa comparire la domanda di macOS e aspetta la risposta. Mai dal filo principale: tutto il resto resterebbe fermo.
    func chiedi(_ chi: [String]) -> Esito {
        SecKeychainSetUserInteractionAllowed(finestre); defer { SecKeychainSetUserInteractionAllowed(true) }
        return prendi(chi, risalva: true)
    }

    private func prendi(_ chi: [String], risalva: Bool) -> Esito {
        var c: [String: Data] = [:], vecchie: [String] = []
        switch leggi(Self.tutte) {
        case .dati(let d): c = (try? JSONDecoder().decode([String: Data].self, from: d)) ?? [:]
        case .manca: break
        case .chiusa: return .serve
        }
        // Prima ogni iPhone aveva la sua voce: si portano tutte in quella nuova.
        for i in chi where c[i] == nil {
            switch leggi("telefono." + i) {
            case .dati(let k): if k.count == 32 { c[i] = k; vecchie.append(i) }
            case .manca: break
            case .chiusa: return .serve
            }
        }
        if risalva || !vecchie.isEmpty, salva(c) { vecchie.forEach(scorda) }
        return .ecco(c)
    }
    /// Aggiornare si può sempre, anche una voce di un'altra versione. Cancellarla e rifarla invece no.
    @discardableResult func salva(_ c: [String: Data]) -> Bool {
        guard let d = try? JSONEncoder().encode(c) else { return false }
        let s = SecItemUpdate(base(Self.tutte), [kSecValueData: d] as CFDictionary)
        guard s == errSecItemNotFound else { return s == errSecSuccess }
        var q = base(Self.tutte) as! [CFString: Any]; q[kSecValueData] = d; q[kSecAttrLabel] = "Zampino"
        return SecItemAdd(q as CFDictionary, nil) == errSecSuccess
    }
    /// Una voce scritta da un'altra versione non si lascia cancellare: almeno ci si scrive sopra, così la chiave non c'è più.
    /// Mai con dati vuoti: provandolo su macOS 27 il servizio di sicurezza è caduto e il portachiavi si è bloccato.
    func scorda(_ i: String) {
        let b = base("telefono." + i)
        if SecItemDelete(b) != errSecSuccess { SecItemUpdate(b, [kSecValueData: Data([0])] as CFDictionary) }
    }

    private func base(_ n: String) -> CFDictionary { [kSecClass: kSecClassGenericPassword, kSecAttrService: servizio, kSecAttrAccount: n] as CFDictionary }
    private func leggi(_ n: String) -> Voce {
        var q = base(n) as! [CFString: Any], r: CFTypeRef?; q[kSecReturnData] = true
        switch SecItemCopyMatching(q as CFDictionary, &r) {
        case errSecSuccess: return (r as? Data).map { .dati($0) } ?? .manca
        case errSecItemNotFound: return .manca
        default: return .chiusa
        }
    }
}
