import Foundation

/// Gli indirizzi con cui l'iPhone ritrova questo Mac da fuori casa.
/// Solo quelli di una rete privata (Tailscale usa 100.64–100.127): nessuna porta del router si apre su internet.
nonisolated enum Strade {
    static func adesso(porta: UInt16) -> [String] {
        #if DEBUG
        if let p = ProcessInfo.processInfo.environment["ZAMPINO_STRADA_PROVA"] { return ["\(p):\(porta)"] }
        #endif
        var l: UnsafeMutablePointer<ifaddrs>?; guard getifaddrs(&l) == 0 else { return [] }; defer { freeifaddrs(l) }
        var r: [String] = [], p = l
        while let q = p {
            p = q.pointee.ifa_next
            guard String(cString: q.pointee.ifa_name).hasPrefix("utun"), let a = q.pointee.ifa_addr, a.pointee.sa_family == UInt8(AF_INET) else { continue }
            let n = UInt32(bigEndian: UnsafeRawPointer(a).assumingMemoryBound(to: sockaddr_in.self).pointee.sin_addr.s_addr)
            if n >> 22 == 0x6440_0000 >> 22 { r.append("\(n >> 24).\(n >> 16 & 255).\(n >> 8 & 255).\(n & 255):\(porta)") }
        }
        return r.sorted()
    }

    /// Gli indirizzi fisici delle schede di rete in uso (Wi-Fi, cavo, adattatori): servono all'iPhone per svegliare il Mac.
    static func fisici() -> [String] {
        var l: UnsafeMutablePointer<ifaddrs>?; guard getifaddrs(&l) == 0 else { return [] }; defer { freeifaddrs(l) }
        var usate: Set<String> = [], r: [(String, String)] = [], p = l
        while let q = p {
            p = q.pointee.ifa_next
            guard let a = q.pointee.ifa_addr else { continue }
            let n = String(cString: q.pointee.ifa_name); guard n.hasPrefix("en") else { continue }
            if a.pointee.sa_family == UInt8(AF_INET) { usate.insert(n) } else if a.pointee.sa_family == UInt8(AF_LINK) {
                let s = UnsafeRawPointer(a).assumingMemoryBound(to: sockaddr_dl.self).pointee; guard s.sdl_alen == 6 else { continue }
                let b = UnsafeRawPointer(a).advanced(by: 8 + Int(s.sdl_nlen))
                r.append((n, (0..<6).map { String(format: "%02x", b.load(fromByteOffset: $0, as: UInt8.self)) }.joined(separator: ":")))
            }
        }
        return Array(r.filter { usate.contains($0.0) }.map(\.1).prefix(4))
    }
}
