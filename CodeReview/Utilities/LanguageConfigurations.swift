import Foundation
import LanguageSupport
import RegexBuilder

private let dartKeywords = [
    "abstract", "as", "assert", "async", "await", "base", "break", "case", "catch", "class", "const", "continue",
    "covariant", "default", "deferred", "do", "dynamic", "else", "enum", "export", "extends", "extension",
    "external", "factory", "false", "final", "finally", "for", "Function", "get", "hide", "if", "implements",
    "import", "in", "interface", "is", "late", "library", "mixin", "new", "null", "of", "on", "operator",
    "part", "required", "rethrow", "return", "sealed", "set", "show", "static", "super", "switch", "sync",
    "this", "throw", "true", "try", "type", "typedef", "var", "void", "when", "while", "with", "yield"
]

private let cFamilyKeywords = [
    "abstract", "as", "async", "await", "base", "break", "case", "catch", "class", "const", "continue",
    "default", "delete", "do", "else", "enum", "export", "extends", "extern", "false", "final", "finally",
    "for", "from", "function", "goto", "if", "implements", "import", "in", "inline", "instanceof",
    "interface", "let", "namespace", "new", "null", "override", "package", "private", "protected", "public",
    "record", "return", "sealed", "static", "struct", "super", "switch", "this", "throw", "throws", "true",
    "try", "type", "typedef", "typeof", "undefined", "union", "using", "var", "virtual", "void",
    "volatile", "while", "yield"
]

private let hashFamilyKeywords = [
    "and", "as", "assert", "async", "await", "break", "class", "continue", "def", "del", "elif", "else",
    "except", "False", "finally", "for", "from", "global", "if", "import", "in", "is", "lambda", "None",
    "nonlocal", "not", "or", "pass", "raise", "return", "True", "try", "type", "while", "with", "yield",
    "do", "end", "module", "require", "include", "extend", "attr", "begin", "rescue", "ensure", "unless",
    "until", "when", "then", "nil", "self", "super"
]

extension LanguageConfiguration {

    static func dart() -> LanguageConfiguration {
        let numberRegex = Regex {
            optNegation
            ChoiceOf {
                Regex {
                    /0x/
                    hexalLit
                }
                Regex {
                    decimalLit
                    "."
                    decimalLit
                    Optionally { exponentLit }
                }
                Regex {
                    decimalLit
                    exponentLit
                }
                decimalLit
            }
        }
        let identifierRegex = Regex {
            identifierHeadCharacters
            ZeroOrMore { identifierCharacters }
        }
        return LanguageConfiguration(
            name: "Dart",
            supportsSquareBrackets: true,
            supportsCurlyBrackets: true,
            stringRegex: /\"(?:\\\"|[^\"])*+\"|'(?:\\'|[^'])*+'/,
            characterRegex: nil,
            numberRegex: numberRegex,
            singleLineComment: "//",
            nestedComment: (open: "/*", close: "*/"),
            identifierRegex: identifierRegex,
            operatorRegex: nil,
            reservedIdentifiers: dartKeywords,
            reservedOperators: []
        )
    }

    static func cFamily() -> LanguageConfiguration {
        let numberRegex = Regex {
            optNegation
            ChoiceOf {
                Regex {
                    /0[xX]/
                    hexalLit
                }
                Regex {
                    /0[bB]/
                    binaryLit
                }
                Regex {
                    decimalLit
                    "."
                    decimalLit
                    Optionally { exponentLit }
                }
                Regex {
                    decimalLit
                    exponentLit
                }
                decimalLit
            }
        }
        let identifierRegex = Regex {
            identifierHeadCharacters
            ZeroOrMore { identifierCharacters }
        }
        return LanguageConfiguration(
            name: "C-family",
            supportsSquareBrackets: true,
            supportsCurlyBrackets: true,
            stringRegex: /\"(?:\\\"|[^\"])*+\"|`(?:[^`])*+`/,
            characterRegex: /'(?:\\'|[^'])+'/,
            numberRegex: numberRegex,
            singleLineComment: "//",
            nestedComment: (open: "/*", close: "*/"),
            identifierRegex: identifierRegex,
            operatorRegex: nil,
            reservedIdentifiers: cFamilyKeywords,
            reservedOperators: []
        )
    }

    static func hashFamily() -> LanguageConfiguration {
        let numberRegex = Regex {
            optNegation
            ChoiceOf {
                Regex {
                    /0[xX]/
                    hexalLit
                }
                Regex {
                    /0[bB]/
                    binaryLit
                }
                Regex {
                    decimalLit
                    "."
                    decimalLit
                    Optionally { exponentLit }
                }
                Regex {
                    decimalLit
                    exponentLit
                }
                decimalLit
            }
        }
        let identifierRegex = Regex {
            identifierHeadCharacters
            ZeroOrMore { identifierCharacters }
        }
        return LanguageConfiguration(
            name: "Hash-family",
            supportsSquareBrackets: true,
            supportsCurlyBrackets: true,
            stringRegex: /\"(?:\\\"|[^\"])*+\"|'(?:\\'|[^'])*+'/,
            characterRegex: nil,
            numberRegex: numberRegex,
            singleLineComment: "#",
            nestedComment: nil,
            identifierRegex: identifierRegex,
            operatorRegex: nil,
            reservedIdentifiers: hashFamilyKeywords,
            reservedOperators: []
        )
    }
}
