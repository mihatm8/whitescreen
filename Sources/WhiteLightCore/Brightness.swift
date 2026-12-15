/// Display-relative brightness applied uniformly to an sRGB tint.
///
/// Scaling sRGB components gives a comfortable visual slider: neutral white at
/// half brightness is sRGB gray `0.5`. This changes the app's color, not the
/// display's hardware brightness setting.
public struct Brightness: Equatable, Sendable {
    public static let full = Brightness(level: 1)

    /// The normalized brightness, from black `0` to the original tint `1`.
    public let level: Double

    /// Invalid persisted values fall back to full brightness; infinities clamp.
    public init(level: Double) {
        self.level = level.isNaN ? 1 : min(max(level, 0), 1)
    }

    public func applying(to color: RGBColor) -> RGBColor {
        if level == 1 { return color }
        if level == 0 { return RGBColor(red: 0, green: 0, blue: 0) }
        return RGBColor(
            red: color.red * level,
            green: color.green * level,
            blue: color.blue * level
        )
    }
}
