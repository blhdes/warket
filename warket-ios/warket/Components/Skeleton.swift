import SwiftUI

// What warket shows while something loads: the shape of what's coming, in a soft grey.
// There are no spinning wheels anywhere in the app. The same behavior as Culla's.

extension View {
    /// Makes grey shapes wait: they come in softly, breathe slowly (not with Reduce Motion), and
    /// VoiceOver reads one single thing. What loads at once never gets to show them.
    func skeleton() -> some View { modifier(SkeletonWait()) }
}

private struct SkeletonWait: ViewModifier {
    @State private var isShown = false
    @State private var isDim = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(isDim ? 0.5 : 1)
            .animation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true), value: isDim)
            .opacity(isShown ? 1 : 0)
            .animation(.easeOut(duration: 0.25), value: isShown)
            .task {
                do {
                    try await Task.sleep(for: .milliseconds(150))
                } catch {
                    return // It loaded first.
                }
                isShown = true
                isDim = !reduceMotion
            }
            .allowsHitTesting(false)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Loading…")
            .accessibilityIdentifier("skeleton")
    }
}

/// Where a line of text will be. It takes the room of its font, so it grows with the text size.
struct SkeletonLine: View {
    let width: CGFloat

    var body: some View {
        Text(verbatim: " ")
            .frame(maxWidth: width, alignment: .leading)
            .overlay {
                GeometryReader { geo in
                    let height = geo.size.height * 0.62
                    RoundedRectangle(cornerRadius: height * 0.35, style: .continuous)
                        .fill(Color(.systemFill))
                        .frame(height: height)
                        .frame(maxHeight: .infinity)
                }
            }
    }
}

// MARK: - Screens

/// The lists screen before its lists: the real rows or tiles, with made-up lengths and no words.
struct ListsSkeleton: View {
    let layout: ListLayout
    @Environment(\.dynamicTypeSize) private var textSize

    private static let items = [12, 8, 11, 9, 6, 10].enumerated().map { place, length in
        ListWithAssetCount(
            list: VaultList(id: "\(place)", name: String(repeating: "m", count: length), tags: ["mmmmmm"],
                            position: place, createdAt: "", updatedAt: ""),
            assetCount: 8
        )
    }

    var body: some View {
        Group {
            if layout == .list {
                List(Self.items) { ListRow(item: $0) }
                    .listStyle(.insetGrouped)
                    .scrollDisabled(true)
            } else {
                LazyVGrid(columns: ListCard.columns(for: textSize), spacing: 12) {
                    ForEach(Self.items) { ListCard(item: $0) }
                }
                .padding(16)
                .frame(maxHeight: .infinity, alignment: .top)
            }
        }
        .redacted(reason: .placeholder)
        .skeleton()
    }
}

/// The same for the assets of a list.
struct AssetsSkeleton: View {
    private static let items = [10, 7, 13, 9, 11, 8].enumerated().map { place, length in
        Asset(id: "\(place)", listId: "", name: String(repeating: "m", count: length), ticker: "mmmm",
              summary: String(repeating: "m", count: 30 - length), description: "", tags: [], resources: [],
              imageUrl: nil, position: place, createdAt: "")
    }

    var body: some View {
        List(Self.items) { AssetRow(asset: $0) }
            .listStyle(.insetGrouped)
            .scrollDisabled(true)
            .redacted(reason: .placeholder)
            .skeleton()
    }
}
