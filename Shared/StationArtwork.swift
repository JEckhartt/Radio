import RadioCore
import SwiftUI
import UIKit

/// Tegels en logo's als UIImage, voor vergrendelscherm, CarPlay en de widget.
@MainActor
enum StationArtwork {
    private static let cache = NSCache<NSString, UIImage>()

    /// Bewaart logo's op schijf, zodat ze meteen verschijnen en ook zonder netwerk blijven staan.
    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.default
        configuration.urlCache = URLCache(memoryCapacity: 4 << 20, diskCapacity: 60 << 20,
                                          directory: .cachesDirectory.appending(path: "logos"))
        configuration.requestCachePolicy = .returnCacheDataElseLoad
        configuration.timeoutIntervalForRequest = 15
        return URLSession(configuration: configuration)
    }()

    static func cachedLogo(for station: Station) -> UIImage? {
        station.artworkURL.flatMap { cache.object(forKey: $0.absoluteString as NSString) }
    }

    /// Nil als er geen bruikbaar logo is; dan blijft de gekleurde tegel staan.
    static func logo(for station: Station) async -> UIImage? {
        guard let url = station.artworkURL else { return nil }
        let key = url.absoluteString as NSString
        if let hit = cache.object(forKey: key) { return hit }
        guard let (data, response) = try? await session.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let image = await UIImage(data: data)?.byPreparingThumbnail(ofSize: fitting(data)),
              image.size.width >= 32 else { return nil }
        cache.setObject(image, forKey: key)
        return image
    }

    static func tile(for station: Station, side: CGFloat) -> UIImage {
        let renderer = ImageRenderer(content: MonogramTile(station: station).frame(width: side, height: side))
        return renderer.uiImage ?? UIImage()
    }

    /// Vierkante logo's zijn app-iconen of covers en mogen de tegel vullen; de rest krijgt lucht rondom.
    static func margin(for image: UIImage) -> CGFloat {
        let ratio = image.size.width / max(image.size.height, 1)
        return (0.95...1.05).contains(ratio) ? 0 : 0.07
    }

    static func framed(_ image: UIImage, side: CGFloat) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(x: 0, y: 0, width: side, height: side))
            let scale = side * (1 - 2 * margin(for: image)) / max(image.size.width, image.size.height)
            let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
            image.draw(in: CGRect(x: (side - size.width) / 2, y: (side - size.height) / 2, width: size.width, height: size.height))
        }
    }

    static func accent(of image: UIImage) -> Accent {
        let side = 40
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        pixels.withUnsafeMutableBytes { buffer in
            guard let cgImage = image.cgImage,
                  let context = CGContext(data: buffer.baseAddress, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                                          space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: side, height: side))
        }
        return Accent(rgba: pixels)
    }

    private static func fitting(_ data: Data) -> CGSize {
        guard let size = UIImage(data: data)?.size, size.width > 0, size.height > 0 else { return CGSize(width: 1, height: 1) }
        let scale = min(1, 600 / max(size.width, size.height))
        return CGSize(width: size.width * scale, height: size.height * scale)
    }
}

extension Accent {
    var gradient: LinearGradient {
        LinearGradient(stops: [.init(color: color(0.28), location: 0), .init(color: color(0.13), location: 0.55),
                               .init(color: color(0.04), location: 1)], startPoint: .top, endPoint: .bottom)
    }

    private func color(_ limit: Double) -> Color {
        let shade = darkened(to: limit)
        return Color(red: shade.red, green: shade.green, blue: shade.blue)
    }
}

extension Station {
    var tint: Color {
        if let color, let value = UInt32(color, radix: 16) {
            return Color(red: Double(value >> 16 & 0xFF) / 255, green: Double(value >> 8 & 0xFF) / 255, blue: Double(value & 0xFF) / 255)
        }
        // Vaste kleur per zender; hashValue verschilt bij elke start van de app.
        let hash = id.unicodeScalars.reduce(UInt32(5381)) { ($0 &* 33) ^ $1.value }
        return Color(hue: Double(hash % 360) / 360, saturation: 0.55, brightness: 0.55)
    }
}

struct MonogramTile: View {
    let station: Station

    var body: some View {
        GeometryReader { geometry in
            Text(station.monogram)
                .font(.system(size: geometry.size.width * 0.42, weight: .heavy, design: .rounded))
                .minimumScaleFactor(0.4)
                .lineLimit(1)
                .foregroundStyle(.white)
                .padding(geometry.size.width * 0.1)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(station.tint.gradient)
    }
}

struct StationTile: View {
    let station: Station
    let side: CGFloat
    @State private var logo: UIImage?

    var body: some View {
        ZStack {
            if let logo {
                Color.white
                Image(uiImage: logo).resizable().scaledToFit().padding(side * StationArtwork.margin(for: logo))
            } else {
                MonogramTile(station: station)
            }
        }
        .frame(width: side, height: side)
        .clipShape(.rect(cornerRadius: 6 + side * 0.05, style: .continuous))
        .accessibilityHidden(true)
        .task(id: station.id) {
            logo = StationArtwork.cachedLogo(for: station)
            if logo == nil { logo = await StationArtwork.logo(for: station) }
        }
    }
}
