import SwiftUI

public struct ScreenBackground: View {
    public init() {}
    public var body: some View {
        LinearGradient(colors: [Theme.Colors.backgroundTop, Theme.Colors.background],
                       startPoint: .top, endPoint: .center)
            .ignoresSafeArea()
    }
}

public struct PrimaryButtonStyle: ButtonStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.Typography.button)
            .foregroundStyle(Theme.Colors.onAccent)
            .frame(maxWidth: .infinity, minHeight: Theme.Size.button)
            .background(Theme.Colors.accent, in: Capsule())
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

public struct SecondaryButtonStyle: ButtonStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.Typography.button)
            .foregroundStyle(Theme.Colors.textPrimary)
            .frame(maxWidth: .infinity, minHeight: Theme.Size.button)
            .background(Theme.Colors.surfaceRaised, in: Capsule())
            .overlay(Capsule().strokeBorder(Theme.Colors.stroke, lineWidth: Theme.Size.hairline))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

public struct CardModifier: ViewModifier {
    let selected: Bool
    public func body(content: Content) -> some View {
        content
            .padding(Theme.Spacing.m)
            .background(Theme.Colors.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.card))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.card)
                .strokeBorder(selected ? Theme.Colors.accent : Theme.Colors.stroke,
                              lineWidth: selected ? Theme.Size.waveLine : Theme.Size.hairline))
    }
}

public extension View {
    func card(selected: Bool = false) -> some View { modifier(CardModifier(selected: selected)) }
}

/// The hero line. `notch` is the dip position on the line (0...1) and `depth`
/// how far it has been carved (0 none, 1 full).
public struct LivingWaveShape: Shape {
    public var phase: Double
    public var depth: Double
    public var notches: [Double]
    public var amplitude: Double
    /// Live levels (0...1) replace the idle ripple when present.
    public var levels: [Float]

    public init(phase: Double = 0, depth: Double = 0, notches: [Double] = [],
                amplitude: Double = 1, levels: [Float] = []) {
        self.phase = phase
        self.depth = depth
        self.notches = notches
        self.amplitude = amplitude
        self.levels = levels
    }

    public var animatableData: AnimatablePair<Double, AnimatablePair<Double, Double>> {
        get { AnimatablePair(phase, AnimatablePair(depth, amplitude)) }
        set { phase = newValue.first; depth = newValue.second.first; amplitude = newValue.second.second }
    }

    /// Height of the line at a horizontal position, before the dip.
    private func height(at x: Double) -> Double {
        if levels.count > 1 {
            let position = x * Double(levels.count - 1)
            let index = min(Int(position), levels.count - 2)
            let t = position - Double(index)
            return Double(levels[index]) * (1 - t) + Double(levels[index + 1]) * t
        }
        let ripple = 0.10 * sin(x * 13 + phase * 2 * .pi) + 0.06 * sin(x * 29 - phase * 4 * .pi)
        return 0.62 + ripple * amplitude
    }

    public func dip(at x: Double) -> Double {
        var keep = 1.0
        for notch in notches {
            let distance = (x - notch) / 0.045
            keep *= 1 - depth * 0.92 * exp(-distance * distance)
        }
        return keep
    }

    public func path(in rect: CGRect) -> Path {
        var path = Path()
        let count = max(Int(rect.width / 2), 2)
        for i in 0...count {
            let x = Double(i) / Double(count)
            let value = min(max(height(at: x) * dip(at: x), 0), 1)
            let point = CGPoint(x: rect.minX + x * rect.width, y: rect.maxY - value * rect.height)
            if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        return path
    }
}

/// Horizontal position of a note on the wave: 250 Hz ... 12 kHz, log spaced.
public enum WaveScale {
    public static func position(of frequency: Double) -> Double {
        min(max(log2(frequency / 125) / log2(16000.0 / 125), 0), 1)
    }
    public static func frequency(at position: Double) -> Double {
        125 * pow(16000.0 / 125, min(max(position, 0), 1))
    }
}
