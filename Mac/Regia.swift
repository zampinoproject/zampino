import Foundation
import ScreenCaptureKit
import VideoToolbox

/// Lo schermo del Mac come un video vero, compresso dal chip. Tutto qui, lontano dal filo principale: anche se il Mac ha da fare l'immagine non inciampa.
/// Si comprime solo quando l'iPhone è pronto a riceverne un altro: così sullo schermo c'è sempre l'ultimo istante e mai una coda di immagini vecchie.
nonisolated final class Regia: NSObject, SCStreamOutput, SCStreamDelegate, @unchecked Sendable {
    let coda = DispatchQueue(label: "zampino.regia", qos: .userInteractive)
    /// macOS ha chiuso la cattura per conto suo. Vero se l'ha fermata una persona.
    var suFine: @Sendable (_ quale: ObjectIdentifier, _ apposta: Bool) -> Void = { _, _ in }

    private final class Posto { let canale: Canale; var partiti: [UInt64] = []; init(_ c: Canale) { canale = c } }
    private var posti: [Posto] = []
    private var leggero = false, avc = false
    private var sessione: VTCompressionSession?, larga = 0, alta = 0
    private var ultimo: CVPixelBuffer?, preso = 0.0
    private var nuovo = false, chiave = true, ritocco = false, comprimo = false
    private var ritocchi = 0, giro = 0
    // Quanto regge la rete: più il telefono tarda a dire "arrivata", meno si manda.
    private var banda = 0.0, base = Double.infinity, ritardo = 0.0, regolata: UInt64 = 0
    private var tetto: Double { leggero ? 5e6 : 28e6 }
    private var fondo: Double { leggero ? 0.35e6 : 2e6 }

    #if DEBUG
    var diProva: String { coda.sync { "posti \(posti.map(\.partiti.count)) in viaggio \(inViaggio) comprimo \(comprimo) nuovo \(nuovo) chiave \(chiave) ultimo \(ultimo != nil) preso \(Int(CACurrentMediaTime() - preso)) s fa, giri \(giro)" } }
    #endif
    /// `avc`: chi guarda è un browser che non sa aprire l'HEVC.
    func guardano(_ c: [Canale], leggero l: Bool, avc h: Bool = false) {
        coda.async { [self] in
            posti.removeAll { p in !c.contains { $0 === p.canale } }
            for c in c where !posti.contains(where: { $0.canale === c }) { posti.append(Posto(c)); chiave = true }
            if l != leggero || banda == 0 { leggero = l; banda = l ? 2e6 : 16e6; base = .infinity; ritardo = 0; chiudi() }
            if h != avc { avc = h; chiudi() }
            if posti.isEmpty { chiudi(); ultimo = nil; nuovo = false } else { prova() }
        }
    }
    /// Un'immagine intera, da cui ripartire.
    func daCapo() { coda.async { [self] in chiave = true; prova() } }
    func arrivata(_ c: Canale) {
        coda.async { [self] in
            guard let p = posti.first(where: { $0.canale === c }), !p.partiti.isEmpty else { return }
            misura(Double(DispatchTime.now().uptimeNanoseconds - p.partiti.removeFirst()) / 1e9)
            prova()
        }
    }

    // MARK: Dalla cattura

    func stream(_ s: SCStream, didOutputSampleBuffer b: CMSampleBuffer, of t: SCStreamOutputType) {
        guard t == .screen else { return }
        if let a = (CMSampleBufferGetSampleAttachmentsArray(b, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]])?.first, let n = a[.status] as? Int, SCFrameStatus(rawValue: n) == .stopped { suFine(ObjectIdentifier(s), false); return }
        guard let p = b.imageBuffer else { return }
        prendi(p, b.presentationTimeStamp.seconds)
    }
    /// Sulla coda della regia.
    func prendi(_ p: CVPixelBuffer, _ quando: Double) { ultimo = p; preso = quando; nuovo = true; ritocchi = 0; prova() }
    func stream(_ s: SCStream, didStopWithError e: any Error) { suFine(ObjectIdentifier(s), (e as? SCStreamError)?.code == .userStopped) }

    // MARK: Verso il telefono

    /// Quante immagini possono essere in viaggio insieme. Più la strada è lunga, più ce ne stanno: se no si va a scatti anche con una linea veloce.
    private var inViaggio: Int { leggero ? min(12, max(4, Int((base.isFinite ? base + 0.05 : 0.1) * 30) + 1)) : 3 }
    private func prova() {
        guard let p = ultimo, !comprimo, nuovo || chiave || ritocco, !posti.isEmpty, posti.allSatisfy({ $0.partiti.count < inViaggio }), let s = pronta(p) else { return }
        let intera = chiave
        comprimo = true; nuovo = false; chiave = false; ritocco = false
        let quando = preso
        let e = VTCompressionSessionEncodeFrame(s, imageBuffer: p, presentationTimeStamp: CMClockGetTime(CMClockGetHostTimeClock()), duration: .invalid, frameProperties: intera ? [kVTEncodeFrameOptionKey_ForceKeyFrame: true] as CFDictionary : nil, infoFlagsOut: nil) { [weak self] stato, _, b in
            guard let self else { return }
            nonisolated(unsafe) let b = b
            self.coda.async { self.uscita(stato == noErr ? b : nil, intera, quando) }
        }
        if e != noErr { chiudi(); uscita(nil, true, quando) }
    }
    private func uscita(_ b: CMSampleBuffer?, _ intera: Bool, _ quando: Double) {
        comprimo = false; giro += 1; let mio = giro
        guard let b, let d = Self.impacca(b, quando) else {
            nuovo = true; if intera { chiave = true }
            coda.asyncAfter(deadline: .now() + 0.03) { [weak self] in self?.prova() }; return
        }
        let ora = DispatchTime.now().uptimeNanoseconds
        posti.forEach { $0.partiti.append(ora); $0.canale.mandaImmagine(d) }
        // Appena tutto si ferma si ripassa la stessa immagine qualche volta: i testi diventano nitidi.
        if ritocchi < 6 { coda.asyncAfter(deadline: .now() + 0.06) { [weak self] in if let self, self.giro == mio, !self.nuovo { self.ritocchi += 1; self.ritocco = true; self.prova() } } }
        prova()
    }
    private func misura(_ r: Double) {
        base = min(base * (leggero ? 1.0003 : 1.002), r); ritardo = ritardo == 0 ? r : ritardo * 0.85 + r * 0.15
        let ora = DispatchTime.now().uptimeNanoseconds
        guard ora - regolata > (leggero ? 250_000_000 : 400_000_000) else { return }
        regolata = ora
        // Da fuori conta quanto si aspetta in fila lungo la strada: meglio un'immagine meno fine che una vecchia.
        let troppo = leggero ? base + 0.06 : base * 2 + 0.05, poco = leggero ? base + 0.03 : base * 1.6 + 0.02
        let b = ritardo > troppo ? max(fondo, banda * 0.75) : ritardo < poco ? min(tetto, banda * 1.1) : banda
        if b != banda { banda = b; if let sessione { VTSessionSetProperty(sessione, key: kVTCompressionPropertyKey_AverageBitRate, value: b as CFNumber) } }
    }

    // MARK: Il compressore

    private func chiudi() { if let sessione { VTCompressionSessionInvalidate(sessione) }; sessione = nil; chiave = true }
    private func pronta(_ p: CVPixelBuffer) -> VTCompressionSession? {
        let w = CVPixelBufferGetWidth(p), h = CVPixelBufferGetHeight(p)
        if let sessione, w == larga, h == alta { return sessione }
        chiudi(); larga = w; alta = h
        var s: VTCompressionSession?
        for spec in [[kVTVideoEncoderSpecification_EnableLowLatencyRateControl: true] as CFDictionary, nil] where s == nil {
            VTCompressionSessionCreate(allocator: nil, width: Int32(w), height: Int32(h), codecType: avc ? kCMVideoCodecType_H264 : kCMVideoCodecType_HEVC, encoderSpecification: spec, imageBufferAttributes: nil, compressedDataAllocator: nil, outputCallback: nil, refcon: nil, compressionSessionOut: &s)
        }
        guard let s else { return nil }
        for (k, v) in [kVTCompressionPropertyKey_RealTime: true, kVTCompressionPropertyKey_AllowFrameReordering: false, kVTCompressionPropertyKey_ExpectedFrameRate: leggero ? 30 : 60, kVTCompressionPropertyKey_AverageBitRate: banda,
                       kVTCompressionPropertyKey_MaxKeyFrameInterval: 100_000, kVTCompressionPropertyKey_PrioritizeEncodingSpeedOverQuality: true] as [CFString: Any] { VTSessionSetProperty(s, key: k, value: v as CFTypeRef) }
        VTCompressionSessionPrepareToEncodeFrames(s); sessione = s
        return s
    }
    /// 1 byte (1 = immagine intera), 8 byte con quando è stata presa, le istruzioni per aprirla se è intera, poi l'immagine.
    private static func impacca(_ b: CMSampleBuffer, _ quando: Double) -> Data? {
        guard let dati = b.dataBuffer, let f = b.formatDescription else { return nil }
        let a = (CMSampleBufferGetSampleAttachmentsArray(b, createIfNecessary: false) as? [[CFString: Any]])?.first, intera = !(a?[kCMSampleAttachmentKey_NotSync] as? Bool ?? false)
        var d = Data([intera ? 1 : 0]); withUnsafeBytes(of: UInt64(quando * 1e6).bigEndian) { d.append(contentsOf: $0) }
        if intera {
            let h264 = f.mediaSubType == .h264
            func istruzione(_ i: Int, _ p: UnsafeMutablePointer<UnsafePointer<UInt8>?>?, _ l: UnsafeMutablePointer<Int>?, _ n: UnsafeMutablePointer<Int>?) -> Bool {
                (h264 ? CMVideoFormatDescriptionGetH264ParameterSetAtIndex(f, parameterSetIndex: i, parameterSetPointerOut: p, parameterSetSizeOut: l, parameterSetCountOut: n, nalUnitHeaderLengthOut: nil)
                      : CMVideoFormatDescriptionGetHEVCParameterSetAtIndex(f, parameterSetIndex: i, parameterSetPointerOut: p, parameterSetSizeOut: l, parameterSetCountOut: n, nalUnitHeaderLengthOut: nil)) == noErr
            }
            var n = 0; guard istruzione(0, nil, nil, &n) else { return nil }
            d.append(UInt8(n))
            for i in 0..<n {
                var p: UnsafePointer<UInt8>?, l = 0
                guard istruzione(i, &p, &l, nil), let p else { return nil }
                d.append(UInt8(l >> 8)); d.append(UInt8(l & 255)); d.append(p, count: l)
            }
        }
        guard let corpo = try? dati.dataBytes() else { return nil }
        d.append(corpo); return d
    }
}
