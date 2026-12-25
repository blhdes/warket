#if APP_SANDBOX
import CoreTransferable
import LinkPresentation
import SwiftUI
import UIKit
import UniformTypeIdentifiers

// The share menu. iOS's own lists real people and apps, so one stray tap could
// send something. This one makes the file, as iOS would, and only says what it is:
// «viaje.png · 1080 × 1350 · 320 KB». The robot reads it at `sandbox.share.title`.
//
// Two ways in, both with Apple's names: UIKit's `UIActivityViewController` and
// SwiftUI's `ShareLink`. Take out the one the app doesn't use.

// MARK: - What it shows

@MainActor
final class SandboxShareController: UIViewController {
    private let describe: () async -> [String]

    init(_ describe: @escaping () async -> [String]) {
        self.describe = describe
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { nil }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        let label = UILabel()
        label.numberOfLines = 0
        label.textAlignment = .center
        label.text = "…"
        let close = UIButton(type: .system, primaryAction: UIAction(title: "Cerrar") { [weak self] _ in self?.dismiss(animated: true) })
        close.accessibilityIdentifier = "sandbox.share.close"
        let stack = UIStackView(arrangedSubviews: [label, close])
        stack.axis = .vertical
        stack.spacing = 24
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: view.centerXAnchor), stack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            stack.widthAnchor.constraint(lessThanOrEqualTo: view.widthAnchor, constant: -48),
        ])
        Task {
            label.text = await describe().joined(separator: "\n")
            // Only once it's ready, so the robot never reads the «…».
            label.accessibilityIdentifier = "sandbox.share.title"
        }
    }
}

@MainActor
enum SandboxShare {
    /// Over whatever is on screen, once the menu it may come from has closed.
    static func present(_ describe: @escaping () async -> [String]) {
        Task {
            try? await Task.sleep(for: .seconds(0.5))
            let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            let window = scenes.flatMap(\.windows).first { $0.windowLevel == .normal && !$0.isHidden }
            guard var top = window?.rootViewController else { fatalError("[sandbox] there's no window to share from") }
            while let next = top.presentedViewController { top = next }
            top.present(SandboxShareController(describe), animated: true)
        }
    }

    /// Makes the file the way iOS would when someone picks where to send it.
    static func describe(_ item: some Transferable) async -> String {
        if let text = item as? String { return text }
        if let link = item as? URL { return describe(file: link) }
        let provider = NSItemProvider()
        provider.register(item)
        guard let type = provider.registeredTypeIdentifiers.first else { return "\(Swift.type(of: item)): nothing to share" }
        return await withCheckedContinuation { answer in
            // iOS deletes the file as soon as this block ends: it's looked at inside.
            _ = provider.loadFileRepresentation(forTypeIdentifier: type) { file, error in
                answer.resume(returning: file.map(describe(file:)) ?? "\(type): \(error?.localizedDescription ?? "no file")")
            }
        }
    }

    nonisolated static func describe(file: URL) -> String {
        guard file.isFileURL else { return file.absoluteString }
        var parts = [file.lastPathComponent]
        if let source = CGImageSourceCreateWithURL(file as CFURL, nil),
           let about = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
           let width = about[kCGImagePropertyPixelWidth], let height = about[kCGImagePropertyPixelHeight] {
            parts.append("\(width) × \(height)")
        }
        if let pages = CGPDFDocument(file as CFURL)?.numberOfPages { parts.append("\(pages) pages") }
        if let size = try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize { parts.append("\(size / 1000) KB") }
        return parts.joined(separator: " · ")
    }
}

// MARK: - UIKit's

nonisolated enum UIActivity { struct ActivityType: Hashable { let rawValue: String } }

@MainActor
protocol UIActivityItemSource: AnyObject {
    func activityViewControllerPlaceholderItem(_ activityViewController: UIActivityViewController) -> Any
    func activityViewController(_ activityViewController: UIActivityViewController, itemForActivityType activityType: UIActivity.ActivityType?) -> Any?
    func activityViewController(_ activityViewController: UIActivityViewController, subjectForActivityType activityType: UIActivity.ActivityType?) -> String
    func activityViewControllerLinkMetadata(_ activityViewController: UIActivityViewController) -> LPLinkMetadata?
}

extension UIActivityItemSource {
    func activityViewController(_ activityViewController: UIActivityViewController, subjectForActivityType activityType: UIActivity.ActivityType?) -> String { "" }
    func activityViewControllerLinkMetadata(_ activityViewController: UIActivityViewController) -> LPLinkMetadata? { nil }
}

@MainActor
final class UIActivityViewController: UIViewController {
    typealias CompletionWithItemsHandler = (UIActivity.ActivityType?, Bool, [Any]?, (any Error)?) -> Void
    var completionWithItemsHandler: CompletionWithItemsHandler?
    var excludedActivityTypes: [UIActivity.ActivityType]?
    private let items: [Any]

    init(activityItems: [Any], applicationActivities: [Any]?) {
        items = activityItems
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { nil }

    override func viewDidLoad() {
        super.viewDidLoad()
        let inside = SandboxShareController { [weak self] in self?.titles() ?? [] }
        addChild(inside)
        inside.view.frame = view.bounds
        inside.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(inside.view)
        inside.didMove(toParent: self)
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        completionWithItemsHandler?(nil, false, nil, nil)
    }

    private func titles() -> [String] {
        items.map { item in
            if let file = item as? URL { return SandboxShare.describe(file: file) }
            guard let source = item as? any UIActivityItemSource else { return "\(item)" }
            return source.activityViewControllerLinkMetadata(self)?.title ?? "(sin título)"
        }
    }
}

// MARK: - SwiftUI's

/// Looks like the real one: a button with the same label.
struct ShareLink<Label: View>: View {
    private let describe: () async -> [String]
    private let label: Label

    var body: some View {
        // Not a `.sheet`: inside a menu, this button is gone by the time it would open.
        Button { SandboxShare.present(describe) } label: { label }
    }

    // One thing.
    init<Item: Transferable, I: Transferable, C: Transferable>(
        item: Item, subject: Text? = nil, message: Text? = nil, preview: SharePreview<I, C>, @ViewBuilder label: () -> Label
    ) {
        describe = { [await SandboxShare.describe(item)] }
        self.label = label()
    }
    init(item: URL, subject: Text? = nil, message: Text? = nil, @ViewBuilder label: () -> Label) {
        describe = { [SandboxShare.describe(file: item)] }
        self.label = label()
    }
    init(item: String, subject: Text? = nil, message: Text? = nil, @ViewBuilder label: () -> Label) {
        describe = { [item] }
        self.label = label()
    }

    // Several.
    init<Items: RandomAccessCollection, I: Transferable, C: Transferable>(
        items: Items, subject: Text? = nil, message: Text? = nil, preview: @escaping (Items.Element) -> SharePreview<I, C>, @ViewBuilder label: () -> Label
    ) where Items.Element: Transferable {
        describe = {
            var all: [String] = []
            for item in items { all.append(await SandboxShare.describe(item)) }
            return all
        }
        self.label = label()
    }
}

/// Without a label of its own it has iOS's. Here it's «Share…», in English.
extension ShareLink where Label == SwiftUI.Label<Text, Image> {
    private static func usual(_ title: Text) -> Label { SwiftUI.Label { title } icon: { Image(systemName: "square.and.arrow.up") } }
    private static var iOSs: Text { Text(verbatim: "Share…") }

    init<Item: Transferable, I: Transferable, C: Transferable>(item: Item, subject: Text? = nil, message: Text? = nil, preview: SharePreview<I, C>) {
        self.init(item: item, preview: preview) { Self.usual(Self.iOSs) }
    }
    init<Item: Transferable, I: Transferable, C: Transferable>(_ title: LocalizedStringKey, item: Item, subject: Text? = nil, message: Text? = nil, preview: SharePreview<I, C>) {
        self.init(item: item, preview: preview) { Self.usual(Text(title)) }
    }
    init<Item: Transferable, I: Transferable, C: Transferable>(_ title: Text, item: Item, subject: Text? = nil, message: Text? = nil, preview: SharePreview<I, C>) {
        self.init(item: item, preview: preview) { Self.usual(title) }
    }

    init(item: URL, subject: Text? = nil, message: Text? = nil) { self.init(item: item) { Self.usual(Self.iOSs) } }
    init(_ title: LocalizedStringKey, item: URL, subject: Text? = nil, message: Text? = nil) { self.init(item: item) { Self.usual(Text(title)) } }
    init(_ title: Text, item: URL, subject: Text? = nil, message: Text? = nil) { self.init(item: item) { Self.usual(title) } }

    init(item: String, subject: Text? = nil, message: Text? = nil) { self.init(item: item) { Self.usual(Self.iOSs) } }
    init(_ title: LocalizedStringKey, item: String, subject: Text? = nil, message: Text? = nil) { self.init(item: item) { Self.usual(Text(title)) } }
    init(_ title: Text, item: String, subject: Text? = nil, message: Text? = nil) { self.init(item: item) { Self.usual(title) } }

    init<Items: RandomAccessCollection, I: Transferable, C: Transferable>(
        items: Items, subject: Text? = nil, message: Text? = nil, preview: @escaping (Items.Element) -> SharePreview<I, C>
    ) where Items.Element: Transferable {
        self.init(items: items, preview: preview) { Self.usual(Self.iOSs) }
    }
    init<Items: RandomAccessCollection, I: Transferable, C: Transferable>(
        _ title: LocalizedStringKey, items: Items, subject: Text? = nil, message: Text? = nil, preview: @escaping (Items.Element) -> SharePreview<I, C>
    ) where Items.Element: Transferable {
        self.init(items: items, preview: preview) { Self.usual(Text(title)) }
    }
}

extension ShareLink {
    init<Items: RandomAccessCollection>(items: Items, subject: Text? = nil, message: Text? = nil, @ViewBuilder label: () -> Label) where Items.Element == URL {
        describe = { items.map { SandboxShare.describe(file: $0) } }
        self.label = label()
    }
}
#endif
