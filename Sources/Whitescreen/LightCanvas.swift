import AppKit
import WhiteLightCore

private let ink = NSColor(srgbRed: 0.17, green: 0.19, blue: 0.22, alpha: 1)
private let mutedInk = NSColor(srgbRed: 0.43, green: 0.45, blue: 0.48, alpha: 1)

extension WhiteLightCore.RGBColor {
    var nsColor: NSColor { NSColor(srgbRed: red, green: green, blue: blue, alpha: 1) }
}

final class LightCanvas: NSView {
    var onTemperatureChange: ((Double) -> Void)?
    var onToggleFill: (() -> Void)?
    var onToggleControls: (() -> Void)?
    var onClose: (() -> Void)?
    var temperature = Temperature.neutral { didSet { updateTemperature() } }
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
    private let brand = NSTextField(labelWithString: "Whitescreen")
    private let brandIcon = NSImageView()
    private let fillButton = QuietButton(title: "Restore window", symbol: "arrow.down.right.and.arrow.up.left")
    private let closeButton = QuietButton(title: "", symbol: "xmark")
    private let heading = NSTextField(labelWithString: "LIGHT TEMPERATURE")
    private let reading = NSTextField(labelWithString: "6,500 K")
    private let descriptionLabel = NSTextField(labelWithString: "A little light. Just right.")
    private let hideButton = QuietButton(title: "Hide controls", symbol: "eye.slash")
    private let hint = NSTextField(labelWithString: "H to hide  ·  F to fill screen  ·  Esc to restore")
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
        heading.font = .systemFont(ofSize: 10, weight: .semibold)
        heading.textColor = mutedInk
        reading.font = .monospacedDigitSystemFont(ofSize: 13, weight: .medium)
        reading.textColor = ink
        reading.alignment = .right
        descriptionLabel.font = .systemFont(ofSize: 12)
        descriptionLabel.textColor = mutedInk
        descriptionLabel.alignment = .center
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
        slider.cell = TemperatureSliderCell()
        slider.minValue = 0
        slider.maxValue = 1
        slider.doubleValue = 0.5
        slider.isContinuous = true
        slider.target = self
        slider.action = #selector(sliderChanged)
        slider.focusRingType = .exterior
        slider.setAccessibilityLabel("Light temperature")
        slider.setAccessibilityHelp("Move left for cool white or right for a warm nightlight. Arrow keys adjust the temperature.")
        for child in [brandIcon, brand, fillButton, closeButton, descriptionLabel, panel, hideButton, hint] { addSubview(child) }
        for child in [heading, reading, slider] { panel.addSubview(child) }
        for (index, name) in ["Cool", "Neutral", "Nightlight"].enumerated() {
            let button = PresetButton(title: name, target: self, action: #selector(presetClicked(_:)))
            button.tag = index
            button.toolTip = "\(name) (\(index + 1))"
            panel.addSubview(button)
            presets.append(button)
        }
        updateTemperature()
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
        panel.frame = NSRect(x: (bounds.width - panelWidth) / 2, y: bounds.height - 240, width: panelWidth, height: 144)
        descriptionLabel.frame = NSRect(x: panel.frame.minX, y: panel.frame.minY - 34, width: panelWidth, height: 20)
        heading.frame = NSRect(x: 24, y: 23, width: 210, height: 18)
        reading.frame = NSRect(x: panelWidth - 132, y: 21, width: 108, height: 20)
        slider.frame = NSRect(x: 20, y: 52, width: panelWidth - 40, height: 34)
        let buttonWidth: CGFloat = 96
        for (index, button) in presets.enumerated() {
            let x = index == 0 ? 16 : (index == 1 ? (panelWidth - buttonWidth) / 2 : panelWidth - buttonWidth - 16)
            button.frame = NSRect(x: x, y: 96, width: buttonWidth, height: 28)
        }
        hideButton.frame = NSRect(x: bounds.midX - 66, y: panel.frame.maxY + 16, width: 132, height: 28)
        hint.frame = NSRect(x: 20, y: bounds.height - 29, width: bounds.width - 40, height: 16)
    }

    override func draw(_ dirtyRect: NSRect) {
        temperature.rgb.nsColor.setFill()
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

    private func updateTemperature() {
        slider.doubleValue = temperature.position
        reading.stringValue = "\(temperature.kelvin.formatted()) K"
        slider.setAccessibilityValueDescription("\(temperature.descriptor), approximately \(temperature.kelvin) kelvin")
        for button in presets {
            button.isSelected = abs(temperature.position - Double(button.tag) / 2) < 0.001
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
    @objc private func presetClicked(_ sender: NSButton) { setTemperature(Temperature(position: Double(sender.tag) / 2)) }
    @objc private func fillClicked() { onToggleFill?() }
    @objc private func hideClicked() { onToggleControls?() }
    @objc private func closeClicked() { onClose?() }
}

final class ControlPanel: NSView {
    override var isFlipped: Bool { true }
    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = NSColor.white.withAlphaComponent(0.9).cgColor
        layer?.cornerRadius = 20
        layer?.borderWidth = 1
        layer?.borderColor = NSColor.black.withAlphaComponent(0.075).cgColor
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
    var isSelected = false { didSet { needsDisplay = true; setAccessibilityValue(isSelected ? "Selected" : "") } }
    override init(frame: NSRect) {
        super.init(frame: frame)
        isBordered = false
        setButtonType(.momentaryPushIn)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override func draw(_ dirtyRect: NSRect) {
        if isSelected || isHighlighted {
            NSColor.black.withAlphaComponent(isHighlighted ? 0.09 : 0.055).setFill()
            NSBezierPath(roundedRect: bounds, xRadius: 8, yRadius: 8).fill()
        }
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 11, weight: isSelected ? .semibold : .regular),
            .foregroundColor: isSelected ? ink : mutedInk
        ]
        let size = (title as NSString).size(withAttributes: attributes)
        (title as NSString).draw(at: NSPoint(x: (bounds.width - size.width) / 2, y: (bounds.height - size.height) / 2), withAttributes: attributes)
    }
}

final class TemperatureSliderCell: NSSliderCell {
    override func barRect(flipped: Bool) -> NSRect {
        let rect = super.barRect(flipped: flipped)
        return NSRect(x: rect.minX, y: rect.midY - 5, width: rect.width, height: 10)
    }
    override func drawBar(inside rect: NSRect, flipped: Bool) {
        let path = NSBezierPath(roundedRect: rect, xRadius: 5, yRadius: 5)
        let gradient = NSGradient(colorsAndLocations:
            (Temperature.cool.rgb.nsColor, 0), (NSColor.white, 0.5), (Temperature.nightlight.rgb.nsColor, 1))!
        gradient.draw(in: path, angle: 0)
        NSColor.black.withAlphaComponent(0.08).setStroke()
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
