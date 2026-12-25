import SwiftUI

/// Single-column row used by the native List layout: name, tags, asset count.
struct ListRow: View {
    let item: ListWithAssetCount
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        // At the accessibility sizes it grows down instead of cutting the words.
        let isTall = textSize.isAccessibilitySize
        let row = isTall ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 12))
        row {
            VStack(alignment: .leading, spacing: 4) {
                Text(item.list.name)
                    .lineLimit(isTall ? nil : 1)
                if !item.list.tags.isEmpty {
                    Text(item.list.tags.prefix(3).map { "#\($0)" }.joined(separator: " "))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(isTall ? nil : 1)
                }
            }

            if !isTall { Spacer(minLength: 8) }

            if item.assetCount > 0 {
                Text(isTall ? item.countText : "\(item.assetCount)")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText(value: Double(item.assetCount)))
                    .animation(.snappy, value: item.assetCount)
                    .accessibilityLabel(item.countText)
            }
        }
        .padding(.vertical, 4)
    }
}
