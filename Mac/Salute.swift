import AppKit
@preconcurrency import Darwin
import IOKit
import IOKit.ps

/// Dice come sta il Mac. Legge solo contatori di sistema: niente permessi, niente finestre.
actor Medico {
    /// Un'app aperta, vista da chi non può chiedere niente ad AppKit.
    struct Aperta: Sendable { let pid: pid_t, id: String, nome: String, barra: Bool }
    @MainActor static func aperte() -> [Aperta] {
        NSWorkspace.shared.runningApplications.compactMap { a in
            guard let id = a.bundleIdentifier, a.activationPolicy == .regular || a.activationPolicy == .accessory && !id.hasPrefix("com.apple.") else { return nil }
            return Aperta(pid: a.processIdentifier, id: id, nome: a.localizedName ?? id, barra: a.activationPolicy == .accessory)
        }
    }

    private let host = mach_host_self()
    private let chip = Medico.testo("machdep.cpu.brand_string") ?? "", ram = Int64(ProcessInfo.processInfo.physicalMemory)
    private let nanosecondi: Double = { var t = mach_timebase_info_data_t(); mach_timebase_info(&t); return Double(t.numer) / Double(t.denom) }()
    private var giri: [(Double, Double)] = [], lavoro: [pid_t: Double] = [:], rete: [String: (UInt32, UInt32)] = [:], quando = 0.0
    private var salute: Double?, saluteChiesta = false
    private let termometro = Termometro()
    private var gradi: Double?

    /// `nil` al primo sguardo: per sapere quanto lavora servono due momenti diversi.
    func visita(_ aperte: [Aperta]) -> Salute? {
        let ora = ProcessInfo.processInfo.systemUptime, dt = ora - quando
        let g = leggiGiri(), l = leggiLavoro(), r = leggiRete()
        defer { giri = g; lavoro = l.mapValues(\.tempo); rete = r; quando = ora }
        guard quando > 0, dt > 0.1, dt < 60, g.count == giri.count else { return nil }

        var s = Salute()
        s.chip = chip; s.acceso = Self.acceso()
        s.nuclei = zip(g, giri).map { a, b in a.1 > b.1 ? min(max((a.0 - b.0) / (a.1 - b.1), 0), 1) : 0 }
        s.cpu = s.nuclei.isEmpty ? 0 : s.nuclei.reduce(0, +) / Double(s.nuclei.count)
        s.gpu = Self.gpu()
        s.memoria = leggiMemoria(); s.memoriaTutta = ram; s.pressione = Self.numero("kern.memorystatus_vm_pressure_level") ?? 1
        if let v = try? URL(fileURLWithPath: "/").resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey]) {
            s.disco = Int64(v.volumeTotalCapacity ?? 0); s.discoLibero = v.volumeAvailableCapacityForImportantUsage ?? 0
        }
        s.calore = ProcessInfo.processInfo.thermalState.rawValue
        let t = termometro.leggi()
        // Il chip sale e scende di dieci gradi in un secondo: quello che senti con le mani è più lento.
        if let m = t.media { gradi = gradi.map { $0 * 0.75 + m * 0.25 } ?? m }
        s.gradi = [t.media == nil ? nil : gradi, t.dentro].compactMap { $0 }.max(); s.punta = t.punta
        for (n, v) in r { if let p = rete[n] { s.giu += Double(v.0 &- p.0) / dt; s.su += Double(v.1 &- p.1) / dt } }
        s.batteria = leggiBatteria(); s.batteria?.gradi = t.batteria

        // Ogni app con i suoi aiutanti: le schede di un browser sono decine di programmi diversi.
        let nuclei = Double(max(g.count, 1)); var pesi: [pid_t: Peso] = [:]
        for a in aperte { pesi[a.pid] = Peso(id: a.id, nome: a.nome, cpu: 0, memoria: 0) }
        for (pid, x) in l {
            let capo = pesi[pid] != nil ? pid : x.capo
            guard pesi[capo] != nil else { continue }
            pesi[capo]!.memoria += x.memoria
            if let prima = lavoro[pid], x.tempo > prima { pesi[capo]!.cpu += (x.tempo - prima) / dt / nuclei }
        }
        // Le app della barra dei menu si vedono solo se pesano davvero.
        for a in aperte where a.barra { if let p = pesi[a.pid], p.cpu < 0.03, p.memoria < 400_000_000 { pesi[a.pid] = nil } }
        s.pesi = Array(pesi.values.sorted { ($0.cpu + Double($0.memoria) / Double(ram) * 0.25, $0.nome) > ($1.cpu + Double($1.memoria) / Double(ram) * 0.25, $1.nome) }.prefix(5))
        return s
    }

    /// Per ogni nucleo: quanto ha lavorato e quanto tempo è passato, da quando il Mac è acceso.
    private func leggiGiri() -> [(Double, Double)] {
        var n: natural_t = 0, info: processor_info_array_t?, quanti: mach_msg_type_number_t = 0
        guard host_processor_info(host, PROCESSOR_CPU_LOAD_INFO, &n, &info, &quanti) == KERN_SUCCESS, let info else { return [] }
        defer { vm_deallocate(mach_task_self_, vm_address_t(UInt(bitPattern: info)), vm_size_t(Int(quanti) * MemoryLayout<integer_t>.stride)) }
        return (0..<Int(n)).map { i in
            func v(_ k: Int32) -> Double { Double(UInt32(bitPattern: info[i * Int(CPU_STATE_MAX) + Int(k)])) }
            let su = v(CPU_STATE_USER) + v(CPU_STATE_SYSTEM) + v(CPU_STATE_NICE)
            return (su, su + v(CPU_STATE_IDLE))
        }
    }

    /// La "memoria utilizzata" di Monitoraggio Attività: app, riservata e compressa.
    private func leggiMemoria() -> Int64 {
        var v = vm_statistics64(), n = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.stride / MemoryLayout<integer_t>.stride)
        let ok = withUnsafeMutablePointer(to: &v) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { host_statistics64(host, HOST_VM_INFO64, $0, &n) } }
        guard ok == KERN_SUCCESS else { return 0 }
        let pagine = Int64(v.internal_page_count) - Int64(v.purgeable_count) + Int64(v.wire_count) + Int64(v.compressor_page_count)
        return min(pagine * Int64(sysconf(_SC_PAGESIZE)), ram)
    }

    private typealias Responsabile = @convention(c) (pid_t) -> pid_t
    private static let responsabile: Responsabile? = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "responsibility_get_pid_responsible_for_pid").map { unsafeBitCast($0, to: Responsabile.self) }
    private func leggiLavoro() -> [pid_t: (tempo: Double, memoria: Int64, capo: pid_t)] {
        var pid = [pid_t](repeating: 0, count: 4096)
        let n = proc_listallpids(&pid, Int32(pid.count * MemoryLayout<pid_t>.stride))
        var o: [pid_t: (tempo: Double, memoria: Int64, capo: pid_t)] = [:]
        for p in pid.prefix(Int(max(n, 0))) where p > 0 {
            var r = rusage_info_v4()
            let ok = withUnsafeMutablePointer(to: &r) { $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(p, RUSAGE_INFO_V4, $0) } }
            guard ok == 0 else { continue }
            o[p] = (Double(r.ri_user_time &+ r.ri_system_time) * nanosecondi / 1e9, Int64(clamping: r.ri_phys_footprint), Self.responsabile?(p) ?? p)
        }
        return o
    }

    private func leggiRete() -> [String: (UInt32, UInt32)] {
        var l: UnsafeMutablePointer<ifaddrs>?; guard getifaddrs(&l) == 0 else { return [:] }; defer { freeifaddrs(l) }
        var o: [String: (UInt32, UInt32)] = [:], p = l
        while let q = p {
            let n = String(cString: q.pointee.ifa_name)
            if n.hasPrefix("en"), q.pointee.ifa_addr?.pointee.sa_family == UInt8(AF_LINK), let d = q.pointee.ifa_data { let x = d.assumingMemoryBound(to: if_data.self).pointee; o[n] = (x.ifi_ibytes, x.ifi_obytes) }
            p = q.pointee.ifa_next
        }
        return o
    }

    private func leggiBatteria() -> Batteria? {
        let s = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery")); guard s != 0 else { return nil }; defer { IOObjectRelease(s) }
        var p: Unmanaged<CFMutableDictionary>?
        guard IORegistryEntryCreateCFProperties(s, &p, kCFAllocatorDefault, 0) == KERN_SUCCESS, let d = p?.takeRetainedValue() as? [String: Any] else { return nil }
        func n(_ k: String) -> Double? { (d[k] as? NSNumber).map { Double($0.int64Value) } }
        guard let ora = n("CurrentCapacity"), let piena = n("MaxCapacity"), piena > 0 else { return nil }
        var b = Batteria(livello: min(ora / piena, 1), carica: d["IsCharging"] as? Bool ?? false, corrente: d["ExternalConnected"] as? Bool ?? false)
        if let t = n("TimeRemaining"), t > 0, t < 6000 { b.minuti = Int(t) }
        b.cicli = n("CycleCount").map { Int($0) }
        if let v = n("Voltage"), let a = n("Amperage") { b.watt = abs(v * a) / 1e6 }
        if !saluteChiesta { saluteChiesta = true; Task { salute = await Self.usura() } }
        b.salute = salute
        return b
    }
    /// La capacità massima come la dice macOS nelle Impostazioni. Ci mette un attimo e cambia di rado: si chiede una volta sola.
    private nonisolated static func usura() async -> Double? {
        await Task.detached(priority: .utility) {
            let p = Process(), t = Pipe(); p.executableURL = URL(fileURLWithPath: "/usr/sbin/system_profiler"); p.arguments = ["SPPowerDataType", "-json"]; p.standardOutput = t; p.standardError = FileHandle.nullDevice
            guard (try? p.run()) != nil else { return nil }
            let d = t.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit()
            guard let s = String(data: d, encoding: .utf8), let r = s.firstMatch(of: /"sppower_battery_health_maximum_capacity"\s*:\s*"(\d+)%"/), let n = Double(r.1) else { return nil }
            return n / 100
        }.value
    }

    private static func gpu() -> Double? {
        var i: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &i) == KERN_SUCCESS else { return nil }; defer { IOObjectRelease(i) }
        var alto: Double?
        while case let s = IOIteratorNext(i), s != 0 {
            if let d = IORegistryEntryCreateCFProperty(s, "PerformanceStatistics" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? [String: Any], let n = d["Device Utilization %"] as? NSNumber { alto = max(alto ?? 0, n.doubleValue / 100) }
            IOObjectRelease(s)
        }
        return alto.map { min($0, 1) }
    }
    private static func acceso() -> Double {
        var t = timeval(), n = MemoryLayout<timeval>.stride
        return sysctlbyname("kern.boottime", &t, &n, nil, 0) == 0 ? max(Date.now.timeIntervalSince1970 - Double(t.tv_sec), 0) : 0
    }
    private static func numero(_ k: String) -> Int? { var v: Int32 = 0, n = MemoryLayout<Int32>.stride; return sysctlbyname(k, &v, &n, nil, 0) == 0 ? Int(v) : nil }
    private static func testo(_ k: String) -> String? {
        var n = 0; guard sysctlbyname(k, nil, &n, nil, 0) == 0, n > 1 else { return nil }
        var b = [UInt8](repeating: 0, count: n); guard sysctlbyname(k, &b, &n, nil, 0) == 0 else { return nil }
        return String(decoding: b.prefix { $0 != 0 }, as: UTF8.self)
    }
}

/// I sensori del chip e della batteria. Apple non li racconta in un modo ufficiale, ma si leggono senza permessi; se un giorno sparissero, resta il giudizio di macOS.
nonisolated final class Termometro {
    private typealias Crea = @convention(c) (CFAllocator?) -> Unmanaged<AnyObject>?
    private typealias Filtra = @convention(c) (AnyObject, CFDictionary) -> Int32
    private typealias Servizi = @convention(c) (AnyObject) -> Unmanaged<CFArray>?
    private typealias Nome = @convention(c) (AnyObject, CFString) -> Unmanaged<AnyObject>?
    private typealias Evento = @convention(c) (AnyObject, Int64, Int32, Int64) -> Unmanaged<AnyObject>?
    private typealias Valore = @convention(c) (AnyObject, Int32) -> Double
    private static func trova<T>(_ n: String, _: T.Type) -> T? { dlsym(UnsafeMutableRawPointer(bitPattern: -2), n).map { unsafeBitCast($0, to: T.self) } }
    private let evento = trova("IOHIDServiceClientCopyEvent", Evento.self), valore = trova("IOHIDEventGetFloatValue", Valore.self)
    private var cliente: AnyObject?, chip: [AnyObject] = [], dentro: [AnyObject] = [], batteria: [AnyObject] = []

    init() {
        guard let crea = Self.trova("IOHIDEventSystemClientCreate", Crea.self), let filtra = Self.trova("IOHIDEventSystemClientSetMatching", Filtra.self), let servizi = Self.trova("IOHIDEventSystemClientCopyServices", Servizi.self), let nome = Self.trova("IOHIDServiceClientCopyProperty", Nome.self), let c = crea(kCFAllocatorDefault)?.takeRetainedValue() else { return }
        _ = filtra(c, ["PrimaryUsagePage": 0xff00, "PrimaryUsage": 5] as CFDictionary); cliente = c
        for s in servizi(c)?.takeRetainedValue() as? [AnyObject] ?? [] {
            let n = (nome(s, "Product" as CFString)?.takeRetainedValue() as? String ?? "").lowercased()
            if n.contains("tdie") { chip.append(s) } else if n.contains("tdev") || n.contains("nand") { dentro.append(s) } else if n.contains("battery") { batteria.append(s) }
        }
    }
    /// `dentro` è la scheda attorno al chip: si scalda e si raffredda piano, come il guscio che tocchi.
    func leggi() -> (media: Double?, punta: Double?, dentro: Double?, batteria: Double?) {
        guard let evento, let valore else { return (nil, nil, nil, nil) }
        func gradi(_ s: [AnyObject]) -> [Double] { s.compactMap { evento($0, 15, 0, 0)?.takeRetainedValue() }.map { valore($0, 15 << 16) }.filter { $0 > 5 && $0 < 130 } }
        func media(_ v: [Double]) -> Double? { v.isEmpty ? nil : v.reduce(0, +) / Double(v.count) }
        let c = gradi(chip)
        return (media(c), c.max(), media(gradi(dentro)), media(gradi(batteria)))
    }
}

/// Trova cosa si può buttare senza rimpianti e, se lo confermi dal telefono, lo butta. Tocca solo quello che ti ha appena mostrato.
actor Scopa {
    /// La cartella Inizio. Le copie di prova lavorano solo su una finta.
    private static var casa: URL? {
        #if DEBUG
        let a = ProcessInfo.processInfo.environment
        if let p = a["ZAMPINO_PULIZIE_PROVA"] { return URL(fileURLWithPath: p) }
        if a["ZAMPINO_CHIAVE_PROVA"] != nil { return nil }
        #endif
        return Cartelle.casa
    }
    private var trovati: [String: [(URL, Int64)]] = [:]
    private static let mese = 30.0 * 86400

    /// `nil` senza "Accesso completo al disco": quelle cartelle farebbero comparire domande sul Mac.
    func cerca(_ aperte: Set<String>) -> [Pulizia]? {
        trovati = [:]
        guard Cartelle.tutto, let casa = Self.casa else { return nil }
        var v: [Pulizia] = []
        func metti(_ id: String, _ nome: String, _ spiega: String, _ simbolo: String, _ cose: [URL], almeno: Int64 = 20_000_000, perSempre: Bool = true) {
            let p = cose.map { ($0, Self.peso($0)) }, b = p.reduce(0) { $0 + $1.1 }
            guard !p.isEmpty, b >= almeno else { return }
            trovati[id] = p; v.append(Pulizia(id: id, nome: nome, spiega: spiega, simbolo: simbolo, byte: b, perSempre: perSempre))
        }
        let cestino = Self.dentro(casa.appending(path: ".Trash"))
        metti("cestino", L("Cestino"), cestino.count == 1 ? L("Una cosa che hai già buttato") : L("\(cestino.count) cose che hai già buttato"), "trash.fill", cestino, almeno: 1)
        let avanzi = Self.dentro(casa.appending(path: "Library/Caches")).filter { Self.avanzo($0, aperte) }
        metti("cache", L("Avanzi delle app"), avanzi.count == 1 ? L("Di un’app chiusa: se le serve, li rifà") : L("Di \(avanzi.count) app chiuse: se servono, li rifanno"), "shippingbox.fill", avanzi)
        if !aperte.contains("com.apple.dt.xcode") { metti("xcode", L("Avanzi di Xcode"), L("Se servono, Xcode li rifà da solo"), "hammer.fill", Self.dentro(casa.appending(path: "Library/Developer/Xcode/DerivedData"))) }
        let vecchi = Self.dentro(casa.appending(path: "Downloads")).filter(Self.dimenticato)
        metti("download", L("Vecchi download"), vecchi.count == 1 ? L("Uno, fermo da più di un mese") : L("\(vecchi.count), fermi da più di un mese"), "arrow.down.circle.fill", vecchi, perSempre: false)
        return v.sorted { $0.byte > $1.byte }
    }

    /// Quanto spazio ha toccato davvero, e cosa non è andato.
    func pulisci(_ id: String, _ aperte: Set<String>) -> (Int64, String?) {
        guard Cartelle.tutto, let casa = Self.casa else { return (0, L("Sul Mac manca il permesso “Accesso completo al disco”.")) }
        guard let cose = trovati[id] else { return (0, L("Nel frattempo è cambiato qualcosa: riguarda l’elenco e riprova.")) }
        trovati[id] = nil
        if id == "xcode", aperte.contains("com.apple.dt.xcode") { return (0, L("Adesso Xcode è aperto: chiudilo e riprova.")) }
        var fatti: Int64 = 0, no = 0
        for (u, b) in cose {
            // Un'app aperta nel frattempo ai suoi file ci tiene.
            if id == "cache", !Self.avanzo(u, aperte) { continue }
            do {
                if id == "download" { try Self.cestina(u, casa) } else { try FileManager.default.removeItem(at: u) }
                fatti += b
            } catch { if FileManager.default.fileExists(atPath: u.path) { no += 1 } }
        }
        return (fatti, no == 0 ? nil : no == 1 ? L("Una cosa non si è lasciata togliere: forse è bloccata.") : L("\(no) cose non si sono lasciate togliere: forse sono bloccate."))
    }

    private static func cestina(_ u: URL, _ casa: URL) throws {
        if casa == Cartelle.casa { try FileManager.default.trashItem(at: u, resultingItemURL: nil) } else { try FileManager.default.moveItem(at: u, to: casa.appending(path: ".Trash/" + u.lastPathComponent)) }
    }
    /// Quello che c'è in una cartella vera; se è un rimando ad altrove, non ci va.
    private static func dentro(_ c: URL) -> [URL] {
        guard let v = try? c.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]), v.isDirectory == true, v.isSymbolicLink != true else { return [] }
        return ((try? FileManager.default.contentsOfDirectory(at: c, includingPropertiesForKeys: [.addedToDirectoryDateKey, .contentModificationDateKey])) ?? []).filter { ![".DS_Store", ".localized"].contains($0.lastPathComponent) }
    }
    /// Solo cartelle che portano il nome di un'app (com.spotify.client), mai quelle di Apple, mai quelle di app aperte.
    private static func avanzo(_ u: URL, _ aperte: Set<String>) -> Bool {
        let n = u.lastPathComponent.lowercased(), pezzi = n.split(separator: ".")
        guard pezzi.count >= 3, (try? u.resourceValues(forKeys: [.isSymbolicLinkKey]))?.isSymbolicLink != true, !n.hasPrefix("com.apple."), !n.hasPrefix(firma), pezzi[0].count <= 4 else { return false }
        return !aperte.contains { a in n == a || n.hasPrefix(a + ".") || a.hasPrefix(n + ".") }
    }
    private static func dimenticato(_ u: URL) -> Bool {
        guard let v = try? u.resourceValues(forKeys: [.addedToDirectoryDateKey, .contentModificationDateKey]), let a = v.addedToDirectoryDate ?? v.contentModificationDate else { return false }
        return max(a, v.contentModificationDate ?? a).timeIntervalSinceNow < -mese
    }
    private static func peso(_ u: URL) -> Int64 {
        let k: Set<URLResourceKey> = [.isDirectoryKey, .isSymbolicLinkKey, .totalFileAllocatedSizeKey]
        guard let v = try? u.resourceValues(forKeys: k) else { return 0 }
        if v.isDirectory != true || v.isSymbolicLink == true { return Int64(v.totalFileAllocatedSize ?? 0) }
        var t: Int64 = 0
        for case let f as URL in FileManager.default.enumerator(at: u, includingPropertiesForKeys: Array(k)) ?? .init() { t += Int64((try? f.resourceValues(forKeys: [.totalFileAllocatedSizeKey]))?.totalFileAllocatedSize ?? 0) }
        return t
    }
}
