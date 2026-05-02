import Foundation
import Testing

@testable import CodeReview

@Suite("LanguageDetector")
struct LanguageDetectorTests {

    @Test func swiftExtension() {
        let lang = LanguageDetector.language(for: "Sources/App/main.swift")
        #expect(lang.name == "Swift")
    }

    @Test func haskellExtension() {
        let lang = LanguageDetector.language(for: "src/Main.hs")
        #expect(lang.name == "Haskell")
    }

    @Test func unknownExtensionFallsBackToNone() {
        let lang = LanguageDetector.language(for: "src/index.ts")
        #expect(lang.name == "Text")
    }

    @Test func noExtensionFallsBackToNone() {
        let lang = LanguageDetector.language(for: "Makefile")
        #expect(lang.name == "Text")
    }

    @Test func extensionIsCaseInsensitive() {
        let lang = LanguageDetector.language(for: "App.SWIFT")
        #expect(lang.name == "Swift")
    }
}
