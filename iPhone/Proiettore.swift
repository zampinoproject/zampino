import AVFoundation
import UIKit

/// Dove si vede lo schermo del Mac.
final class Telo: UIView {
    override class var layerClass: AnyClass { AVSampleBufferDisplayLayer.self }
    var strato: AVSampleBufferDisplayLayer { layer as! AVSampleBufferDisplayLayer }
    var suMisura: () -> Void = {}
    override func layoutSubviews() { super.layoutSubviews(); suMisura() }
}

/// Riceve il video dello schermo del Mac e lo proietta. Le immagini non passano mai dal filo principale né da SwiftUI: le pagine restano libere di muoversi.
nonisolated final class Proiettore: @unchecked Sendable {
    @MainActor let telo: Telo
    private let lampada: AVSampleBufferVideoRenderer
    private let serratura = NSLock()
    private var formato: CMVideoFormatDescription?, acceso = false, chiesta = 0.0
    /// Quanto è grande lo schermo del Mac: arriva con la prima immagine.
    private let suMisura: @Sendable (CGSize) -> Void
    /// Si è perso il filo: serve un'immagine intera.
    private let suBuio: @Sendable () -> Void

    @MainActor init(suMisura: @escaping @Sendable (CGSize) -> Void, suBuio: @escaping @Sendable () -> Void) {
        telo = Telo(); telo.strato.videoGravity = .resize; lampada = telo.strato.sampleBufferRenderer
        self.suMisura = suMisura; self.suBuio = suBuio
    }
    /// Da capo: aspetta la prossima immagine intera.
    func accendi() { serratura.withLock { acceso = true; formato = nil } }
    func spegni() { serratura.withLock { acceso = false; formato = nil; lampada.flush(removingDisplayedImage: true, completionHandler: nil) } }

    func mostra(_ d: Data) {
        serratura.withLock {
            guard acceso, d.count > 10 else { return }
            var i = d.startIndex + 9
            if d[d.startIndex] == 1 {
                var pezzi: [Data] = []; let n = Int(d[i]); i += 1
                for _ in 0..<n {
                    guard i + 2 <= d.endIndex else { return }
                    let l = Int(d[i]) << 8 | Int(d[i + 1]); i += 2
                    guard i + l <= d.endIndex else { return }
                    pezzi.append(d.subdata(in: i..<i + l)); i += l
                }
                guard let f = try? CMVideoFormatDescription(hevcParameterSets: pezzi) else { return }
                formato = f; suMisura(CGSize(width: Double(f.dimensions.width), height: Double(f.dimensions.height)))
            }
            if lampada.status == .failed || lampada.requiresFlushToResumeDecoding { lampada.flush(); if d[d.startIndex] != 1 { formato = nil } }
            guard let formato else { chiedi(); return }
            guard i < d.endIndex, let b = Self.busta(d.subdata(in: i..<d.endIndex), formato) else { return }
            lampada.enqueue(b)
        }
    }
    private func chiedi() { let ora = CACurrentMediaTime(); if ora - chiesta > 0.4 { chiesta = ora; suBuio() } }
    private static func busta(_ d: Data, _ f: CMVideoFormatDescription) -> CMSampleBuffer? {
        var blocco: CMBlockBuffer?
        guard CMBlockBufferCreateWithMemoryBlock(allocator: nil, memoryBlock: nil, blockLength: d.count, blockAllocator: nil, customBlockSource: nil, offsetToData: 0, dataLength: d.count, flags: kCMBlockBufferAssureMemoryNowFlag, blockBufferOut: &blocco) == noErr, let blocco,
              d.withUnsafeBytes({ CMBlockBufferReplaceDataBytes(with: $0.baseAddress!, blockBuffer: blocco, offsetIntoDestination: 0, dataLength: d.count) }) == noErr else { return nil }
        var t = CMSampleTimingInfo(duration: .invalid, presentationTimeStamp: CMClockGetTime(CMClockGetHostTimeClock()), decodeTimeStamp: .invalid), n = d.count, b: CMSampleBuffer?
        guard CMSampleBufferCreateReady(allocator: nil, dataBuffer: blocco, formatDescription: f, sampleCount: 1, sampleTimingEntryCount: 1, sampleTimingArray: &t, sampleSizeEntryCount: 1, sampleSizeArray: &n, sampleBufferOut: &b) == noErr, let b else { return nil }
        // Subito sullo schermo, senza aspettare un orario.
        if let a = CMSampleBufferGetSampleAttachmentsArray(b, createIfNecessary: true) as? [NSMutableDictionary] { a.first?[kCMSampleAttachmentKey_DisplayImmediately] = true }
        return b
    }
}
