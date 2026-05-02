import LanguageSupport

enum LanguageDetector {
    static func language(for path: String) -> LanguageConfiguration {
        let ext = path.split(separator: ".").last.map { String($0).lowercased() } ?? ""
        switch ext {
        case "swift": return .swift()
        case "hs", "lhs": return .haskell()
        default: return .none
        }
    }
}
