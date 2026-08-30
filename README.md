<p align="center">
  <img src="assets/icon.png" width="128" alt="OWLMsg icon">
</p>

<h1 align="center">OWLMsg</h1>

<p align="center">
  A native macOS app for <b>Meta Messenger</b> — chat, calls, attachments, and
  notifications in a real window.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/license-MIT-blue.svg" alt="MIT">
  <img src="https://img.shields.io/badge/macOS-14%2B-black.svg" alt="macOS 14+">
  <img src="https://img.shields.io/badge/universal-Intel%20%2B%20Apple%20Silicon-green.svg" alt="Universal">
</p>

## Why

Meta **discontinued the standalone Messenger app for macOS** (Dec 2025), then
**shut down messenger.com itself** (Apr 2026 — it now redirects to
`facebook.com/messages`). The only official option left is Facebook in a
browser tab — no dedicated window, no Dock unread badge, no background
notifications, no menu-bar presence, and it competes with all your other tabs.
OWLMsg brings back a focused, app-like Messenger experience on the Mac.

## Features

- 💬 Dedicated Messenger window that **stays logged in** across restarts
- 📞 **Voice & video calls** (camera/mic), each call in its own window
- 📎 **Send attachments** (file picker) and **receive** them (saved to `~/Downloads`)
- 🔔 Native **notifications** + Dock **unread badge**
- 🦉 **Menu-bar item**: open, unread count, launch-at-login, quit
- 🌙 **Runs in the background** when the window is closed, so notifications keep arriving
- 🔗 External links open in your default browser

> **Status — v0.1.2 (early).** Confirmed working: the app launches, **stays logged
> in**, conversations render, and **new-message notifications** fire (with Dock
> badge). v0.1.2 fixed the three defects that broke **attachment/video downloads**
> (verified against a WKWebView probe harness) and made **closing a call window
> actually end the call** — live in-app verification against Messenger itself is
> still pending. If something doesn't work, please
> [open an issue](https://github.com/aunguyen/OWLMsg/issues).

## Install

### Option A — Download a release (no build tools)

1. Grab `OWLMsg-x.y.z.zip` from the [**Releases**](https://github.com/aunguyen/OWLMsg/releases)
   page, unzip it, and move **OWLMsg.app** to `/Applications`.
2. **First launch — allow it past Gatekeeper.** The app isn't notarized (that needs a
   paid Apple Developer account), so macOS blocks it the first time. Do one of:
   - **Right-click** OWLMsg.app → **Open** → **Open**, or
   - **System Settings → Privacy & Security →** "OWLMsg was blocked…" → **Open Anyway**, or
   - Terminal: `xattr -dr com.apple.quarantine /Applications/OWLMsg.app`
3. Log into Facebook once — the session persists afterward.

### Option B — Build from source

Requirements: **macOS 14+** and the Swift toolchain (Xcode or Command Line Tools).

```bash
git clone https://github.com/aunguyen/OWLMsg.git
cd OWLMsg
./script/build_owlmsg.sh            # build, sign, install to /Applications
```

Flags: `--open` (launch after), `--no-install` (just build `dist/OWLMsg.app`),
`--universal` (Intel + Apple Silicon), `--zip` (package a release zip). The script
signs with your first local **Apple Development** identity when present (better for
notifications), otherwise ad-hoc; override with `OWLMSG_SIGNING_IDENTITY`.

## How it works

There is no official public API for personal Messenger, so OWLMsg is a native
AppKit shell around a `WKWebView`. It loads the Messenger UI at
**`facebook.com/messages`**, which rides your persistent Facebook session.

> The dedicated `messenger.com` login isn't usable inside an embedded webview —
> its two-factor step relies on a cross-origin iframe that strands and never mints
> a Messenger session. Riding the facebook.com session sidesteps that entirely.
> Full findings are in [`docs/superpowers/specs/`](docs/superpowers/specs/).

Pure logic (unread-count parsing, badge formatting, link routing) lives in the
`OWLMsgCore` library with unit tests; the app shell lives in `OWLMsg`.

## Permissions

On your first call, macOS prompts for **camera** and **microphone** access —
required for Messenger voice/video calls.

## Limitations

- **Unofficial.** Not affiliated with or endorsed by Meta; may break if Meta
  changes their web app.
- The view includes Facebook's top navigation bar (it is `facebook.com/messages`).
- Toast notifications are best-effort; the Dock **unread badge** is the reliable signal.
- Not notarized → the one-time Gatekeeper step above.

## Development

```bash
swift test     # runs OWLMsgCore unit tests
```

```
Sources/OWLMsgCore/   pure, testable logic (unread parser, badge, link classifier)
Sources/OWLMsg/       the app (window, webview, notifications, badge, menu bar)
script/               build_owlmsg.sh, generate_app_icon.swift
docs/                 design + decision notes
```

## Disclaimer

OWLMsg is an independent project. "Messenger", "Facebook", and "Meta" are
trademarks of Meta Platforms, Inc. This project is **not** affiliated with,
endorsed by, or sponsored by Meta. Use at your own risk, and in accordance with
Meta's terms of service.

## License

[MIT](LICENSE) © 2026 Au Nguyen
