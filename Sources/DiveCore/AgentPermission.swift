import Foundation

/// Default-deny permission gate for AI agent backends and external automation.
/// Nothing AI-driven runs until the owner explicitly grants permission in Settings.
public enum AgentPermission: Sendable {
    public static let aiAllowedKey = "aiAgentExplicitPermission"
    public static let voiceAgentAllowedKey = "voiceAgentExplicitPermission"

    /// When OSMODIVE_NO_AI is truthy, all AI backends and voice agents stay locked off.
    public static func forcedOff(_ environment: [String: String] = ProcessInfo.processInfo.environment) -> Bool {
        ["1", "true", "yes", "on"].contains(environment["OSMODIVE_NO_AI"]?.trimmingCharacters(in: .whitespaces).lowercased() ?? "")
    }

    /// Strict opt-in: `nil` or anything other than explicit `true` keeps AI backends disabled.
    public static func aiAllowed(_ stored: Any?, environment: [String: String] = ProcessInfo.processInfo.environment) -> Bool {
        !forcedOff(environment) && (stored as? Bool == true)
    }

    /// Third-party speech-to-speech voice agents require BOTH AI backend permission AND explicit voice agent consent.
    public static func voiceAgentAllowed(_ stored: Any?, aiAllowed: Bool,
                                         environment: [String: String] = ProcessInfo.processInfo.environment) -> Bool {
        aiAllowed && !forcedOff(environment) && (stored as? Bool == true)
    }

    /// Real hardware keyboard/mouse events on macOS carry source PID 0; synthetic events from other processes carry the sender's PID.
    public static func isHardwareEvent(sourcePID: Int64) -> Bool {
        sourcePID == 0
    }

    private static let agentOrAutomationPattern = #"(?i)(claude|anthropic|chatgpt|openai|codex|cursor|windsurf|exafunction|opencode|antigravity|copilot|aider|cline|raycast|alfred|shortcuts|automator|keyboardmaestro|hammerspoon|bettertouchtool|terminal|iterm|warp|kitty|ghostty|alacritty|wezterm|hyper|tabby)"#

    /// True when the bundle ID or display name belongs to an AI agent, terminal, or desktop automation tool.
    public static func isAgentOrAutomationApp(bundle: String, name: String = "") -> Bool {
        let combined = bundle + " " + name
        return combined.range(of: agentOrAutomationPattern, options: .regularExpression) != nil
    }
}
