// Shared motion and haptics. Springs never overshoot noticeably, nothing makes
// a sound, and every movement has a still fallback for Reduce Motion.
import SwiftUI

public enum Motion {
    /// Buttons, chips and dial releases.
    public static let snappyControl = Animation.spring(response: 0.26, dampingFraction: 0.86)
    /// Card reveals, sheets, progress and step changes.
    public static let calmLayout = Animation.spring(response: 0.42, dampingFraction: 1)
    /// Only for the moment the Living Wave carves the listener's note.
    public static let livingNotch = Animation.timingCurve(0.16, 1, 0.3, 1, duration: 1.1)
    public static let fadeIn = Animation.easeOut(duration: 0.22)
    public static let fadeOut = Animation.easeIn(duration: 0.14)
    public static let breathing = Animation.easeInOut(duration: 4).repeatForever(autoreverses: true)

    public static func respecting(_ reduceMotion: Bool, _ animation: Animation) -> Animation {
        reduceMotion ? fadeIn : animation
    }

    /// Opacity handoff that leaves slightly faster than it arrives.
    public static var fastCrossfade: AnyTransition {
        .asymmetric(insertion: .opacity.animation(fadeIn), removal: .opacity.animation(fadeOut))
    }
}

/// Haptics are reserved for deliberate snaps, ticks, state locks and warnings.
public enum Haptic: Sendable {
    case dialTick, anchorSnap, answer, cardRate, lockIn, volumeWarning, unplugged

    var feedback: SensoryFeedback {
        switch self {
        case .dialTick: .selection
        case .anchorSnap: .impact(weight: .medium, intensity: 0.6)
        case .answer, .cardRate: .impact(weight: .light)
        case .lockIn: .success
        case .volumeWarning: .warning
        case .unplugged: .error
        }
    }
}

public extension EnvironmentValues {
    /// Off on the Night Screen.
    @Entry var hapticsEnabled: Bool = true
}

private struct HapticModifier<Value: Equatable>: ViewModifier {
    @Environment(\.hapticsEnabled) private var enabled
    let haptic: Haptic
    let trigger: Value

    func body(content: Content) -> some View {
        let enabled = enabled
        content.sensoryFeedback(haptic.feedback, trigger: trigger) { _, _ in enabled }
    }
}

/// Press: a small scale down with an immediate spring back.
private struct PressEffect: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let pressed: Bool

    func body(content: Content) -> some View {
        content
            .scaleEffect(pressed && !reduceMotion ? 0.97 : 1)
            .opacity(pressed && reduceMotion ? 0.8 : 1)
            .animation(Motion.snappyControl, value: pressed)
    }
}

public struct PressButtonStyle: ButtonStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label.modifier(PressEffect(pressed: configuration.isPressed))
    }
}

public extension ButtonStyle where Self == PressButtonStyle {
    static var press: PressButtonStyle { PressButtonStyle() }
}

/// Visual, then words, then controls: each rises a little and fades in.
private struct Entrance: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let layer: Int
    let shown: Bool

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : Theme.Spacing.s)
            .animation(Motion.respecting(reduceMotion, Motion.calmLayout).delay(Double(layer) * 0.06), value: shown)
    }
}

/// A tight horizontal shake for something that went off its mark.
private struct Shake: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let trigger: Int

    func body(content: Content) -> some View {
        let still = reduceMotion
        content.keyframeAnimator(initialValue: CGFloat.zero, trigger: trigger) { view, x in
            view.offset(x: still ? 0 : x)
        } keyframes: { _ in
            LinearKeyframe(10, duration: 0.05)
            LinearKeyframe(-9, duration: 0.07)
            LinearKeyframe(6, duration: 0.06)
            LinearKeyframe(-3, duration: 0.05)
            LinearKeyframe(0, duration: 0.05)
        }
    }
}

private struct Shimmer: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var travel: CGFloat = -1

    func body(content: Content) -> some View {
        content
            .redacted(reason: .placeholder)
            .overlay {
                if !reduceMotion {
                    GeometryReader { proxy in
                        LinearGradient(colors: [.clear, Theme.Colors.textPrimary.opacity(0.16), .clear],
                                       startPoint: .leading, endPoint: .trailing)
                            .frame(width: proxy.size.width / 2)
                            .offset(x: proxy.size.width * (travel + 0.25))
                    }
                    .mask(content)
                    .allowsHitTesting(false)
                }
            }
            .onAppear {
                withAnimation(.linear(duration: 1.2).repeatForever(autoreverses: false)) { travel = 1 }
            }
    }
}

public extension View {
    func haptic<Value: Equatable>(_ haptic: Haptic, trigger: Value) -> some View {
        modifier(HapticModifier(haptic: haptic, trigger: trigger))
    }
    func pressEffect(_ pressed: Bool) -> some View { modifier(PressEffect(pressed: pressed)) }
    func entrance(_ layer: Int, shown: Bool) -> some View { modifier(Entrance(layer: layer, shown: shown)) }
    func shake(trigger: Int) -> some View { modifier(Shake(trigger: trigger)) }
    /// A layout-matched placeholder while real content is on its way.
    func skeleton() -> some View { modifier(Shimmer()) }
}

/// The app's mark drawn as three strokes. Used while an instrument loads.
public struct MarkLoader: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Phase {
        var first = 0.0, second = 0.0, third = 0.0, fade = 1.0
    }

    public init() {}

    private func strokes(_ phase: Phase) -> some View {
        let shape = LivingWaveShape(depth: 1, notches: [0.66])
        let style = StrokeStyle(lineWidth: Theme.Size.waveLine, lineCap: .round, lineJoin: .round)
        return ZStack {
            shape.trim(from: 0, to: 0.46 * phase.first).stroke(Theme.Colors.accent, style: style)
            shape.trim(from: 0.5, to: 0.5 + 0.24 * phase.second).stroke(Theme.Colors.warm, style: style)
            shape.trim(from: 0.78, to: 0.78 + 0.22 * phase.third).stroke(Theme.Colors.accent, style: style)
        }
        .opacity(phase.fade)
    }

    public var body: some View {
        Group {
            if reduceMotion {
                strokes(Phase(first: 1, second: 1, third: 1))
            } else {
                KeyframeAnimator(initialValue: Phase(), repeating: true) { phase in
                    strokes(phase)
                } keyframes: { _ in
                    KeyframeTrack(\.first) {
                        CubicKeyframe(1, duration: 0.45)
                        LinearKeyframe(1, duration: 0.75)
                    }
                    KeyframeTrack(\.second) {
                        LinearKeyframe(0, duration: 0.3)
                        CubicKeyframe(1, duration: 0.4)
                        LinearKeyframe(1, duration: 0.5)
                    }
                    KeyframeTrack(\.third) {
                        LinearKeyframe(0, duration: 0.55)
                        CubicKeyframe(1, duration: 0.35)
                        LinearKeyframe(1, duration: 0.3)
                    }
                    KeyframeTrack(\.fade) {
                        LinearKeyframe(1, duration: 0.95)
                        LinearKeyframe(0, duration: 0.25)
                    }
                }
            }
        }
        .accessibilityLabel("Shaping your sound")
    }
}
