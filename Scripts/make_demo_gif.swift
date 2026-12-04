import Foundation
import AVFoundation
import ImageIO
import UniformTypeIdentifiers

let fm = FileManager.default
let root = URL(fileURLWithPath: fm.currentDirectoryPath)
let videoURL = root.appendingPathComponent("assets/demo.mp4")
let gifURL = root.appendingPathComponent("assets/demo.gif")

let asset = AVURLAsset(url: videoURL)
let generator = AVAssetImageGenerator(asset: asset)
generator.maximumSize = CGSize(width: 960, height: 540)
generator.requestedTimeToleranceBefore = .zero
generator.requestedTimeToleranceAfter = .zero
generator.appliesPreferredTrackTransform = true

let frameCount = 75
let durationSeconds = 5.0
let delay = durationSeconds / Double(frameCount)

try? fm.removeItem(at: gifURL)
guard let dest = CGImageDestinationCreateWithURL(
    gifURL as CFURL,
    UTType.gif.identifier as CFString,
    frameCount,
    nil
) else {
    fatalError("Failed to create GIF destination")
}

let fileProps: [CFString: Any] = [
    kCGImagePropertyGIFDictionary: [
        kCGImagePropertyGIFLoopCount: 0
    ]
]
CGImageDestinationSetProperties(dest, fileProps as CFDictionary)

let frameProps: [CFString: Any] = [
    kCGImagePropertyGIFDictionary: [
        kCGImagePropertyGIFUnclampedDelayTime: delay,
        kCGImagePropertyGIFDelayTime: delay
    ]
]

for i in 0..<frameCount {
    let seconds = Double(i) * delay
    let time = CMTime(seconds: seconds, preferredTimescale: 600)
    let cgImage = try generator.copyCGImage(at: time, actualTime: nil)
    CGImageDestinationAddImage(dest, cgImage, frameProps as CFDictionary)
}

if !CGImageDestinationFinalize(dest) {
    fatalError("Failed to finalize GIF")
}

print("Generated \(gifURL.path)")
