import AppKit
import CoreGraphics
import Foundation

func savePNG(_ image: NSImage, to path: String, pixelSize: NSSize) throws {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: Int(pixelSize.width),
        pixelsHigh: Int(pixelSize.height),
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return }

    rep.size = pixelSize
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    image.draw(in: NSRect(origin: .zero, size: pixelSize))
    NSGraphicsContext.restoreGraphicsState()

    if let png = rep.representation(using: .png, properties: [:]) {
        try png.write(to: URL(fileURLWithPath: path))
    }
}

func renderIcon(size: CGFloat) -> NSImage {
    NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
        guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
        let pad = size * 0.085
        let box = rect.insetBy(dx: pad, dy: pad)
        let corner = box.width * 0.225

        // Squircle base shadow & clip
        let bgPath = NSBezierPath(roundedRect: box, xRadius: corner, yRadius: corner)
        NSGraphicsContext.saveGraphicsState()
        bgPath.addClip()

        let colors = [
            NSColor(calibratedRed: 0.05, green: 0.07, blue: 0.13, alpha: 1.0).cgColor,
            NSColor(calibratedRed: 0.09, green: 0.06, blue: 0.18, alpha: 1.0).cgColor
        ] as CFArray
        let space = CGColorSpaceCreateDeviceRGB()
        if let grad = CGGradient(colorsSpace: space, colors: colors, locations: [0, 1]) {
            ctx.drawLinearGradient(
                grad,
                start: CGPoint(x: box.minX, y: box.maxY),
                end: CGPoint(x: box.maxX, y: box.minY),
                options: []
            )
        }

        // Ambient cyan glow
        if let glow = CGGradient(
            colorsSpace: space,
            colors: [
                NSColor(calibratedRed: 0.04, green: 0.85, blue: 0.98, alpha: 0.28).cgColor,
                NSColor.clear.cgColor
            ] as CFArray,
            locations: [0, 1]
        ) {
            ctx.drawRadialGradient(
                glow,
                startCenter: CGPoint(x: box.midX, y: box.midY),
                startRadius: 0,
                endCenter: CGPoint(x: box.midX, y: box.midY),
                endRadius: box.width * 0.48,
                options: []
            )
        }

        NSGraphicsContext.restoreGraphicsState()

        // Subtle glass border
        NSColor.white.withAlphaComponent(0.18).setStroke()
        bgPath.lineWidth = max(1, size * 0.012)
        bgPath.stroke()

        // Outer gauge track
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = box.width * 0.33
        let track = NSBezierPath()
        track.appendArc(withCenter: center, radius: radius, startAngle: 215, endAngle: -35, clockwise: true)
        track.lineWidth = size * 0.062
        track.lineCapStyle = .round
        NSColor.white.withAlphaComponent(0.10).setStroke()
        track.stroke()

        // Active neon gauge arc (Cyan -> Electric Blue -> Purple)
        let activeArc = NSBezierPath()
        activeArc.appendArc(withCenter: center, radius: radius, startAngle: 215, endAngle: 10, clockwise: true)
        activeArc.lineWidth = size * 0.064
        activeArc.lineCapStyle = .round
        NSColor(calibratedRed: 0.05, green: 0.88, blue: 0.99, alpha: 1.0).setStroke()
        activeArc.stroke()

        let activeArc2 = NSBezierPath()
        activeArc2.appendArc(withCenter: center, radius: radius, startAngle: 85, endAngle: 10, clockwise: true)
        activeArc2.lineWidth = size * 0.064
        activeArc2.lineCapStyle = .round
        NSColor(calibratedRed: 0.68, green: 0.34, blue: 0.98, alpha: 1.0).setStroke()
        activeArc2.stroke()

        // Center ECG Pulse Waveform
        let pulse = NSBezierPath()
        let w = box.width * 0.44
        let startX = center.x - w * 0.5
        let midY = center.y - size * 0.01
        pulse.move(to: CGPoint(x: startX, y: midY))
        pulse.line(to: CGPoint(x: startX + w * 0.22, y: midY))
        pulse.line(to: CGPoint(x: startX + w * 0.36, y: midY + box.height * 0.17))
        pulse.line(to: CGPoint(x: startX + w * 0.52, y: midY - box.height * 0.16))
        pulse.line(to: CGPoint(x: startX + w * 0.68, y: midY + box.height * 0.09))
        pulse.line(to: CGPoint(x: startX + w * 0.78, y: midY))
        pulse.line(to: CGPoint(x: startX + w, y: midY))
        pulse.lineWidth = size * 0.042
        pulse.lineCapStyle = .round
        pulse.lineJoinStyle = .round

        NSColor(calibratedRed: 0.18, green: 0.95, blue: 0.78, alpha: 1.0).setStroke()
        pulse.stroke()

        return true
    }
}

func renderDMGBackground() -> NSImage {
    let w: CGFloat = 640
    let h: CGFloat = 380
    return NSImage(size: NSSize(width: w, height: h), flipped: false) { rect in
        guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
        let space = CGColorSpaceCreateDeviceRGB()
        if let grad = CGGradient(
            colorsSpace: space,
            colors: [
                NSColor(calibratedRed: 0.06, green: 0.07, blue: 0.11, alpha: 1.0).cgColor,
                NSColor(calibratedRed: 0.09, green: 0.08, blue: 0.15, alpha: 1.0).cgColor
            ] as CFArray,
            locations: [0, 1]
        ) {
            ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: h), end: CGPoint(x: w, y: 0), options: [])
        }

        let title = "iPulse" as NSString
        let titleAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 24, weight: .bold),
            .foregroundColor: NSColor.white
        ]
        let tSize = title.size(withAttributes: titleAttrs)
        title.draw(at: CGPoint(x: (w - tSize.width) / 2, y: h - 56), withAttributes: titleAttrs)

        let sub = "Rendimiento en Tiempo Real • Ágil, Visual y Nativo" as NSString
        let subAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12.5, weight: .medium),
            .foregroundColor: NSColor(calibratedRed: 0.05, green: 0.85, blue: 0.98, alpha: 0.9)
        ]
        let sSize = sub.size(withAttributes: subAttrs)
        sub.draw(at: CGPoint(x: (w - sSize.width) / 2, y: h - 78), withAttributes: subAttrs)

        // Arrow in middle
        let arrow = NSBezierPath()
        arrow.move(to: CGPoint(x: w * 0.44, y: h * 0.47))
        arrow.line(to: CGPoint(x: w * 0.56, y: h * 0.47))
        arrow.move(to: CGPoint(x: w * 0.53, y: h * 0.50))
        arrow.line(to: CGPoint(x: w * 0.56, y: h * 0.47))
        arrow.line(to: CGPoint(x: w * 0.53, y: h * 0.44))
        arrow.lineWidth = 3.5
        arrow.lineCapStyle = .round
        arrow.lineJoinStyle = .round
        NSColor(calibratedRed: 0.05, green: 0.85, blue: 0.98, alpha: 0.85).setStroke()
        arrow.stroke()

        let hint = "Arrastra iPulse a la carpeta Aplicaciones para instalar" as NSString
        let hintAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 11.5, weight: .regular),
            .foregroundColor: NSColor.white.withAlphaComponent(0.6)
        ]
        let hSize = hint.size(withAttributes: hintAttrs)
        hint.draw(at: CGPoint(x: (w - hSize.width) / 2, y: 26), withAttributes: hintAttrs)

        return true
    }
}

let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "./build"
let iconsetDir = "\(outDir)/AppIcon.iconset"
try FileManager.default.createDirectory(atPath: iconsetDir, withIntermediateDirectories: true)

let specs: [(String, CGFloat)] = [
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
    let img = renderIcon(size: px)
    try savePNG(img, to: "\(iconsetDir)/\(name)", pixelSize: NSSize(width: px, height: px))
}

let bg = renderDMGBackground()
try savePNG(bg, to: "\(outDir)/dmg-background.png", pixelSize: NSSize(width: 640, height: 380))
print("Assets generated in \(outDir)")
