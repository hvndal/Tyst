#if os(iOS)
@preconcurrency import AVFoundation
import Accelerate
import TystDSP

// Blocks that run off the main actor are built in free functions so they never
// inherit actor isolation.

func makeScapeNode(_ handle: DSPHandle, format: AVAudioFormat) -> AVAudioSourceNode {
    let scape = handle.scape
    return AVAudioSourceNode(format: format) { [handle] _, _, frameCount, bufferList -> OSStatus in
        _ = handle  // keeps the C objects alive as long as the node
        let buffers = UnsafeMutableAudioBufferListPointer(bufferList)
        guard buffers.count == 2,
              let left = buffers[0].mData?.assumingMemoryBound(to: Float.self),
              let right = buffers[1].mData?.assumingMemoryBound(to: Float.self)
        else { return noErr }
        tyst_scape_render(scape, left, right, frameCount)
        return noErr
    }
}

/// Log-spaced magnitude bins for the Living Wave. Lives on the tap's thread.
final class SpectrumAnalyzer: @unchecked Sendable {
    static let binCount = 96
    private let size = 2048
    private let log2n: vDSP_Length = 11
    private let setup: FFTSetup
    private var window: [Float]
    private var smoothed = [Float](repeating: 0, count: SpectrumAnalyzer.binCount)

    init() {
        setup = vDSP_create_fftsetup(log2n, FFTRadix(kFFTRadix2))!
        window = [Float](repeating: 0, count: size)
        vDSP_hann_window(&window, vDSP_Length(size), Int32(vDSP_HANN_NORM))
    }

    deinit { vDSP_destroy_fftsetup(setup) }

    func analyze(_ samples: UnsafeMutablePointer<Float>, count: Int, sampleRate: Double) -> [Float]? {
        guard count >= size else { return nil }
        var windowed = [Float](repeating: 0, count: size)
        vDSP_vmul(samples, 1, window, 1, &windowed, 1, vDSP_Length(size))
        var real = [Float](repeating: 0, count: size / 2)
        var imaginary = [Float](repeating: 0, count: size / 2)
        var power = [Float](repeating: 0, count: size / 2)
        real.withUnsafeMutableBufferPointer { r in
            imaginary.withUnsafeMutableBufferPointer { i in
                var split = DSPSplitComplex(realp: r.baseAddress!, imagp: i.baseAddress!)
                windowed.withUnsafeBytes { raw in
                    vDSP_ctoz(raw.bindMemory(to: DSPComplex.self).baseAddress!, 2, &split, 1, vDSP_Length(size / 2))
                }
                vDSP_fft_zrip(setup, &split, 1, log2n, FFTDirection(FFT_FORWARD))
                vDSP_zvmags(&split, 1, &power, 1, vDSP_Length(size / 2))
            }
        }
        for bin in 0..<Self.binCount {
            let low = 125 * pow(128.0, Double(bin) / Double(Self.binCount))
            let high = 125 * pow(128.0, Double(bin + 1) / Double(Self.binCount))
            let first = max(Int(low / sampleRate * Double(size)), 1)
            let last = min(max(Int(high / sampleRate * Double(size)), first), size / 2 - 1)
            var mean: Float = 0
            for k in first...last { mean += power[k] }
            mean /= Float(last - first + 1)
            let db = 10 * log10(mean / Float(size * size) + 1e-12)
            let value = min(max((db + 85) / 60, 0), 1)
            smoothed[bin] += (value - smoothed[bin]) * 0.45
        }
        return smoothed
    }
}

func installSpectrumTap(on node: AVAudioNode, sink: @escaping @Sendable ([Float]) -> Void) {
    let analyzer = SpectrumAnalyzer()
    // 1600 frames at 48 kHz is 30 updates a second.
    node.installTap(onBus: 0, bufferSize: 2048, format: nil) { buffer, _ in
        guard let data = buffer.floatChannelData?[0],
              let bins = analyzer.analyze(data, count: Int(buffer.frameLength), sampleRate: buffer.format.sampleRate)
        else { return }
        sink(bins)
    }
}

/// Route changes, interruptions and volume moves, delivered as plain values.
final class SessionObserver: @unchecked Sendable {
    private var tokens: [NSObjectProtocol] = []
    private var volume: NSKeyValueObservation?

    init(handle: DSPHandle, send: @escaping @Sendable (AudioEvent) -> Void) {
        let center = NotificationCenter.default
        tokens.append(center.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: nil) { note in
            let raw = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt ?? 0
            if AVAudioSession.RouteChangeReason(rawValue: raw) == .oldDeviceUnavailable {
                handle.kill()  // silence first, tidy up afterwards
                send(.headphonesRemoved)
            } else {
                send(.routeChanged)
            }
        })
        tokens.append(center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: nil) { note in
            let type = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt ?? 0
            if AVAudioSession.InterruptionType(rawValue: type) == .began {
                send(.interruptionBegan)
            } else {
                let raw = note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
                send(.interruptionEnded(shouldResume: AVAudioSession.InterruptionOptions(rawValue: raw).contains(.shouldResume)))
            }
        })
        tokens.append(center.addObserver(forName: AVAudioSession.mediaServicesWereResetNotification, object: nil, queue: nil) { _ in
            send(.mediaReset)
        })
        volume = AVAudioSession.sharedInstance().observe(\.outputVolume, options: [.new]) { _, change in
            if let value = change.newValue { send(.volume(value)) }
        }
    }

    deinit {
        tokens.forEach(NotificationCenter.default.removeObserver)
        volume?.invalidate()
    }
}
#endif
