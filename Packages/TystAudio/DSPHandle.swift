#if os(iOS)
import TystCore
import TystDSP

/// Owns the C objects. Control calls are serialised by AudioEngineController;
/// kill and revive are single atomics and safe from any thread.
final class DSPHandle: @unchecked Sendable {
    static let sampleRate = 48_000.0
    let engine: OpaquePointer
    let scape: OpaquePointer

    init() {
        engine = tyst_engine_create(Self.sampleRate)!
        scape = tyst_scape_create(Self.sampleRate)!
    }

    deinit {
        tyst_engine_destroy(engine)
        tyst_scape_destroy(scape)
    }

    func kill() { tyst_engine_kill(engine) }
    func revive() { tyst_engine_revive(engine) }

    func setSlot(_ slot: Int, sound: Sound?, gain: Float = 1) {
        guard let sound, case .scape(let layers) = sound.source else {
            tyst_scape_set_slot(scape, Int32(slot), nil, 0, 0, 1)
            return
        }
        let recipe = layers.map(\.cValue)
        tyst_scape_set_slot(scape, Int32(slot), recipe, Int32(recipe.count),
                            sound.trim * gain, UInt32.random(in: 1...UInt32.max))
    }
}
#endif
