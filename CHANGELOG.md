# Changelog

All notable changes to OWLMsg are documented here. The format is based on
[Keep a Changelog](https://keepachangelog.com/), and this project uses
[semantic versioning](https://semver.org/).

## [0.1.2] - 2026-08-30

QC pass over the attachment/video/call paths: every fix below was first
verified against a live WKWebView probe harness replicating the app's delegate
logic, plus current (Aug 2026) research on Messenger web and WebKit.

### Fixed
- **Attachment/media downloads now work.** Three independent defects, all
  measured as `downloads started = 0` before the fix:
  - Responses marked `Content-Disposition: attachment` (Messenger's CDN
    download links) rendered in a blank popup instead of downloading — WebKit
    never honors that header itself; the app now checks it and converts to a
    `WKDownload`.
  - `blob:` anchor downloads (how E2EE Messenger saves media) were a silent
    no-op — the blob URL was handed to `NSWorkspace`, which has no handler.
    `shouldPerformDownload` (the anchor `download` attribute) is now honored
    first.
  - Same-origin `<a download>` links navigated the chat away to the raw file.
- **Closing a call window now ends the call.** Closing via the red button left
  the web view alive off-screen with the microphone and camera still capturing;
  popup windows now unload their page on close by any path.
- **Call popups no longer clear the Dock badge** or fire phantom "new message"
  notifications: they share the JS bridge, and their title reports (every 3s
  during a call) were resetting the unread state. Bridge messages from popups
  are now ignored.
- Popups opened solely to trigger a download closed automatically instead of
  lingering as blank stuck windows; downloads they spawned are kept alive.
- The attach-file panel could appear behind other apps when OWLMsg was in the
  background ("attach did nothing") — it is now a sheet on the app window.
- JS `prompt()` was unimplemented and silently returned null.

### Changed
- **User agent now matches current desktop Safari (26.6) byte-for-byte**, via
  `applicationNameForUserAgent` so WebKit supplies Safari's frozen
  `Intel Mac OS X 10_15_7` platform token. The previous hardcoded UA claimed a
  nonstandard OS token (`14_6`) with a two-year-old Safari version —
  fingerprintable, and risky now that Meta gates E2EE web features on
  supported browsers (Chrome/Safari/Edge). Bump the version in
  `AppConfig.safariUASuffix` alongside Safari releases.
- Download completion/failure now raises a native notification with the saved
  filename (was: a bare beep on success, an invisible log line on failure).
- JS `alert()`/`confirm()` dialogs are per-window sheets — they used to be
  app-modal and froze every window, calls included.
- Fullscreen video is enabled (`isElementFullscreenEnabled`).

### Notes
- Meta shut down the Messenger desktop apps (Dec 2025) and messenger.com
  itself (Apr 2026, now a redirect). `facebook.com/messages` — what OWLMsg has
  used all along — is the only remaining web entry point, and a Facebook login
  is required.
- Clearing the app's website data store would re-trigger Meta's E2EE "Secure
  Storage PIN" device-authorization flow — avoid adding cache-clearing
  features casually.

## [0.1.1] - 2026-06-17

### Added
- **New-message notifications.** A native macOS notification now fires when a new
  conversation receives a message. The trigger is derived from Messenger's unread
  count (the page title), so it works regardless of how Meta delivers the message.
- **"Send Test Notification"** item in the menu-bar menu, to verify that
  notifications are permitted and displaying.

### Changed
- Notifications are suppressed while OWLMsg is the frontmost app (you'd see the
  message anyway).
- A short "settle window" after each page load/relaunch prevents phantom
  notifications from the unread count's transient `0 → N` flicker while the page
  boots.

### Notes
- A second message in an *already-unread* conversation does not change the unread
  count, so it won't raise its own notification (the Dock badge still reflects it).

## [0.1.0] - 2026-06-16

### Added
- Initial release: native macOS Messenger client in a `WKWebView`, loading the
  Messenger UI from `facebook.com/messages`.
- Persistent login, voice/video calls (camera/mic), attachment upload and
  download, Dock unread badge, menu-bar item (open / unread / launch-at-login /
  quit), background running on window close, and external links opening in the
  default browser.
- Universal build (Intel + Apple Silicon).

[0.1.2]: https://github.com/aunguyen/OWLMsg/releases/tag/v0.1.2
[0.1.1]: https://github.com/aunguyen/OWLMsg/releases/tag/v0.1.1
[0.1.0]: https://github.com/aunguyen/OWLMsg/releases/tag/v0.1.0
