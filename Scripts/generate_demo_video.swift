import Cocoa
import AVFoundation
import CoreVideo
import CoreMedia

let width = 1280
let height = 720
let fps: Int32 = 30
let totalFrames = 150 // 5.0 seconds

func easeInOut(_ t: CGFloat) -> CGFloat {
    let clamped = max(0, min(1, t))
    return clamped * clamped * (3 - 2 * clamped)
}

func drawRoundedRect(_ cg: CGContext, rect: CGRect, radius: CGFloat, fill: NSColor, stroke: NSColor? = nil, lineWidth: CGFloat = 1) {
    let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    cg.saveGState()
    cg.addPath(path)
    cg.setFillColor(fill.cgColor)
    cg.fillPath()
    if let stroke = stroke {
        cg.addPath(path)
        cg.setStrokeColor(stroke.cgColor)
        cg.setLineWidth(lineWidth)
        cg.strokePath()
    }
    cg.restoreGState()
}

func drawCrosshair(_ cg: CGContext, at pt: CGPoint, size: CGFloat = 14) {
    cg.saveGState()
    cg.setStrokeColor(NSColor.black.withAlphaComponent(0.8).cgColor)
    cg.setLineWidth(4)
    cg.move(to: CGPoint(x: pt.x - size, y: pt.y))
    cg.addLine(to: CGPoint(x: pt.x + size, y: pt.y))
    cg.move(to: CGPoint(x: pt.x, y: pt.y - size))
    cg.addLine(to: CGPoint(x: pt.x, y: pt.y + size))
    cg.strokePath()

    cg.setStrokeColor(NSColor.white.cgColor)
    cg.setLineWidth(1.8)
    cg.move(to: CGPoint(x: pt.x - size, y: pt.y))
    cg.addLine(to: CGPoint(x: pt.x + size, y: pt.y))
    cg.move(to: CGPoint(x: pt.x, y: pt.y - size))
    cg.addLine(to: CGPoint(x: pt.x, y: pt.y + size))
    cg.strokePath()
    cg.restoreGState()
}

func drawArrowCursor(_ cg: CGContext, at tip: CGPoint) {
    let pts: [CGPoint] = [
        tip,
        CGPoint(x: tip.x + 1, y: tip.y - 22),
        CGPoint(x: tip.x + 6, y: tip.y - 16),
        CGPoint(x: tip.x + 11, y: tip.y - 25),
        CGPoint(x: tip.x + 15, y: tip.y - 23),
        CGPoint(x: tip.x + 10, y: tip.y - 14),
        CGPoint(x: tip.x + 17, y: tip.y - 13)
    ]
    let path = CGMutablePath()
    path.move(to: pts[0])
    for p in pts.dropFirst() { path.addLine(to: p) }
    path.closeSubpath()

    cg.saveGState()
    cg.setLineJoin(.round)
    cg.addPath(path)
    cg.setStrokeColor(NSColor.white.cgColor)
    cg.setLineWidth(3)
    cg.strokePath()
    cg.addPath(path)
    cg.setFillColor(NSColor.black.cgColor)
    cg.fillPath()
    cg.restoreGState()
}

func renderFrame(_ frame: Int, into pixelBuffer: CVPixelBuffer) {
    CVPixelBufferLockBaseAddress(pixelBuffer, [])
    defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, []) }

    guard let baseAddress = CVPixelBufferGetBaseAddress(pixelBuffer) else { return }
    let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
    let cs = CGColorSpaceCreateDeviceRGB()

    guard let cg = CGContext(
        data: baseAddress,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: bytesPerRow,
        space: cs,
        bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
    ) else { return }

    let nsCtx = NSGraphicsContext(cgContext: cg, flipped: false)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = nsCtx

    let W = CGFloat(width)
    let H = CGFloat(height)

    // Dark macOS desktop backdrop
    let bgColors = [
        NSColor(srgbRed: 0.067, green: 0.075, blue: 0.098, alpha: 1).cgColor,
        NSColor(srgbRed: 0.114, green: 0.125, blue: 0.165, alpha: 1).cgColor
    ] as CFArray
    if let grad = CGGradient(colorsSpace: cs, colors: bgColors, locations: [0, 1]) {
        cg.drawLinearGradient(grad, start: CGPoint(x: 0, y: 0), end: CGPoint(x: W, y: H), options: [])
    }

    // Top macOS menu bar
    let menuH: CGFloat = 34
    cg.setFillColor(NSColor.black.withAlphaComponent(0.55).cgColor)
    cg.fill(CGRect(x: 0, y: H - menuH, width: W, height: menuH))

    let menuAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 13, weight: .semibold),
        .foregroundColor: NSColor.white.withAlphaComponent(0.88)
    ]
    ("Finder   File   Edit   View" as NSString).draw(at: NSPoint(x: 22, y: H - 25), withAttributes: menuAttrs)
    ("Fri 21:26" as NSString).draw(at: NSPoint(x: W - 84, y: H - 25), withAttributes: menuAttrs)

    // Recording state timeline
    let isSelecting = (frame >= 18 && frame < 72)
    let isRecording = (frame >= 72 && frame < 126)
    let isSaved = (frame >= 126)

    // SnapRec menu bar status icon
    if isRecording {
        let pillRect = CGRect(x: W - 186, y: H - 28, width: 82, height: 22)
        drawRoundedRect(cg, rect: pillRect, radius: 11, fill: NSColor(srgbRed: 0.95, green: 0.18, blue: 0.15, alpha: 0.28), stroke: NSColor(srgbRed: 0.95, green: 0.18, blue: 0.15, alpha: 0.65), lineWidth: 1)
        let pulse = 0.65 + 0.35 * sin(CGFloat(frame - 72) * 0.25)
        cg.setFillColor(NSColor(srgbRed: 1.0, green: 0.23, blue: 0.19, alpha: pulse).cgColor)
        cg.fillEllipse(in: CGRect(x: pillRect.minX + 8, y: pillRect.minY + 6, width: 10, height: 10))
        let recAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .bold),
            .foregroundColor: NSColor.white
        ]
        ("REC" as NSString).draw(at: NSPoint(x: pillRect.minX + 24, y: pillRect.minY + 3), withAttributes: recAttrs)
    } else {
        let iconRect = CGRect(x: W - 128, y: H - 26, width: 22, height: 16)
        drawRoundedRect(cg, rect: iconRect, radius: 4, fill: .clear, stroke: NSColor.white.withAlphaComponent(0.85), lineWidth: 1.5)
        cg.setFillColor(NSColor.white.withAlphaComponent(0.85).cgColor)
        cg.fillEllipse(in: CGRect(x: iconRect.midX - 3, y: iconRect.midY - 3, width: 6, height: 6))
    }

    // Center demo app window
    let winRect = CGRect(x: 240, y: 110, width: 800, height: 490)
    drawRoundedRect(
        cg,
        rect: winRect,
        radius: 16,
        fill: NSColor(srgbRed: 0.133, green: 0.141, blue: 0.173, alpha: 1),
        stroke: NSColor.white.withAlphaComponent(0.12),
        lineWidth: 1.5
    )

    // Window title bar & traffic lights
    cg.setFillColor(NSColor.white.withAlphaComponent(0.04).cgColor)
    cg.fill(CGRect(x: winRect.minX, y: winRect.maxY - 40, width: winRect.width, height: 40))
    for (idx, col) in [NSColor.systemRed, NSColor.systemYellow, NSColor.systemGreen].enumerated() {
        cg.setFillColor(col.withAlphaComponent(0.85).cgColor)
        cg.fillEllipse(in: CGRect(x: winRect.minX + 18 + CGFloat(idx) * 20, y: winRect.maxY - 26, width: 12, height: 12))
    }
    let winTitleAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 13, weight: .medium),
        .foregroundColor: NSColor(white: 0.65, alpha: 1)
    ]
    ("Workspace — Demo Preview" as NSString).draw(at: NSPoint(x: winRect.midX - 85, y: winRect.maxY - 27), withAttributes: winTitleAttrs)

    // Animated content inside the target recording region
    let contentBars: [(CGFloat, CGFloat, NSColor)] = [
        (0.55, 420, NSColor(srgbRed: 0.36, green: 0.62, blue: 1.0, alpha: 0.30)),
        (0.45, 340, NSColor.white.withAlphaComponent(0.14)),
        (0.35, 460, NSColor.white.withAlphaComponent(0.10)),
        (0.25, 290, NSColor(srgbRed: 0.25, green: 0.85, blue: 0.55, alpha: 0.25))
    ]
    for (idx, bar) in contentBars.enumerated() {
        let shift = isRecording ? sin(CGFloat(frame - 72) * 0.16 + CGFloat(idx)) * 24.0 : 0.0
        let barRect = CGRect(x: winRect.minX + 160 + shift, y: winRect.minY + 120 + CGFloat(3 - idx) * 72, width: bar.1, height: 28)
        drawRoundedRect(cg, rect: barRect, radius: 8, fill: bar.2)
    }

    // Target region coordinates (CoreGraphics bottom-left origin)
    // User drags from top-left (380, 510) to bottom-right (900, 190) -> 520 x 320
    let startPt = CGPoint(x: 380, y: 510)
    let endPt = CGPoint(x: 900, y: 190)

    if frame < 30 {
        let t = easeInOut(CGFloat(frame) / 29.0)
        let cur = CGPoint(x: 280 + (startPt.x - 280) * t, y: 570 + (startPt.y - 570) * t)
        if frame >= 18 {
            drawCrosshair(cg, at: cur)
        } else {
            drawArrowCursor(cg, at: cur)
        }
    } else if isSelecting {
        let t = easeInOut(CGFloat(frame - 30) / 41.0)
        let cur = CGPoint(x: startPt.x + (endPt.x - startPt.x) * t, y: startPt.y + (endPt.y - startPt.y) * t)
        let selRect = CGRect(
            x: min(startPt.x, cur.x),
            y: min(startPt.y, cur.y),
            width: abs(cur.x - startPt.x),
            height: abs(cur.y - startPt.y)
        )

        if selRect.width > 2 && selRect.height > 2 {
            drawRoundedRect(cg, rect: selRect, radius: 1, fill: NSColor.white.withAlphaComponent(0.08), stroke: NSColor.white.withAlphaComponent(0.95), lineWidth: 2)
            let w = Int(round(selRect.width))
            let h = Int(round(selRect.height))
            let dimStr = "\(w) × \(h)" as NSString
            let dimAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .semibold),
                .foregroundColor: NSColor.white
            ]
            let dSz = dimStr.size(withAttributes: dimAttrs)
            let badgeRect = CGRect(x: cur.x + 14, y: cur.y - 34, width: dSz.width + 18, height: 24)
            drawRoundedRect(cg, rect: badgeRect, radius: 6, fill: NSColor.black.withAlphaComponent(0.85))
            dimStr.draw(at: NSPoint(x: badgeRect.minX + 9, y: badgeRect.minY + 4), withAttributes: dimAttrs)
        }
        drawCrosshair(cg, at: cur)
    } else if isRecording {
        // Subtle dashed outline showing active capture region + floating recording timer HUD
        cg.saveGState()
        let activeRect = CGRect(x: startPt.x, y: endPt.y, width: endPt.x - startPt.x, height: startPt.y - endPt.y)
        cg.setStrokeColor(NSColor(srgbRed: 1.0, green: 0.23, blue: 0.19, alpha: 0.55).cgColor)
        cg.setLineWidth(1.5)
        cg.setLineDash(phase: CGFloat(frame) * 0.5, lengths: [6, 5])
        cg.stroke(activeRect)
        cg.restoreGState()

        let elapsedSec = (frame - 72) / 30
        let timerText = String(format: "Recording  00:%02d", elapsedSec)
        let hudRect = CGRect(x: W / 2 - 92, y: 42, width: 184, height: 38)
        drawRoundedRect(cg, rect: hudRect, radius: 19, fill: NSColor.black.withAlphaComponent(0.80), stroke: NSColor(srgbRed: 1.0, green: 0.23, blue: 0.19, alpha: 0.55), lineWidth: 1.2)
        cg.setFillColor(NSColor(srgbRed: 1.0, green: 0.23, blue: 0.19, alpha: 1).cgColor)
        cg.fillEllipse(in: CGRect(x: hudRect.minX + 16, y: hudRect.midY - 5, width: 10, height: 10))
        let tAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 14, weight: .semibold),
            .foregroundColor: NSColor.white
        ]
        (timerText as NSString).draw(at: NSPoint(x: hudRect.minX + 34, y: hudRect.minY + 10), withAttributes: tAttrs)

        drawArrowCursor(cg, at: endPt)
    } else {
        drawArrowCursor(cg, at: endPt)
    }

    // Shortcut HUD: fades in on frames 4..26 and flashes on frames 126..138
    var hudAlpha: CGFloat = 0
    if frame >= 4 && frame < 26 {
        hudAlpha = frame < 10 ? CGFloat(frame - 4) / 6.0 : (frame > 20 ? CGFloat(26 - frame) / 6.0 : 1.0)
    } else if frame >= 126 && frame < 138 {
        hudAlpha = frame < 130 ? CGFloat(frame - 126) / 4.0 : CGFloat(138 - frame) / 8.0
    }
    if hudAlpha > 0.01 {
        let hudRect = CGRect(x: W / 2 - 64, y: H - 104, width: 128, height: 46)
        drawRoundedRect(
            cg,
            rect: hudRect,
            radius: 12,
            fill: NSColor.black.withAlphaComponent(0.82 * hudAlpha),
            stroke: NSColor.white.withAlphaComponent(0.25 * hudAlpha),
            lineWidth: 1.2
        )
        let kAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 21, weight: .bold),
            .foregroundColor: NSColor.white.withAlphaComponent(hudAlpha)
        ]
        let ks = "⌘⇧6" as NSString
        let ksz = ks.size(withAttributes: kAttrs)
        ks.draw(at: NSPoint(x: hudRect.midX - ksz.width / 2, y: hudRect.midY - ksz.height / 2), withAttributes: kAttrs)
    }

    // Saved toast sliding in on frames 128..149
    if isSaved {
        let slideT = easeInOut(CGFloat(frame - 128) / 10.0)
        let toastW: CGFloat = 292
        let toastX = W - 24 - toastW + (1 - slideT) * 340
        let toastRect = CGRect(x: toastX, y: H - 102, width: toastW, height: 50)
        drawRoundedRect(
            cg,
            rect: toastRect,
            radius: 12,
            fill: NSColor(srgbRed: 0.11, green: 0.12, blue: 0.15, alpha: 0.96),
            stroke: NSColor.white.withAlphaComponent(0.18),
            lineWidth: 1.2
        )
        cg.setFillColor(NSColor.systemGreen.cgColor)
        cg.fillEllipse(in: CGRect(x: toastRect.minX + 16, y: toastRect.midY - 6, width: 12, height: 12))
        let sAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 13.5, weight: .semibold),
            .foregroundColor: NSColor.white
        ]
        ("Saved: Screen Recording.mov" as NSString).draw(at: NSPoint(x: toastRect.minX + 38, y: toastRect.midY - 9), withAttributes: sAttrs)
    }

    NSGraphicsContext.restoreGraphicsState()
}

let fm = FileManager.default
let root = URL(fileURLWithPath: fm.currentDirectoryPath)
let outURL = root.appendingPathComponent("assets/demo.mp4")
try? fm.removeItem(at: outURL)

let writer = try AVAssetWriter(outputURL: outURL, fileType: .mp4)
let videoSettings: [String: Any] = [
    AVVideoCodecKey: AVVideoCodecType.h264,
    AVVideoWidthKey: width,
    AVVideoHeightKey: height
]
let input = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
input.expectsMediaDataInRealTime = false

let attrs: [String: Any] = [
    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
    kCVPixelBufferWidthKey as String: width,
    kCVPixelBufferHeightKey as String: height
]
let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: attrs)

writer.add(input)
writer.startWriting()
writer.startSession(atSourceTime: .zero)

for f in 0..<totalFrames {
    while !input.isReadyForMoreMediaData {
        Thread.sleep(forTimeInterval: 0.005)
    }
    guard let pool = adaptor.pixelBufferPool else {
        fatalError("No pixel buffer pool")
    }
    var pb: CVPixelBuffer?
    CVPixelBufferPoolCreatePixelBuffer(nil, pool, &pb)
    guard let pixelBuffer = pb else {
        fatalError("Failed to allocate pixel buffer")
    }
    renderFrame(f, into: pixelBuffer)
    let pts = CMTime(value: CMTimeValue(f), timescale: fps)
    adaptor.append(pixelBuffer, withPresentationTime: pts)
}

input.markAsFinished()
let sem = DispatchSemaphore(value: 0)
writer.finishWriting {
    sem.signal()
}
sem.wait()

if writer.status != .completed {
    fatalError("AVAssetWriter failed: \(writer.error?.localizedDescription ?? "unknown")")
}
print("Generated \(outURL.path)")
