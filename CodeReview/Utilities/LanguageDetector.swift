import LanguageSupport

enum LanguageDetector {
    static func language(for path: String) -> LanguageConfiguration {
        let ext = path.split(separator: ".").last.map { String($0).lowercased() } ?? ""
        switch ext {
        case "swift": return .swift()
        case "hs", "lhs": return .haskell()
        case "dart": return .dart()
        case "js", "jsx", "ts", "tsx", "mjs", "cjs",
            "java", "kt", "kts",
            "c", "cc", "cpp", "cxx", "c++", "h", "hh", "hpp",
            "m", "mm", "cs", "go", "rs", "scala", "groovy",
            "json", "jsonc":
            return .cFamily()
        case "py", "pyw", "rb", "rake", "gemspec",
            "sh", "bash", "zsh", "fish",
            "yaml", "yml", "toml", "ini", "conf":
            return .hashFamily()
        default: return .none
        }
    }
}
