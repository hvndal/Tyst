import SwiftUI
import TystCore
import TystDesign

/// The listener's own sound line, with its dip at their note.
struct LivingWaveView: View {
    var notches: [Double]
    var depth: Double = 1
    var levels: [Float] = []
    var phase: Double = 0
    var probe: Double?

    var body: some View {
        let shape = LivingWaveShape(phase: phase, depth: depth, notches: notches, levels: levels)
        ZStack {
            shape.stroke(Theme.Colors.accent,
                         style: StrokeStyle(lineWidth: Theme.Size.waveLine, lineCap: .round, lineJoin: .round))
            GeometryReader { proxy in
                if let probe {
                    // The probe keeps its height, so it stands proud inside the dip.
                    Circle().fill(Theme.Colors.warm)
                        .frame(width: Theme.Spacing.s, height: Theme.Spacing.s)
                        .position(x: proxy.size.width * probe,
                                  y: proxy.size.height * (shape.dip(at: probe) < 0.6 ? 0.25 : 0.36))
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel(notches.isEmpty ? "Your sound line" : "Your sound line with a dip at your note")
    }
}
