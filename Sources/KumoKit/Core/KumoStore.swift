import Foundation

/// Local JSON persistence. The app points this at the shared App Group container so
/// the packet-tunnel extension sees the exact same active state.
public final class KumoStore {
    public let fileURL: URL

    public init(fileURL: URL) {
        self.fileURL = fileURL
    }

    public func load() -> PersistedState? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(PersistedState.self, from: data)
    }

    public func save(_ state: PersistedState) throws {
        let directory = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(state)
        try data.write(to: fileURL, options: [.atomic])
    }

    /// A throwaway store used by previews and unit tests.
    public static func temporary(name: String = "preview") -> KumoStore {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("kumo-\(name)-\(UUID().uuidString)", isDirectory: true)
        return KumoStore(fileURL: directory.appendingPathComponent("state.json"))
    }
}
