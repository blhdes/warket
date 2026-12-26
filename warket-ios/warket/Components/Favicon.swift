import SwiftUI

/// The icon of a link's site, beside its title. While it loads, or if there's none, a link symbol.
struct Favicon: View {
    let address: String
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 20

    var body: some View {
        Group {
            if !address.isEmpty, let url = URL(string: address) {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFit()
                    } else {
                        placeholder
                    }
                }
            } else {
                placeholder
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private var placeholder: some View {
        Image(systemName: "link").font(.caption).foregroundStyle(Color.secondary)
    }
}
