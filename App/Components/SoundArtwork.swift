import SwiftUI
import TystCore
import TystDesign

/// Photo first (the licensed pack), then the bundled illustration, then a
/// drawn gradient so a card is never empty.
struct SoundArtwork: View {
    let sound: Sound

    private var image: UIImage? {
        UIImage(named: "photo-\(sound.id).jpg") ?? UIImage(named: "art-\(sound.id).jpg")
    }

    var body: some View {
        Color.clear
            .overlay {
                if let image {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    LinearGradient(colors: Theme.Colors.art(sound.category.rawValue),
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                    Image(systemName: sound.symbol)
                        .font(Theme.Typography.title)
                        .foregroundStyle(Theme.Colors.textPrimary)
                }
            }
            .clipped()
            .accessibilityHidden(true)
    }
}
