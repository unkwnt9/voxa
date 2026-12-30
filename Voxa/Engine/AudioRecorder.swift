import AVFoundation
import Foundation

final class AudioRecorder: NSObject {
    private var recorder: AVAudioRecorder?
    private var levelTimer: Timer?
    private(set) var url: URL?

    var onLevel: ((CGFloat) -> Void)?

    static func authorizationStatus() -> AVAuthorizationStatus {
        AVCaptureDevice.authorizationStatus(for: .audio)
    }

    static func requestAccess() async -> Bool {
        await withCheckedContinuation { cont in
            AVCaptureDevice.requestAccess(for: .audio) { ok in cont.resume(returning: ok) }
        }
    }

    func start() throws {
        let out = FileManager.default.temporaryDirectory.appendingPathComponent("voxa-rec.wav")
        try? FileManager.default.removeItem(at: out)
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: 16000,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsNonInterleaved: false
        ]
        let rec = try AVAudioRecorder(url: out, settings: settings)
        rec.isMeteringEnabled = true
        rec.prepareToRecord()
        guard rec.record() else {
            throw NSError(domain: "Voxa", code: -1, userInfo: [NSLocalizedDescriptionKey: "Could not start recording"])
        }
        recorder = rec
        url = out
        levelTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            guard let self, let rec = self.recorder else { return }
            rec.updateMeters()
            let db = rec.averagePower(forChannel: 0)
            let normalized = max(0, min(1, (db + 55) / 55))
            self.onLevel?(CGFloat(normalized))
        }
        if let t = levelTimer { RunLoop.main.add(t, forMode: .common) }
    }

    func stop() -> (url: URL, secs: Double)? {
        levelTimer?.invalidate()
        levelTimer = nil
        guard let rec = recorder, let out = url else { return nil }
        rec.stop()
        recorder = nil
        let size = (try? FileManager.default.attributesOfItem(atPath: out.path)[.size] as? Int) ?? 0
        let secs = max(0, Double(size - 44) / 32000.0)
        return (out, secs)
    }

    func cancel() {
        levelTimer?.invalidate()
        levelTimer = nil
        recorder?.stop()
        recorder = nil
        if let u = url { try? FileManager.default.removeItem(at: u) }
    }
}
