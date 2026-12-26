import SwiftUI

/// What the bar over the keyboard offers.
enum NoteTool: String, CaseIterable, Identifiable {
    // Their names for the robot.
    case title = "notes.title", bold = "notes.bold", italic = "notes.italic"
    case list = "notes.list", numbers = "notes.numbers", link = "notes.link"

    var id: Self { self }

    var label: LocalizedStringKey {
        switch self {
        case .title: "Heading"
        case .bold: "Bold"
        case .italic: "Italic"
        case .list: "Bulleted List"
        case .numbers: "Numbered List"
        case .link: "Link"
        }
    }

    var symbol: String {
        switch self {
        case .title: "textformat"
        case .bold: "bold"
        case .italic: "italic"
        case .list: "list.bullet"
        case .numbers: "list.number"
        case .link: "link"
        }
    }
}

/// The buttons over the keyboard while notes are written, so nobody needs to know Markdown.
struct FormatBar: View {
    let notes: NotesState

    var body: some View {
        HStack(spacing: 0) {
            ForEach(NoteTool.allCases) { tool in
                let isOn = notes.active.contains(tool)
                Button { notes.use(tool) } label: {
                    Image(systemName: tool.symbol)
                        .font(.body.weight(isOn ? .semibold : .regular))
                        .foregroundStyle(isOn ? Color.accentColor : .primary)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(isOn ? AnyShapeStyle(.fill.tertiary) : AnyShapeStyle(.clear), in: .capsule)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(tool.label))
                .accessibilityAddTraits(isOn ? .isSelected : [])
                .accessibilityIdentifier(tool.rawValue)
                .accessibilityShowsLargeContentViewer { Label(tool.label, systemImage: tool.symbol) }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .padding(.horizontal, 6)
        .glassEffect(.regular, in: .capsule)
        .frame(maxWidth: 480)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
    }
}
