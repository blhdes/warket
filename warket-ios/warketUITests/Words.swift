//
//  Words.swift
//
//  The words that are on screen, in each language.
//

import XCTest

/// The app's own translations, read from its catalog, so the robot looks for the
/// words that are really on screen. Asked for by their key.
///
/// `Localizable.xcstrings` has to be a member of the robot's target too.
struct Words {
    let language: String
    let locale: Locale
    private let translations: Bundle?

    /// Dates and numbers need a country too.
    private static let regions = [
        "en": "en_US", "es": "es_ES", "ca": "ca_ES", "de": "de_DE", "fr": "fr_FR", "it": "it_IT", "nl": "nl_NL",
        "ja": "ja_JP", "ko": "ko_KR", "pt-BR": "pt_BR", "pt-PT": "pt_PT", "zh-Hans": "zh_CN", "zh-Hant": "zh_TW",
    ]

    init(language: String) {
        self.language = language
        locale = Locale(identifier: Self.regions[language] ?? language)
        translations = Bundle(for: SandboxCase.self).path(forResource: language, ofType: "lproj").flatMap(Bundle.init(path:))
    }

    /// «Galerías» for `Galleries`; «40 fotos» for `%lld photos` and 40.
    func text(_ key: String, _ values: [CVarArg] = []) -> String {
        let missing = "⚠️ " + key
        var found = translations?.localizedString(forKey: key, value: missing, table: nil) ?? missing
        // In the language of the code not all of them are in the catalog: the key is
        // the text. The same without a catalog at all. In any other it stays marked,
        // so it isn't found, and the report says what's missing.
        if found == missing, language == Pretend.sourceLanguage || translations == nil { found = key }
        return values.isEmpty ? found : String(format: found, locale: locale, arguments: values)
    }
}

extension SandboxCase {
    /// The words on screen for one of the app's texts. Always with the key written
    /// here, `t("Done")`: check.py looks each one up before anything is launched.
    func t(_ key: String, _ values: CVarArg...) -> String { words.text(key, values) }
}
