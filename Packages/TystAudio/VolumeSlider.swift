#if os(iOS)
import MediaPlayer
import SwiftUI
import TystCore

/// The system volume control with the halfway mark used for matching.
public struct VolumeSlider: View {
    private let tint: Color
    private let mark: Color

    public init(tint: Color, mark: Color) {
        self.tint = tint
        self.mark = mark
    }

    public var body: some View {
        SystemVolume(tint: UIColor(tint))
            .frame(height: 32)
            .background(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule().fill(mark)
                        .frame(width: 3, height: 32)
                        .offset(x: proxy.size.width * CGFloat(VolumeGuard.reference) - 1.5)
                }
            }
            .accessibilityLabel("Volume. Set it to the halfway mark.")
    }
}

private struct SystemVolume: UIViewRepresentable {
    let tint: UIColor
    func makeUIView(context: Context) -> MPVolumeView {
        let view = MPVolumeView(frame: .zero)
        view.tintColor = tint
        return view
    }
    func updateUIView(_ view: MPVolumeView, context: Context) {}
}
#endif
