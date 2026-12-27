import Foundation

/// The ear profile lives in one local file. It is never synced, and it is kept
/// out of device backups.
public struct ProfileStore: Sendable {
    public let url: URL

    public init(directory: URL) {
        url = directory.appendingPathComponent("ear-profile.json")
    }

    public func load() -> EarProfile? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(EarProfile.self, from: data)
    }

    public func save(_ profile: EarProfile) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(profile)
        #if os(iOS)
        try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        #else
        try data.write(to: url, options: [.atomic])
        #endif
        #if canImport(Darwin)
        var file = url
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try file.setResourceValues(values)
        #endif
    }

    public func erase() { try? FileManager.default.removeItem(at: url) }
}
