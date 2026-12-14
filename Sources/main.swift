import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model = MemoryModel()
    private var panel: NSPanel!
    private var timer: Timer?
    private var statusItem: NSStatusItem!
    private var toggleItem: NSMenuItem!
    private var pinItem: NSMenuItem!

    private var pinned: Bool {
        UserDefaults.standard.object(forKey: "pinned") as? Bool ?? true
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        configurePanel()
        configureMenu()
        showPanel()

        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            self?.model.refresh()
        }
        timer.tolerance = 0.05
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func configurePanel() {
        let view = NSHostingController(rootView: MemoryView(model: model) { [weak self] in
            self?.toggleHistory()
        })
        view.sizingOptions = []
        panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: MemoryView.width,
                                            height: MemoryView.compactHeight),
                        styleMask: [.titled, .closable, .nonactivatingPanel],
                        backing: .buffered, defer: false)
        panel.contentViewController = view
        panel.title = "Memory Lens"
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.level = pinned ? .floating : .normal
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        if let screen = NSScreen.main?.visibleFrame {
            panel.setFrameTopLeftPoint(NSPoint(x: screen.maxX - panel.frame.width - 20, y: screen.maxY - 20))
        }
        panel.setFrameAutosaveName("Memory Lens")
        resizePanel()
    }

    private func toggleHistory() {
        model.showsHistory.toggle()
        resizePanel()
    }

    private func resizePanel() {
        let contentHeight = model.showsHistory ? MemoryView.expandedHeight : MemoryView.compactHeight
        let desiredFrame = panel.frameRect(forContentRect: NSRect(x: 0, y: 0, width: MemoryView.width,
                                                                  height: contentHeight))
        var frame = panel.frame
        let top = frame.maxY
        frame.size = desiredFrame.size
        frame.origin.y = top - frame.height

        if let screen = panel.screen?.visibleFrame {
            frame.origin.y = max(screen.minY, min(frame.origin.y, screen.maxY - frame.height))
        }
        panel.setFrame(frame, display: true)
    }

    private func configureMenu() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "memorychip", accessibilityDescription: "Memory Lens")
        statusItem.button?.toolTip = "Memory Lens"

        let menu = NSMenu()
        toggleItem = menu.addItem(withTitle: "ウィジェットを表示", action: #selector(togglePanel), keyEquivalent: "")
        toggleItem.target = self
        pinItem = menu.addItem(withTitle: "常に手前に表示", action: #selector(togglePin), keyEquivalent: "")
        pinItem.target = self
        pinItem.state = pinned ? .on : .off
        menu.addItem(.separator())
        let quitItem = menu.addItem(withTitle: "Memory Lensを終了", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quitItem.target = NSApp
        menu.delegate = self
        statusItem.menu = menu
    }

    private func showPanel() {
        model.refresh()
        panel.orderFrontRegardless()
    }

    @objc private func togglePanel() {
        if panel.isVisible {
            panel.orderOut(nil)
        } else {
            showPanel()
        }
    }

    @objc private func togglePin() {
        let newValue = !pinned
        UserDefaults.standard.set(newValue, forKey: "pinned")
        panel.level = newValue ? .floating : .normal
        pinItem.state = newValue ? .on : .off
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showPanel()
        return false
    }
}

extension AppDelegate: NSMenuDelegate {
    func menuWillOpen(_ menu: NSMenu) {
        toggleItem.title = panel.isVisible ? "ウィジェットを隠す" : "ウィジェットを表示"
    }
}

if CommandLine.arguments.contains("--sample") {
    let reader = MemoryReader()
    let sample = reader.sample()
    func describe(_ value: UInt64?) -> String {
        value.map(String.init) ?? "unavailable"
    }
    print("physical_bytes=\(reader.capacity)")
    print("used_bytes=\(describe(sample.used))")
    print("general_estimate_bytes=\(describe(sample.general))")
    print("gpu_in_use_bytes=\(describe(sample.gpu))")
    exit(reader.capacity > 0 && sample.used != nil && sample.gpu != nil ? 0 : 1)
}

let application = NSApplication.shared
let delegate = AppDelegate()
application.delegate = delegate
application.run()
