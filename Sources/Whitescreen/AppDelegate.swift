import AppKit
import WhiteLightCore

final class LightWindow: NSWindow {
    var handleKey: ((NSEvent) -> Bool)?
    var toggleFill: (() -> Void)?
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, handleKey?(event) == true { return }
        super.sendEvent(event)
    }

    // The green button uses the same-Space mode, never native fullscreen.
    override func toggleFullScreen(_ sender: Any?) { toggleFill?() }
    override func zoom(_ sender: Any?) { toggleFill?() }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private(set) var window: LightWindow!
    private(set) var canvas: LightCanvas!
    private(set) var fillsScreen = false
    private var restoredFrame = NSRect(x: 0, y: 0, width: 960, height: 640)
    private var fillMenuItem: NSMenuItem!
    private var controlsMenuItem: NSMenuItem!
    private let isSmokeTest = CommandLine.arguments.contains("--smoke-test")

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildMenu()
        let screen = NSScreen.main ?? NSScreen.screens.first
        if let screen {
            restoredFrame.origin = NSPoint(x: screen.visibleFrame.midX - 480, y: screen.visibleFrame.midY - 320)
        }
        window = LightWindow(contentRect: restoredFrame,
            styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.title = "Whitescreen"
        window.minSize = NSSize(width: 600, height: 420)
        window.collectionBehavior = [.fullScreenNone]
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.appearance = NSAppearance(named: .aqua)
        canvas = LightCanvas(frame: NSRect(origin: .zero, size: restoredFrame.size))
        if !isSmokeTest {
            let defaults = UserDefaults.standard
            defaults.register(defaults: ["temperaturePosition": 0.5, "brightness": 1.0])
            canvas.temperature = Temperature(position: defaults.double(forKey: "temperaturePosition"))
            canvas.brightness = Brightness(level: defaults.double(forKey: "brightness"))
            canvas.onTemperatureChange = { defaults.set($0, forKey: "temperaturePosition") }
            canvas.onBrightnessChange = { defaults.set($0, forKey: "brightness") }
        }
        window.backgroundColor = canvas.lightColor.nsColor
        canvas.onToggleFill = { [weak self] in self?.toggleFill(nil) }
        canvas.onToggleControls = { [weak self] in self?.toggleControls(nil) }
        canvas.onClose = { NSApp.terminate(nil) }
        window.contentView = canvas
        window.handleKey = { [weak self] in self?.handleKey($0) ?? false }
        window.toggleFill = { [weak self] in self?.toggleFill(nil) }
        setFilled(true)
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(canvas)
        NSApp.activate(ignoringOtherApps: true)
        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        if isSmokeTest {
            DispatchQueue.main.async { self.runSmokeTest() }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        window.makeKeyAndOrderFront(nil)
        return true
    }

    func applicationWillTerminate(_ notification: Notification) { NSApp.presentationOptions = [] }
    func windowDidBecomeKey(_ notification: Notification) { updatePresentation() }
    func windowDidResignKey(_ notification: Notification) { NSApp.presentationOptions = [] }
    func applicationDidBecomeActive(_ notification: Notification) { updatePresentation() }
    func applicationDidResignActive(_ notification: Notification) { NSApp.presentationOptions = [] }

    private func updatePresentation() {
        NSApp.presentationOptions = fillsScreen && window?.isKeyWindow == true && NSApp.isActive
            ? [.autoHideDock, .autoHideMenuBar] : []
    }

    @objc private func screensChanged() {
        guard fillsScreen, let screen = window.screen ?? NSScreen.main else { return }
        window.setFrame(screen.frame, display: true)
    }

    func setFilled(_ fill: Bool) {
        guard fill != fillsScreen, let screen = window.screen ?? NSScreen.main else { return }
        if fill {
            restoredFrame = window.frame
            fillsScreen = true
            window.styleMask = [.borderless]
            window.hasShadow = false
            window.setFrame(screen.frame, display: true)
        } else {
            fillsScreen = false
            NSApp.presentationOptions = []
            window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
            window.title = "Whitescreen"
            window.hasShadow = true
            let visible = screen.visibleFrame
            var frame = restoredFrame
            frame.size.width = min(frame.width, visible.width)
            frame.size.height = min(frame.height, visible.height)
            frame.origin.x = max(visible.minX, min(frame.minX, visible.maxX - frame.width))
            frame.origin.y = max(visible.minY, min(frame.minY, visible.maxY - frame.height))
            window.setFrame(frame, display: true)
        }
        window.collectionBehavior = [.fullScreenNone]
        canvas.fillsScreen = fill
        fillMenuItem.title = fill ? "Restore Window" : "Fill Screen"
        window.makeKeyAndOrderFront(nil)
        updatePresentation()
    }

    @objc func toggleFill(_ sender: Any?) { setFilled(!fillsScreen) }
    @objc private func closeWindow(_ sender: Any?) { window.close() }
    @objc func toggleControls(_ sender: Any?) {
        canvas.controlsHidden.toggle()
        controlsMenuItem.title = canvas.controlsHidden ? "Show Controls" : "Hide Controls"
    }
    @objc private func cool(_ sender: Any?) { canvas.setTemperature(.cool) }
    @objc private func neutral(_ sender: Any?) { canvas.setTemperature(.neutral) }
    @objc private func nightlight(_ sender: Any?) { canvas.setTemperature(.nightlight) }

    private func handleKey(_ event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if flags.contains(.command) {
            if event.keyCode == 36 { toggleFill(nil); return true }
            return false
        }
        guard !flags.contains(.control), !flags.contains(.option) else { return false }
        switch event.keyCode {
        case 53:
            if fillsScreen { setFilled(false) }
            if canvas.controlsHidden { toggleControls(nil) }
            return true
        case 123, 124, 125, 126:
            let horizontal = event.keyCode == 123 || event.keyCode == 124
            let direction = event.keyCode == 123 || event.keyCode == 125 ? -1.0 : 1.0
            let step = direction * (flags.contains(.shift) ? 0.05 : 0.01)
            let brightnessFocused = !canvas.controlsHidden && window.firstResponder === canvas.brightnessSlider
            if horizontal && !brightnessFocused {
                canvas.setTemperature(Temperature(position: canvas.temperature.position + step))
            } else {
                let percent = ((canvas.brightness.level + step) * 100).rounded()
                canvas.setBrightness(Brightness(level: percent / 100))
            }
            return true
        default:
            switch event.charactersIgnoringModifiers?.lowercased() {
            case "f": toggleFill(nil)
            case "h": toggleControls(nil)
            case "1": cool(nil)
            case "2": neutral(nil)
            case "3": nightlight(nil)
            default: return false
            }
            return true
        }
    }

    private func buildMenu() {
        let menu = NSMenu()
        let appItem = NSMenuItem()
        menu.addItem(appItem)
        let appMenu = NSMenu(title: "Whitescreen")
        appItem.submenu = appMenu
        appMenu.addItem(withTitle: "About Whitescreen", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Hide Whitescreen", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Quit Whitescreen", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let fileItem = NSMenuItem()
        menu.addItem(fileItem)
        let fileMenu = NSMenu(title: "File")
        fileItem.submenu = fileMenu
        let closeItem = fileMenu.addItem(withTitle: "Close Window", action: #selector(closeWindow(_:)), keyEquivalent: "w")
        closeItem.target = self
        let viewItem = NSMenuItem()
        menu.addItem(viewItem)
        let viewMenu = NSMenu(title: "View")
        viewItem.submenu = viewMenu
        fillMenuItem = viewMenu.addItem(withTitle: "Fill Screen", action: #selector(toggleFill(_:)), keyEquivalent: "\r")
        fillMenuItem.target = self
        controlsMenuItem = viewMenu.addItem(withTitle: "Hide Controls", action: #selector(toggleControls(_:)), keyEquivalent: "")
        controlsMenuItem.target = self
        viewMenu.addItem(.separator())
        for (title, action) in [("Cool", #selector(cool(_:))), ("Neutral", #selector(neutral(_:))), ("Nightlight", #selector(nightlight(_:)))] {
            let item = viewMenu.addItem(withTitle: title, action: action, keyEquivalent: "")
            item.target = self
        }
        let windowItem = NSMenuItem()
        menu.addItem(windowItem)
        let windowMenu = NSMenu(title: "Window")
        windowItem.submenu = windowMenu
        windowMenu.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        NSApp.windowsMenu = windowMenu
        NSApp.mainMenu = menu
    }

    private func runSmokeTest() {
        var checks: [String: Bool] = [:]
        checks["launchFillsCurrentDisplay"] = window.frame == window.screen?.frame
        checks["noNativeFullscreenSpace"] = !window.styleMask.contains(.fullScreen) && window.collectionBehavior.contains(.fullScreenNone)
        setFilled(false)
        checks["restoresResizableWindow"] = window.styleMask.contains(.titled) && window.styleMask.contains(.resizable)
        let originalFrame = window.frame
        setFilled(true)
        setFilled(false)
        checks["roundTripPreservesWindowFrame"] = window.frame == originalFrame
        canvas.setTemperature(.nightlight)
        checks["presetUpdatesSlider"] = canvas.slider.doubleValue == 1
        canvas.slider.doubleValue = 0
        canvas.slider.sendAction(canvas.slider.action, to: canvas.slider.target)
        checks["sliderUpdatesTemperature"] = canvas.temperature == .cool
        toggleControls(nil)
        checks["controlsCanHide"] = canvas.controlsHidden && canvas.panel.isHidden
        toggleControls(nil)
        checks["controlsCanReturn"] = !canvas.controlsHidden && !canvas.panel.isHidden
        func press(_ key: UInt16, _ characters: String, flags: NSEvent.ModifierFlags = []) {
            let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags,
                timestamp: 0, windowNumber: window.windowNumber, context: nil,
                characters: characters, charactersIgnoringModifiers: characters, isARepeat: false, keyCode: key)!
            window.sendEvent(event)
        }
        press(3, "f")
        checks["fillShortcut"] = fillsScreen && !window.styleMask.contains(.fullScreen)
        press(4, "h")
        press(53, "\u{1b}")
        checks["escapeRestoresWindowAndControls"] = !fillsScreen && !canvas.controlsHidden
        canvas.setTemperature(.neutral)
        press(124, "\u{f703}")
        checks["arrowShortcut"] = abs(canvas.temperature.position - 0.51) < 0.0001
        checks["defaultBrightness"] = canvas.brightness == .full && canvas.brightnessSlider.doubleValue == 1
        let previousTemperature = canvas.temperature
        canvas.brightnessSlider.doubleValue = 0.5
        canvas.brightnessSlider.sendAction(canvas.brightnessSlider.action, to: canvas.brightnessSlider.target)
        checks["brightnessSliderDimsLight"] = canvas.lightColor.red == 0.5 && canvas.temperature == previousTemperature
        press(4, "h")
        press(125, "\u{f701}")
        checks["dimWithControlsHidden"] = canvas.controlsHidden && canvas.brightnessSlider.doubleValue == 0.49
        press(126, "\u{f700}", flags: .shift)
        checks["shiftBrightensFivePercent"] = canvas.brightnessSlider.doubleValue == 0.54 && canvas.temperature == previousTemperature
        press(4, "h")
        for (key, characters, value) in [(UInt16(18), "1", Temperature.cool), (19, "2", .neutral), (20, "3", .nightlight)] {
            press(key, characters)
            checks["presetShortcut\(characters)"] = canvas.temperature == value && canvas.brightness.level == 0.54
        }
        canvas.setBrightness(Brightness(level: 0))
        press(125, "\u{f701}")
        checks["zeroBrightnessIsBlack"] = canvas.lightColor == WhiteLightCore.RGBColor(red: 0, green: 0, blue: 0)
        checks["dimPanelAtZero"] = canvas.panel.isDark
        canvas.setBrightness(.full)
        press(126, "\u{f700}")
        checks["fullBrightnessPreservesTint"] = canvas.lightColor == Temperature.nightlight.rgb && !canvas.panel.isDark
        let previewFrame = window.frame
        window.setContentSize(NSSize(width: 600, height: 400))
        canvas.layoutSubtreeIfNeeded()
        checks["controlsFitSmallWindow"] = canvas.bounds.contains(canvas.panel.frame)
            && canvas.panel.bounds.contains(canvas.brightnessSlider.frame)
            && canvas.slider.frame.maxY < canvas.brightnessSlider.frame.minY
        window.setFrame(previewFrame, display: true)
        if let index = CommandLine.arguments.firstIndex(of: "--preview-dir"), CommandLine.arguments.count > index + 1 {
            let directory = URL(fileURLWithPath: CommandLine.arguments[index + 1], isDirectory: true)
            do {
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                var renderedCount = 0
                let previews: [(String, Temperature, Double)] = [
                    ("neutral", .neutral, 1), ("cool", .cool, 1), ("nightlight", .nightlight, 1),
                    ("dim", .nightlight, 0.35), ("black", .neutral, 0), ("half", .neutral, 0.5)
                ]
                for (name, temperature, level) in previews {
                    canvas.setTemperature(temperature)
                    canvas.setBrightness(Brightness(level: level))
                    canvas.layoutSubtreeIfNeeded()
                    canvas.displayIfNeeded()
                    guard let bitmap = canvas.bitmapImageRepForCachingDisplay(in: canvas.bounds) else { continue }
                    canvas.cacheDisplay(in: canvas.bounds, to: bitmap)
                    if let data = bitmap.representation(using: .png, properties: [:]) {
                        try data.write(to: directory.appendingPathComponent("\(name).png"))
                        renderedCount += 1
                    }
                }
                checks["renderedPreviews"] = renderedCount == previews.count
            } catch { checks["renderedPreviews"] = false }
        }
        let data = try! JSONSerialization.data(withJSONObject: checks, options: [.prettyPrinted, .sortedKeys])
        print(String(decoding: data, as: UTF8.self))
        NSApp.presentationOptions = []
        exit(checks.values.allSatisfy { $0 } ? 0 : 1)
    }
}
