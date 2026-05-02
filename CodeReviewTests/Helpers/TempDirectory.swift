import Foundation

final class TempDirectory: @unchecked Sendable {
    let url: URL

    init() {
        let base = FileManager.default.temporaryDirectory
            .appendingPathComponent("code-review-tests-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        self.url = base
    }

    deinit {
        try? FileManager.default.removeItem(at: url)
    }
}
