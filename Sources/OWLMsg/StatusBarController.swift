import AppKit
import OWLMsgCore

/// Menu-bar presence: show/hide the window, see the unread count, toggle
/// launch-at-login, and quit.
final class StatusBarController {
    private let statusItem: NSStatusItem
    private let unreadMenuItem = NSMenuItem(title: "No unread messages", action: nil, keyEquivalent: "")
    private let launchAtLoginItem = NSMenuItem(
        title: "Launch at Login",
        action: #selector(toggleLaunchAtLogin),
        keyEquivalent: ""
    )

    var onShow: (() -> Void)?
    var onTestNotification: (() -> Void)?

    init() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        configureButton(unread: 0)
        buildMenu()
    }

    func updateUnread(_ count: Int) {
        configureButton(unread: count)
        unreadMenuItem.title = count > 0
            ? "\(count) unread conversation\(count == 1 ? "" : "s")"
            : "No unread messages"
    }

    private func configureButton(unread: Int) {
        guard let button = statusItem.button else { return }
        button.image = NSImage(
            systemSymbolName: "message.fill",
            accessibilityDescription: AppConfig.displayName
        )
        button.title = BadgeFormatter.label(for: unread).map { " \($0)" } ?? ""
        button.imagePosition = .imageLeading
    }

    private func buildMenu() {
        let menu = NSMenu()

        let showItem = NSMenuItem(title: "Open OWLMsg", action: #selector(showWindow), keyEquivalent: "")
        showItem.target = self
        menu.addItem(showItem)

        menu.addItem(.separator())

        unreadMenuItem.isEnabled = false
        menu.addItem(unreadMenuItem)

        menu.addItem(.separator())

        launchAtLoginItem.target = self
        launchAtLoginItem.state = LoginItemManager.isEnabled ? .on : .off
        menu.addItem(launchAtLoginItem)

        let testItem = NSMenuItem(title: "Send Test Notification", action: #selector(sendTestNotification), keyEquivalent: "")
        testItem.target = self
        menu.addItem(testItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit OWLMsg", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    @objc private func showWindow() {
        onShow?()
    }

    @objc private func sendTestNotification() {
        onTestNotification?()
    }

    @objc private func toggleLaunchAtLogin() {
        let enabled = LoginItemManager.setEnabled(!LoginItemManager.isEnabled)
        launchAtLoginItem.state = enabled ? .on : .off
    }
}
