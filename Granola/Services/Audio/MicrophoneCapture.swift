import AVFoundation
import Foundation

final class MicrophoneCapture {
    private let engine = AVAudioEngine()
    private var audioFile: AVAudioFile?
    private var bufferCallback: ((AVAudioPCMBuffer) -> Void)?

    var isRunning: Bool { engine.isRunning }

    func start(writingTo fileURL: URL?, onBuffer: @escaping (AVAudioPCMBuffer) -> Void) throws {
        bufferCallback = onBuffer

        let inputNode = engine.inputNode
        let inputFormat = inputNode.outputFormat(forBus: 0)

        if let fileURL {
            audioFile = try AVAudioFile(
                forWriting: fileURL,
                settings: inputFormat.settings,
                commonFormat: inputFormat.commonFormat,
                interleaved: inputFormat.isInterleaved
            )
        }

        inputNode.installTap(onBus: 0, bufferSize: 4096, format: inputFormat) { [weak self] buffer, _ in
            guard let self else { return }
            try? self.audioFile?.write(from: buffer)
            self.bufferCallback?(buffer)
        }

        try engine.start()
    }

    func stop() {
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        audioFile = nil
        bufferCallback = nil
    }
}
