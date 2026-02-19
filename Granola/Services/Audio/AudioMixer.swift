import AVFoundation
import CoreMedia
import Foundation

final class AudioMixer {
    static let outputSampleRate: Double = 16000
    static let outputFormat = AVAudioFormat(
        commonFormat: .pcmFormatInt16,
        sampleRate: outputSampleRate,
        channels: 2,
        interleaved: true
    )!

    private var onMixedBuffer: ((Data) -> Void)?
    private var micBuffer16k = Data()
    private var sysBuffer16k = Data()
    private let lock = NSLock()

    func start(onMixedBuffer: @escaping (Data) -> Void) {
        self.onMixedBuffer = onMixedBuffer
    }

    func receiveMicBuffer(_ buffer: AVAudioPCMBuffer) {
        guard let data = resample(buffer: buffer, to: Self.outputSampleRate) else { return }
        lock.lock()
        micBuffer16k.append(data)
        flushIfReady()
        lock.unlock()
    }

    func receiveSystemBuffer(_ sampleBuffer: CMSampleBuffer) {
        guard let pcmBuffer = sampleBuffer.toPCMBuffer() else { return }
        guard let data = resample(buffer: pcmBuffer, to: Self.outputSampleRate) else { return }
        lock.lock()
        sysBuffer16k.append(data)
        flushIfReady()
        lock.unlock()
    }

    private func flushIfReady() {
        let chunkSize = 3200 // 100ms at 16kHz, 16-bit = 3200 bytes
        while micBuffer16k.count >= chunkSize && sysBuffer16k.count >= chunkSize {
            let micChunk = micBuffer16k.prefix(chunkSize)
            let sysChunk = sysBuffer16k.prefix(chunkSize)
            micBuffer16k.removeFirst(chunkSize)
            sysBuffer16k.removeFirst(chunkSize)

            var interleaved = Data(capacity: chunkSize * 2)
            micChunk.withUnsafeBytes { micPtr in
                sysChunk.withUnsafeBytes { sysPtr in
                    let mic16 = micPtr.bindMemory(to: Int16.self)
                    let sys16 = sysPtr.bindMemory(to: Int16.self)
                    for i in 0..<mic16.count {
                        var m = mic16[i]
                        var s = sys16[i]
                        interleaved.append(Data(bytes: &m, count: 2))
                        interleaved.append(Data(bytes: &s, count: 2))
                    }
                }
            }
            onMixedBuffer?(interleaved)
        }
    }

    private func resample(buffer: AVAudioPCMBuffer, to targetRate: Double) -> Data? {
        guard let inputFormat = buffer.format as AVAudioFormat?,
              inputFormat.sampleRate != targetRate else {
            return buffer.toData()
        }
        let outputFormat = AVAudioFormat(
            commonFormat: .pcmFormatInt16,
            sampleRate: targetRate,
            channels: 1,
            interleaved: true
        )!
        guard let converter = AVAudioConverter(from: inputFormat, to: outputFormat) else {
            return nil
        }
        let ratio = targetRate / inputFormat.sampleRate
        let outputFrameCount = AVAudioFrameCount(Double(buffer.frameLength) * ratio)
        guard let outputBuffer = AVAudioPCMBuffer(
            pcmFormat: outputFormat, frameCapacity: outputFrameCount
        ) else { return nil }

        var error: NSError?
        var consumed = false
        converter.convert(to: outputBuffer, error: &error) { _, outStatus in
            if consumed {
                outStatus.pointee = .noDataNow
                return nil
            }
            consumed = true
            outStatus.pointee = .haveData
            return buffer
        }
        return outputBuffer.toData()
    }

    func stop() {
        onMixedBuffer = nil
        lock.lock()
        micBuffer16k.removeAll()
        sysBuffer16k.removeAll()
        lock.unlock()
    }
}

// MARK: - Helpers

extension AVAudioPCMBuffer {
    func toData() -> Data? {
        guard let channelData = int16ChannelData else { return nil }
        return Data(bytes: channelData[0], count: Int(frameLength) * 2)
    }
}

extension CMSampleBuffer {
    func toPCMBuffer() -> AVAudioPCMBuffer? {
        guard let formatDesc = CMSampleBufferGetFormatDescription(self),
              let asbd = CMAudioFormatDescriptionGetStreamBasicDescription(formatDesc) else {
            return nil
        }
        guard let avFormat = AVAudioFormat(streamDescription: asbd) else { return nil }
        let frameCount = CMSampleBufferGetNumSamples(self)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: avFormat,
                                            frameCapacity: AVAudioFrameCount(frameCount)) else {
            return nil
        }
        buffer.frameLength = AVAudioFrameCount(frameCount)

        guard let blockBuffer = CMSampleBufferGetDataBuffer(self) else { return nil }
        var length = 0
        var dataPointer: UnsafeMutablePointer<Int8>?
        CMBlockBufferGetDataPointer(blockBuffer, atOffset: 0, lengthAtOffsetOut: nil,
                                    totalLengthOut: &length, dataPointerOut: &dataPointer)
        guard let dataPointer else { return nil }

        if let floatData = buffer.floatChannelData {
            memcpy(floatData[0], dataPointer, length)
        } else if let int16Data = buffer.int16ChannelData {
            memcpy(int16Data[0], dataPointer, length)
        }
        return buffer
    }
}
