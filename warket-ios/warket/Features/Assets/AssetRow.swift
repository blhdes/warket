import SwiftUI

/// Compact asset row for the assets list: thumbnail, name + ticker, summary.
struct AssetRow: View {
    let asset: Asset
    @ScaledMetric(relativeTo: .body) private var thumbSize: CGFloat = 40
    @Environment(\.dynamicTypeSize) private var textSize
    @Environment(\.redactionReasons) private var redactionReasons

    var body: some View {
        // At the accessibility sizes it grows down instead of cutting the words.
        let isTall = textSize.isAccessibilitySize
        let row = isTall ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 12))
        let title = isTall ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: 6))
        row {
            thumbnail

            VStack(alignment: .leading, spacing: 3) {
                title {
                    Text(asset.name)
                        .font(.headline)
                        .lineLimit(isTall ? nil : 1)
                    if !asset.ticker.isEmpty {
                        Text(asset.ticker.uppercased())
                            .font(.caption.weight(.semibold))
                            .monospaced()
                            .foregroundStyle(.secondary)
                    }
                }
                if !asset.summary.isEmpty {
                    Text(asset.summary)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(isTall ? 4 : 2)
                }
            }

            if !isTall { Spacer(minLength: 0) }
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private var thumbnail: some View {
        Group {
            if let raw = asset.imageUrl, !raw.isEmpty, let url = URL(string: raw) {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        placeholder
                    }
                }
            } else {
                placeholder
            }
        }
        .frame(width: min(thumbSize, 64), height: min(thumbSize, 64))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .accessibilityHidden(true)
    }

    private var placeholder: some View {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(.fill.tertiary)
            .overlay {
                // While it loads, the square alone.
                if redactionReasons.isEmpty {
                    Text(initials)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .padding(4)
                }
            }
    }

    private var initials: String {
        let base = asset.ticker.isEmpty ? asset.name : asset.ticker
        return String(base.prefix(2)).uppercased()
    }
}
