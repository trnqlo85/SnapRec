import Cocoa

func makeBitmapContext(width: Int, height: Int) -> (NSBitmapImageRep, NSGraphicsContext, CGContext) {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: width,
        pixelsHigh: height,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    rep.size = NSSize(width: width, height: height)
    let ctx = NSGraphicsContext(bitmapImageRep: rep)!
    return (rep, ctx, ctx.cgContext)
}

func savePNG(_ rep: NSBitmapImageRep, to url: URL) throws {
    let data = rep.representation(using: .png, properties: [:])!
    try data.write(to: url)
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
    cg.setStrokeColor(NSColor.black.withAlphaComponent(0.7).cgColor)
    cg.setLineWidth(3.5)
    cg.move(to: CGPoint(x: pt.x - size, y: pt.y))
    cg.addLine(to: CGPoint(x: pt.x + size, y: pt.y))
    cg.move(to: CGPoint(x: pt.x, y: pt.y - size))
    cg.addLine(to: CGPoint(x: pt.x, y: pt.y + size))
    cg.strokePath()

    cg.setStrokeColor(NSColor.white.cgColor)
    cg.setLineWidth(1.5)
    cg.move(to: CGPoint(x: pt.x - size, y: pt.y))
    cg.addLine(to: CGPoint(x: pt.x + size, y: pt.y))
    cg.move(to: CGPoint(x: pt.x, y: pt.y - size))
    cg.addLine(to: CGPoint(x: pt.x, y: pt.y + size))
    cg.strokePath()
    cg.restoreGState()
}

func drawHeroBanner(iconURL: URL, outURL: URL) throws {
    let W = 1280
    let H = 640
    let (rep, ctx, cg) = makeBitmapContext(width: W, height: H)

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = ctx

    let fullRect = CGRect(x: 0, y: 0, width: W, height: H)
    let cs = CGColorSpaceCreateDeviceRGB()

    // Background gradient #121318 -> #1B1D24
    let bgColors = [
        NSColor(srgbRed: 0.071, green: 0.075, blue: 0.094, alpha: 1).cgColor,
        NSColor(srgbRed: 0.106, green: 0.114, blue: 0.141, alpha: 1).cgColor
    ] as CFArray
    if let grad = CGGradient(colorsSpace: cs, colors: bgColors, locations: [0, 1]) {
        cg.drawLinearGradient(grad, start: CGPoint(x: 0, y: 0), end: CGPoint(x: W, y: H), options: [])
    }

    // Subtle radial red accent glow behind icon
    let glowColors = [
        NSColor(srgbRed: 0.95, green: 0.18, blue: 0.15, alpha: 0.16).cgColor,
        NSColor(srgbRed: 0.95, green: 0.18, blue: 0.15, alpha: 0.0).cgColor
    ] as CFArray
    if let glow = CGGradient(colorsSpace: cs, colors: glowColors, locations: [0, 1]) {
        let center = CGPoint(x: 240, y: 320)
        cg.drawRadialGradient(glow, startCenter: center, startRadius: 20, endCenter: center, endRadius: 280, options: [])
    }

    // Subtle frame border
    drawRoundedRect(
        cg,
        rect: fullRect.insetBy(dx: 1, dy: 1),
        radius: 0,
        fill: .clear,
        stroke: NSColor.white.withAlphaComponent(0.08),
        lineWidth: 2
    )

    // Left: AppIcon.png (260x260)
    if let iconImage = NSImage(contentsOf: iconURL) {
        let iconRect = NSRect(x: 110, y: (H - 260) / 2, width: 260, height: 260)
        iconImage.draw(in: iconRect)
    }

    // Right: Title, subtitle, and pill badges
    let textX: CGFloat = 420

    let titleAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 72, weight: .bold),
        .foregroundColor: NSColor.white
    ]
    ("SnapRec" as NSString).draw(at: NSPoint(x: textX, y: 376), withAttributes: titleAttrs)

    let subAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 25, weight: .regular),
        .foregroundColor: NSColor(white: 0.78, alpha: 1)
    ]
    let subtitleRect = NSRect(x: textX, y: 278, width: 760, height: 80)
    ("Drag-to-record screen regions on macOS —\njust like ⌘⇧4, for video." as NSString).draw(in: subtitleRect, withAttributes: subAttrs)

    // 4 pill badges with arrows
    let pills = ["⌘⇧6 Start", "Drag Region", "Release to Record", "⌘⇧6 Stop"]
    let pillFont = NSFont.systemFont(ofSize: 16, weight: .semibold)
    let arrowAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 16, weight: .bold),
        .foregroundColor: NSColor(white: 0.45, alpha: 1)
    ]

    var curX: CGFloat = textX
    let pillY: CGFloat = 195
    let pillH: CGFloat = 38

    for (idx, label) in pills.enumerated() {
        let isAccent = (idx == 0 || idx == 3)
        let textColor = isAccent ? NSColor.white : NSColor(white: 0.90, alpha: 1)
        let attrs: [NSAttributedString.Key: Any] = [.font: pillFont, .foregroundColor: textColor]
        let tSize = (label as NSString).size(withAttributes: attrs)
        let pillW = tSize.width + 26
        let pillRect = CGRect(x: curX, y: pillY, width: pillW, height: pillH)

        let fill = isAccent
            ? NSColor(srgbRed: 0.949, green: 0.149, blue: 0.122, alpha: 0.22)
            : NSColor.white.withAlphaComponent(0.07)
        let stroke = isAccent
            ? NSColor(srgbRed: 0.949, green: 0.149, blue: 0.122, alpha: 0.55)
            : NSColor.white.withAlphaComponent(0.14)

        drawRoundedRect(cg, rect: pillRect, radius: 19, fill: fill, stroke: stroke, lineWidth: 1.2)
        (label as NSString).draw(
            at: NSPoint(x: curX + 13, y: pillY + (pillH - tSize.height) / 2),
            withAttributes: attrs
        )

        curX += pillW
        if idx < pills.count - 1 {
            let arrow = "→" as NSString
            let aSize = arrow.size(withAttributes: arrowAttrs)
            arrow.draw(at: NSPoint(x: curX + 10, y: pillY + (pillH - aSize.height) / 2), withAttributes: arrowAttrs)
            curX += aSize.width + 20
        }
    }

    NSGraphicsContext.restoreGraphicsState()
    try savePNG(rep, to: outURL)
}

func drawWorkflowSteps(outURL: URL) throws {
    let W = 1280
    let H = 440
    let (rep, ctx, cg) = makeBitmapContext(width: W, height: H)

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = ctx

    // Solid dark canvas background
    cg.setFillColor(NSColor(srgbRed: 0.059, green: 0.063, blue: 0.078, alpha: 1).cgColor)
    cg.fill(CGRect(x: 0, y: 0, width: W, height: H))

    let cardMargin: CGFloat = 24
    let gap: CGFloat = 20
    let cardW = (CGFloat(W) - cardMargin * 2 - gap * 2) / 3.0
    let cardH = CGFloat(H) - cardMargin * 2

    let steps: [(title: String, caption: String)] = [
        ("1. Press ⌘⇧6", "Crosshair appears at your cursor on any display — no toolbar, no dimmed screen."),
        ("2. Drag & Release", "Drag a box and let go. Recording starts immediately for that exact region."),
        ("3. Stop & Save", "Press ⌘⇧6 again or click REC. Saves crisp 60fps .mov straight to your Desktop.")
    ]

    for i in 0..<3 {
        let cardX = cardMargin + CGFloat(i) * (cardW + gap)
        let cardY = cardMargin
        let cardRect = CGRect(x: cardX, y: cardY, width: cardW, height: cardH)

        drawRoundedRect(
            cg,
            rect: cardRect,
            radius: 18,
            fill: NSColor(srgbRed: 0.098, green: 0.102, blue: 0.125, alpha: 1),
            stroke: NSColor.white.withAlphaComponent(0.10),
            lineWidth: 1.5
        )

        // Mini mockup screen inside top half of card
        let mockRect = CGRect(x: cardX + 20, y: cardY + 150, width: cardW - 40, height: 218)
        drawRoundedRect(
            cg,
            rect: mockRect,
            radius: 12,
            fill: NSColor(srgbRed: 0.137, green: 0.145, blue: 0.176, alpha: 1),
            stroke: NSColor.white.withAlphaComponent(0.10),
            lineWidth: 1
        )

        // Fake mini window inside mockup
        let miniWin = CGRect(x: mockRect.minX + 22, y: mockRect.minY + 22, width: mockRect.width - 44, height: mockRect.height - 56)
        drawRoundedRect(
            cg,
            rect: miniWin,
            radius: 8,
            fill: NSColor(srgbRed: 0.180, green: 0.192, blue: 0.235, alpha: 1),
            stroke: NSColor.white.withAlphaComponent(0.08),
            lineWidth: 1
        )
        // Traffic lights
        let dotY = miniWin.maxY - 12
        for (dIdx, col) in [NSColor.systemRed, NSColor.systemYellow, NSColor.systemGreen].enumerated() {
            cg.setFillColor(col.withAlphaComponent(0.75).cgColor)
            cg.fillEllipse(in: CGRect(x: miniWin.minX + 10 + CGFloat(dIdx) * 12, y: dotY, width: 7, height: 7))
        }

        if i == 0 {
            // Card 1: ⌘⇧6 HUD + Crosshair
            let hudRect = CGRect(x: mockRect.midX - 50, y: mockRect.midY + 16, width: 100, height: 38)
            drawRoundedRect(cg, rect: hudRect, radius: 10, fill: NSColor.black.withAlphaComponent(0.75), stroke: NSColor.white.withAlphaComponent(0.25), lineWidth: 1)
            let hudAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 18, weight: .bold),
                .foregroundColor: NSColor.white
            ]
            let s = "⌘⇧6" as NSString
            let sz = s.size(withAttributes: hudAttrs)
            s.draw(at: NSPoint(x: hudRect.midX - sz.width / 2, y: hudRect.midY - sz.height / 2), withAttributes: hudAttrs)

            drawCrosshair(cg, at: CGPoint(x: mockRect.midX + 52, y: mockRect.midY - 28), size: 15)
        } else if i == 1 {
            // Card 2: Selection rect + 480 × 320 badge + crosshair
            let selRect = CGRect(x: mockRect.minX + 44, y: mockRect.minY + 34, width: 196, height: 120)
            drawRoundedRect(
                cg,
                rect: selRect,
                radius: 2,
                fill: NSColor.white.withAlphaComponent(0.10),
                stroke: NSColor.white.withAlphaComponent(0.95),
                lineWidth: 2
            )
            let badgeRect = CGRect(x: selRect.maxX - 78, y: selRect.minY - 26, width: 78, height: 22)
            drawRoundedRect(cg, rect: badgeRect, radius: 5, fill: NSColor.black.withAlphaComponent(0.85))
            let dimAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .semibold),
                .foregroundColor: NSColor.white
            ]
            let dimStr = "480 × 320" as NSString
            let dSz = dimStr.size(withAttributes: dimAttrs)
            dimStr.draw(at: NSPoint(x: badgeRect.midX - dSz.width / 2, y: badgeRect.midY - dSz.height / 2), withAttributes: dimAttrs)

            drawCrosshair(cg, at: CGPoint(x: selRect.maxX, y: selRect.minY), size: 13)
        } else {
            // Card 3: Mini menu bar at top of mockup showing ● REC + Saved .mov toast
            let barRect = CGRect(x: mockRect.minX, y: mockRect.maxY - 26, width: mockRect.width, height: 26)
            drawRoundedRect(cg, rect: barRect, radius: 4, fill: NSColor.black.withAlphaComponent(0.55))

            let recPill = CGRect(x: barRect.maxX - 74, y: barRect.minY + 4, width: 64, height: 18)
            drawRoundedRect(cg, rect: recPill, radius: 9, fill: NSColor(srgbRed: 0.949, green: 0.149, blue: 0.122, alpha: 0.25))
            cg.setFillColor(NSColor(srgbRed: 1.0, green: 0.23, blue: 0.19, alpha: 1).cgColor)
            cg.fillEllipse(in: CGRect(x: recPill.minX + 7, y: recPill.minY + 4, width: 10, height: 10))
            let recAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 11, weight: .bold),
                .foregroundColor: NSColor.white
            ]
            ("REC" as NSString).draw(at: NSPoint(x: recPill.minX + 22, y: recPill.minY + 2), withAttributes: recAttrs)

            // Saved file toast
            let toastRect = CGRect(x: mockRect.midX - 110, y: mockRect.midY - 22, width: 220, height: 42)
            drawRoundedRect(
                cg,
                rect: toastRect,
                radius: 10,
                fill: NSColor(srgbRed: 0.11, green: 0.12, blue: 0.15, alpha: 0.96),
                stroke: NSColor.white.withAlphaComponent(0.18),
                lineWidth: 1
            )
            cg.setFillColor(NSColor.systemGreen.cgColor)
            cg.fillEllipse(in: CGRect(x: toastRect.minX + 12, y: toastRect.midY - 5, width: 10, height: 10))
            let toastAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 12, weight: .medium),
                .foregroundColor: NSColor.white
            ]
            let fStr = "Screen Recording.mov" as NSString
            let fSz = fStr.size(withAttributes: toastAttrs)
            fStr.draw(at: NSPoint(x: toastRect.minX + 30, y: toastRect.midY - fSz.height / 2), withAttributes: toastAttrs)
        }

        // Step Title & Caption below mockup
        let titleAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 22, weight: .bold),
            .foregroundColor: NSColor.white
        ]
        (steps[i].title as NSString).draw(at: NSPoint(x: cardX + 22, y: cardY + 104), withAttributes: titleAttrs)

        let capAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 14.5, weight: .regular),
            .foregroundColor: NSColor(white: 0.72, alpha: 1)
        ]
        let capRect = NSRect(x: cardX + 22, y: cardY + 20, width: cardW - 44, height: 74)
        (steps[i].caption as NSString).draw(in: capRect, withAttributes: capAttrs)
    }

    NSGraphicsContext.restoreGraphicsState()
    try savePNG(rep, to: outURL)
}

func drawMenuBarPreview(iconURL: URL, outURL: URL) throws {
    let W = 1280
    let H = 560
    let (rep, ctx, cg) = makeBitmapContext(width: W, height: H)

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = ctx

    let cs = CGColorSpaceCreateDeviceRGB()
    let bgColors = [
        NSColor(srgbRed: 0.063, green: 0.067, blue: 0.086, alpha: 1).cgColor,
        NSColor(srgbRed: 0.094, green: 0.102, blue: 0.133, alpha: 1).cgColor
    ] as CFArray
    if let grad = CGGradient(colorsSpace: cs, colors: bgColors, locations: [0, 1]) {
        cg.drawLinearGradient(grad, start: CGPoint(x: 0, y: 0), end: CGPoint(x: W, y: H), options: [])
    }

    // Subtle outer border
    drawRoundedRect(cg, rect: CGRect(x: 1, y: 1, width: W - 2, height: H - 2), radius: 0, fill: .clear, stroke: NSColor.white.withAlphaComponent(0.08), lineWidth: 2)

    // macOS Top Menu Bar (y: 524..560)
    cg.setFillColor(NSColor.black.withAlphaComponent(0.55).cgColor)
    cg.fill(CGRect(x: 0, y: 524, width: CGFloat(W), height: 36))
    cg.setFillColor(NSColor.white.withAlphaComponent(0.10).cgColor)
    cg.fill(CGRect(x: 0, y: 524, width: CGFloat(W), height: 1))

    let barAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 13.5, weight: .semibold),
        .foregroundColor: NSColor.white.withAlphaComponent(0.88)
    ]
    ("Finder   File   Edit   View   Window   Help" as NSString).draw(at: NSPoint(x: 24, y: 533), withAttributes: barAttrs)
    ("Fri 22:04" as NSString).draw(at: NSPoint(x: CGFloat(W) - 86, y: 533), withAttributes: barAttrs)

    // Highlighted SnapRec menu bar icon pill at x=1136, y=528
    let iconPill = CGRect(x: 1136, y: 528, width: 38, height: 28)
    drawRoundedRect(cg, rect: iconPill, radius: 6, fill: NSColor.white.withAlphaComponent(0.18))
    // Minimal camera+plus glyph inside pill
    drawRoundedRect(cg, rect: CGRect(x: 1144, y: 534, width: 22, height: 15), radius: 3.5, fill: .clear, stroke: .white, lineWidth: 1.6)
    cg.setFillColor(NSColor(srgbRed: 1.0, green: 0.23, blue: 0.19, alpha: 1).cgColor)
    cg.fillEllipse(in: CGRect(x: 1152, y: 538.5, width: 6, height: 6))

    // LEFT PANEL: First-Launch Setup Dialog ("Welcome to SnapRec")
    let cardRect = CGRect(x: 56, y: 76, width: 452, height: 392)
    cg.saveGState()
    cg.setShadow(offset: CGSize(width: 0, height: -14), blur: 30, color: NSColor.black.withAlphaComponent(0.55).cgColor)
    drawRoundedRect(
        cg,
        rect: cardRect,
        radius: 18,
        fill: NSColor(srgbRed: 0.149, green: 0.153, blue: 0.180, alpha: 0.98),
        stroke: NSColor.white.withAlphaComponent(0.14),
        lineWidth: 1.5
    )
    cg.restoreGState()

    // App Icon inside setup dialog
    if let iconImage = NSImage(contentsOf: iconURL) {
        iconImage.draw(in: NSRect(x: cardRect.midX - 38, y: cardRect.maxY - 96, width: 76, height: 76))
    }

    let welcomeAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 20, weight: .bold),
        .foregroundColor: NSColor.white
    ]
    let wStr = "Welcome to SnapRec" as NSString
    let wSz = wStr.size(withAttributes: welcomeAttrs)
    wStr.draw(at: NSPoint(x: cardRect.midX - wSz.width / 2, y: cardRect.maxY - 128), withAttributes: welcomeAttrs)

    let infoPara = NSMutableParagraphStyle()
    infoPara.alignment = .center
    let infoAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 13.5, weight: .regular),
        .foregroundColor: NSColor(white: 0.74, alpha: 1),
        .paragraphStyle: infoPara
    ]
    ("Choose your default recording format and save folder.\nYou can change these anytime from the menu bar." as NSString)
        .draw(in: NSRect(x: cardRect.minX + 34, y: cardRect.maxY - 180, width: cardRect.width - 68, height: 44), withAttributes: infoAttrs)

    let fieldLabelAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 13.5, weight: .medium),
        .foregroundColor: NSColor(white: 0.85, alpha: 1)
    ]
    let valueAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 13.5, weight: .regular),
        .foregroundColor: NSColor.white
    ]

    // Format row
    ("Format:" as NSString).draw(at: NSPoint(x: cardRect.minX + 46, y: 230), withAttributes: fieldLabelAttrs)
    let popupRect = CGRect(x: cardRect.minX + 114, y: 223, width: 294, height: 30)
    drawRoundedRect(cg, rect: popupRect, radius: 7, fill: NSColor.white.withAlphaComponent(0.09), stroke: NSColor.white.withAlphaComponent(0.16), lineWidth: 1)
    ("MP4 (.mp4)" as NSString).draw(at: NSPoint(x: popupRect.minX + 12, y: 229), withAttributes: valueAttrs)
    ("⌄" as NSString).draw(at: NSPoint(x: popupRect.maxX - 22, y: 231), withAttributes: valueAttrs)

    // Folder row
    ("Folder:" as NSString).draw(at: NSPoint(x: cardRect.minX + 46, y: 180), withAttributes: fieldLabelAttrs)
    let folderPill = CGRect(x: cardRect.minX + 114, y: 173, width: 186, height: 30)
    drawRoundedRect(cg, rect: folderPill, radius: 7, fill: NSColor.white.withAlphaComponent(0.06), stroke: NSColor.white.withAlphaComponent(0.12), lineWidth: 1)
    ("Desktop" as NSString).draw(at: NSPoint(x: folderPill.minX + 12, y: 179), withAttributes: valueAttrs)

    let chooseBtn = CGRect(x: cardRect.minX + 310, y: 173, width: 98, height: 30)
    drawRoundedRect(cg, rect: chooseBtn, radius: 7, fill: NSColor.white.withAlphaComponent(0.14), stroke: NSColor.white.withAlphaComponent(0.18), lineWidth: 1)
    let cStr = "Choose..." as NSString
    let cSz = cStr.size(withAttributes: valueAttrs)
    cStr.draw(at: NSPoint(x: chooseBtn.midX - cSz.width / 2, y: chooseBtn.midY - cSz.height / 2), withAttributes: valueAttrs)

    // Buttons row
    let secBtn = CGRect(x: cardRect.minX + 44, y: 102, width: 174, height: 34)
    drawRoundedRect(cg, rect: secBtn, radius: 8, fill: NSColor.white.withAlphaComponent(0.12), stroke: NSColor.white.withAlphaComponent(0.16), lineWidth: 1)
    let secStr = "Use Defaults" as NSString
    let secSz = secStr.size(withAttributes: valueAttrs)
    secStr.draw(at: NSPoint(x: secBtn.midX - secSz.width / 2, y: secBtn.midY - secSz.height / 2), withAttributes: valueAttrs)

    let priBtn = CGRect(x: cardRect.minX + 234, y: 102, width: 174, height: 34)
    drawRoundedRect(cg, rect: priBtn, radius: 8, fill: NSColor(srgbRed: 0.039, green: 0.518, blue: 1.0, alpha: 1))
    let priAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 13.5, weight: .semibold),
        .foregroundColor: NSColor.white
    ]
    let priStr = "Save & Start" as NSString
    let priSz = priStr.size(withAttributes: priAttrs)
    priStr.draw(at: NSPoint(x: priBtn.midX - priSz.width / 2, y: priBtn.midY - priSz.height / 2), withAttributes: priAttrs)

    // Caption below left panel
    let capAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 13.5, weight: .medium),
        .foregroundColor: NSColor(white: 0.62, alpha: 1)
    ]
    ("One-time first-launch setup (optional — change anytime)" as NSString)
        .draw(at: NSPoint(x: cardRect.minX + 52, y: 44), withAttributes: capAttrs)

    // RIGHT PANEL: Menu Bar Dropdown anchored below SnapRec icon
    let menuRect = CGRect(x: 896, y: 234, width: 300, height: 284)
    cg.saveGState()
    cg.setShadow(offset: CGSize(width: 0, height: -14), blur: 32, color: NSColor.black.withAlphaComponent(0.65).cgColor)
    drawRoundedRect(
        cg,
        rect: menuRect,
        radius: 12,
        fill: NSColor(srgbRed: 0.145, green: 0.149, blue: 0.176, alpha: 0.98),
        stroke: NSColor.white.withAlphaComponent(0.16),
        lineWidth: 1.2
    )
    cg.restoreGState()

    enum MenuRow {
        case item(String, String, Bool, Bool) // title, rightHint, highlighted, isSubmenu
        case separator
    }

    let rows: [MenuRow] = [
        .item("Drag to Record (⌘⇧6)", "", false, false),
        .separator,
        .item("Include Microphone Audio", "", false, false),
        .item("Shortcut", "›", false, true),
        .item("Format (MP4)", "›", true, true),
        .separator,
        .item("Save Location (Desktop)", "›", false, true),
        .item("Permissions", "›", false, true),
        .separator,
        .item("Quit SnapRec", "⌘Q", false, false)
    ]

    let rowAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 14, weight: .regular),
        .foregroundColor: NSColor.white.withAlphaComponent(0.92)
    ]
    let rowBoldAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 14, weight: .semibold),
        .foregroundColor: NSColor.white
    ]
    let hintAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 14, weight: .medium),
        .foregroundColor: NSColor.white.withAlphaComponent(0.55)
    ]

    var curY = menuRect.maxY - 12
    var formatRowTopY: CGFloat = 0

    for row in rows {
        switch row {
        case .separator:
            curY -= 6
            cg.setFillColor(NSColor.white.withAlphaComponent(0.10).cgColor)
            cg.fill(CGRect(x: menuRect.minX + 12, y: curY, width: menuRect.width - 24, height: 1))
            curY -= 6
        case .item(let title, let hint, let highlighted, _):
            curY -= 28
            let itemRect = CGRect(x: menuRect.minX + 6, y: curY, width: menuRect.width - 12, height: 26)
            if highlighted {
                formatRowTopY = curY + 26
                drawRoundedRect(cg, rect: itemRect, radius: 6, fill: NSColor(srgbRed: 0.039, green: 0.518, blue: 1.0, alpha: 0.92))
            }
            (title as NSString).draw(
                at: NSPoint(x: menuRect.minX + 18, y: curY + 4),
                withAttributes: highlighted ? rowBoldAttrs : rowAttrs
            )
            if !hint.isEmpty {
                let hAttrs = highlighted ? rowBoldAttrs : hintAttrs
                let hSz = (hint as NSString).size(withAttributes: hAttrs)
                (hint as NSString).draw(at: NSPoint(x: menuRect.maxX - 18 - hSz.width, y: curY + 4), withAttributes: hAttrs)
            }
            curY -= 4
        }
    }

    // Popped-open Format Submenu to the left of "Format (MP4)"
    let subH: CGFloat = 104
    let subRect = CGRect(x: 684, y: formatRowTopY - subH + 6, width: 204, height: subH)
    cg.saveGState()
    cg.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: NSColor.black.withAlphaComponent(0.6).cgColor)
    drawRoundedRect(
        cg,
        rect: subRect,
        radius: 11,
        fill: NSColor(srgbRed: 0.145, green: 0.149, blue: 0.176, alpha: 0.98),
        stroke: NSColor.white.withAlphaComponent(0.16),
        lineWidth: 1.2
    )
    cg.restoreGState()

    let fmtItems = [("✓  MP4 (.mp4)", true), ("     MOV (.mov)", false), ("     GIF (.gif)", false)]
    var subY = subRect.maxY - 10
    for (label, selected) in fmtItems {
        subY -= 28
        if selected {
            drawRoundedRect(cg, rect: CGRect(x: subRect.minX + 6, y: subY, width: subRect.width - 12, height: 26), radius: 6, fill: NSColor(srgbRed: 0.039, green: 0.518, blue: 1.0, alpha: 0.92))
        }
        (label as NSString).draw(at: NSPoint(x: subRect.minX + 14, y: subY + 4), withAttributes: selected ? rowBoldAttrs : rowAttrs)
        subY -= 2
    }

    ("Live Menu Bar Controls" as NSString).draw(at: NSPoint(x: menuRect.minX + 68, y: 194), withAttributes: capAttrs)

    NSGraphicsContext.restoreGraphicsState()
    try savePNG(rep, to: outURL)
}

let fm = FileManager.default
let root = URL(fileURLWithPath: fm.currentDirectoryPath)
let assetsDir = root.appendingPathComponent("assets")
try fm.createDirectory(at: assetsDir, withIntermediateDirectories: true)

let iconURL = root.appendingPathComponent("Resources/AppIcon.png")
try drawHeroBanner(iconURL: iconURL, outURL: assetsDir.appendingPathComponent("hero-banner.png"))
try drawWorkflowSteps(outURL: assetsDir.appendingPathComponent("workflow-steps.png"))
try drawMenuBarPreview(iconURL: iconURL, outURL: assetsDir.appendingPathComponent("menubar-menu.png"))
print("Generated promo assets in \(assetsDir.path)")
