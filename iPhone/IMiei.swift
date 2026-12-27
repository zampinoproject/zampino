import SwiftUI
import UIKit

/// Un Mac già collegato una volta. La sua chiave sta nel portachiavi; qui quello che serve per ritrovarlo.
struct MacMio: Codable, Identifiable, Equatable {
    var id: String, nome: String
    /// Gli indirizzi con cui ritrovarlo da fuori. Li dice lui, quando siete insieme.
    var strade: [String] = []
    var ip: String?, fisici: [String] = []
    /// Si è spento, e l'ha detto prima di andarsene. Vale finché non torna.
    var spento: Modello.Spento?
    /// L'ultima volta che si sono visti, il Mac si spegneva da solo da chiuso.
    var spegneDaSolo = false
}

/// Cambiare Mac, aggiungerne uno, scollegare questo.
struct SceltaMac: View {
    let m: Modello
    var body: some View {
        if m.macs.count > 1 { Section { ForEach(m.macs) { x in Button { m.scegli(x.id) } label: { if x.id == m.mio?.id { Label(x.nome, systemImage: "checkmark") } else { Text(x.nome) } } } } }
        Button("Aggiungi un Mac", systemImage: "plus") { m.inquadro = true }
        if let x = m.mio { Button("Scollega \(x.nome)", systemImage: "xmark.circle", role: .destructive) { m.dimentica() } }
    }
}

/// Apple non dice più alle app come hai chiamato l'iPhone: sul Mac si legge il modello, così se ne hai due li riconosci.
enum Telefonino {
    static var nome: String {
        var s = utsname(); uname(&s)
        var c = withUnsafeBytes(of: &s.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
        if let x = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] { c = x }
        let n = UIDevice.current.name
        return n != "iPhone" ? n : modelli[c].map { "iPhone " + $0 } ?? n
    }
    private static let modelli = [
        "iPhone12,1": "11", "iPhone12,3": "11 Pro", "iPhone12,5": "11 Pro Max", "iPhone12,8": "SE",
        "iPhone13,1": "12 mini", "iPhone13,2": "12", "iPhone13,3": "12 Pro", "iPhone13,4": "12 Pro Max",
        "iPhone14,4": "13 mini", "iPhone14,5": "13", "iPhone14,2": "13 Pro", "iPhone14,3": "13 Pro Max", "iPhone14,6": "SE",
        "iPhone14,7": "14", "iPhone14,8": "14 Plus", "iPhone15,2": "14 Pro", "iPhone15,3": "14 Pro Max",
        "iPhone15,4": "15", "iPhone15,5": "15 Plus", "iPhone16,1": "15 Pro", "iPhone16,2": "15 Pro Max",
        "iPhone17,3": "16", "iPhone17,4": "16 Plus", "iPhone17,1": "16 Pro", "iPhone17,2": "16 Pro Max", "iPhone17,5": "16e",
        "iPhone18,3": "17", "iPhone18,1": "17 Pro", "iPhone18,2": "17 Pro Max", "iPhone18,4": "Air", "iPhone18,5": "17e"
    ]
}

/// Con un Apple ID gratuito le app installate così durano 7 giorni. Meglio saperlo prima che smetta di aprirsi.
enum Scadenza {
    static let quando: Date? = {
        #if DEBUG
        if let s = ProcessInfo.processInfo.environment["ZAMPINO_SCADE"].flatMap(Double.init) { return .now + s }
        #endif
        guard let u = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"), let d = try? Data(contentsOf: u),
              let a = d.range(of: Data("<?xml".utf8)), let z = d.range(of: Data("</plist>".utf8), in: a.lowerBound..<d.endIndex),
              let p = try? PropertyListSerialization.propertyList(from: d[a.lowerBound..<z.upperBound], format: nil) as? [String: Any] else { return nil }
        return p["ExpirationDate"] as? Date
    }()
    /// Mancano meno di due giorni.
    static var vicina: Date? { quando.flatMap { $0.timeIntervalSinceNow < 2 * 86400 && $0 > .now ? $0 : nil } }
}
