# Changelog

All notable changes to OWLMsg are documented here. The format is based on
[Keep a Changelog](https://keepachangelog.com/), and this project uses
[semantic versioning](https://semver.org/).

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

[0.1.1]: https://github.com/aunguyen/OWLMsg/releases/tag/v0.1.1
[0.1.0]: https://github.com/aunguyen/OWLMsg/releases/tag/v0.1.0
