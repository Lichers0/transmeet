import ScreenCaptureKit
import AVFoundation
import Foundation

final class SystemAudioCapture: NSObject, SCStreamOutput {
    private var stream: SCStream?
    private var bufferCallback: ((CMSampleBuffer) -> Void)?

    func start(
        writingTo fileURL: URL?,
        onBuffer: @escaping (CMSampleBuffer) -> Void
    ) async throws {
        bufferCallback = onBuffer

        let content = try await SCShareableContent.excludingDesktopWindows(
            false, onScreenWindowsOnly: false
        )

        if let display = content.displays.first {
            let excludeFilter = SCContentFilter(
                display: display,
                excludingApplications: [],
                exceptingWindows: []
            )

            let config = SCStreamConfiguration()
            config.capturesAudio = true
            config.excludesCurrentProcessAudio = true
            config.sampleRate = 48000
            config.channelCount = 1

            // Minimize video capture (we only need audio)
            config.width = 2
            config.height = 2
            config.minimumFrameInterval = CMTime(value: 1, timescale: 1)

            let stream = SCStream(
                filter: excludeFilter,
                configuration: config,
                delegate: nil
            )

            try stream.addStreamOutput(self, type: .audio, sampleHandlerQueue: .global())
            try await stream.startCapture()
            self.stream = stream
        }
    }

    func stop() async {
        try? await stream?.stopCapture()
        stream = nil
        bufferCallback = nil
    }

    // MARK: - SCStreamOutput

    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer,
                of type: SCStreamOutputType) {
        guard type == .audio else { return }
        bufferCallback?(sampleBuffer)
    }
}
