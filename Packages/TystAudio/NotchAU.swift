#if os(iOS)
@preconcurrency import AVFoundation
import TystDSP

/// In-process effect that runs the whole TystDSP master chain: personal
/// cut-outs, ear balance, fades, test tones and the safety limiter.
final class NotchAU: AUAudioUnit, @unchecked Sendable {
    static let componentDescription = AudioComponentDescription(
        componentType: kAudioUnitType_Effect,
        componentSubType: 0x746E_6368,       // 'tnch'
        componentManufacturer: 0x5479_7374,  // 'Tyst'
        componentFlags: 0, componentFlagsMask: 0)

    static func register() {
        AUAudioUnit.registerSubclass(NotchAU.self, as: componentDescription, name: "Tyst: Notch", version: 1)
    }

    /// Filled in after creation; the render block reads it on every cycle.
    private final class EngineBox {
        var handle: DSPHandle?
        var engine: OpaquePointer?
    }
    private let box = EngineBox()

    func connect(_ handle: DSPHandle) {
        box.handle = handle
        box.engine = handle.engine
    }

    private var inputBusArray: AUAudioUnitBusArray!
    private var outputBusArray: AUAudioUnitBusArray!
    private let inputBus: AUAudioUnitBus
    private let outputBus: AUAudioUnitBus

    override init(componentDescription: AudioComponentDescription,
                  options: AudioComponentInstantiationOptions = []) throws {
        let format = AVAudioFormat(standardFormatWithSampleRate: DSPHandle.sampleRate, channels: 2)!
        inputBus = try AUAudioUnitBus(format: format)
        outputBus = try AUAudioUnitBus(format: format)
        try super.init(componentDescription: componentDescription, options: options)
        inputBusArray = AUAudioUnitBusArray(audioUnit: self, busType: .input, busses: [inputBus])
        outputBusArray = AUAudioUnitBusArray(audioUnit: self, busType: .output, busses: [outputBus])
        maximumFramesToRender = 4096
    }

    override var inputBusses: AUAudioUnitBusArray { inputBusArray }
    override var outputBusses: AUAudioUnitBusArray { outputBusArray }
    override var canProcessInPlace: Bool { true }

    override var internalRenderBlock: AUInternalRenderBlock {
        let box = box
        return { actionFlags, timestamp, frameCount, _, outputData, _, pullInputBlock in
            guard let pullInputBlock else { return kAudioUnitErr_NoConnection }
            let status = pullInputBlock(actionFlags, timestamp, frameCount, 0, outputData)
            guard status == noErr, let engine = box.engine else { return status }
            let buffers = UnsafeMutableAudioBufferListPointer(outputData)
            guard buffers.count == 2,
                  let left = buffers[0].mData?.assumingMemoryBound(to: Float.self),
                  let right = buffers[1].mData?.assumingMemoryBound(to: Float.self)
            else { return status }
            tyst_engine_process(engine, left, right, frameCount)
            return noErr
        }
    }
}
#endif
