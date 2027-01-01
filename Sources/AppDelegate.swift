import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var controller: InterviewController!
    private var panelController: FloatingPanelController!
    private var statusItem: NSStatusItem!

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        controller = InterviewController()
        panelController = FloatingPanelController(controller: controller)
        setupMenuBar()

        NotificationCenter.default.addObserver(
            forName: .openInterviewSettings,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.panelController.openSettingsWindow()
            }
        }

        panelController.show()
    }

    func applicationWillTerminate(_ notification: Notification) {
        controller.stopListening()
        GlobalHotkeyManager.shared.unregisterAll()
    }

    private func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "waveform.and.magnifyingglass", accessibilityDescription: "AI 面试助手")
            button.toolTip = "AI 面试助手 v2（macOS 原生版）"
        }

        let menu = NSMenu()
        menu.addItem(withTitle: "显示 / 隐藏悬浮窗 (⌥⇧H)", action: #selector(toggleHUD), keyEquivalent: "")
        menu.addItem(withTitle: "居中吸附到摄像头下方", action: #selector(recenterHUD), keyEquivalent: "")
        menu.addItem(withTitle: "切换紧凑提词条 / 完整工作台", action: #selector(toggleMode), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "开始 / 停止双轨监听 (⌥⇧L)", action: #selector(toggleListening), keyEquivalent: "")
        menu.addItem(withTitle: "运行互动效果演示 (零配置)", action: #selector(runDemo), keyEquivalent: "")
        menu.addItem(withTitle: "切换防录屏隐身保护", action: #selector(toggleStealth), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "打开设置与诊断...", action: #selector(openSettings), keyEquivalent: ",")
        menu.addItem(.separator())
        menu.addItem(withTitle: "退出 AI 面试助手", action: #selector(quitApp), keyEquivalent: "q")

        for item in menu.items {
            item.target = self
        }
        statusItem.menu = menu
    }

    @objc private func toggleHUD() { panelController.toggleVisibility() }
    @objc private func recenterHUD() { panelController.recenterBelowCamera() }
    @objc private func toggleMode() { controller.toggleCompactMode() }
    @objc private func toggleListening() { controller.toggleListening() }
    @objc private func runDemo() {
        panelController.show()
        controller.runInteractiveDemo()
    }
    @objc private func toggleStealth() { controller.toggleStealthMode() }
    @objc private func openSettings() { panelController.openSettingsWindow() }
    @objc private func quitApp() { NSApp.terminate(nil) }
}
