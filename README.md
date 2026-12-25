# OsmoDive (Hardened macOS-Only Fork)

**Privacy-first, explicit-permission voice control for macOS.** This fork (`zd74-dotcom/osmodive`) is **macOS-only** (the Windows target has been removed) and hardens OsmoDive for privacy-focused power users: **no AI agent backend or third-party voice agent may run, connect, read screen contents, or act without explicit user permission.**

[![CI](https://github.com/zd74-dotcom/osmodive/actions/workflows/ci.yml/badge.svg)](https://github.com/zd74-dotcom/osmodive/actions/workflows/ci.yml) [![License: MIT](https://img.shields.io/badge/license-MIT-blue)](LICENSE) ![macOS 13 or later](https://img.shields.io/badge/macOS-13%2B-black?logo=apple) ![Swift 6.2](https://img.shields.io/badge/Swift-6.2-orange?logo=swift)

[Install](#install) · [Security & explicit permission](#security-and-explicit-permission) · [Private mode](#private-mode) · [Privacy](#privacy-and-analytics) · [FAQ](#faq)

[![Skydive, but free: OsmoDive demo video. Open source, runs on Claude.](docs/images/osmodive-video.jpg)](https://youtu.be/fehJJVGhUUU)

Control your Mac by talking. Hold **right Option** (or a shortcut you choose), say what you want, let go. Or switch on hands-free and just talk.

"Open Notes and write a shopping list." "Where are my AirPods?" "Keep scrolling." "I don't like this one, show me something else."

- **macOS-only:** Windows code, scripts, and CI jobs have been removed.
- **Default-deny AI agent access:** `Allow AI agent backend` is **OFF by default** (and can be locked off with `OSMODIVE_NO_AI=1`). Third-party voice agents require a separate explicit toggle (`Allow third-party voice agent`).
- **Always-ask enforcement:** Never-ask mode is removed. Every AI click, type, key press, scroll, app/window switch, web open, screen text read, and screenshot requires explicit hardware-originated confirmation.
- **Privacy-first defaults:** Private mode is **ON by default**, telemetry key is cleared (opt-in only), and daily GitHub update checks are **OFF by default**.
- **Sensitive app & private window blocking:** Password managers, 2FA/authenticator apps, wallets, macOS authentication dialogs, and private/incognito browser windows are blocked from both Accessibility reads and screenshots.
- **Speech stays on your Mac,** unless you explicitly enable and connect a third-party voice agent with your own key.

> **Security note.** Even with explicit per-action confirmation and hardened checks, treat any text on screen as untrusted and review every prompt before approving.

## What you need
- macOS 13 or later (Intel or Apple silicon). "Look at pictures" needs macOS 14 or later.
- Xcode with Swift 6.2 or later
- One AI from the table below
- For hands-free and the best speech recognition (NVIDIA Parakeet, recommended): Apple silicon and about 2.5 GB of disk space. Intel Macs use Apple's speech recognition.

## Install
> **Cloned before v0.6.0?** Run `git pull && Support/install` once in your clone. From then on OsmoDive checks for updates by itself.

Run this inside this folder.

```bash
Support/install
```

On Apple silicon, OsmoDive then offers Parakeet speech (recommended, about 2.5 GB) on the Home page of its window. Click "Set Up" and keep the app open. It installs on its own, with no Homebrew needed, and starts Parakeet when it finishes. Until then holding right Option uses Apple's speech recognition. You can also run `Support/setup-speech` in this folder.

Then allow three things when macOS asks: **Accessibility** (to read controls and click), **Microphone** and **Speech Recognition**. Eye tracking also asks for the camera, and "Look at pictures" for **Screen & System Audio Recording**. Both only if you turn them on. macOS wants OsmoDive reopened after you allow pictures, and may ask you again from time to time. Updates keep these permissions, because `Support/install` signs every build with the same certificate: your Apple Development certificate if you have one, or one it makes for this Mac and keeps in `~/Library/Application Support/OsmoDive/signing`. An Apple certificate is the stronger choice: a program that already runs as you could read the password of the one made for this Mac and sign an app that macOS takes for OsmoDive. If you installed 0.7.0 or earlier without an Apple certificate, macOS asks one last time after the next update.

## Menu bar only
Turn on "Menu bar only" under General to keep OsmoDive out of the Dock. It then starts without a window, and holding the talk key works as usual. "Show OsmoDive" in the menu bar menu, or opening the app again, brings the window and the Dock icon back until you close the window. The window still opens at start while Accessibility is off. The switch is off by default.

## Updating
Automatic update checks are **OFF by default** (and blocked while [private mode](#private-mode) is on). When you explicitly enable "Check for updates" and turn Private mode off, OsmoDive checks GitHub once a day for releases of `zd74-dotcom/osmodive`.

- **Update** verifies that `~/Library/Application Support/OsmoDive/source`, the clone directory, and `Support/install` are non-symlinks owned by your user (not group/world-writable), that the clone is on `main` with a clean working tree (including untracked files), that `origin` matches an allowed `zd74-dotcom/osmodive` remote URL, and that no `core.hooksPath`, `core.fsmonitor`, or custom executable `.git/hooks/*` entries exist. Only then does it run `git pull --ff-only && Support/install` in Terminal.
- **Otherwise,** Update opens the [releases page](https://github.com/zd74-dotcom/osmodive/releases) instead. Update manually with `git pull && Support/install`.
- Release asset helpers enforce HTTPS on `github.com/zd74-dotcom/osmodive/releases/download/<tag>/<asset>`, reject dot-segment/percent-encoded traversal, queries, and fragments, and require a valid 64-hex `sha256:` digest.

## Choose your AI
AI agent backends are **disabled by default**. Open the OsmoDive window under **AI Model** and turn on **Allow AI agent backend** first (unless locked off by `OSMODIVE_NO_AI=1`). OsmoDive does **not** auto-detect, auto-connect, auto-load models, warm sessions, or run speculative requests while this switch is off. After granting permission, pick a provider and click **Use This AI**.

| Choice | What you need | Cost | State |
|---|---|---|---|
| Claude plan | [Claude Code](https://code.claude.com), signed in | Counts toward your plan | Tested. Quick requests use Sonnet 5.5, hard ones Opus 5.5. You can pick Haiku 5.5 for quick requests, but it is less exact |
| Claude API key (fast) | An Anthropic API key | Billed per token to your Anthropic account, not your plan | Beta, not tested with a real key. Quick requests use Sonnet 5.5, hard ones Opus 5.5. Haiku 5.5 is a choice, but it is less exact. Talks to Anthropic directly and keeps OsmoDive's rules in Anthropic's prompt cache |
| ChatGPT plan | [Codex CLI](https://github.com/openai/codex), signed in with ChatGPT (`codex login`) | Counts toward your plan | Beta. Pick a recommended model, or one under "Other models" (they work but may be slower). Tested on a ChatGPT Go plan with Codex 0.179 |
| Local model | [Ollama](https://ollama.com) or LM Studio, running on this Mac | Free | Beta. See [Local models](#local-models) |
| API key | Any server with the OpenAI chat format: OpenAI, OpenRouter, Gemini and others | You pay per request | Beta, not tested with a real account |

- OsmoDive never reads your Claude or ChatGPT sign-in. It starts the official command line program with a strict environment allowlist (`ClaudeSession` and `CodexSession` only pass required runtime/auth/proxy variables and strip unrelated secrets such as `AWS_*`, `OPENAI_API_KEY`, and `GITHUB_TOKEN`). Setup scripts no longer run `curl | bash`; install Claude Code manually from [code.claude.com](https://code.claude.com) after verifying the installer.
- Codex runs with its shell, apps, web search, MCP servers and every other optional feature switched off. If the shell or another known tool stays on, OsmoDive does not start it.
- API keys are saved in your macOS keychain, one per server. "Get a Key" opens the key page for OpenAI, OpenRouter, Gemini or Anthropic. "Paste" fills the key from your clipboard if it looks like one. "Test" checks it with free calls, such as the model list, never a paid request.
- With a Claude API key, OsmoDive sends one small request when it starts or when you switch to it, so the rules are cached before you speak. That request is billed too, at about 2 cents with Sonnet 5.5 and less with Haiku 5.5. It does not repeat while OsmoDive sits idle.
- Want another model? "Copy Setup Prompt" copies a prompt for Claude Code, Codex or any AI. Paste it there and it walks you through the setup. It tells your AI never to ask for your key: you paste the key into OsmoDive only.
- Your AI provider's terms apply. Check that yours allows this use of your plan.
- A small local model will follow the steps less well than a large one.

## Voice
By default OsmoDive turns your speech into text on your Mac and speaks its own answers. You can also connect a speech-to-speech model with your own key. Pick it in the OsmoDive window under "Voice", paste the key, then press "Start talking" or double-tap right Option. That model hears you and talks back. It works your Mac only through OsmoDive: it hands each request to OsmoDive, which plans it with your chosen AI and runs it with the same checks and questions as always.

| Choice | What you need | Cost | State |
|---|---|---|---|
| OsmoDive (default) | Nothing more | Free | Tested |
| Gemini Live | A Gemini API key | Google bills you | Beta, not tested with a real account |
| ElevenLabs Agents | An agent with OsmoDive's four tools, see [docs/VOICE.md](docs/VOICE.md) | ElevenLabs bills you | Beta, not tested with a real account |
| OpenAI Realtime | An OpenAI API key | OpenAI bills you | Beta, not tested with a real account |

- While the conversation is on, your voice goes to that company, and so does what OsmoDive reads on screen when the model asks.
- Rules about naming an app, address or window check what you said, as the provider wrote it down. A request that names one you did not say asks first, and questions such as "Send?" always need your click. Each request must come from your latest words.
- The provider hears everything near the microphone, so other audio in the room, such as a video, can be heard as you.
- Holding right Option still uses OsmoDive's own speech. So does hands-free.
- Keys are saved in your macOS keychain.

### Spoken replies
OsmoDive says its short answers out loud. Under Listening > Spoken replies you choose when (off, in hands-free, which is the default, or always), the voice, and the speed. Play Sample lets you hear it.

**Talk while it works** is off by default. Switch it on and OsmoDive says a short line such as "On it" when a request needs more than 1.5 seconds, and "Still working on it" on long ones. The lines are fixed, so they need no extra AI turn, and the work goes on while it speaks. In hands-free it stays quiet when the microphone has no echo cancelling, so "stop" is always heard.

- **A Mac voice** is the default. Automatic picks the best one installed for your language. Premium voices sound far better and are a free download: System Settings > Accessibility > Read & Speak (Spoken Content on older macOS) > System voice > Manage Voices. With a Personal Voice made on this Mac, click Allow and it joins the list.
- **ElevenLabs** speaks with any of your ElevenLabs voices, including cloned ones. It uses the same ElevenLabs key as the Voice connector. ElevenLabs bills you.
- **Your own server** with the OpenAI speech format, such as [Kokoro-FastAPI](https://github.com/remsky/Kokoro-FastAPI) on this Mac (`http://localhost:8880/v1`, model `kokoro`, voice `af_heart`) or OpenRouter. Plain `http` works only for localhost.

With ElevenLabs, or a server that is not on this Mac, the text OsmoDive speaks goes to that company. If a cloud voice fails or sends no sound within 4 seconds, the Mac voice says the line and the settings show why. In private mode a cloud voice is not used: the Mac voice speaks instead. A server at localhost still works. The connected speech-to-speech conversation keeps its own voice.

## Use it
- **Talk:** hold right Option, or tap it twice for hands-free. Letting go ends a request. In hands-free, a short pause ends it.
- **Several at once:** start a second or third request while the first one runs. They think at the same time and take turns with the mouse and keyboard. A request for an app that is busy waits. Say "also", "at the same time" or "meanwhile" between separate tasks, such as "send Anna a message and also start a timer for 10 minutes", and they run side by side in the same way, unless one needs the other ("send it", "that one"). Without those words, one request stays one request.
- **Instant mode:** off at first. Switch it on in the OsmoDive window. Parts you have finished start while you say the rest. In "open Mail, check the inbox, then open Notes", it opens Mail and checks the inbox before you finish. A part is finished when the next one starts with "then", "and then", "also", a comma or a full stop and a command word, or "and" with a new command. In hands-free, a short pause finishes only a short command such as "close this window" or "mute". While you hold the key, a breath of about half a second finishes "zoom in" or "switch to Mail" too, and about one second finishes "click Save", "search for Coldplay" or "play the first song", so it acts before you let go. If you then add words to that part ("search for Pink... Floyd"), it holds still and carries on with the full words. A part that was already done is not undone: it tells you, and does what you said in the end. "Search for Coldplay" with Spotify in front uses no AI. The part you are still saying waits until you finish. Each part waits for the one before it. A message ("text Anna...", "reply to Tom...") is one part up to "also". Sending, deleting, paying, Return, and anything it would ask about wait until you finish. "Actually", "no" or "stop" holds every part. If you stop part way, or it does not hear your last words, the parts stop.
- **Stop:** say "stop", or click or press any key. That ends every running request. "Stop listening" ends hands-free.
- **Your own shortcut:** in the OsmoDive window, open "Listening" and press "Record", then the keys you want. It can be right Option, right Command, right Control, the Globe key, an F-key, or a key with modifiers such as Control+Option+Space. Holding and tapping twice work the same with each. "Reset" brings back right Option. OsmoDive refuses keys you type with and common shortcuts such as Command+C, and says why. It cannot always tell that another app uses the same keys. If both react, pick another one.
- **Point:** say "this" or "here" with the pointer on something, or look at it with eye tracking on.
- **Eye tracking (experimental):** rough, an area of the screen rather than a point. Press "Set up again" and follow the dots for about 40 seconds. It then learns from where you click. "Show a ring where I look" shows its guess.
- **Windows by place:** "close the app above Claude", "go to the window on the left". It works from the places of your open windows and needs no picture.
- **Look at pictures:** off at first. Needs macOS 14 or later. Switch it on for images, charts, drawings and buttons without a name. The AI gets one picture of the app in use, inside the area of its window, or of the whole screen. The AI chooses which, and is told to ask only when a request needs it. A request can use up to eight. Names stay the default, because they are faster and more exact.
- **Long jobs:** one request can take up to 60 rounds or 20 minutes. It looks at the screen after each round and keeps notes between apps.
- **Follow-ups:** "no, the other one" works. It remembers the last eight things you asked, what came of them and where, until you quit the app. This stays in memory and is never written to disk.
- **Interrupt it:** speak while it works and it stops clicking and typing until it knows what you mean. "No, the other one" or "make it blue" changes the running request, and it keeps the steps that were right. A separate wish runs next to it. "Stop" ends everything, and what you say next can correct the stopped request. In hands-free, other voices in the room can hold it still for up to about 10 seconds.
- **Only after its name:** in hands-free, switch on "Only listen after OsmoDive". Then it ignores all talk that does not start with "OsmoDive". You can also say the name, wait, and then say what you want. "Stop" works without the name. Holding the talk shortcut never needs the name.
- **Go back:** "go back to that", "is the download finished?". It returns to the app and window of that request and reads how it stands now. On a website it returns to the window, which may show another page by then.
- **If it ignores you:** start with "OsmoDive" or "Dive".

Speculative app launches, early plans while speaking, and speculative next-turn requests are **disabled** in this fork (`earlyPlans == 0`, `earlyTurns == 0`). Nothing launches or contacts an AI until you finish speaking and explicitly allow the backend and each action.

Hands-free is off at launch. It switches off when the screen locks or sleeps, and after 30 quiet minutes. It lets go of the microphone while another app records.

## Languages
OsmoDive listens in English unless you pick another language under Listening > Language: Czech, Dutch, French, German, Italian, Polish, Portuguese, Slovak or Spanish. OsmoDive's own speech runs on your Mac in every language.

- **Parakeet writes the words.** English uses Parakeet v2 as before. The other languages use Parakeet v3, about 2.5 GB, which "Set Up" installs for the language you picked, pinned to one revision like v2. Hold-to-talk and hands-free both need it.
- **Live words while you talk come from macOS.** Only English comes installed for dictation on the Mac. Add your language under System Settings > Keyboard > Dictation and the words show while you speak. Until then, Parakeet writes the whole request when you let go of right Option.
- **Safety in every language at once.** Buttons that send, pay, delete, buy, install or sign out ask first in English, Czech, Slovak, German, Polish, French, Spanish, Italian, Portuguese and Dutch, whatever language you speak, because apps show buttons in the language of your Mac. The lists are in `Sources/DiveCore/Words.swift`; additions are welcome.
- **What you say counts in English and your language.** Spoken stop, stop listening, yes and no work in both. Other languages' words never count, so a Spanish "para" on TV does not stop an English speaker's work, and English behaves exactly as before. A spoken yes only ever answers while you hold right Option. Lone short words are the hardest thing for Parakeet v3, so "Stop" is the surest way to stop in any language.
- The AI answers in the language you speak. Spoken replies use the best installed macOS voice for your language, or the voice you chose under Spoken replies.
- More languages Parakeet v3 hears (Danish, Greek, Swedish, Ukrainian and others) can join with their words in `Words.swift`.

## Built-in voice commands
These run at once, with no AI call. Risky keys still wait for your Yes in "Ask before risky steps". Everything else goes to your AI.

- "Stop", "cancel", "never mind": stops every running request.
- "Open Safari", "open the Notes app": opens or switches to an installed app.
- "Open a new tab in Safari", "new window in Chrome", "close the tab in Safari": brings that app to the front, then presses the shortcut.
- "New tab", "new window", "close this tab", "reopen the closed tab", "next tab", "previous tab": presses the shortcut in the app in front.
- "Copy", "paste", "undo", "redo", "select all", "zoom in", "zoom out", "page down", "page up": presses the shortcut in the app in front.
- "Command W", "Command-Shift-T", "press escape", "press command s": presses those keys.
- "Scroll down", "scroll up a little", "scroll down a lot": scrolls the page.
- "Again", "a little more": repeats the last scroll, within 15 seconds.
- "Keep scrolling", "scroll down slowly", "keep scrolling up": scrolls slowly until you say stop.
- "Scroll to the bottom", "scroll to the top": goes to the end or the start of the page.
- "Show my notifications": opens Notification Center.
- "Search YouTube for jazz", "search Coldplay on Spotify", "google weather", "open wikipedia": opens the site or its search. Also works for Google, Instagram, Reddit, GitHub, Amazon, LinkedIn, X, TikTok, Facebook, Gmail and Maps.
- "Type hello world": types the words where the cursor is.
- "Click", "double click", "right click": clicks where the pointer is.
- "Click Save", "press Send", "choose Settings": clicks the control with that name, when only one has it. Otherwise the AI picks.

## Local models
**Pick a model that can skip thinking.** Some models always think first, which can take minutes for each step. Ollama's `qwen3:4b` is one of them. To check yours, run `curl -s localhost:11434/api/show -d '{"model":"NAME"}'` and look at `thinking` near the end: `false` in its `values` means it can be switched off. OsmoDive then does that for you.

- **Ollama:** OsmoDive asks for a 16K context by itself and keeps the model loaded for 30 minutes. That needs more memory than the size of the download: `qwen3:4b` (2.5 GB) used 5.1 GB.
- **LM Studio and others:** set the context to 16K when you load the model, and switch thinking off there.
- **Two requests at once** wait for each other, because Ollama answers one at a time unless you set `OLLAMA_NUM_PARALLEL`.
- A model that can see pictures is only needed with "Look at pictures" on.

### Tested local models
We have not found a local model we can recommend yet. Tested with Ollama 0.40.11 on an Apple M5 with 24 GB that was busy with other work, by checking the planned steps, not by running them on screen.

| Model | Result |
|---|---|
| `qwen3:8b` | Not recommended yet. Fast once loaded: about 3 seconds for a typical plan and under 9 at worst. Too often wrong: 7 of 22 requests were right in each of two rounds. Asked to archive one email, it pressed Archive before selecting it |
| `qwen3:4b` | Not recommended. It always thinks, so "Open a new tab in Safari" took minutes, and the steps were wrong |

The [built-in voice commands](#built-in-voice-commands) need no model.

## Security and explicit permission
Never-ask mode has been **removed** in this fork. OsmoDive enforces:

- **Default-deny AI access:** Neither AI agent backends (`aiAgentExplicitPermission`) nor third-party voice agents (`voiceAgentExplicitPermission`) run until explicitly enabled in Settings. Setting `OSMODIVE_NO_AI=1` locks both off.
- **Per-action confirmation (`Always asks`):** Every AI click, point click, text entry, key press, scroll/glide, app open, window switch, Notification Center open, web open/search, visible text read (`read`), and screenshot (`see`) requires explicit confirmation.
- **Hardware-only input and approvals:** Synthetic keyboard/mouse events from other processes (`sourcePID != 0`, including AI agents and automation tools) are ignored by the talk-key monitor and cannot approve confirmation prompts. Connected voice agents can never answer confirmation prompts.
- **CLI backdoors removed:** `--inspect` and `--bench` command-line flags have been removed; `--render-ui` is restricted to `#if DEBUG` builds.
- **Sensitive app & private window blocking:** Password managers (1Password, Bitwarden, KeePass, Keychain Access, Apple Passwords, etc.), 2FA/authenticators (Authy, Yubico Authenticator, Ente Auth, Raivo, 2FAS), wallets (Ledger, Trezor, MetaMask, Exodus, Electrum), macOS authentication dialogs, and private/incognito browser windows are blocked from Accessibility scans, text reads, and screenshots.
- **Hardened shell, web, and endpoint checks:** Shell command filtering NFKC-normalizes text and strips invisible/zero-width/bidi characters before matching (`rm -r -f`, `rm --recursive`, `sh -c`, `python3 -c`, `osascript`, `git clean -f`, `security`, `tccutil`, `launchctl`, etc.). Hidden/control characters are blocked in all apps. Web query checks enforce word order. Remote `.api` server URLs reject link-local, metadata (`169.254.*`), and RFC1918/private IP literals. AI/automation apps (Claude, ChatGPT, Codex, Cursor, Windsurf, OpenCode, Antigravity, Copilot, Aider, Cline, Raycast, Alfred, Shortcuts, Automator, terminals) are guarded and always prompt before opening or typing.

## What leaves your Mac
Simple commands send nothing. For everything else, your chosen AI gets:
- your request, and up to eight earlier ones with their app, window title and result
- the name of the app in front, the names of your installed apps, and the names of visible controls (a list row can contain an email subject, for example)
- the visible text of a window, when the request needs reading
- the names and places of your open windows, when you talk about where something is
- a picture of one window or the whole screen, only with "Look at pictures" on and only when a request needs to see. It can hold anything visible there, such as messages. OsmoDive leaves its own window and known password apps out, and never saves a picture to disk

With ElevenLabs or a server that is not on this Mac as the voice for spoken replies (off at first), that company gets the text OsmoDive speaks, such as "Opened Notes" or a short answer about your screen. The Mac voice and a server at localhost keep it on your Mac.

With a connected voice model (off at first), that company also gets your voice while the conversation is on, the requests its model passes on and, when the model asks, the name of the app in front with the names of its controls and its visible text.

In hands-free, talk that is not a command also goes to the AI, which is told to ignore it. With "Only listen after OsmoDive" on, talk without the name stays on your Mac. Anything said near the microphone could also lead to a picture while "Look at pictures" is on. Audio leaves the Mac only with a connected voice model. Camera pictures never leave the Mac. With a local model and OsmoDive's own voice, this list goes only to that model on your Mac. Websites and searches you ask for open in your browser as usual.

OsmoDive has no account and no server of its own. Timings are written to `~/Library/Logs/Dive/timings.jsonl` on your Mac, without your words. Anonymous usage data, with nothing from the list above, is described in [Privacy and analytics](#privacy-and-analytics).

## Private mode
Private mode is **ON by default** under General > Privacy and stops OsmoDive's own background traffic on your Mac. While it is on:

- **No usage data:** OsmoDive sends no anonymous usage data and deletes the random install ID.
- **No update checks:** OsmoDive stops asking GitHub for new versions, so update by hand with `git pull && Support/install`.
- **A quieter Claude Code:** OsmoDive starts it with `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1`, which turns off its telemetry, error reports and auto-updater. Changing the switch stops a running request and restarts the AI.

**What still leaves your Mac:** everything in [What leaves your Mac](#what-leaves-your-mac) once you explicitly grant AI permission. Your requests, with the names of controls on screen, still go to the AI you chose, and your audio still goes to a voice model if you explicitly enabled and connected one. Spoken replies use the Mac voice instead of a cloud voice; a speech server at localhost still works.

To enforce it from Terminal, run `OSMODIVE_PRIVATE=1 Support/install` or export `OSMODIVE_PRIVATE=1` (the environment can only make privacy stricter).

## Privacy and analytics
In this fork, **no analytics key is bundled** (`Analytics.projectKey == ""`) and telemetry is **strictly opt-in** (default **OFF**). No usage data leaves your Mac unless you both build with a custom `OsmoDivePostHogKey` in `Info.plist`, disable Private mode, and turn on "Share anonymous usage data". Setting `OSMODIVE_NO_ANALYTICS=1` or `DO_NOT_TRACK=1` always overrides the switch.

When enabled with a custom key, only allowlisted macOS events (`platform: "macos"`, `os: "macos"`, `arch: "arm64" | "x86_64"`) with `$ip: null`, `$geoip_disable: true`, and `$process_person_profile: false` are allowed. It never sends what you said or typed, your speech, your screen or what is on it, the names of apps you open, window titles, or file paths. Local state lives in `~/Library/Application Support/Dive/analytics/`.

## What it cannot do
- Follow video or games live. It sees single pictures, and only with "Look at pictures" on.
- Work well in apps that name their buttons badly while "Look at pictures" is off.
- Track your eyes precisely. A webcam gives an area, not a point, and the accuracy has not been measured.

See [docs/COMPARE.md](docs/COMPARE.md) for how it differs from other tools.

## OsmoDive vs OpenAI Skydive
|  | OsmoDive | OpenAI Skydive |
|---|---|---|
| Price | Free and open source (MIT). Uses an AI plan you already have | Needs ChatGPT Pro, from $100 a month, on a personal account |
| AI | Claude plan, ChatGPT plan, local model or API key | ChatGPT |
| Works on | macOS 13 or later | macOS 26 or later |
| Reads the screen | Control names first, one picture only when needed and if you allow it | Sees the screen |
| Source code | Public | Closed |

The full comparison with Freefall, Opensky, TipTour and other open source Skydive alternatives is in [docs/COMPARE.md](docs/COMPARE.md).

## How it works
1. Key down: the app scans the front window while you talk (`Screen.swift`).
2. Speech becomes text on the Mac (`Speech/`). Apple shows live words and NVIDIA Parakeet decides the final text.
3. `Router.swift` runs simple commands with no AI call.
4. Anything else goes to the AI as a numbered list of control names. It answers with one step per line, and each step runs as it arrives. If it needs another look, the next turn starts on the first good read of the new screen and is used only if two later reads agree (`NextTurn.swift`).
5. When names are not enough, the AI can ask for a picture (`Look.swift`), if you allow it.
6. `Safety.swift` checks every step.

To add another AI, write one type that follows `Brain` (`ClaudeSession.swift`) and add it to `Models.swift`.

Tests: `swift test`. They use stand-ins, so they need no account and no network. They use the Python 3 that comes with Xcode.

Code, log and settings names still say "Dive", the first name of this project.

## FAQ
**Is there a free alternative to OpenAI Skydive?** Yes. OsmoDive is free and open source under MIT. You talk, and it clicks, types and scrolls on your Mac with the AI plan you already have.

**Does it work with Claude?** Yes. It uses your Claude Code login, so requests count toward your Claude plan. No API key is needed.

**Does it work with ChatGPT or Codex?** Yes, through the Codex CLI signed in with ChatGPT. Pick any model your plan offers, including the ones under "Other models".

**Can it use a local model?** Yes, through Ollama or LM Studio. This path is built but not tested yet. Speech becomes text on your Mac. The names and text it reads still go to the AI you choose.

**Does it work on Windows?** No. This fork is macOS-only; all Windows code, scripts, and CI workflows have been removed.

**Can AI agents use OsmoDive without my permission?** No. AI backends and third-party voice agents are OFF by default (and can be locked off with `OSMODIVE_NO_AI=1`), speculative actions are disabled, synthetic events from other processes are rejected, CLI `--inspect`/`--bench` flags are removed, and every AI action or screen read requires explicit hardware-originated confirmation.

**Is it safe to let it click for me?** Never-ask mode is removed so every AI action asks first, and sensitive apps and private windows are blocked. Any hardware click or key press by you stops it.

## License
MIT. See [LICENSE](LICENSE) and [NOTICES.md](NOTICES.md) for the projects it builds on.
