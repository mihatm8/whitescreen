import Testing
@testable import WhiteLightCore

struct TemperatureTests {
    @Test func presetsAndNeutralWhite() {
        #expect(Temperature.cool.position == 0)
        #expect(Temperature.cool.kelvin == 9_000)
        #expect(Temperature.neutral.position == 0.5)
        #expect(Temperature.neutral.kelvin == 6_500)
        #expect(Temperature.neutral.rgb == RGBColor(red: 1, green: 1, blue: 1))
        #expect(Temperature.nightlight.position == 1)
        #expect(Temperature.nightlight.kelvin == 1_800)
        #expect(Temperature.cool.descriptor == "Cool white")
        #expect(Temperature.neutral.descriptor == "Neutral white")
        #expect(Temperature.nightlight.descriptor == "Nightlight")
    }

    @Test func outOfRangeAndNonfinitePositionsAreSafe() {
        #expect(Temperature(position: -1) == .cool)
        #expect(Temperature(position: 2) == .nightlight)
        #expect(Temperature(position: -.infinity) == .cool)
        #expect(Temperature(position: .infinity) == .nightlight)
        #expect(Temperature(position: .nan) == .neutral)
    }

    @Test func everySliderPositionProducesValidColorAndDecreasingKelvin() {
        var previousKelvin = Int.max
        for step in 0...10_000 {
            let temperature = Temperature(position: Double(step) / 10_000)
            #expect(temperature.kelvin <= previousKelvin)
            #expect((1_800...9_000).contains(temperature.kelvin))
            for channel in [temperature.rgb.red, temperature.rgb.green, temperature.rgb.blue] {
                #expect(channel.isFinite)
                #expect((0...1).contains(channel))
            }
            // At least one channel stays at full intensity across the spectrum.
            #expect(max(temperature.rgb.red, temperature.rgb.green, temperature.rgb.blue) == 1)
            previousKelvin = temperature.kelvin
        }
    }

    @Test func tintRemainsContinuousAroundNeutral() {
        let left = Temperature(position: 0.5 - 0.000_001).rgb
        let right = Temperature(position: 0.5 + 0.000_001).rgb
        #expect(abs(left.red - right.red) <= 0.000_001)
        #expect(abs(left.green - right.green) <= 0.000_001)
        #expect(abs(left.blue - right.blue) <= 0.000_001)
    }

    @Test func spectrumBecomesWarmerWithoutChannelReversals() {
        var previous = Temperature.cool.rgb
        for step in 1...1_000 {
            let current = Temperature(position: Double(step) / 1_000).rgb
            #expect(current.red >= previous.red)
            #expect(current.blue <= previous.blue)
            if step <= 500 {
                #expect(current.green >= previous.green)
            } else {
                #expect(current.green <= previous.green)
            }
            previous = current
        }
        #expect(abs(Temperature.cool.rgb.red - 0.80) <= 0.000_001)
        #expect(abs(Temperature.cool.rgb.green - 0.88) <= 0.000_001)
        #expect(abs(Temperature.nightlight.rgb.green - 0.55) <= 0.000_001)
        #expect(abs(Temperature.nightlight.rgb.blue - 0.22) <= 0.000_001)
    }
}
