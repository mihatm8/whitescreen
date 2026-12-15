import Testing
@testable import WhiteLightCore

struct BrightnessTests {
    @Test func outOfRangeAndNonfiniteLevelsAreSafe() {
        #expect(Brightness(level: -1).level == 0)
        #expect(Brightness(level: 2) == .full)
        #expect(Brightness(level: -.infinity).level == 0)
        #expect(Brightness(level: .infinity) == .full)
        #expect(Brightness(level: .nan) == .full)
        #expect(Brightness(level: 0.37).level == 0.37)
    }

    @Test func endpointsPreserveOriginalTintAndProduceExactBlack() {
        let black = RGBColor(red: 0, green: 0, blue: 0)
        for step in 0...100 {
            let tint = Temperature(position: Double(step) / 100).rgb
            #expect(Brightness.full.applying(to: tint) == tint)
            #expect(Brightness(level: 0).applying(to: tint) == black)
        }
        #expect(Brightness.full.applying(to: black) == black)
    }

    @Test func halfBrightnessHasPerceptualMidpointForNeutralWhite() {
        let dimmed = Brightness(level: 0.5).applying(to: Temperature.neutral.rgb)
        #expect(dimmed == RGBColor(red: 0.5, green: 0.5, blue: 0.5))
    }

    @Test func dimmingPreservesTintChannelRatios() {
        for step in 0...100 {
            let tint = Temperature(position: Double(step) / 100).rgb
            for level in [0.01, 0.1, 0.5, 0.9] {
                let dimmed = Brightness(level: level).applying(to: tint)
                #expect(abs(dimmed.red / dimmed.green - tint.red / tint.green) < 0.000_000_001)
                #expect(abs(dimmed.blue / dimmed.green - tint.blue / tint.green) < 0.000_000_001)
                #expect(abs(max(dimmed.red, dimmed.green, dimmed.blue) - level) < 0.000_000_001)
            }
        }
    }

    @Test func brightnessIncreasesSmoothlyWithinValidColorBounds() {
        for temperature in [Temperature.cool, .neutral, .nightlight] {
            var previous = Brightness(level: 0).applying(to: temperature.rgb)
            for step in 1...1_000 {
                let color = Brightness(level: Double(step) / 1_000).applying(to: temperature.rgb)
                for (channel, prior) in zip(
                    [color.red, color.green, color.blue],
                    [previous.red, previous.green, previous.blue]
                ) {
                    #expect(channel.isFinite && (0...1).contains(channel))
                    #expect(channel >= prior)
                    #expect(channel - prior <= 0.001_000_001)
                }
                previous = color
            }
        }
    }
}
