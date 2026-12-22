import AppKit
import SwiftUI
import Combine

final class FloatingPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, ObservableObject {
    private var statusItem: NSStatusItem!
    private var panel: FloatingPanel!
    private var hotKey: GlobalHotKey?
    private let manager = RemindersManager()
    private var cancellables = Set<AnyCancellable>()
    
    private let pinnedKey = "QuickReminders.isPinned"
    private let widthKey = "QuickReminders.windowWidth"
    private let heightKey = "QuickReminders.windowHeight"
    private let nudgeIntervalKey = "QuickReminders.nudgeMinutes"
    
    private var nudgeTimer: Timer?
    @Published var nudgeMinutes: Int = {
        if UserDefaults.standard.object(forKey: "QuickReminders.nudgeMinutes") == nil {
            return 1
        }
        return UserDefaults.standard.integer(forKey: "QuickReminders.nudgeMinutes")
    }() {
        didSet {
            UserDefaults.standard.set(nudgeMinutes, forKey: nudgeIntervalKey)
            restartNudgeTimer()
        }
    }
    @Published var nudgePulseId: UUID? = nil
    
    @Published var isPinned: Bool = {
        if UserDefaults.standard.object(forKey: "QuickReminders.isPinned") == nil {
            return true
        }
        return UserDefaults.standard.bool(forKey: "QuickReminders.isPinned")
    }() {
        didSet {
            UserDefaults.standard.set(isPinned, forKey: pinnedKey)
            updatePanelBehavior()
        }
    }
    @Published var focusTrigger: UUID = UUID()
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        
        setupEditMenu()
        setupStatusItem()
        setupPanel()
        setupHotKey()
        observeRemindersCount()
        restartNudgeTimer()
        
        // Show panel once on initial launch so user immediately sees it
        showPanel(positionedNearStatusItem: true)
    }
    
    func restartNudgeTimer() {
        nudgeTimer?.invalidate()
        nudgeTimer = nil
        guard nudgeMinutes > 0 else { return }
        let interval = TimeInterval(nudgeMinutes * 60)
        nudgeTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.triggerNudge(force: false)
            }
        }
    }
    
    func triggerNudge(force: Bool = false) {
        guard force || (!manager.reminders.isEmpty && manager.hasAccess) else { return }
        // Pop window back to front
        showPanel(positionedNearStatusItem: false)
        // Subtle crisp system chime
        if let sound = NSSound(named: NSSound.Name("Pop")) ?? NSSound(named: NSSound.Name("Glass")) {
            sound.volume = 0.65
            sound.play()
        }
        // Gentle window wiggle to catch attention
        shakePanel()
        // Trigger animal hop & speech bubble
        let id = UUID()
        nudgePulseId = id
        Task {
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            if self.nudgePulseId == id {
                self.nudgePulseId = nil
            }
        }
    }
    
    private func shakePanel() {
        let origin = panel.frame.origin
        let offsets: [CGFloat] = [-7, 7, -5, 5, -2, 0]
        for (idx, dx) in offsets.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(idx) * 0.045) { [weak self] in
                guard let self else { return }
                var f = self.panel.frame
                f.origin.x = origin.x + dx
                self.panel.setFrameOrigin(f.origin)
            }
        }
    }
    
    private func setupEditMenu() {
        let mainMenu = NSMenu()
        let editMenuItem = NSMenuItem()
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenuItem.submenu = editMenu
        mainMenu.addItem(editMenuItem)
        NSApp.mainMenu = mainMenu
    }
    
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showPanel(positionedNearStatusItem: false)
        return true
    }
    
    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "checklist", accessibilityDescription: "QuickReminders")
            button.imagePosition = .imageLeading
            button.action = #selector(toggleFromStatusItem)
            button.target = self
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
    }
    
    private func observeRemindersCount() {
        manager.$reminders
            .receive(on: DispatchQueue.main)
            .sink { [weak self] items in
                guard let button = self?.statusItem.button else { return }
                let count = items.count
                button.title = count > 0 ? " \(count)" : ""
            }
            .store(in: &cancellables)
    }
    
    private func setupPanel() {
        let savedW = UserDefaults.standard.double(forKey: widthKey)
        let savedH = UserDefaults.standard.double(forKey: heightKey)
        let initW = min(680, max(320, savedW >= 320 ? savedW : 352))
        let initH = min(920, max(380, savedH >= 380 ? savedH : 484))
        
        let styleMask: NSWindow.StyleMask = [.borderless, .nonactivatingPanel, .resizable]
        panel = FloatingPanel(
            contentRect: NSRect(x: 0, y: 0, width: initW, height: initH),
            styleMask: styleMask,
            backing: .buffered,
            defer: false
        )
        panel.minSize = NSSize(width: 320, height: 380)
        panel.maxSize = NSSize(width: 680, height: 920)
        panel.contentMinSize = NSSize(width: 320, height: 380)
        panel.contentMaxSize = NSSize(width: 680, height: 920)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isMovableByWindowBackground = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.delegate = self
        
        let rootView = RootContainerView(delegate: self, manager: manager)
        let hostingView = NSHostingView(rootView: rootView)
        hostingView.sizingOptions = []
        hostingView.autoresizingMask = [.width, .height]
        hostingView.frame = NSRect(x: 0, y: 0, width: initW, height: initH)
        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = NSColor.clear.cgColor
        panel.contentView = hostingView
        
        updatePanelBehavior()
    }
    
    private func updatePanelBehavior() {
        panel.hidesOnDeactivate = false
        panel.level = isPinned ? .floating : .popUpMenu
    }
    
    private func setupHotKey() {
        // ⌘ + Shift + T
        hotKey = GlobalHotKey { [weak self] in
            Task { @MainActor in
                self?.toggleFromHotKey()
            }
        }
    }
    
    @objc private func toggleFromStatusItem() {
        if let event = NSApp.currentEvent, event.type == .rightMouseUp {
            let menu = NSMenu()
            menu.addItem(withTitle: isPinned ? "取消釘選置頂" : "釘選置頂", action: #selector(togglePinAction), keyEquivalent: "")
            menu.addItem(withTitle: "開啟 Apple 提醒事項", action: #selector(openNativeReminders), keyEquivalent: "")
            menu.addItem(withTitle: "關於 HanamiEcho", action: #selector(openHanamiEcho), keyEquivalent: "")
            menu.addItem(.separator())
            menu.addItem(withTitle: "結束 QuickReminders", action: #selector(quitApp), keyEquivalent: "q")
            statusItem.menu = menu
            statusItem.button?.performClick(nil)
            statusItem.menu = nil
            return
        }
        
        if panel.isVisible {
            panel.orderOut(nil)
        } else {
            showPanel(positionedNearStatusItem: !isPinned)
        }
    }
    
    private func toggleFromHotKey() {
        if panel.isVisible && panel.isKeyWindow {
            panel.orderOut(nil)
        } else {
            showPanel(positionedNearStatusItem: false)
        }
    }
    
    func showPanel(positionedNearStatusItem: Bool) {
        let panelWidth = panel.frame.width
        let panelHeight = panel.frame.height
        
        if positionedNearStatusItem,
           let button = statusItem.button,
           let buttonWindow = button.window,
           buttonWindow.frame.width > 0,
           buttonWindow.frame.minY > 100 {
            let buttonRect = buttonWindow.convertToScreen(button.convert(button.bounds, to: nil))
            var x = buttonRect.midX - panelWidth / 2
            var y = buttonRect.minY - panelHeight - 6
            
            if let screen = buttonWindow.screen ?? NSScreen.main {
                let visible = screen.visibleFrame
                x = min(max(x, visible.minX + 8), visible.maxX - panelWidth - 8)
                y = min(max(y, visible.minY + 8), visible.maxY - panelHeight - 4)
            }
            panel.setFrameOrigin(NSPoint(x: x, y: y))
        } else if !panel.isVisible || positionedNearStatusItem, let screen = NSScreen.main {
            let visible = screen.visibleFrame
            let x = visible.maxX - panelWidth - 16
            let y = visible.maxY - panelHeight - 12
            panel.setFrameOrigin(NSPoint(x: x, y: y))
        }
        
        manager.refreshAuthorizationStatus()
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        focusTrigger = UUID()
    }
    
    func hidePanel() {
        panel.orderOut(nil)
    }
    
    func windowDidResignKey(_ notification: Notification) {
        if !isPinned {
            panel.orderOut(nil)
        }
    }
    
    func windowWillResize(_ sender: NSWindow, to frameSize: NSSize) -> NSSize {
        NSSize(
            width: min(max(frameSize.width, 320), 680),
            height: min(max(frameSize.height, 380), 920)
        )
    }
    
    func windowDidResize(_ notification: Notification) {
        let size = panel.frame.size
        if size.width >= 320 && size.height >= 380 {
            UserDefaults.standard.set(Double(size.width), forKey: widthKey)
            UserDefaults.standard.set(Double(size.height), forKey: heightKey)
        }
    }
    
    @objc private func togglePinAction() {
        isPinned.toggle()
        if isPinned && !panel.isVisible {
            showPanel(positionedNearStatusItem: true)
        }
    }
    
    @objc private func openNativeReminders() {
        manager.openAppleRemindersApp()
    }
    
    @objc private func openHanamiEcho() {
        if let url = URL(string: "https://hanamiecho.com") {
            NSWorkspace.shared.open(url)
        }
    }
    
    @objc func quitApp() {
        NSApp.terminate(nil)
    }
}

private struct RootContainerView: View {
    @ObservedObject var delegate: AppDelegate
    @ObservedObject var manager: RemindersManager
    
    var body: some View {
        QuickRemindersView(
            manager: manager,
            isPinned: $delegate.isPinned,
            nudgeMinutes: $delegate.nudgeMinutes,
            isNudging: delegate.nudgePulseId != nil,
            focusTrigger: delegate.focusTrigger,
            onTestNudge: { delegate.triggerNudge(force: true) },
            onClose: { delegate.hidePanel() },
            onQuit: { delegate.quitApp() }
        )
    }
}

@main
struct QuickRemindersMain {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.run()
    }
}
