// Writes sample photos as JPEGs with real dates and locations, ready for the simulator's photo library:
//   swift run seed-photos <folder> [photos-per-year]
//   xcrun simctl addmedia booted <folder>/*.jpg
import Foundation
import ImageIO
import PhotoPlanetariumCore
import PhotoPlanetariumSamples
import UniformTypeIdentifiers

guard CommandLine.arguments.count >= 2 else {
    print("usage: seed-photos <folder> [photos-per-year]")
    exit(64)
}
let folder = URL(filePath: CommandLine.arguments[1], directoryHint: .isDirectory)
let perYear = CommandLine.arguments.count > 2 ? Int(CommandLine.arguments[2]) ?? 25 : 25
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

let stamp = DateFormatter()
stamp.locale = Locale(identifier: "en_US_POSIX")
stamp.timeZone = .gmt
stamp.dateFormat = "yyyy:MM:dd HH:mm:ss"

let samples = SampleLibrary.samples(perYear: Array(repeating: perYear, count: 12))
for sample in samples {
    guard let image = ScenePainter.image(for: sample, longSide: 1600),
          let file = CGImageDestinationCreateWithURL(folder.appending(path: "\(sample.item.id).jpg") as CFURL, UTType.jpeg.identifier as CFString, 1, nil)
    else { continue }
    let when = stamp.string(from: sample.item.date), spot = sample.item.coordinate!
    let details: [CFString: Any] = [
        kCGImageDestinationLossyCompressionQuality: 0.8,
        kCGImagePropertyExifDictionary: [kCGImagePropertyExifDateTimeOriginal: when, kCGImagePropertyExifDateTimeDigitized: when, kCGImagePropertyExifOffsetTimeOriginal: "+00:00"],
        kCGImagePropertyTIFFDictionary: [kCGImagePropertyTIFFDateTime: when],
        kCGImagePropertyGPSDictionary: [
            kCGImagePropertyGPSLatitude: abs(spot.latitude), kCGImagePropertyGPSLatitudeRef: spot.latitude >= 0 ? "N" : "S",
            kCGImagePropertyGPSLongitude: abs(spot.longitude), kCGImagePropertyGPSLongitudeRef: spot.longitude >= 0 ? "E" : "W",
        ],
    ]
    CGImageDestinationAddImage(file, image, details as CFDictionary)
    CGImageDestinationFinalize(file)
}
print("Wrote \(samples.count) photos to \(folder.path())")
