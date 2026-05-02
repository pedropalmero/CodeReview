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
        let lang = LanguageDetector.language(for: "src/view.xaml")
        #expect(lang.name == "Text")
    }

    @Test func dartExtension() {
        let lang = LanguageDetector.language(for: "lib/main.dart")
        #expect(lang.name == "Dart")
    }

    @Test func typescriptExtension() {
        let lang = LanguageDetector.language(for: "src/index.ts")
        #expect(lang.name == "C-family")
    }

    @Test func pythonExtension() {
        let lang = LanguageDetector.language(for: "scripts/build.py")
        #expect(lang.name == "Hash-family")
    }

    @Test func goExtension() {
        let lang = LanguageDetector.language(for: "main.go")
        #expect(lang.name == "C-family")
    }

    @Test func rustExtension() {
        let lang = LanguageDetector.language(for: "src/main.rs")
        #expect(lang.name == "C-family")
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
