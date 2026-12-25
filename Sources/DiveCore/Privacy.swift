import Foundation

/// Private mode: ON by default in this hardened macOS fork. Stops OsmoDive's own background traffic:
/// anonymous usage data, update checks, and Claude Code's telemetry, error reports and auto-updater.
/// It does not change what an explicitly permitted request sends: the owner's words, control names and allowed pictures still go to the AI they chose.
public enum Privacy {
    /// The UserDefaults key. Missing (`nil`) defaults to `true`; only explicit `false` disables private mode when OSMODIVE_PRIVATE is unset.
    public static let key = "privateMode"

    /// The stored switch (defaulting to ON), or OSMODIVE_PRIVATE=1. The environment can only make it stricter.
    public static func isOn(_ stored: Any?, environment: [String: String] = ProcessInfo.processInfo.environment) -> Bool {
        forced(environment) || (stored as? Bool ?? true)
    }

    /// OSMODIVE_PRIVATE forces private mode on, so the switch cannot turn it off.
    public static func forced(_ environment: [String: String] = ProcessInfo.processInfo.environment) -> Bool {
        ["1", "true", "yes", "on"].contains(environment["OSMODIVE_PRIVATE"]?.trimmingCharacters(in: .whitespaces).lowercased() ?? "")
    }

    public static var current: Bool { isOn(UserDefaults.standard.object(forKey: key)) }

    /// Turns off Claude Code's own telemetry, error reports and auto-updater in the process OsmoDive starts.
    public static let quietClaude = ["CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC": "1"]

    public static let title = "Private mode"
    public static let note = "On by default. Turns off usage data, update checks and Claude Code's own telemetry. Your requests still go to the AI you chose once you grant explicit permission."

    private static let sensitiveAppPattern = #"(?i)(1password|agilebits|bitwarden|keychain|com\.apple\.passwords|dashlane|lastpass|keepass|enpass|nordpass|proton\.?pass|strongbox|roboform|keeper|macpass|buttercup|authy|yubico|authenticator|ente\.auth|raivo|2fas|ledger|trezor|metamask|exodus|electrum|com\.apple\.securityagent|com\.apple\.localauthentication|com\.apple\.keychainaccess)"#
    private static let privateWindowPattern = #"(?i)(private browsing|incognito|inprivate|private window|\(private\))"#

    /// True for password managers, 2FA/authenticator apps, wallets, and macOS authentication prompts.
    /// Neither Accessibility reads nor screenshots may inspect these apps.
    public static func isSensitiveApp(bundle: String, name: String = "") -> Bool {
        let combined = bundle + " " + name
        return combined.range(of: sensitiveAppPattern, options: .regularExpression) != nil
    }

    /// True when a window title indicates a private/incognito browsing session.
    public static func isPrivateWindow(title: String) -> Bool {
        title.range(of: privateWindowPattern, options: .regularExpression) != nil
    }
}
