import AppKit
import SwiftUI

private final class KeyablePanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

@MainActor
public final class HUDWindowController {
    private var callPanel: NSPanel?
    private var notificationPanel: NSPanel?
    private var dialerPanel: NSPanel?
    private let appState: AppState

    private let hudWidth: CGFloat = 340
    private let callHUDHeight: CGFloat = 76
    private let notificationHeight: CGFloat = 92
    private let dialerWidth: CGFloat = 292
    private let dialerHeight: CGFloat = 430
    private let rightMargin: CGFloat = 20
    private let topMargin: CGFloat = 16
    private let stackSpacing: CGFloat = 12

    public init(appState: AppState) {
        self.appState = appState
    }

    public func showCallHUD() {
        let panel = ensureCallPanel()
        positionCallPanel(panel)
        presentPanel(panel)
        repositionNotificationIfVisible()
    }

    public func hideCallHUD() {
        guard let callPanel, callPanel.isVisible else { return }
        dismissPanel(callPanel) { [weak self] in
            self?.repositionNotificationIfVisible()
        }
    }

    public func showNotification() {
        let panel = ensureNotificationPanel()
        positionNotificationPanel(panel)
        presentPanel(panel)
    }

    public func hideNotification() {
        guard let notificationPanel, notificationPanel.isVisible else { return }
        dismissPanel(notificationPanel)
    }

    public func showDialer() {
        let panel = ensureDialerPanel()
        positionDialerPanel(panel)
        panel.alphaValue = 0
        panel.makeKeyAndOrderFront(nil)
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.2
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1
        }
    }

    public func hideDialer() {
        guard let dialerPanel, dialerPanel.isVisible else { return }
        dismissPanel(dialerPanel)
    }

    private func presentPanel(_ panel: NSPanel) {
        if !panel.isVisible {
            panel.alphaValue = 0
            panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.22
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                panel.animator().alphaValue = 1
            }
        } else {
            panel.orderFrontRegardless()
        }
    }

    private func dismissPanel(_ panel: NSPanel, completion: (() -> Void)? = nil) {
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.18
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().alphaValue = 0
        }, completionHandler: {
            Task { @MainActor in
                panel.orderOut(nil)
                completion?()
            }
        })
    }

    private func ensureCallPanel() -> NSPanel {
        if let callPanel {
            return callPanel
        }

        let created = makeFloatingPanel(width: hudWidth, height: callHUDHeight)
        let hostingView = NSHostingView(rootView: CallHUDView(appState: appState))
        hostingView.frame = NSRect(x: 0, y: 0, width: hudWidth, height: callHUDHeight)
        hostingView.autoresizingMask = [.width, .height]
        created.contentView = hostingView

        self.callPanel = created
        return created
    }

    private func ensureNotificationPanel() -> NSPanel {
        if let notificationPanel {
            return notificationPanel
        }

        let created = makeFloatingPanel(width: hudWidth, height: notificationHeight)
        let hostingView = NSHostingView(rootView: NotificationToastView(appState: appState))
        hostingView.frame = NSRect(x: 0, y: 0, width: hudWidth, height: notificationHeight)
        hostingView.autoresizingMask = [.width, .height]
        created.contentView = hostingView

        self.notificationPanel = created
        return created
    }

    private func ensureDialerPanel() -> NSPanel {
        if let dialerPanel {
            return dialerPanel
        }

        let created = makeFloatingPanel(width: dialerWidth, height: dialerHeight, keyable: true)
        let hostingView = NSHostingView(rootView: DialerView(appState: appState))
        hostingView.frame = NSRect(x: 0, y: 0, width: dialerWidth, height: dialerHeight)
        hostingView.autoresizingMask = [.width, .height]
        created.contentView = hostingView

        self.dialerPanel = created
        return created
    }

    private func makeFloatingPanel(width: CGFloat, height: CGFloat, keyable: Bool = false) -> NSPanel {
        let panelType: NSPanel.Type = keyable ? KeyablePanel.self : NSPanel.self
        let panel = panelType.init(
            contentRect: NSRect(x: 0, y: 0, width: width, height: height),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isMovableByWindowBackground = true
        panel.hidesOnDeactivate = false
        return panel
    }

    private func positionCallPanel(_ panel: NSPanel) {
        guard let visibleFrame = activeVisibleFrame() else { return }
        let x = visibleFrame.maxX - hudWidth - rightMargin
        let y = visibleFrame.maxY - callHUDHeight - topMargin
        panel.setFrameOrigin(NSPoint(x: x, y: y))
    }

    private func positionNotificationPanel(_ panel: NSPanel) {
        guard let visibleFrame = activeVisibleFrame() else { return }
        let x = visibleFrame.maxX - hudWidth - rightMargin
        let isCallVisible = (callPanel?.isVisible == true) || appState.callStatus != .idle
        let y: CGFloat
        if isCallVisible {
            y = visibleFrame.maxY - callHUDHeight - topMargin - stackSpacing - notificationHeight
        } else {
            y = visibleFrame.maxY - notificationHeight - topMargin
        }
        panel.setFrameOrigin(NSPoint(x: x, y: y))
    }

    private func positionDialerPanel(_ panel: NSPanel) {
        guard let visibleFrame = activeVisibleFrame() else { return }
        let x = visibleFrame.maxX - dialerWidth - rightMargin
        let y = visibleFrame.maxY - dialerHeight - topMargin
        panel.setFrameOrigin(NSPoint(x: x, y: y))
    }

    private func repositionNotificationIfVisible() {
        guard let notificationPanel, notificationPanel.isVisible else { return }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.2
            context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            positionNotificationPanel(notificationPanel)
        }
    }

    private func activeVisibleFrame() -> NSRect? {
        (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame
    }
}
