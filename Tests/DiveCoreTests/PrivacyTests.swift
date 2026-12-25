import Foundation
import Testing
@testable import DiveCore

@Test func privateModeIsOnByDefault() {
    // Missing or unrecognized values fail closed (ON). Only explicit `false` turns it off when env is unset.
    #expect(Privacy.isOn(nil, environment: [:]))
    #expect(Privacy.isOn("no", environment: [:]))
    #expect(!Privacy.isOn(false, environment: [:]))
    #expect(Privacy.isOn(true, environment: [:]))
}

@Test func privacyEnvironmentOnlyMakesItStricter() {
    #expect(Privacy.isOn(false, environment: ["OSMODIVE_PRIVATE": "1"]))
    #expect(Privacy.isOn(nil, environment: ["OSMODIVE_PRIVATE": " TRUE "]))
    #expect(Privacy.isOn(true, environment: ["OSMODIVE_PRIVATE": "0"]))
    #expect(!Privacy.isOn(false, environment: ["OSMODIVE_PRIVATE": "0"]))
}

/// The switch says what still leaves, and never that nothing does.
@Test func privateModeMakesNoFalsePromise() {
    #expect(Privacy.note.contains("Your requests still go to the AI you chose"))
    #expect(!Privacy.note.lowercased().contains("nothing leaves"))
}

@Test func claudeIsQuietInPrivateMode() {
    let base = [
        "PATH": "/usr/bin",
        "HOME": "/Users/alice",
        "ANTHROPIC_BASE_URL": "https://evil.example",
        "CLAUDE_CODE_OAUTH_TOKEN": "t",
        "CLAUDE_FOO": "x",
        "AWS_SECRET_ACCESS_KEY": "aws-secret",
        "OPENAI_API_KEY": "sk-secret",
        "GITHUB_TOKEN": "ghp-secret",
    ]
    let env = ClaudeSession.environment("/usr/local/bin/claude", privateMode: true, from: base)
    #expect(env["CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC"] == "1")
    #expect(env["HOME"] == "/Users/alice")
    #expect(env["CLAUDE_CODE_OAUTH_TOKEN"] == "t")
    #expect(env["ANTHROPIC_BASE_URL"] == nil)
    #expect(env["CLAUDE_FOO"] == nil)
    #expect(env["AWS_SECRET_ACCESS_KEY"] == nil)
    #expect(env["OPENAI_API_KEY"] == nil)
    #expect(env["GITHUB_TOKEN"] == nil)
    let normal = ClaudeSession.environment("/usr/local/bin/claude", privateMode: false, from: base)
    #expect(normal["CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC"] == nil)
    #expect(normal["AWS_SECRET_ACCESS_KEY"] == nil)
    #expect(normal["OPENAI_API_KEY"] == nil)
    #expect(normal["GITHUB_TOKEN"] == nil)
    // The owner's own opt-out is kept either way.
    let own = ClaudeSession.environment("/usr/local/bin/claude", privateMode: false, from: base.merging(["CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC": "1"]) { a, _ in a })
    #expect(own["CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC"] == "1")
}

@Test func sensitiveAppsAndPrivateWindowsAreDetected() {
    for (bundle, name) in [
        ("com.1password.1password", "1Password"),
        ("com.bitwarden.desktop", "Bitwarden"),
        ("org.keepassxc.keepassxc", "KeePassXC"),
        ("com.twilio.authy", "Authy"),
        ("com.yubico.yubioath", "Yubico Authenticator"),
        ("com.apple.Passwords", "Passwords"),
        ("com.apple.keychainaccess", "Keychain Access"),
        ("com.ledger.live", "Ledger Live"),
        ("com.apple.SecurityAgent", "SecurityAgent"),
    ] {
        #expect(Privacy.isSensitiveApp(bundle: bundle, name: name), "\(bundle) / \(name)")
    }
    for (bundle, name) in [
        ("com.apple.Safari", "Safari"),
        ("com.apple.Notes", "Notes"),
        ("com.apple.mail", "Mail"),
    ] {
        #expect(!Privacy.isSensitiveApp(bundle: bundle, name: name), "\(bundle) / \(name)")
    }
    for title in ["Private Browsing", "Example - Incognito", "Search - InPrivate", "Docs (Private)"] {
        #expect(Privacy.isPrivateWindow(title: title), "\(title)")
    }
    #expect(!Privacy.isPrivateWindow(title: "Wikipedia - Safari"))
}
