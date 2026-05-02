import Foundation

enum Fixtures {
    static func diff(_ name: String, file: StaticString = #filePath) -> String {
        let dir = URL(fileURLWithPath: String(describing: file))
            .deletingLastPathComponent()
            .appendingPathComponent("Fixtures")
        let url = dir.appendingPathComponent("\(name).diff")
        return (try? String(contentsOf: url, encoding: .utf8)) ?? ""
    }
}
