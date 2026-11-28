// Renders the Cloudy app icon. Four designs are kept here so the choice can be revisited:
//
//   classic  white cloud with a "kept on this Mac" arrow, on a sky-blue tile
//   switch   white cloud holding an on/off switch, on a sky-blue tile
//   folder   blue folder carrying a cloud, with a green "downloaded" badge, on a light tile
//   split    a cloud that is half solid (on this Mac) and half outline (in iCloud), on a night-sky tile
//   split-a, split-b, split-c   the same with a smaller cloud (600, 530 and 460 wide on the 824 tile)
//
// Usage:
//   swift Tools/make-icon.swift Cloudy/Assets.xcassets/AppIcon.appiconset [design]
//       writes icon_<size>.png for 16…1024 into the folder (design defaults to classic)
//   swift Tools/make-icon.swift --options Design/icon-options
//       writes a 1024px PNG of each smaller-cloud design, plus preview.png showing them side by side
import AppKit

let canvas: CGFloat = 1024
let sRGB = CGColorSpace(name: CGColorSpace.sRGB)!

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func gradient(_ colors: [CGColor], _ locations: [CGFloat]? = nil) -> CGGradient {
    CGGradient(colorsSpace: sRGB, colors: colors as CFArray, locations: locations)!
}

/// macOS-style continuous-corner tile (superellipse) inside the standard 824pt icon grid.
func squircle(in rect: CGRect, exponent n: CGFloat = 5) -> CGPath {
    let path = CGMutablePath()
    let a = rect.width / 2, b = rect.height / 2
    for i in 0...720 {
        let t = CGFloat(i) / 720 * 2 * .pi
        let c = cos(t), s = sin(t)
        let point = CGPoint(x: rect.midX + a * copysign(pow(abs(c), 2 / n), c), y: rect.midY + b * copysign(pow(abs(s), 2 / n), s))
        i == 0 ? path.move(to: point) : path.addLine(to: point)
    }
    path.closeSubpath()
    return path
}

/// One outline of a cloud: a pill-shaped base with a large and a small hump. Its height is 0.63 of
/// `width`; `origin` is the bottom-left corner.
func cloud(at origin: CGPoint, width w: CGFloat) -> CGPath {
    func circle(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat) -> CGPath {
        CGPath(ellipseIn: CGRect(x: origin.x + (cx - r) * w, y: origin.y + (cy - r) * w, width: 2 * r * w, height: 2 * r * w), transform: nil)
    }
    let base = CGPath(
        roundedRect: CGRect(x: origin.x, y: origin.y, width: w, height: 0.36 * w),
        cornerWidth: 0.18 * w, cornerHeight: 0.18 * w, transform: nil
    )
    return base.union(circle(0.40, 0.36, 0.27)).union(circle(0.68, 0.31, 0.19))
}

/// The rounded tile every design sits on, with its drop shadow, filled top to bottom with `colors`.
/// Leaves the context clipped to the tile until the matching `restoreGState()`.
func drawTile(_ context: CGContext, colors: [CGColor], locations: [CGFloat]? = nil) -> CGPath {
    let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
    let tilePath = squircle(in: tile)
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: color(0x000000, 0.28))
    context.addPath(tilePath)
    context.setFillColor(colors.last!)
    context.fillPath()
    context.restoreGState()

    context.saveGState()
    context.addPath(tilePath)
    context.clip()
    context.drawLinearGradient(gradient(colors, locations), start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])
    context.restoreGState()
    return tilePath
}

func glow(_ context: CGContext, in tilePath: CGPath, center: CGPoint, radius: CGFloat, color glowColor: UInt32, alpha: CGFloat) {
    context.saveGState()
    context.addPath(tilePath)
    context.clip()
    context.drawRadialGradient(
        gradient([color(glowColor, alpha), color(glowColor, 0)]),
        startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: []
    )
    context.restoreGState()
}

/// Fills `path` top to bottom with `colors`, over a soft shadow.
func fill(_ context: CGContext, _ path: CGPath, colors: [CGColor], shadow: CGColor, blur: CGFloat = 30, drop: CGFloat = 14) {
    let box = path.boundingBoxOfPath
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -drop), blur: blur, color: shadow)
    context.addPath(path)
    context.setFillColor(colors.last!)
    context.fillPath()
    context.restoreGState()

    context.saveGState()
    context.addPath(path)
    context.clip()
    context.drawLinearGradient(gradient(colors), start: CGPoint(x: box.midX, y: box.maxY), end: CGPoint(x: box.midX, y: box.minY), options: [])
    context.restoreGState()
}

/// A downward arrow: a shaft with a chevron head, centred on `center`.
func downArrow(_ context: CGContext, center: CGPoint, height: CGFloat, lineWidth: CGFloat, color strokeColor: CGColor) {
    let head = height * 0.46
    context.saveGState()
    context.setStrokeColor(strokeColor)
    context.setLineWidth(lineWidth)
    context.setLineCap(.round)
    context.setLineJoin(.round)
    context.move(to: CGPoint(x: center.x, y: center.y + height / 2))
    context.addLine(to: CGPoint(x: center.x, y: center.y - height / 2))
    context.strokePath()
    context.move(to: CGPoint(x: center.x - head, y: center.y - height / 2 + head))
    context.addLine(to: CGPoint(x: center.x, y: center.y - height / 2))
    context.addLine(to: CGPoint(x: center.x + head, y: center.y - height / 2 + head))
    context.strokePath()
    context.restoreGState()
}

// MARK: Designs

let skyBlue = [color(0x6FD0FF), color(0x2E9BFF), color(0x1668E8)]

func drawClassic(in context: CGContext) {
    let tile = drawTile(context, colors: skyBlue, locations: [0, 0.5, 1])
    glow(context, in: tile, center: CGPoint(x: 512, y: 560), radius: 420, color: 0xFFFFFF, alpha: 0.35)
    fill(context, cloud(at: CGPoint(x: 197, y: 318), width: 630), colors: [color(0xFFFFFF), color(0xFFFFFF)], shadow: color(0x0B3F9E, 0.35))
    downArrow(context, center: CGPoint(x: 512, y: 470), height: 160, lineWidth: 46, color: color(0x1E7BF2))
}

/// A cloud with a switch in it: you choose what stays.
func drawSwitch(in context: CGContext) {
    let tile = drawTile(context, colors: skyBlue, locations: [0, 0.5, 1])
    glow(context, in: tile, center: CGPoint(x: 512, y: 600), radius: 440, color: 0xFFFFFF, alpha: 0.38)
    fill(context, cloud(at: CGPoint(x: 172, y: 296), width: 680), colors: [color(0xFFFFFF), color(0xEAF3FF)], shadow: color(0x0B3F9E, 0.38))

    // The switch sits in the cloud's base, turned on.
    let track = CGRect(x: 356, y: 340, width: 312, height: 156)
    let trackPath = CGPath(roundedRect: track, cornerWidth: 78, cornerHeight: 78, transform: nil)
    fill(context, trackPath, colors: [color(0x2FBF57), color(0x45DB6E)], shadow: color(0x0B3F9E, 0), blur: 0, drop: 0)
    // A darker rim along the top edge gives the track some depth.
    context.saveGState()
    context.addPath(trackPath)
    context.clip()
    context.setShadow(offset: CGSize(width: 0, height: -8), blur: 14, color: color(0x0A5A25, 0.45))
    context.setStrokeColor(color(0x0A5A25, 0.5))
    context.setLineWidth(10)
    context.addPath(CGPath(roundedRect: track.insetBy(dx: -5, dy: -5), cornerWidth: 83, cornerHeight: 83, transform: nil))
    context.strokePath()
    context.restoreGState()
    let knob = CGPath(ellipseIn: CGRect(x: track.maxX - 144, y: track.minY + 12, width: 132, height: 132), transform: nil)
    fill(context, knob, colors: [color(0xFFFFFF), color(0xF1F4F8)], shadow: color(0x06361A, 0.4), blur: 14, drop: 6)
}

/// A folder carrying a cloud, badged as downloaded.
func drawFolder(in context: CGContext) {
    let tile = drawTile(context, colors: [color(0xFFFFFF), color(0xDCE8F6)])
    glow(context, in: tile, center: CGPoint(x: 512, y: 820), radius: 500, color: 0xFFFFFF, alpha: 0.9)

    let body = CGRect(x: 196, y: 262, width: 632, height: 440)
    let back = CGPath(roundedRect: body, cornerWidth: 58, cornerHeight: 58, transform: nil)
        .union(CGPath(roundedRect: CGRect(x: body.minX, y: body.maxY - 110, width: 268, height: 172), cornerWidth: 50, cornerHeight: 50, transform: nil))
    fill(context, back, colors: [color(0x2A7DE8), color(0x1257C2)], shadow: color(0x0B3F9E, 0.30), blur: 34, drop: 18)

    let front = CGPath(roundedRect: CGRect(x: body.minX, y: body.minY, width: body.width, height: 372), cornerWidth: 58, cornerHeight: 58, transform: nil)
    fill(context, front, colors: [color(0x6CC6FF), color(0x2189F7)], shadow: color(0x072E78, 0.35), blur: 22, drop: -8)
    // A light edge along the top of the front panel.
    context.saveGState()
    context.addPath(front)
    context.clip()
    context.setStrokeColor(color(0xFFFFFF, 0.55))
    context.setLineWidth(8)
    context.addPath(front)
    context.strokePath()
    context.restoreGState()

    fill(context, cloud(at: CGPoint(x: 322, y: 338), width: 340), colors: [color(0xFFFFFF), color(0xEEF6FF)], shadow: color(0x0A3F9C, 0.32), blur: 18, drop: 8)

    // The badge: green, ringed in the tile's colour so it reads as sitting on top of the folder.
    let badge = CGRect(x: 664, y: 196, width: 224, height: 224)
    context.setFillColor(color(0xEAF1FA))
    context.fillEllipse(in: badge.insetBy(dx: -16, dy: -16))
    fill(context, CGPath(ellipseIn: badge, transform: nil), colors: [color(0x4ADC72), color(0x23AE4B)], shadow: color(0x0A5A25, 0.35), blur: 16, drop: 8)
    downArrow(context, center: CGPoint(x: badge.midX, y: badge.midY), height: 104, lineWidth: 28, color: color(0xFFFFFF))
}

/// One cloud, half here and half there: solid for what is on this Mac, outlined for what stays in iCloud.
/// `width` is the cloud's width on the 1024pt canvas (the tile is 824 wide).
func drawSplit(in context: CGContext, width: CGFloat = 680) {
    let tile = drawTile(context, colors: [color(0x4A3AD6), color(0x231C82), color(0x0C0F3D)], locations: [0, 0.5, 1])
    glow(context, in: tile, center: CGPoint(x: 400, y: 640), radius: 460, color: 0x7C8CFF, alpha: 0.45)

    // Centred on the tile; line weights follow the cloud's size.
    let scale = width / 680
    let shape = cloud(at: CGPoint(x: 512 - width / 2, y: 510 - 0.315 * width), width: width)
    let middle: CGFloat = 512
    let left = CGRect(x: 0, y: 0, width: middle, height: canvas)
    let right = CGRect(x: middle, y: 0, width: canvas - middle, height: canvas)

    // The outlined half: a faint body with a dashed edge.
    context.saveGState()
    context.clip(to: right)
    context.addPath(shape)
    context.setFillColor(color(0xFFFFFF, 0.10))
    context.fillPath()
    context.addPath(shape)
    context.clip()
    context.setStrokeColor(color(0xC9D2FF, 0.95))
    context.setLineWidth(44 * scale)   // half of it falls outside the clip, leaving the inner half as the line
    context.setLineDash(phase: 14 * scale, lengths: [46 * scale, 34 * scale])
    context.addPath(shape)
    context.strokePath()
    context.restoreGState()

    // The solid half.
    context.saveGState()
    context.clip(to: left)
    fill(context, shape, colors: [color(0xFFFFFF), color(0xDDE6FF)], shadow: color(0x05072A, 0.5), blur: 34 * scale, drop: 16 * scale)
    context.restoreGState()
}

let designs: [(name: String, title: String, draw: (CGContext) -> Void)] = [
    ("classic", "Classic", drawClassic),
    ("switch", "Switch", drawSwitch),
    ("folder", "Folder", drawFolder),
    ("split", "Half and half", { drawSplit(in: $0) }),
    ("split-a", "Cloud at 600", { drawSplit(in: $0, width: 600) }),
    ("split-b", "Cloud at 530", { drawSplit(in: $0, width: 530) }),
    ("split-c", "Cloud at 460", { drawSplit(in: $0, width: 460) }),
]

// MARK: Output

func render(_ draw: (CGContext) -> Void, size: Int) -> NSBitmapImageRep {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let context = NSGraphicsContext(bitmapImageRep: bitmap)!.cgContext
    context.scaleBy(x: CGFloat(size) / canvas, y: CGFloat(size) / canvas)
    draw(context)
    return bitmap
}

func write(_ bitmap: NSBitmapImageRep, to url: URL) {
    try! bitmap.representation(using: .png, properties: [:])!.write(to: url)
}

let arguments = Array(CommandLine.arguments.dropFirst())

if arguments.first == "--options" {
    let folder = URL(fileURLWithPath: arguments.dropFirst().first ?? ".")
    try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let options = designs.filter { $0.name.hasPrefix("split-") }

    // The side-by-side sheet: each design large, then at the sizes it has to survive in Finder and the Dock.
    let column = 600, height = 860
    let sheet = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: column * options.count, pixelsHigh: height, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let graphics = NSGraphicsContext(bitmapImageRep: sheet)!
    let context = graphics.cgContext
    context.setFillColor(color(0xECEDF1))
    context.fill(CGRect(x: 0, y: 0, width: column * options.count, height: height))
    context.interpolationQuality = .high

    for (index, option) in options.enumerated() {
        write(render(option.draw, size: 1024), to: folder.appendingPathComponent("\(option.name).png"))
        let x = CGFloat(index * column)
        let large = render(option.draw, size: 1024).cgImage!
        context.draw(large, in: CGRect(x: x + 60, y: 330, width: 480, height: 480))
        var smallX = x + 150
        for size in [128, 64, 32, 16] {
            // Rendered at twice the size and drawn down, as a Retina display would show it.
            let small = render(option.draw, size: size * 2).cgImage!
            context.draw(small, in: CGRect(x: smallX, y: 170 + CGFloat(128 - size) / 2, width: CGFloat(size), height: CGFloat(size)))
            smallX += CGFloat(size) + 28
        }
        NSGraphicsContext.current = graphics
        let label = NSAttributedString(string: "\(["A", "B", "C", "D"][index])  \(option.title)", attributes: [
            .font: NSFont.systemFont(ofSize: 34, weight: .semibold),
            .foregroundColor: NSColor(calibratedWhite: 0.15, alpha: 1),
        ])
        label.draw(at: CGPoint(x: x + (CGFloat(column) - label.size().width) / 2, y: 70))
        NSGraphicsContext.current = nil
    }
    write(sheet, to: folder.appendingPathComponent("preview.png"))
    print("wrote \(options.count) options and preview.png to \(folder.path)")
} else {
    let output = URL(fileURLWithPath: arguments.first ?? ".")
    let name = arguments.dropFirst().first ?? "classic"
    guard let design = designs.first(where: { $0.name == name }) else {
        print("unknown design “\(name)”; choose one of: \(designs.map(\.name).joined(separator: ", "))")
        exit(1)
    }
    for size in [16, 32, 64, 128, 256, 512, 1024] {
        write(render(design.draw, size: size), to: output.appendingPathComponent("icon_\(size).png"))
    }
    print("wrote the \(design.name) icon to \(output.path)")
}
