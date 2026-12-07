import Foundation
import ImageIO

extension URL {
    /// The picture here at most `maxPixels` across, whatever size and kind it came as: for Now Playing and the
    /// widgets. YouTube answers a missing picture with a grey placeholder and a 404: not a cover.
    nonisolated func coverImage(maxPixels: Int) async -> CGImage? {
        let options = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                       kCGImageSourceThumbnailMaxPixelSize: maxPixels] as CFDictionary
        guard let (data, response) = try? await URLSession.shared.data(from: self),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let source = CGImageSourceCreateWithData(data as CFData, nil)
        else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options)
    }
}
