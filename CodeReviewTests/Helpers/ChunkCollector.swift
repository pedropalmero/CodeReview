import Foundation

final class ChunkCollector: @unchecked Sendable {
    private let lock = NSLock()
    private var chunks: [String] = []

    func add(_ chunk: String) {
        lock.withLock { chunks.append(chunk) }
    }

    var all: [String] {
        lock.withLock { chunks }
    }
}
