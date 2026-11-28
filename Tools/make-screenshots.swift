// Composes the Mac App Store screenshots (2880 × 1800) from captures of the app.
//
// Usage: swift Tools/make-screenshots.swift <captures folder> AppStore/screenshots
//
// The captures come from a debug build: `cloudy://demo` fills the app with sample folders (nothing on
// disk is touched) and writes cloudy-panel.png, cloudy-settings-folders.png and
// cloudy-settings-activity.png, at four times their point size, into the first folder Cloudy manages.
import AppKit

let arguments = Array(CommandLine.arguments.dropFirst())
guard arguments.count == 2 else {
    print("usage: swift Tools/make-screenshots.swift <captures folder> <output folder>")
    exit(1)
}
let captures = URL(fileURLWithPath: arguments[0])
let output = URL(fileURLWithPath: arguments[1])
try! FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

let width: CGFloat = 2880, height: CGFloat = 1800

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func capture(_ name: String) -> NSImage {
    guard let image = NSImage(contentsOf: captures.appendingPathComponent(name)) else {
        print("missing capture \(name) in \(captures.path)")
        exit(1)
    }
    return image
}

func pixelSize(_ image: NSImage) -> NSSize {
    guard let rep = image.representations.first else { return image.size }
    return NSSize(width: rep.pixelsWide, height: rep.pixelsHigh)
}

/// The night-sky backdrop the icon uses, with a soft glow.
func background() {
    NSGradient(colors: [color(0x4A3AD6), color(0x231C82), color(0x0C0F3D)], atLocations: [0, 0.55, 1], colorSpace: .sRGB)!
        .draw(in: NSRect(x: 0, y: 0, width: width, height: height), angle: -90)
    NSGradient(colors: [color(0x7C8CFF, 0.40), color(0x7C8CFF, 0)])!
        .draw(fromCenter: NSPoint(x: 900, y: 1500), radius: 0, toCenter: NSPoint(x: 900, y: 1500), radius: 1500, options: [])
}

func text(_ string: String, size: CGFloat, weight: NSFont.Weight, color textColor: NSColor, lineHeight: CGFloat = 1.12,
          alignment: NSTextAlignment = .left) -> NSAttributedString {
    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = alignment
    paragraph.lineHeightMultiple = lineHeight
    return NSAttributedString(string: string, attributes: [
        .font: NSFont.systemFont(ofSize: size, weight: weight),
        .foregroundColor: textColor,
        .paragraphStyle: paragraph,
        .kern: size > 80 ? -size * 0.02 : 0,
    ])
}

/// Draws `string` with its top-left corner at (x, top) inside a box `maxWidth` wide; returns the bottom edge.
@discardableResult
func draw(_ string: NSAttributedString, x: CGFloat, top: CGFloat, maxWidth: CGFloat) -> CGFloat {
    let bounds = string.boundingRect(with: NSSize(width: maxWidth, height: 4000), options: [.usesLineFragmentOrigin, .usesFontLeading])
    let rect = NSRect(x: x, y: top - ceil(bounds.height), width: maxWidth, height: ceil(bounds.height))
    string.draw(with: rect, options: [.usesLineFragmentOrigin, .usesFontLeading])
    return rect.minY
}

/// A capture drawn as a floating panel or window: rounded corners over a soft shadow.
func drawFloating(_ image: NSImage, in frame: NSRect, radius: CGFloat) {
    let shape = NSBezierPath(roundedRect: frame, xRadius: radius, yRadius: radius)
    NSGraphicsContext.current?.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowOffset = NSSize(width: 0, height: -28)
    shadow.shadowBlurRadius = 80
    shadow.shadowColor = color(0x02041C, 0.6)
    shadow.set()
    color(0xFFFFFF).setFill()
    shape.fill()
    NSGraphicsContext.current?.restoreGraphicsState()

    NSGraphicsContext.current?.saveGraphicsState()
    shape.addClip()
    image.draw(in: frame, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: [.interpolation: NSImageInterpolation.high])
    NSGraphicsContext.current?.restoreGraphicsState()
    color(0xFFFFFF, 0.25).setStroke()
    shape.lineWidth = 2
    shape.stroke()
}

/// A Settings capture inside a window: a title bar with the three window buttons above the content.
func drawWindow(_ image: NSImage, title: String, x: CGFloat, top: CGFloat, contentWidth: CGFloat) {
    let pixels = pixelSize(image)
    let contentHeight = contentWidth * pixels.height / pixels.width
    let bar: CGFloat = 96
    let frame = NSRect(x: x, y: top - bar - contentHeight, width: contentWidth, height: bar + contentHeight)
    let shape = NSBezierPath(roundedRect: frame, xRadius: 36, yRadius: 36)

    NSGraphicsContext.current?.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowOffset = NSSize(width: 0, height: -28)
    shadow.shadowBlurRadius = 80
    shadow.shadowColor = color(0x02041C, 0.6)
    shadow.set()
    color(0xECECEC).setFill()
    shape.fill()
    NSGraphicsContext.current?.restoreGraphicsState()

    NSGraphicsContext.current?.saveGraphicsState()
    shape.addClip()
    color(0xECECEC).setFill()
    frame.fill()
    image.draw(in: NSRect(x: frame.minX, y: frame.minY, width: contentWidth, height: contentHeight), from: .zero,
               operation: .sourceOver, fraction: 1, respectFlipped: true, hints: [.interpolation: NSImageInterpolation.high])
    color(0xF6F6F6).setFill()
    NSRect(x: frame.minX, y: frame.maxY - bar, width: contentWidth, height: bar).fill()
    color(0x000000, 0.10).setFill()
    NSRect(x: frame.minX, y: frame.maxY - bar - 2, width: contentWidth, height: 2).fill()
    for (index, hex) in [UInt32(0xFF5F57), 0xFEBC2E, 0x28C840].enumerated() {
        color(hex).setFill()
        NSBezierPath(ovalIn: NSRect(x: frame.minX + 36 + CGFloat(index) * 44, y: frame.maxY - bar / 2 - 14, width: 28, height: 28)).fill()
    }
    let label = text(title, size: 30, weight: .semibold, color: color(0x3A3A3C), alignment: .center)
    label.draw(with: NSRect(x: frame.minX, y: frame.maxY - bar / 2 - 20, width: contentWidth, height: 40), options: [.usesLineFragmentOrigin])
    NSGraphicsContext.current?.restoreGraphicsState()
    color(0xFFFFFF, 0.25).setStroke()
    shape.lineWidth = 2
    shape.stroke()
}

/// One outline of a cloud (the same shape as the icon). Its height is 0.63 of `width`.
func cloud(at origin: CGPoint, width w: CGFloat) -> CGPath {
    func circle(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat) -> CGPath {
        CGPath(ellipseIn: CGRect(x: origin.x + (cx - r) * w, y: origin.y + (cy - r) * w, width: 2 * r * w, height: 2 * r * w), transform: nil)
    }
    let base = CGPath(roundedRect: CGRect(x: origin.x, y: origin.y, width: w, height: 0.36 * w), cornerWidth: 0.18 * w, cornerHeight: 0.18 * w, transform: nil)
    return base.union(circle(0.40, 0.36, 0.27)).union(circle(0.68, 0.31, 0.19))
}

/// A translucent menu bar across the top, with Cloudy's cloud among the status items.
/// Returns the x position of the cloud's centre, so the panel can hang under it.
func menuBar(cloudX: CGFloat) {
    let bar = NSRect(x: 0, y: height - 68, width: width, height: 68)
    color(0xFFFFFF, 0.16).setFill()
    bar.fill()
    let attributes: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 30, weight: .semibold), .foregroundColor: NSColor.white]
    ("Finder" as NSString).draw(at: NSPoint(x: 120, y: bar.midY - 18), withAttributes: attributes)
    let regular: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 30, weight: .regular), .foregroundColor: NSColor.white]
    var x: CGFloat = 270
    for item in ["File", "Edit", "View", "Go", "Window", "Help"] {
        (item as NSString).draw(at: NSPoint(x: x, y: bar.midY - 18), withAttributes: regular)
        x += (item as NSString).size(withAttributes: regular).width + 44
    }
    let clock = "Mon 9:41 AM" as NSString
    clock.draw(at: NSPoint(x: width - clock.size(withAttributes: regular).width - 40, y: bar.midY - 18), withAttributes: regular)

    // The highlighted status item, as it looks while its panel is open.
    color(0xFFFFFF, 0.22).setFill()
    NSBezierPath(roundedRect: NSRect(x: cloudX - 40, y: bar.minY + 8, width: 80, height: 52), xRadius: 12, yRadius: 12).fill()
    let context = NSGraphicsContext.current!.cgContext
    context.saveGState()
    context.addPath(cloud(at: CGPoint(x: cloudX - 24, y: bar.midY - 15), width: 48))
    context.setStrokeColor(NSColor.white.cgColor)
    context.setLineWidth(4)
    context.strokePath()
    context.restoreGState()
}

func render(_ name: String, _ body: () -> Void) {
    // Drawn without an alpha channel: the App Store wants opaque screenshots.
    let context = CGContext(data: nil, width: Int(width), height: Int(height), bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
    NSGraphicsContext.current?.imageInterpolation = .high
    background()
    body()
    NSGraphicsContext.restoreGraphicsState()
    let url = output.appendingPathComponent(name)
    let destination = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, context.makeImage()!, nil)
    CGImageDestinationFinalize(destination)
    print("wrote \(name)")
}

let lavender = color(0xD5DAFF)

// 1. The menu bar panel.
render("mac-01-panel.png") {
    let panel = capture("cloudy-panel.png")
    let pixels = pixelSize(panel)
    let panelWidth: CGFloat = 1180
    let panelHeight = panelWidth * pixels.height / pixels.width
    let panelX: CGFloat = 1500
    menuBar(cloudX: panelX + panelWidth - 200)
    drawFloating(panel, in: NSRect(x: panelX, y: height - 68 - 16 - panelHeight, width: panelWidth, height: panelHeight), radius: 36)

    let bottom = draw(text("Choose what\nstays on\nyour Mac", size: 168, weight: .bold, color: .white, lineHeight: 0.98), x: 180, top: 1380, maxWidth: 1250)
    draw(text("Keep the folders you work in downloaded. Send the rest back to iCloud, and get the space back.",
              size: 58, weight: .regular, color: lavender, lineHeight: 1.2), x: 186, top: bottom - 56, maxWidth: 1120)
}

// 2. The three settings.
render("mac-02-modes.png") {
    draw(text("Three settings for every folder", size: 136, weight: .bold, color: .white, alignment: .center), x: 0, top: 1640, maxWidth: width)
    draw(text("A folder without its own setting follows the folder above it.", size: 56, weight: .regular, color: lavender, alignment: .center),
         x: 0, top: 1440, maxWidth: width)

    let cards: [(title: String, body: String, tint: UInt32, symbol: Int)] = [
        ("Keep Downloaded", "Always on this Mac and ready offline. If macOS removes a file to save space, Cloudy downloads it again.", 0x34C759, 0),
        ("Cloud Only", "Stays in iCloud. Downloads are removed to free up space, and every file still opens with a click.", 0x1E86F7, 1),
        ("Automatic", "macOS decides what stays on this Mac, exactly as it does today.", 0x8E8E93, 2),
    ]
    let cardWidth: CGFloat = 800, cardHeight: CGFloat = 860, gap: CGFloat = 70
    let startX = (width - cardWidth * 3 - gap * 2) / 2
    for (index, card) in cards.enumerated() {
        let frame = NSRect(x: startX + CGFloat(index) * (cardWidth + gap), y: 330, width: cardWidth, height: cardHeight)
        let shape = NSBezierPath(roundedRect: frame, xRadius: 56, yRadius: 56)
        NSGraphicsContext.current?.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowOffset = NSSize(width: 0, height: -24)
        shadow.shadowBlurRadius = 70
        shadow.shadowColor = color(0x02041C, 0.55)
        shadow.set()
        color(0xFFFFFF).setFill()
        shape.fill()
        NSGraphicsContext.current?.restoreGraphicsState()

        // The badge: the mode's colour, with its mark in white.
        let badge = NSRect(x: frame.minX + 72, y: frame.maxY - 72 - 200, width: 200, height: 200)
        color(card.tint).setFill()
        NSBezierPath(ovalIn: badge).fill()
        let context = NSGraphicsContext.current!.cgContext
        context.saveGState()
        context.setStrokeColor(NSColor.white.cgColor)
        context.setFillColor(NSColor.white.cgColor)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        switch card.symbol {
        case 0:   // a down arrow
            context.setLineWidth(24)
            context.move(to: CGPoint(x: badge.midX, y: badge.midY + 50))
            context.addLine(to: CGPoint(x: badge.midX, y: badge.midY - 46))
            context.strokePath()
            context.move(to: CGPoint(x: badge.midX - 44, y: badge.midY - 4))
            context.addLine(to: CGPoint(x: badge.midX, y: badge.midY - 48))
            context.addLine(to: CGPoint(x: badge.midX + 44, y: badge.midY - 4))
            context.strokePath()
        case 1:   // a solid cloud
            context.addPath(cloud(at: CGPoint(x: badge.midX - 62, y: badge.midY - 40), width: 124))
            context.fillPath()
        default:  // an outlined cloud
            context.setLineWidth(12)
            context.addPath(cloud(at: CGPoint(x: badge.midX - 60, y: badge.midY - 38), width: 120))
            context.strokePath()
        }
        context.restoreGState()

        let bottom = draw(text(card.title, size: 76, weight: .bold, color: color(0x1C1C1E)), x: frame.minX + 72, top: badge.minY - 64, maxWidth: cardWidth - 144)
        draw(text(card.body, size: 46, weight: .regular, color: color(0x48484A), lineHeight: 1.22), x: frame.minX + 72, top: bottom - 36, maxWidth: cardWidth - 144)
    }
    draw(text("Cloudy never deletes or moves your files. It only changes which ones are downloaded.", size: 50, weight: .medium, color: lavender, alignment: .center),
         x: 0, top: 220, maxWidth: width)
}

// 3. Settings.
render("mac-03-settings.png") {
    let bottom = draw(text("Set it once.\nCloudy keeps\nit that way.", size: 156, weight: .bold, color: .white, lineHeight: 0.98), x: 180, top: 1400, maxWidth: 1200)
    draw(text("Hide folders from the menu bar, open at login, and watch the space you’ve freed add up.",
              size: 58, weight: .regular, color: lavender, lineHeight: 1.2), x: 186, top: bottom - 56, maxWidth: 1060)
    drawWindow(capture("cloudy-settings-activity.png"), title: "Cloudy Settings", x: 1640, top: 1660, contentWidth: 1060)
    drawWindow(capture("cloudy-settings-folders.png"), title: "Cloudy Settings", x: 1380, top: 1250, contentWidth: 1060)
}
