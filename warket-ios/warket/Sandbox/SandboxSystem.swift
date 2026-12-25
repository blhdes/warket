#if APP_SANDBOX
import Security
import SwiftUI
import UIKit
import UniformTypeIdentifiers

// The clipboard, the Keychain and the Files app, with Apple's names.

// MARK: - Clipboard

@MainActor
final class UIPasteboard {
    enum OptionsKey: Hashable { case localOnly, expirationDate }
    static let general = UIPasteboard()

    var string: String? { didSet { tell(string ?? "") } }
    var url: URL? { didSet { tell(url?.absoluteString ?? "") } }

    func setItems(_ items: [[String: Any]], options: [OptionsKey: Any] = [:]) {
        let seconds = (options[.expirationDate] as? Date)?.timeIntervalSinceNow ?? 0
        tell(items.first?.values.first as? String ?? "", isLocal: options[.localOnly] as? Bool ?? false, seconds: Int(seconds.rounded()))
    }

    private func tell(_ text: String, isLocal: Bool = false, seconds: Int = 0) {
        SandboxWorld.report.clipboard = text
        SandboxWorld.report.clipboardIsLocal = isLocal
        SandboxWorld.report.clipboardSeconds = seconds
    }
}

// MARK: - Keychain

/// Kept in the test app's own settings, that starting over erases.
enum SandboxKeychain {
    private static let prefix = "sandbox.keychain."

    static func read(_ account: String) -> String? { UserDefaults.standard.string(forKey: prefix + account) }
    static func save(_ value: String?, for account: String) {
        UserDefaults.standard.set(value, forKey: prefix + account)
        tell()
    }
    static func tell() {
        let isSaved = read("vault_hash") != nil
        MainActor.assumeIsolated { SandboxWorld.report.hasSavedKey = isSaved }
    }
    static func account(_ query: CFDictionary) -> String {
        guard let account = (query as? [String: Any])?[kSecAttrAccount as String] as? String else { fatalError("[sandbox] a Keychain call without its account") }
        return account
    }
    static func value(_ attributes: CFDictionary) -> String {
        guard let data = (attributes as? [String: Any])?[kSecValueData as String] as? Data else { fatalError("[sandbox] a Keychain call without its value") }
        return String(decoding: data, as: UTF8.self)
    }
}

func SecItemAdd(_ attributes: CFDictionary, _ result: UnsafeMutablePointer<CFTypeRef?>?) -> OSStatus {
    SandboxKeychain.save(SandboxKeychain.value(attributes), for: SandboxKeychain.account(attributes))
    return errSecSuccess
}

func SecItemUpdate(_ query: CFDictionary, _ attributes: CFDictionary) -> OSStatus {
    let account = SandboxKeychain.account(query)
    guard SandboxKeychain.read(account) != nil else { return errSecItemNotFound }
    SandboxKeychain.save(SandboxKeychain.value(attributes), for: account)
    return errSecSuccess
}

func SecItemCopyMatching(_ query: CFDictionary, _ result: UnsafeMutablePointer<CFTypeRef?>?) -> OSStatus {
    guard let value = SandboxKeychain.read(SandboxKeychain.account(query)) else { return errSecItemNotFound }
    result?.pointee = Data(value.utf8) as CFData
    return errSecSuccess
}

func SecItemDelete(_ query: CFDictionary) -> OSStatus {
    let account = SandboxKeychain.account(query)
    guard SandboxKeychain.read(account) != nil else { return errSecItemNotFound }
    SandboxKeychain.save(nil, for: account)
    return errSecSuccess
}

// MARK: - Files

/// The files there are to pick. `exported` is the last one the app saved.
enum SandboxFile: String, CaseIterable {
    case new, merge, broken, noName, exported

    static let folder = URL.documentsDirectory

    @MainActor
    var url: URL {
        if self == .exported { return Self.folder.appending(path: SandboxWorld.report.exported) }
        let text = switch self {
        case .new: #"{"version":1,"app":"warket","exported_at":"","lists":[{"name":"From a file","tags":["imported"],"assets":[{"name":"Sony","ticker":"SONY"},{"name":"Nintendo"}]}]}"#
        case .merge: #"{"version":1,"app":"warket","exported_at":"","lists":[{"name":"CRYPTO","tags":["other"],"assets":[{"name":"Solana","ticker":"SOL"}]}]}"#
        case .broken: "this is not a vault"
        default: #"{"version":1,"app":"warket","exported_at":"","lists":[{"name":"Half a list","assets":[{"ticker":"AAA"}]}]}"#
        }
        let url = URL.temporaryDirectory.appending(path: "\(rawValue).json")
        do { try Data(text.utf8).write(to: url) } catch { fatalError("[sandbox] \(error)") }
        return url
    }
}

// As members of the very types the app calls them on, Swift picks these over the ones every view has.

extension _ViewModifier_Content {
    func fileExporter(
        isPresented: Binding<Bool>, document: JSONDocument?, contentType: UTType, defaultFilename: String?,
        onCompletion: @escaping (Result<URL, any Error>) -> Void
    ) -> SandboxExporter<Self> {
        SandboxExporter(content: self, isPresented: isPresented, document: document, name: defaultFilename ?? "file", onCompletion: onCompletion)
    }
}

struct SandboxExporter<Content: View>: View {
    let content: Content
    @Binding var isPresented: Bool
    let document: JSONDocument?, name: String
    let onCompletion: (Result<URL, any Error>) -> Void

    var body: some View {
        content.sheet(isPresented: $isPresented) {
            VStack(spacing: 24) {
                Text(verbatim: "\(name).json")
                Button("Guardar (inventado)", action: save).accessibilityIdentifier("sandbox.export.save")
            }
        }
    }

    private func save() {
        guard let document, let vault = try? JSONDecoder().decode(VaultExport.self, from: document.data) else {
            fatalError("[sandbox] the app exported something that isn't a vault")
        }
        let url = SandboxFile.folder.appending(path: "\(name).json")
        do { try document.data.write(to: url) } catch { fatalError("[sandbox] \(error)") }
        SandboxWorld.report.exported = url.lastPathComponent
        SandboxWorld.report.exportedLists = vault.lists.count
        SandboxWorld.report.exportedAssets = vault.lists.map(\.assets.count).reduce(0, +)
        isPresented = false
        onCompletion(.success(url))
    }

    func fileImporter(
        isPresented: Binding<Bool>, allowedContentTypes: [UTType], onCompletion: @escaping (Result<URL, any Error>) -> Void
    ) -> some View {
        sheet(isPresented: isPresented) {
            VStack(spacing: 24) {
                ForEach(SandboxFile.allCases, id: \.self) { file in
                    Button(file.rawValue) {
                        isPresented.wrappedValue = false
                        onCompletion(.success(file.url))
                    }
                    .accessibilityIdentifier("sandbox.import.\(file.rawValue)")
                }
            }
        }
    }
}
#endif
