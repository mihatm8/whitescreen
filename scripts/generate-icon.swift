import AppKit

guard CommandLine.arguments.count == 2 else {
    fatalError("Usage: swift scripts/generate-icon.swift <output.png>")
}

let size = NSSize(width: 1024, height: 1024)
let image = NSImage(size: size)
image.lockFocus()

let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
NSGraphicsContext.saveGraphicsState()
let shadow = NSShadow()
shadow.shadowColor = NSColor.black.withAlphaComponent(0.14)
shadow.shadowBlurRadius = 38
shadow.shadowOffset = NSSize(width: 0, height: -16)
shadow.set()
NSColor.white.setFill()
tile.fill()
NSGraphicsContext.restoreGraphicsState()

let gradient = NSGradient(colorsAndLocations:
    (NSColor(srgbRed: 0.74, green: 0.83, blue: 1, alpha: 1), 0),
    (NSColor(srgbRed: 0.97, green: 0.98, blue: 1, alpha: 1), 0.45),
    (NSColor(srgbRed: 1, green: 0.89, blue: 0.67, alpha: 1), 0.76),
    (NSColor(srgbRed: 1, green: 0.68, blue: 0.36, alpha: 1), 1)
)!
gradient.draw(in: tile, angle: -30)

NSColor.white.withAlphaComponent(0.7).setStroke()
tile.lineWidth = 3
tile.stroke()

let cardRect = NSRect(x: 230, y: 264, width: 564, height: 162)
let card = NSBezierPath(roundedRect: cardRect, xRadius: 62, yRadius: 62)
NSGraphicsContext.saveGraphicsState()
let cardShadow = NSShadow()
cardShadow.shadowColor = NSColor(srgbRed: 0.4, green: 0.35, blue: 0.25, alpha: 0.12)
cardShadow.shadowBlurRadius = 28
cardShadow.shadowOffset = NSSize(width: 0, height: -10)
cardShadow.set()
NSColor.white.withAlphaComponent(0.83).setFill()
card.fill()
NSGraphicsContext.restoreGraphicsState()
NSColor.white.withAlphaComponent(0.9).setStroke()
card.lineWidth = 2
card.stroke()

let track = NSBezierPath(roundedRect: NSRect(x: 282, y: 331, width: 460, height: 28), xRadius: 14, yRadius: 14)
gradient.draw(in: track, angle: 0)
NSColor(srgbRed: 0.42, green: 0.42, blue: 0.44, alpha: 0.15).setStroke()
track.lineWidth = 1
track.stroke()

NSGraphicsContext.saveGraphicsState()
let knobShadow = NSShadow()
knobShadow.shadowColor = NSColor.black.withAlphaComponent(0.18)
knobShadow.shadowBlurRadius = 12
knobShadow.shadowOffset = NSSize(width: 0, height: -3)
knobShadow.set()
NSColor.white.setFill()
NSBezierPath(ovalIn: NSRect(x: 475, y: 307, width: 76, height: 76)).fill()
NSGraphicsContext.restoreGraphicsState()

image.unlockFocus()
guard let tiff = image.tiffRepresentation,
      let bitmap = NSBitmapImageRep(data: tiff),
      let png = bitmap.representation(using: .png, properties: [:]) else {
    fatalError("Could not render app icon")
}
try png.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
