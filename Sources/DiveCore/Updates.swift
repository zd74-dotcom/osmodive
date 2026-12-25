import Foundation

/// A version such as 0.6.0. Build data after "+" is ignored, and a pre-release ("-beta.1") is older than its release.
public struct SemVer: Comparable, CustomStringConvertible, Sendable {
    public let major: Int, minor: Int, patch: Int
    public let pre: [String]

    public init?(_ text: String) {
        var s = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("v") || s.hasPrefix("V") { s.removeFirst() }
        if let plus = s.firstIndex(of: "+") { s = String(s[..<plus]) }
        var pre: [String] = []
        if let dash = s.firstIndex(of: "-") {
            pre = s[s.index(after: dash)...].split(separator: ".", omittingEmptySubsequences: false).map(String.init)
            guard !pre.contains(where: \.isEmpty) else { return nil }
            s = String(s[..<dash])
        }
        let parts = s.split(separator: ".", omittingEmptySubsequences: false)
        guard (1...3).contains(parts.count) else { return nil }
        var n: [Int] = []
        for p in parts {
            guard !p.isEmpty, p.allSatisfy(\.isASCII), p.allSatisfy(\.isNumber), let v = Int(p) else { return nil }
            n.append(v)
        }
        while n.count < 3 { n.append(0) }
        (major, minor, patch, self.pre) = (n[0], n[1], n[2], pre)
    }

    public var description: String { "\(major).\(minor).\(patch)" + (pre.isEmpty ? "" : "-" + pre.joined(separator: ".")) }

    public static func < (a: SemVer, b: SemVer) -> Bool {
        if (a.major, a.minor, a.patch) != (b.major, b.minor, b.patch) { return (a.major, a.minor, a.patch) < (b.major, b.minor, b.patch) }
        if a.pre.isEmpty || b.pre.isEmpty { return !a.pre.isEmpty && b.pre.isEmpty }
        for (x, y) in zip(a.pre, b.pre) where x != y {
            switch (Int(x), Int(y)) {
            case let (i?, j?): return i < j
            case (_?, nil): return true
            case (nil, _?): return false
            default: return x < y
            }
        }
        return a.pre.count < b.pre.count
    }

    public static func == (a: SemVer, b: SemVer) -> Bool { !(a < b) && !(b < a) }
}

/// The newest GitHub Release, as far as an update needs it.
public struct Release: Decodable, Sendable {
    public struct Asset: Decodable, Sendable, Equatable {
        public let name: String
        public let size: Int
        public let url: String
        /// "sha256:..." when GitHub reports a valid digest.
        public let digest: String?
        enum CodingKeys: String, CodingKey { case name, size, digest, url = "browser_download_url" }
        public init(name: String, size: Int, url: String, digest: String? = nil) { (self.name, self.size, self.url, self.digest) = (name, size, url, digest) }

        /// Lower-case 64-hex SHA-256 digest when valid, else nil.
        public var sha256: String? {
            guard let d = digest, d.lowercased().hasPrefix("sha256:"), d.count == 71 else { return nil }
            let hex = String(d.dropFirst(7)).lowercased()
            let validHex = hex.unicodeScalars.allSatisfy {
                (0x30...0x39).contains($0.value) || (0x61...0x66).contains($0.value)
            }
            return validHex ? hex : nil
        }
    }
    public let tag: String
    public let page: String
    public let assets: [Asset]
    enum CodingKeys: String, CodingKey { case tag = "tag_name", page = "html_url", assets }

    public var version: SemVer? { SemVer(tag) }

    /// The asset with this exact name, valid non-traversal download URL on this repository, and valid SHA-256 digest.
    public func asset(named name: String) -> Asset? {
        assets.first { $0.name == name && $0.size > 0 && $0.sha256 != nil && Updates.isValidDownloadURL($0.url, assetName: name) }
    }
}

public enum Updates {
    public static let repository = "zd74-dotcom/osmodive"
    public static let latest = URL(string: "https://api.github.com/repos/\(repository)/releases/latest")!
    public static let releases = URL(string: "https://github.com/\(repository)/releases")!
    public static let downloads = "https://github.com/\(repository)/releases/download/"
    public static let interval: TimeInterval = 24 * 60 * 60

    public static let defaultAllowedRemotes: Set<String> = [
        "https://github.com/\(repository)",
        "https://github.com/\(repository).git",
        "git@github.com:\(repository).git",
        "git@github.com:\(repository)",
    ]

    /// Strict validation preventing dot-segment traversal (`..`), percent-encoded slashes/dots, queries, fragments, or foreign hosts/repos.
    public static func isValidDownloadURL(_ raw: String, assetName: String) -> Bool {
        let lower = raw.lowercased()
        if raw.contains("..") || raw.contains("/./") || raw.contains("\\")
            || lower.contains("%2e") || lower.contains("%2f") || lower.contains("%5c") {
            return false
        }
        guard let c = URLComponents(string: raw),
              c.scheme?.lowercased() == "https",
              c.host?.lowercased() == "github.com",
              c.user == nil, c.password == nil, c.port == nil,
              c.query == nil, c.fragment == nil,
              !assetName.isEmpty, !assetName.contains("/"), !assetName.contains("\\"), assetName != ".", assetName != ".."
        else { return false }
        let parts = c.path.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        let repoParts = repository.split(separator: "/").map(String.init)
        guard repoParts.count == 2, parts.count == 7 else { return false }
        return parts[0].isEmpty
            && parts[1] == repoParts[0]
            && parts[2] == repoParts[1]
            && parts[3] == "releases"
            && parts[4] == "download"
            && !parts[5].isEmpty && parts[5] != "." && parts[5] != ".."
            && parts[6] == assetName
    }

    /// Strict validation for GitHub release page URLs belonging to this repository.
    public static func isValidReleasePage(_ raw: String) -> URL? {
        let lower = raw.lowercased()
        if raw.contains("..") || raw.contains("/./") || raw.contains("\\")
            || lower.contains("%2e") || lower.contains("%2f") || lower.contains("%5c") {
            return nil
        }
        guard let c = URLComponents(string: raw),
              c.scheme?.lowercased() == "https",
              c.host?.lowercased() == "github.com",
              c.user == nil, c.password == nil, c.port == nil,
              c.query == nil, c.fragment == nil,
              c.path.hasPrefix("/\(repository)/releases"),
              let url = c.url
        else { return nil }
        return url
    }

    /// The release when it is newer than this copy. Nil when it is not, or when either version cannot be read.
    public static func newer(_ release: Release, than current: String) -> Release? {
        guard let mine = SemVer(current), let theirs = release.version, mine < theirs else { return nil }
        return release
    }

    /// Asks GitHub for the newest release. No sign-in, 5 seconds at most, and any failure is nil.
    public static func fetch(configuration: URLSessionConfiguration = .ephemeral) async -> Release? {
        configuration.timeoutIntervalForRequest = 5
        configuration.timeoutIntervalForResource = 5
        let session = URLSession(configuration: configuration)
        defer { session.finishTasksAndInvalidate() }
        var r = URLRequest(url: latest, timeoutInterval: 5)
        r.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        r.setValue("OsmoDive-update-check", forHTTPHeaderField: "User-Agent")
        guard let (data, answer) = try? await session.data(for: r), (answer as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return try? JSONDecoder().decode(Release.self, from: data)
    }

    /// True when `path` is not a symlink, is owned by the current user, and is not group- or world-writable.
    public static func safeOwnership(_ path: String) -> Bool {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: path),
              let type = attrs[.type] as? FileAttributeType,
              type != .typeSymbolicLink,
              let owner = attrs[.ownerAccountID] as? NSNumber,
              let perms = attrs[.posixPermissions] as? NSNumber
        else { return false }
        return owner.uint32Value == getuid() && (perms.uint16Value & 0o022) == 0
    }

    /// The clone's folder when a plain `git pull --ff-only` can safely update it:
    /// owned by current user, not group/world-writable, clean working tree (including untracked files),
    /// on `main`, `origin` matches allowed remotes, and no custom git hooks or fsmonitor configured.
    public static func readyClone(_ clone: String, allowedRemotes: Set<String>? = nil) -> String? {
        let fm = FileManager.default
        let install = clone + "/Support/install"
        guard !clone.isEmpty,
              fm.fileExists(atPath: clone + "/.git"),
              fm.isExecutableFile(atPath: install),
              safeOwnership(clone),
              safeOwnership(install)
        else { return nil }
        guard git(clone, ["rev-parse", "--abbrev-ref", "HEAD"]) == "main" else { return nil }
        guard let changes = git(clone, ["status", "--porcelain", "--untracked-files=normal"]), changes.isEmpty else { return nil }
        let allowed = Set((allowedRemotes ?? defaultAllowedRemotes).map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() })
        guard let origin = git(clone, ["remote", "get-url", "origin"])?.lowercased(), allowed.contains(origin) else { return nil }
        if let hooksPath = git(clone, ["config", "--local", "--get", "core.hooksPath"]), !hooksPath.isEmpty { return nil }
        if let fsmonitor = git(clone, ["config", "--local", "--get", "core.fsmonitor"]), !fsmonitor.isEmpty { return nil }
        let hooksDir = clone + "/.git/hooks"
        if let entries = try? fm.contentsOfDirectory(atPath: hooksDir) {
            for entry in entries where !entry.hasSuffix(".sample") {
                if fm.isExecutableFile(atPath: hooksDir + "/" + entry) { return nil }
            }
        }
        return clone
    }

    private static func git(_ clone: String, _ args: [String]) -> String? {
        let p = Process(), out = Pipe()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/git")
        p.arguments = ["-C", clone] + args
        p.standardOutput = out
        p.standardError = FileHandle.nullDevice
        do { try p.run() } catch { return nil }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        guard p.terminationStatus == 0 else { return nil }
        return String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The Terminal script for Update: pull the clone, build and install. On a failure it opens the releases page.
    public static func terminalScript(clone: String, page: URL) -> String {
        let c = quoted(clone), p = quoted(page.absoluteString)
        return """
        #!/bin/zsh
        cd \(c) || { open \(p); exit 1; }
        echo "Updating OsmoDive from $PWD"
        if git pull --ff-only && Support/install; then
          echo; echo "OsmoDive is up to date. You can close this window."
        else
          echo; echo "The update did not finish. The releases page has the steps."; open \(p)
        fi

        """
    }

    /// The permissions to ask macOS for again. A build signed with another certificate than the one before is a new app to
    /// macOS: its old row stays in System Settings, switched on, and does nothing until someone removes it by hand.
    /// With the same certificate nothing is ever cleared, also when macOS answers "not allowed" for a moment after an update.
    /// Only the installed app does this, and only once per change, so a switch the owner turned off is not asked about twice.
    public static func stalePermissions(path: String, signerChanged: Bool, trusted: Bool, pictures: Bool, sees: Bool) -> [String] {
        guard path == "/Applications/OsmoDive.app", signerChanged else { return [] }
        return (trusted ? [] : ["Accessibility"]) + (pictures && !sees ? ["ScreenCapture"] : [])
    }

    /// Text for a zsh script: one argument in single quotes.
    public static func quoted(_ s: String) -> String { "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'" }
}
