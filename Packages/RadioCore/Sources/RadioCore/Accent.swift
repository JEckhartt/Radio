import Foundation

/// De opvallendste kleur van een logo, voor de achtergrond van de speler.
public struct Accent: Hashable, Sendable {
    public let red, green, blue: Double

    public init(red: Double, green: Double, blue: Double) {
        (self.red, self.green, self.blue) = (red, green, blue)
    }

    static let neutral = Accent(red: 0.3, green: 0.31, blue: 0.35)

    /// `rgba`: vier bytes per pixel. Wit, zwart en grijs tellen niet mee.
    public init(rgba: [UInt8]) {
        var bins = Array(repeating: (weight: 0.0, red: 0.0, green: 0.0, blue: 0.0), count: 18)
        let count = rgba.count / 4
        for index in 0..<count {
            let red = Double(rgba[index * 4]) / 255, green = Double(rgba[index * 4 + 1]) / 255, blue = Double(rgba[index * 4 + 2]) / 255
            let high = max(red, green, blue), range = high - min(red, green, blue)
            guard high > 0.2, range / high > 0.12 else { continue }
            var hue = high == red ? (green - blue) / range : high == green ? 2 + (blue - red) / range : 4 + (red - green) / range
            if hue < 0 { hue += 6 }
            let bin = Int(hue * 3) % 18, weight = range
            bins[bin].weight += weight
            bins[bin].red += red * weight
            bins[bin].green += green * weight
            bins[bin].blue += blue * weight
        }
        guard let best = bins.max(by: { $0.weight < $1.weight }), best.weight > Double(count) * 0.01 else {
            self = .neutral
            return
        }
        // Pastel wordt na verdonkeren vaal, dus de kleur eerst wat verzadigen.
        let color = [best.red, best.green, best.blue].map { $0 / best.weight }
        let high = color.max()!, saturation = 1 - color.min()! / high
        let boost = min(1, saturation * 1.05 + 0.15) / saturation
        let vivid = color.map { max(0, high - (high - $0) * boost) }
        self.init(red: vivid[0], green: vivid[1], blue: vivid[2])
    }

    public var luminance: Double {
        func linear(_ value: Double) -> Double { value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }

    /// Donkerder tot de helderheid onder de grens zit; onder 0,18 haalt witte tekst contrast 4,5.
    public func darkened(to limit: Double) -> Accent {
        var factor = 1.0
        var result = self
        while result.luminance > limit {
            factor -= 0.02
            result = Accent(red: red * factor, green: green * factor, blue: blue * factor)
        }
        return result
    }
}
