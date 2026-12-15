import AppKit
import WhiteLightCore

private let ink = NSColor(srgbRed: 0.17, green: 0.19, blue: 0.22, alpha: 1)
private let mutedInk = NSColor(srgbRed: 0.43, green: 0.45, blue: 0.48, alpha: 1)

extension WhiteLightCore.RGBColor {
    var nsColor: NSColor { NSColor(srgbRed: red, green: green, blue: blue, alpha: 1) }

    // Choose contrasting text even when a warm tint is dimmer than neutral white.
    var luminance: Double {
        func linear(_ c: Double) -> Double {
            c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }
}

final class LightCanvas: NSView {
    var onTemperatureChange: ((Double) -> Void)?
    var onBrightnessChange: ((Double) -> Void)?
    var onToggleFill: (() -> Void)?
    var onToggleControls: (() -> Void)?
    var onClose: (() -> Void)?
    var temperature = Temperature.neutral { didSet { updateTemperature() } }
    var brightness = Brightness.full { didSet { updateBrightness() } }
    var lightColor: WhiteLightCore.RGBColor { brightness.applying(to: temperature.rgb) }
    var fillsScreen = true { didSet { updateWindowButton() } }
    var controlsHidden = false {
        didSet {
            for view in subviews { view.isHidden = controlsHidden }
            if controlsHidden { NSCursor.setHiddenUntilMouseMoves(true) }
            needsDisplay = true
        }
    }
    let panel = ControlPanel()
    let slider = NSSlider(value: 0.5, minValue: 0, maxValue: 1, target: nil, action: nil)
    let brightnessSlider = NSSlider(value: 1, minValue: 0, maxValue: 1, target: nil, action: nil)
    private let brand = NSTextField(labelWithString: "Whitescreen")
    private let brandIcon = NSImageView()
    private let fillButton = QuietButton(title: "Restore window", symbol: "arrow.down.right.and.arrow.up.left")
    private let closeButton = QuietButton(title: "", symbol: "xmark")
    private let heading = NSTextField(labelWithString: "LIGHT TEMPERATURE")
    private let reading = NSTextField(labelWithString: "6,500 K")
    private let divider = NSBox()
    private let brightnessHeading = NSTextField(labelWithString: "BRIGHTNESS")
    private let brightnessReading = NSTextField(labelWithString: "100%")
    private let hideButton = QuietButton(title: "Hide controls", symbol: "eye.slash")
    private let hint = NSTextField(labelWithString: "← →  Temperature     ·     ↑ ↓  Brightness     ·     H  Hide     ·     Esc  Restore")
    private var presets: [PresetButton] = []

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    override init(frame: NSRect) {
        super.init(frame: frame)
        appearance = NSAppearance(named: .aqua)
        brand.font = .systemFont(ofSize: 15, weight: .semibold)
        brand.textColor = ink
        brandIcon.image = NSImage(systemSymbolName: "sun.max", accessibilityDescription: nil)
        brandIcon.contentTintColor = ink
        for label in [heading, brightnessHeading] {
            label.font = .systemFont(ofSize: 10, weight: .semibold)
            label.textColor = mutedInk
        }
        for label in [reading, brightnessReading] {
            label.font = .monospacedDigitSystemFont(ofSize: 13, weight: .medium)
            label.textColor = ink
            label.alignment = .right
        }
        divider.boxType = .separator
        hint.font = .systemFont(ofSize: 10)
        hint.textColor = mutedInk
        hint.alignment = .center
        fillButton.target = self
        fillButton.action = #selector(fillClicked)
        closeButton.target = self
        closeButton.action = #selector(closeClicked)
        closeButton.toolTip = "Quit Whitescreen (⌘Q)"
        closeButton.setAccessibilityLabel("Quit Whitescreen")
        hideButton.target = self
        hideButton.action = #selector(hideClicked)
        hideButton.toolTip = "Hide controls (H). Press H or click anywhere to show them."
        for control in [slider, brightnessSlider] {
            control.cell = LightSliderCell()
            control.minValue = 0
            control.maxValue = 1
            control.isContinuous = true
            control.target = self
            control.focusRingType = .exterior
        }
        slider.action = #selector(sliderChanged)
        slider.setAccessibilityLabel("Light temperature")
        slider.setAccessibilityHelp("Use the left and right arrow keys to adjust the temperature.")
        brightnessSlider.action = #selector(brightnessChanged)
        brightnessSlider.setAccessibilityLabel("Brightness")
        brightnessSlider.setAccessibilityHelp("Use the up and down arrow keys to adjust the light in this window.")
        brightnessSlider.toolTip = "Adjust the light in Whitescreen (↑ / ↓). Hold Shift for larger steps."
        for child in [brandIcon, brand, fillButton, closeButton, panel, hideButton, hint] { addSubview(child) }
        for child in [heading, reading, slider, divider, brightnessHeading, brightnessReading, brightnessSlider] { panel.addSubview(child) }
        for (index, name) in ["Cool", "Neutral", "Nightlight"].enumerated() {
            let button = PresetButton(title: name, target: self, action: #selector(presetClicked(_:)))
            button.tag = index
            button.toolTip = "\(name) (\(index + 1))"
            panel.addSubview(button)
            presets.append(button)
        }
        updateTemperature()
        updateBrightness()
        updateWindowButton()
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layout() {
        super.layout()
        let margin: CGFloat = bounds.width < 700 ? 24 : 38
        let top: CGFloat = fillsScreen ? 38 + (window?.screen?.safeAreaInsets.top ?? 0) : 24
        brandIcon.frame = NSRect(x: margin, y: top + 3, width: 20, height: 20)
        brand.frame = NSRect(x: margin + 30, y: top + 3, width: 130, height: 24)
        closeButton.frame = NSRect(x: bounds.width - margin - 30, y: top - 1, width: 30, height: 30)
        fillButton.frame = NSRect(x: closeButton.frame.minX - 159, y: top - 1, width: 147, height: 30)
        let panelWidth = min(540, bounds.width - 48)
        panel.frame = NSRect(x: (bounds.width - panelWidth) / 2, y: bounds.height - 292, width: panelWidth, height: 196)
        heading.frame = NSRect(x: 24, y: 20, width: 210, height: 18)
        reading.frame = NSRect(x: panelWidth - 132, y: 18, width: 108, height: 20)
        slider.frame = NSRect(x: 20, y: 39, width: panelWidth - 40, height: 34)
        let buttonWidth: CGFloat = 96
        for (index, button) in presets.enumerated() {
            let x = index == 0 ? 16 : (index == 1 ? (panelWidth - buttonWidth) / 2 : panelWidth - buttonWidth - 16)
            button.frame = NSRect(x: x, y: 75, width: buttonWidth, height: 28)
        }
        divider.frame = NSRect(x: 24, y: 115, width: panelWidth - 48, height: 1)
        brightnessHeading.frame = heading.frame.offsetBy(dx: 0, dy: 112)
        brightnessReading.frame = reading.frame.offsetBy(dx: 0, dy: 112)
        brightnessSlider.frame = slider.frame.offsetBy(dx: 0, dy: 112)
        hideButton.frame = NSRect(x: bounds.midX - 66, y: panel.frame.maxY + 16, width: 132, height: 28)
        hint.frame = NSRect(x: 20, y: bounds.height - 29, width: bounds.width - 40, height: 16)
    }

    override func draw(_ dirtyRect: NSRect) {
        lightColor.nsColor.setFill()
        bounds.fill()
    }

    override func mouseDown(with event: NSEvent) {
        if controlsHidden { onToggleControls?(); return }
        window?.makeFirstResponder(self)
        if !fillsScreen, convert(event.locationInWindow, from: nil).y < 80 {
            window?.performDrag(with: event)
        }
    }

    func setTemperature(_ value: Temperature) {
        temperature = value
        onTemperatureChange?(value.position)
    }

    func setBrightness(_ value: Brightness) {
        brightness = value
        onBrightnessChange?(value.level)
    }

    private func updateTemperature() {
        slider.doubleValue = temperature.position
        reading.stringValue = "\(temperature.kelvin.formatted()) K"
        slider.setAccessibilityValueDescription("\(temperature.descriptor), approximately \(temperature.kelvin) kelvin")
        for button in presets {
            button.isSelected = abs(temperature.position - Double(button.tag) / 2) < 0.001
        }
        (brightnessSlider.cell as? LightSliderCell)?.brightEnd = temperature.rgb.nsColor
        brightnessSlider.needsDisplay = true
        updateLight()
    }

    private func updateBrightness() {
        brightnessSlider.doubleValue = brightness.level
        brightnessReading.stringValue = "\(Int((brightness.level * 100).rounded()))%"
        brightnessSlider.setAccessibilityValueDescription(brightnessReading.stringValue)
        updateLight()
    }

    private func updateLight() {
        let luminance = lightColor.luminance
        let dark = luminance < 0.18
        let foreground: NSColor = dark ? .white : (luminance < 0.32 ? .black : ink)
        let secondary = luminance > 0.85 ? mutedInk : foreground
        brand.textColor = foreground
        brandIcon.contentTintColor = foreground
        hint.textColor = secondary
        for button in [fillButton, closeButton, hideButton] { button.contentTintColor = secondary }
        if panel.isDark != dark {
            panel.isDark = dark
            for label in [heading, brightnessHeading] { label.textColor = dark ? .lightGray : mutedInk }
            for label in [reading, brightnessReading] { label.textColor = dark ? .white : ink }
            for button in presets { button.isDark = dark }
        }
        needsDisplay = true
    }

    private func updateWindowButton() {
        fillButton.title = fillsScreen ? "Restore window" : "Fill screen"
        fillButton.image = NSImage(systemSymbolName: fillsScreen ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right", accessibilityDescription: nil)
        fillButton.toolTip = fillsScreen ? "Restore window (Esc or F)" : "Fill this display without a separate desktop (F)"
        needsLayout = true
    }

    @objc private func sliderChanged() { setTemperature(Temperature(position: slider.doubleValue)) }
    @objc private func brightnessChanged() {
        let percent = (brightnessSlider.doubleValue * 100).rounded()
        setBrightness(Brightness(level: percent / 100))
    }
    @objc private func presetClicked(_ sender: NSButton) { setTemperature(Temperature(position: Double(sender.tag) / 2)) }
    @objc private func fillClicked() { onToggleFill?() }
    @objc private func hideClicked() { onToggleControls?() }
    @objc private func closeClicked() { onClose?() }
}

final class ControlPanel: NSView {
    override var isFlipped: Bool { true }
    var isDark = false {
        didSet { updateAppearance() }
    }
    private func updateAppearance() {
        appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
        let surface = isDark ? NSColor(white: 0.12, alpha: 0.96) : NSColor.white.withAlphaComponent(0.9)
        layer?.backgroundColor = surface.cgColor
        layer?.borderColor = (isDark ? NSColor.white : .black).withAlphaComponent(isDark ? 0.15 : 0.075).cgColor
    }
    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.cornerRadius = 20
        layer?.borderWidth = 1
        updateAppearance()
        shadow = NSShadow()
        shadow?.shadowColor = NSColor.black.withAlphaComponent(0.09)
        shadow?.shadowBlurRadius = 24
        shadow?.shadowOffset = NSSize(width: 0, height: -8)
        setAccessibilityElement(false)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

final class QuietButton: NSButton {
    init(title: String, symbol: String) {
        super.init(frame: .zero)
        self.title = title
        image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        imagePosition = title.isEmpty ? .imageOnly : .imageLeading
        imageScaling = .scaleProportionallyDown
        font = .systemFont(ofSize: 11, weight: .medium)
        contentTintColor = mutedInk
        isBordered = false
        bezelStyle = .inline
        focusRingType = .exterior
        setButtonType(.momentaryPushIn)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

final class PresetButton: NSButton {
    var isDark = false { didSet { needsDisplay = true } }
    var isSelected = false { didSet { needsDisplay = true; setAccessibilityValue(isSelected ? "Selected" : "") } }
    override init(frame: NSRect) {
        super.init(frame: frame)
        isBordered = false
        setButtonType(.momentaryPushIn)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override func draw(_ dirtyRect: NSRect) {
        if isSelected || isHighlighted {
            let selection = isDark ? NSColor.white : .black
            selection.withAlphaComponent(isHighlighted ? 0.18 : (isDark ? 0.11 : 0.055)).setFill()
            NSBezierPath(roundedRect: bounds, xRadius: 8, yRadius: 8).fill()
        }
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 11, weight: isSelected ? .semibold : .regular),
            .foregroundColor: isDark ? (isSelected ? NSColor.white : .lightGray) : (isSelected ? ink : mutedInk)
        ]
        let size = (title as NSString).size(withAttributes: attributes)
        (title as NSString).draw(at: NSPoint(x: (bounds.width - size.width) / 2, y: (bounds.height - size.height) / 2), withAttributes: attributes)
    }
}

final class LightSliderCell: NSSliderCell {
    // The brightness track previews the current tint from black to full intensity.
    var brightEnd: NSColor?
    override func barRect(flipped: Bool) -> NSRect {
        let rect = super.barRect(flipped: flipped)
        return NSRect(x: rect.minX, y: rect.midY - 5, width: rect.width, height: 10)
    }
    override func drawBar(inside rect: NSRect, flipped: Bool) {
        let path = NSBezierPath(roundedRect: rect, xRadius: 5, yRadius: 5)
        let gradient: NSGradient?
        if let brightEnd {
            gradient = NSGradient(starting: .black, ending: brightEnd)
        } else {
            gradient = NSGradient(colorsAndLocations:
                (Temperature.cool.rgb.nsColor, 0), (NSColor.white, 0.5), (Temperature.nightlight.rgb.nsColor, 1))
        }
        gradient?.draw(in: path, angle: 0)
        NSColor.labelColor.withAlphaComponent(0.12).setStroke()
        path.lineWidth = 0.7
        path.stroke()
    }
    override func knobRect(flipped: Bool) -> NSRect {
        let track = barRect(flipped: flipped)
        let center = track.minX + 11 + CGFloat((doubleValue - minValue) / (maxValue - minValue)) * (track.width - 22)
        return NSRect(x: center - 11, y: track.midY - 11, width: 22, height: 22)
    }
    override func drawKnob(_ knobRect: NSRect) {
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.2)
        shadow.shadowBlurRadius = 4
        shadow.shadowOffset = NSSize(width: 0, height: -1)
        shadow.set()
        let knob = NSBezierPath(ovalIn: knobRect)
        NSColor.white.setFill()
        knob.fill()
        NSGraphicsContext.restoreGraphicsState()
        NSColor.black.withAlphaComponent(0.12).setStroke()
        knob.lineWidth = 0.7
        knob.stroke()
    }
}
