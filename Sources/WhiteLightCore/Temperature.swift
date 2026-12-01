/// An sRGB screen color. Components are in the closed range `0...1`.
public struct RGBColor: Equatable, Sendable {
    public let red: Double
    public let green: Double
    public let blue: Double

    public init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }
}

/// A white-light tint, from cool white through pure white to a warm nightlight.
///
/// Kelvin values describe the intended appearance; these screen colors are not
/// calibrated color-temperature measurements. Display settings affect the result.
public struct Temperature: Equatable, Sendable {
    public static let cool = Temperature(position: 0)
    public static let neutral = Temperature(position: 0.5)
    public static let nightlight = Temperature(position: 1)

    /// The normalized slider position: cool `0`, neutral `0.5`, nightlight `1`.
    public let position: Double

    /// Invalid persisted values fall back to neutral; infinities clamp to an end.
    public init(position: Double) {
        self.position = position.isNaN ? 0.5 : min(max(position, 0), 1)
    }

    /// A nominal, rounded Kelvin label for this tint.
    public var kelvin: Int {
        if position <= 0.5 {
            return Int((9_000 - position * 5_000).rounded())
        }
        return Int((6_500 - (position - 0.5) * 9_400).rounded())
    }

    public var descriptor: String {
        switch kelvin {
        case 7_500...: return "Cool white"
        case 5_000..<7_500: return "Neutral white"
        case 2_500..<5_000: return "Warm white"
        default: return "Nightlight"
        }
    }

    /// Smooth interpolation preserves a pure-white center with no abrupt tint jump.
    public var rgb: RGBColor {
        if position <= 0.5 {
            let amount = Self.smoothstep(position * 2)
            return RGBColor(
                red: Self.mix(0.80, 1, amount),
                green: Self.mix(0.88, 1, amount),
                blue: 1
            )
        }

        let amount = Self.smoothstep((position - 0.5) * 2)
        return RGBColor(
            red: 1,
            green: Self.mix(1, 0.55, amount),
            blue: Self.mix(1, 0.22, amount)
        )
    }

    private static func smoothstep(_ value: Double) -> Double {
        value * value * (3 - 2 * value)
    }

    private static func mix(_ start: Double, _ end: Double, _ amount: Double) -> Double {
        start + (end - start) * amount
    }
}
