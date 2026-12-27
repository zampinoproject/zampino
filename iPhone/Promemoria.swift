import UserNotifications

/// Zampino installato così scade, di solito dopo sette giorni. Il giorno prima l'iPhone lo ricorda, anche se Zampino è chiuso.
final class Promemoria: NSObject, UNUserNotificationCenterDelegate {
    static let uno = Promemoria()
    private let nome = "scadenza"
    private var centro: UNUserNotificationCenter { .current() }
    /// Il file che scarica un assistente è lo stesso, con un'etichetta in più: così il promemoria sa a chi mandarti.
    static let assistente: Bool = {
        #if DEBUG
        if let da = ProcessInfo.processInfo.environment["ZAMPINO_DA"] { return da == "assistente" }
        #endif
        return Bundle.main.object(forInfoDictionaryKey: "ZampinoDa") as? String == "assistente"
    }()

    /// Un giorno prima della fine, ma mai di notte. Niente se quel momento è già passato.
    nonisolated static func quando(fine: Date, adesso: Date = .now, calendario: Calendar = .current) -> Date? {
        var d = fine.addingTimeInterval(-86_400)
        let ora = calendario.component(.hour, from: d)
        if ora < 9 { d = calendario.date(bySettingHour: 9, minute: 0, second: 0, of: d) ?? d }
        else if ora >= 21 { d = calendario.date(bySettingHour: 20, minute: 0, second: 0, of: d) ?? d }
        return d > adesso ? d : nil
    }

    /// Si rifà a ogni apertura: reinstallando Zampino la scadenza si sposta, e il promemoria con lei.
    func rimetti() async {
        centro.removePendingNotificationRequests(withIdentifiers: [nome])
        guard let fine = Scadenza.quando, let d = Self.quando(fine: fine) else { return }
        centro.removeDeliveredNotifications(withIdentifiers: [nome])
        guard await centro.notificationSettings().authorizationStatus == .authorized else { return }
        let c = UNMutableNotificationContent()
        c.title = L("Zampino scade domani"); c.sound = .default
        c.body = Self.assistente ? L("Collega il cavo al Mac e chiedi al tuo assistente di reinstallarlo.") : L("Collega il cavo al Mac, apri iloader e premi Importa IPA.")
        let t = UNCalendarNotificationTrigger(dateMatching: Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: d), repeats: false)
        try? await centro.add(UNNotificationRequest(identifier: nome, content: c, trigger: t))
    }
    func daChiedere() async -> Bool {
        guard Scadenza.quando != nil else { return false }
        return await centro.notificationSettings().authorizationStatus == .notDetermined
    }
    func chiedi() async { _ = try? await centro.requestAuthorization(options: [.alert, .sound]); await rimetti() }

    /// Se arriva mentre Zampino è aperto si vede lo stesso.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions { [.banner, .list, .sound] }
}
