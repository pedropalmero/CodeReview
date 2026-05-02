import Foundation

struct GitRunner: Sendable {
    let run: @Sendable ([String]) async throws -> String

    static func process(repoPath: String) -> GitRunner {
        GitRunner { args in
            try await Task.detached(priority: .userInitiated) {
                try Process.run("/usr/bin/git", arguments: ["-C", repoPath] + args)
            }.value
        }
    }
}
