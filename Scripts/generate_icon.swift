import Cocoa

func renderIcon(pixelSize: Int) -> Data? {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelSize,
        pixelsHigh: pixelSize,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return nil }

    rep.size = NSSize(width: pixelSize, height: pixelSize)
    guard let ctx = NSGraphicsContext(bitmapImageRep: rep) else { return nil }

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = ctx
    let cg = ctx.cgContext

    let s = CGFloat(pixelSize)
    let scale = s / 1024.0

    // Transparent background
    cg.clear(CGRect(x: 0, y: 0, width: s, height: s))

    // Squircle icon container (standard macOS inset ~100/1024)
    let inset = 100.0 * scale
    let boxSize = s - inset * 2.0
    let boxRect = CGRect(x: inset, y: inset, width: boxSize, height: boxSize)
    let cornerRadius = 185.0 * scale
    let squirclePath = CGPath(roundedRect: boxRect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    // Subtle drop shadow
    cg.saveGState()
    cg.setShadow(
        offset: CGSize(width: 0, height: -18.0 * scale),
        blur: 32.0 * scale,
        color: NSColor.black.withAlphaComponent(0.38).cgColor
    )
    cg.addPath(squirclePath)
    cg.setFillColor(NSColor(srgbRed: 0.09, green: 0.09, blue: 0.10, alpha: 1.0).cgColor)
    cg.fillPath()
    cg.restoreGState()

    // Clip to squircle and draw sleek dark matte charcoal gradient
    cg.saveGState()
    cg.addPath(squirclePath)
    cg.clip()

    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let gradientColors = [
        NSColor(srgbRed: 0.086, green: 0.086, blue: 0.094, alpha: 1.0).cgColor, // bottom #161618
        NSColor(srgbRed: 0.122, green: 0.122, blue: 0.133, alpha: 1.0).cgColor  // top #1F1F22
    ] as CFArray
    if let gradient = CGGradient(colorsSpace: colorSpace, colors: gradientColors, locations: [0.0, 1.0]) {
        cg.drawLinearGradient(
            gradient,
            start: CGPoint(x: s / 2.0, y: boxRect.minY),
            end: CGPoint(x: s / 2.0, y: boxRect.maxY),
            options: []
        )
    }

    // Subtle inner rim
    let borderRect = boxRect.insetBy(dx: 1.5 * scale, dy: 1.5 * scale)
    let borderPath = CGPath(
        roundedRect: borderRect,
        cornerWidth: max(1, cornerRadius - 1.5 * scale),
        cornerHeight: max(1, cornerRadius - 1.5 * scale),
        transform: nil
    )
    cg.addPath(borderPath)
    cg.setStrokeColor(NSColor.white.withAlphaComponent(0.10).cgColor)
    cg.setLineWidth(max(1.0, 2.5 * scale))
    cg.strokePath()
    cg.restoreGState()

    // Optical center shifted slightly up-left to balance the bottom-right cursor
    let cx = 496.0 * scale
    let cy = 532.0 * scale

    // Three white corner brackets (top-left, top-right, bottom-left; no bottom-right)
    let halfFrame = 220.0 * scale
    let minX = cx - halfFrame
    let maxX = cx + halfFrame
    let minY = cy - halfFrame
    let maxY = cy + halfFrame
    let arm = 105.0 * scale
    let strokeW = max(1.5, 30.0 * scale)

    cg.saveGState()
    cg.setStrokeColor(NSColor.white.withAlphaComponent(0.98).cgColor)
    cg.setLineWidth(strokeW)
    cg.setLineCap(.round)
    cg.setLineJoin(.round)

    let corners: [(CGPoint, CGPoint, CGPoint)] = [
        // Bottom-left
        (CGPoint(x: minX, y: minY + arm), CGPoint(x: minX, y: minY), CGPoint(x: minX + arm, y: minY)),
        // Top-left
        (CGPoint(x: minX, y: maxY - arm), CGPoint(x: minX, y: maxY), CGPoint(x: minX + arm, y: maxY)),
        // Top-right
        (CGPoint(x: maxX - arm, y: maxY), CGPoint(x: maxX, y: maxY), CGPoint(x: maxX, y: maxY - arm))
    ]
    for (p1, p2, p3) in corners {
        cg.beginPath()
        cg.move(to: p1)
        cg.addLine(to: p2)
        cg.addLine(to: p3)
        cg.strokePath()
    }
    cg.restoreGState()

    // Vibrant flat red recording circle (#F2261F)
    let dotRadius = 132.0 * scale
    let dotRect = CGRect(
        x: cx - dotRadius,
        y: cy - dotRadius,
        width: dotRadius * 2.0,
        height: dotRadius * 2.0
    )
    cg.saveGState()
    cg.setFillColor(NSColor(srgbRed: 0.949, green: 0.149, blue: 0.122, alpha: 1.0).cgColor)
    cg.fillEllipse(in: dotRect)
    cg.restoreGState()

    // Symmetric mouse cursor arrow overlapping bottom-right of the red dot
    let tip = CGPoint(x: cx + 68.0 * scale, y: cy - 58.0 * scale)
    let angle = 28.0 * CGFloat.pi / 180.0
    let cosA = cos(angle)
    let sinA = sin(angle)

    let localCursor: [CGPoint] = [
        CGPoint(x: 0.0, y: 0.0),
        CGPoint(x: -82.0, y: -176.0),
        CGPoint(x: -25.0, y: -150.0),
        CGPoint(x: -25.0, y: -234.0),
        CGPoint(x: 25.0, y: -234.0),
        CGPoint(x: 25.0, y: -150.0),
        CGPoint(x: 82.0, y: -176.0)
    ]

    let cursorPath = CGMutablePath()
    for (idx, pt) in localCursor.enumerated() {
        let rx = (pt.x * cosA - pt.y * sinA) * scale + tip.x
        let ry = (pt.x * sinA + pt.y * cosA) * scale + tip.y
        let worldPt = CGPoint(x: rx, y: ry)
        if idx == 0 {
            cursorPath.move(to: worldPt)
        } else {
            cursorPath.addLine(to: worldPt)
        }
    }
    cursorPath.closeSubpath()

    cg.saveGState()
    cg.setLineJoin(.round)
    cg.setLineCap(.round)
    // Stroke white outline outside & fill dark charcoal interior
    cg.addPath(cursorPath)
    cg.setStrokeColor(NSColor.white.cgColor)
    cg.setLineWidth(max(1.5, 34.0 * scale))
    cg.strokePath()

    cg.addPath(cursorPath)
    cg.setFillColor(NSColor(srgbRed: 0.102, green: 0.102, blue: 0.114, alpha: 1.0).cgColor) // #1A1A1D
    cg.fillPath()
    cg.restoreGState()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

let fileManager = FileManager.default
let rootDir = URL(fileURLWithPath: fileManager.currentDirectoryPath)
let resourcesDir = rootDir.appendingPathComponent("Resources")
let iconsetDir = resourcesDir.appendingPathComponent("AppIcon.iconset")

try? fileManager.removeItem(at: iconsetDir)
try fileManager.createDirectory(at: iconsetDir, withIntermediateDirectories: true)

if let fullPNG = renderIcon(pixelSize: 1024) {
    try fullPNG.write(to: resourcesDir.appendingPathComponent("AppIcon.png"))
}

let specs: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (name, px) in specs {
    guard let data = renderIcon(pixelSize: px) else {
        fatalError("Failed to render \(name)")
    }
    try data.write(to: iconsetDir.appendingPathComponent(name))
}

print("Generated iconset at \(iconsetDir.path)")
