import AppKit
import SwiftUI

final class StealthHUDPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class FloatingPanelController {
    let panel: StealthHUDPanel
    private let controller: InterviewController
    private var settingsWindow: NSWindow?

    init(controller: InterviewController) {
        self.controller = controller

        let initialSize = FloatingPanelController.targetSize(
            compact: controller.isCompactMode,
            hasActiveTurn: controller.activeTurn != nil
        )
        let origin = FloatingPanelController.centeredTopOrigin(for: initialSize)

        let p = StealthHUDPanel(
            contentRect: NSRect(origin: origin, size: initialSize),
            styleMask: [.borderless, .nonactivatingPanel, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        p.isFloatingPanel = true
        p.level = .floating
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = true
        p.isMovableByWindowBackground = true
        p.hidesOnDeactivate = false
        p.minSize = NSSize(width: 600, height: 112)

        let hosting = NSHostingView(rootView: HUDMainView(controller: controller))
        p.contentView = hosting
        self.panel = p

        controller.onWindowStyleChanged = { [weak self] in
            self?.syncWindowProperties(animateSize: true)
        }
        controller.onTogglePanelVisibility = { [weak self] in
            self?.toggleVisibility()
        }

        syncWindowProperties(animateSize: false)
    }

    func show() {
        syncWindowProperties(animateSize: false)
        panel.orderFrontRegardless()
    }

    func hide() {
        panel.orderOut(nil)
    }

    func toggleVisibility() {
        if panel.isVisible {
            hide()
        } else {
            if controller.isClickThrough {
                controller.isClickThrough = false
            }
            show()
        }
    }

    func recenterBelowCamera() {
        let size = panel.frame.size
        let origin = Self.centeredTopOrigin(for: size)
        panel.setFrame(NSRect(origin: origin, size: size), display: true, animate: true)
    }

    func openSettingsWindow() {
        if let existing = settingsWindow {
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 760, height: 580),
            styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        win.title = "AI 面试助手 v2 · 设置与系统诊断"
        win.titlebarAppearsTransparent = true
        win.isMovableByWindowBackground = true
        win.center()
        win.isReleasedWhenClosed = false
        win.sharingType = controller.isStealthMode ? .none : .readOnly
        win.contentView = NSHostingView(rootView: SettingsView(controller: controller) {
            win.close()
        })
        self.settingsWindow = win
        win.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func syncWindowProperties(animateSize: Bool) {
        panel.sharingType = controller.isStealthMode ? .none : .readOnly
        panel.alphaValue = CGFloat(controller.hudOpacity)
        panel.ignoresMouseEvents = controller.isClickThrough
        settingsWindow?.sharingType = controller.isStealthMode ? .none : .readOnly

        if animateSize {
            let target = Self.targetSize(
                compact: controller.isCompactMode,
                hasActiveTurn: controller.activeTurn != nil
            )
            let current = panel.frame
            // Anchor top-center edge so expanding grows downward cleanly below the camera!
            let newOriginX = current.midX - target.width / 2
            let newOriginY = current.maxY - target.height
            let screenFrame = panel.screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
            let clampedX = max(screenFrame.minX + 12, min(screenFrame.maxX - target.width - 12, newOriginX))
            let clampedY = max(screenFrame.minY + 12, min(screenFrame.maxY - target.height - 8, newOriginY))
            panel.setFrame(
                NSRect(x: clampedX, y: clampedY, width: target.width, height: target.height),
                display: true,
                animate: true
            )
        }
    }

    private static func targetSize(compact: Bool, hasActiveTurn: Bool) -> NSSize {
        if !compact {
            return NSSize(width: 920, height: 610)
        }
        return hasActiveTurn ? NSSize(width: 720, height: 470) : NSSize(width: 700, height: 152)
    }

    private static func centeredTopOrigin(for size: NSSize) -> NSPoint {
        let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let x = screen.midX - size.width / 2
        let y = screen.maxY - size.height - 14
        return NSPoint(x: x, y: y)
    }
}
