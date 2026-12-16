import SwiftUI
import AppKit

// MARK: - Theme & Palette

enum PulseTheme {
    static let bgCanvas = Color(red: 0.05, green: 0.06, blue: 0.09)
    static let cardBg = Color(red: 0.09, green: 0.10, blue: 0.15).opacity(0.88)
    static let cardBgElevated = Color(red: 0.12, green: 0.14, blue: 0.20).opacity(0.92)
    static let cardBorder = Color.white.opacity(0.09)

    static let cyan = Color(red: 0.05, green: 0.85, blue: 0.98)
    static let blue = Color(red: 0.23, green: 0.51, blue: 0.98)
    static let purple = Color(red: 0.68, green: 0.34, blue: 0.98)
    static let magenta = Color(red: 0.95, green: 0.27, blue: 0.62)
    static let emerald = Color(red: 0.16, green: 0.85, blue: 0.58)
    static let amber = Color(red: 0.98, green: 0.72, blue: 0.16)
    static let orange = Color(red: 0.99, green: 0.52, blue: 0.18)
    static let coral = Color(red: 0.98, green: 0.30, blue: 0.36)

    static func loadColor(_ pct: Double) -> Color {
        if pct >= 85 { return coral }
        if pct >= 65 { return amber }
        return emerald
    }

    static func pressureInfo(_ level: Int, usedPct: Double) -> (String, Color) {
        if level >= 4 || usedPct >= 92 {
            return ("Crítica", coral)
        } else if level >= 2 || usedPct >= 78 {
            return ("Moderada", amber)
        } else {
            return ("Óptima", emerald)
        }
    }

    static func thermalColor(_ severity: Int) -> Color {
        switch severity {
        case 0: return emerald
        case 1: return amber
        case 2: return orange
        default: return coral
        }
    }
}

// MARK: - Glass Card Container

struct GlassCard<Content: View>: View {
    var padding: CGFloat = 14
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(PulseTheme.cardBg)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.16), Color.white.opacity(0.04)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1
                            )
                    )
            )
    }
}

// MARK: - Neon Arc Gauge

struct NeonArcGauge: View {
    let title: String
    let valueText: String
    let subtitle: String
    let percent: Double // 0...100
    let gradientColors: [Color]
    var size: CGFloat = 94
    var lineWidth: CGFloat = 8.5

    var body: some View {
        let clamped = min(1.0, max(0.0, percent / 100.0))
        ZStack {
            Circle()
                .trim(from: 0.14, to: 0.86)
                .stroke(
                    Color.white.opacity(0.08),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(90))

            Circle()
                .trim(from: 0.14, to: 0.14 + 0.72 * clamped)
                .stroke(
                    AngularGradient(
                        gradient: Gradient(colors: gradientColors),
                        center: .center,
                        startAngle: .degrees(135),
                        endAngle: .degrees(405)
                    ),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(90))
                .shadow(color: (gradientColors.last ?? .cyan).opacity(0.45), radius: 6)

            VStack(spacing: 1) {
                Text(valueText)
                    .font(.system(size: size * 0.21, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                Text(title)
                    .font(.system(size: size * 0.115, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.65))
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: size * 0.10, weight: .medium, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(gradientColors.first ?? .cyan)
                }
            }
            .offset(y: 2)
        }
        .frame(width: size, height: size)
    }
}

// MARK: - High-Performance GPU Canvas Live Area Chart

struct LiveAreaChart: View {
    let primary: [Double]
    var secondary: [Double]? = nil
    let primaryColor: Color
    var secondaryColor: Color = .orange
    /// Pass `100` for fixed percentage scale, or `nil` for dynamic auto-scale (e.g. network/disk/watts)
    var fixedMax: Double? = 100.0
    var minFloor: Double = 1024.0
    var showGrid: Bool = true

    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height
            guard w > 4, h > 4 else { return }

            if showGrid {
                var gridPath = Path()
                for step in 1...3 {
                    let y = h * CGFloat(step) / 4.0
                    gridPath.move(to: CGPoint(x: 0, y: y))
                    gridPath.addLine(to: CGPoint(x: w, y: y))
                }
                context.stroke(
                    gridPath,
                    with: .color(Color.white.opacity(0.06)),
                    style: StrokeStyle(lineWidth: 1, dash: [3, 4])
                )
            }

            let maxVal: Double = {
                if let fixed = fixedMax { return max(1.0, fixed) }
                let pMax = primary.max() ?? 0
                let sMax = secondary?.max() ?? 0
                return max(minFloor, max(pMax, sMax) * 1.15)
            }()

            if let sec = secondary, sec.count > 1 {
                drawSeries(
                    context: &context,
                    values: sec,
                    maxVal: maxVal,
                    size: size,
                    color: secondaryColor,
                    fillTopOpacity: 0.22,
                    lineWidth: 1.7
                )
            }

            if primary.count > 1 {
                drawSeries(
                    context: &context,
                    values: primary,
                    maxVal: maxVal,
                    size: size,
                    color: primaryColor,
                    fillTopOpacity: 0.32,
                    lineWidth: 2.1
                )
            }
        }
    }

    private func drawSeries(
        context: inout GraphicsContext,
        values: [Double],
        maxVal: Double,
        size: CGSize,
        color: Color,
        fillTopOpacity: Double,
        lineWidth: CGFloat
    ) {
        let w = size.width
        let h = size.height
        let count = values.count
        let stepX = w / CGFloat(max(1, count - 1))

        var points: [CGPoint] = []
        points.reserveCapacity(count)
        for (i, v) in values.enumerated() {
            let norm = min(1.0, max(0.0, v / maxVal))
            let x = CGFloat(i) * stepX
            let y = h - CGFloat(norm) * (h - 4) - 2
            points.append(CGPoint(x: x, y: y))
        }

        var linePath = Path()
        linePath.move(to: points[0])
        for i in 1..<points.count {
            let prev = points[i - 1]
            let cur = points[i]
            let midX = (prev.x + cur.x) * 0.5
            linePath.addCurve(
                to: cur,
                control1: CGPoint(x: midX, y: prev.y),
                control2: CGPoint(x: midX, y: cur.y)
            )
        }

        var areaPath = linePath
        areaPath.addLine(to: CGPoint(x: w, y: h))
        areaPath.addLine(to: CGPoint(x: 0, y: h))
        areaPath.closeSubpath()

        context.fill(
            areaPath,
            with: .linearGradient(
                Gradient(colors: [color.opacity(fillTopOpacity), color.opacity(0.01)]),
                startPoint: CGPoint(x: w * 0.5, y: 0),
                endPoint: CGPoint(x: w * 0.5, y: h)
            )
        )

        context.stroke(
            linePath,
            with: .color(color),
            style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
        )

        // Glowing live dot on latest point
        if let last = points.last {
            let dotRect = CGRect(x: last.x - 3, y: last.y - 3, width: 6, height: 6)
            context.fill(Path(ellipseIn: dotRect), with: .color(color))
        }
    }
}

// MARK: - Zero-Layout GPU Canvas Progress Bar

struct NeonBar: View {
    let percent: Double // 0...100
    var colors: [Color]
    var height: CGFloat = 6

    var body: some View {
        Canvas { ctx, size in
            let r = size.height * 0.5
            let track = Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: r)
            ctx.fill(track, with: .color(Color.white.opacity(0.08)))

            let frac = min(1.0, max(0.0, percent / 100.0))
            let fillW = max(size.height, size.width * CGFloat(frac))
            if frac > 0.005 {
                let fillRect = CGRect(x: 0, y: 0, width: min(size.width, fillW), height: size.height)
                let fillPath = Path(roundedRect: fillRect, cornerRadius: r)
                ctx.fill(
                    fillPath,
                    with: .linearGradient(
                        Gradient(colors: colors),
                        startPoint: .zero,
                        endPoint: CGPoint(x: fillRect.width, y: 0)
                    )
                )
            }
        }
        .frame(height: height)
    }
}

// MARK: - Per-Core Mini Equalizer Bar Strip (for Popover, Single Canvas)

struct CompactCoresStrip: View {
    let cores: [CoreMetric]

    var body: some View {
        VStack(spacing: 3) {
            Canvas { ctx, size in
                guard !cores.isEmpty else { return }
                let spacing: CGFloat = 5
                let totalSpacing = spacing * CGFloat(max(0, cores.count - 1))
                let barW = max(4, (size.width - totalSpacing) / CGFloat(cores.count))
                let h = size.height

                for (idx, core) in cores.enumerated() {
                    let x = CGFloat(idx) * (barW + spacing)
                    let trackRect = CGRect(x: x, y: 0, width: barW, height: h)
                    ctx.fill(Path(roundedRect: trackRect, cornerRadius: 3), with: .color(Color.white.opacity(0.07)))

                    let fillH = max(3, h * CGFloat(min(100, max(0, core.usage)) / 100.0))
                    let fillRect = CGRect(x: x, y: h - fillH, width: barW, height: fillH)
                    let gradColors = core.isPerformance
                        ? [PulseTheme.cyan, PulseTheme.blue]
                        : [PulseTheme.emerald, PulseTheme.emerald.opacity(0.75)]
                    ctx.fill(
                        Path(roundedRect: fillRect, cornerRadius: 3),
                        with: .linearGradient(
                            Gradient(colors: gradColors),
                            startPoint: CGPoint(x: x, y: h - fillH),
                            endPoint: CGPoint(x: x, y: h)
                        )
                    )
                }
            }
            .frame(height: 34)

            HStack(spacing: 5) {
                ForEach(cores) { core in
                    Text(core.label)
                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(core.isPerformance ? PulseTheme.cyan : PulseTheme.emerald)
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }
}

// MARK: - Stacked Memory Ribbon (Single Canvas)

struct MemoryBreakdownBar: View {
    let appBytes: UInt64
    let wiredBytes: UInt64
    let compressedBytes: UInt64
    let totalBytes: UInt64

    var body: some View {
        Canvas { ctx, size in
            let r = size.height * 0.5
            let fullRect = CGRect(origin: .zero, size: size)
            let clipPath = Path(roundedRect: fullRect, cornerRadius: r)
            ctx.fill(clipPath, with: .color(Color.white.opacity(0.08)))
            ctx.clip(to: clipPath)

            let total = Double(max(1, totalBytes))
            let appW = size.width * CGFloat(min(1.0, Double(appBytes) / total))
            let wiredW = size.width * CGFloat(min(1.0, Double(wiredBytes) / total))
            let compW = size.width * CGFloat(min(1.0, Double(compressedBytes) / total))

            var cursor: CGFloat = 0
            if appW > 0.5 {
                ctx.fill(Path(CGRect(x: cursor, y: 0, width: appW, height: size.height)), with: .color(PulseTheme.cyan))
                cursor += appW + 1
            }
            if wiredW > 0.5 {
                ctx.fill(Path(CGRect(x: cursor, y: 0, width: wiredW, height: size.height)), with: .color(PulseTheme.amber))
                cursor += wiredW + 1
            }
            if compW > 0.5 {
                ctx.fill(Path(CGRect(x: cursor, y: 0, width: compW, height: size.height)), with: .color(PulseTheme.purple))
            }
        }
        .frame(height: 8)
    }
}

// MARK: - Menu Bar Retina Renderer (Zero-jitter CoreGraphics NSImage)

enum MenuBarRenderer {
    @MainActor private static var lastSignature: String = ""
    @MainActor private static var lastImage: NSImage? = nil

    @MainActor
    static func renderStatusImage(snapshot: SystemSnapshot, style: MenuBarDisplayStyle) -> NSImage {
        let sig: String
        switch style {
        case .minimal:
            sig = String(format: "min:%2.0f", snapshot.cpuTotal)
        case .compact:
            sig = String(format: "cmp:%2.0f:%2.0f:%2.0f", snapshot.cpuTotal, snapshot.memUsedPercent, snapshot.gpu.deviceUtilization)
        case .full:
            sig = String(
                format: "ful:%2.0f:%2.0f:%2.0f:%4.1f:%@:%@",
                snapshot.cpuTotal,
                snapshot.gpu.deviceUtilization,
                snapshot.memUsedPercent,
                snapshot.power.systemWatts,
                ByteFmt.compactSpeed(snapshot.netDownBytesPerSec),
                ByteFmt.compactSpeed(snapshot.netUpBytesPerSec)
            )
        }

        if sig == lastSignature, let cached = lastImage {
            return cached
        }

        let rendered: NSImage
        switch style {
        case .minimal:
            rendered = renderMinimal(snapshot: snapshot)
        case .compact:
            rendered = renderCompact(snapshot: snapshot)
        case .full:
            rendered = renderFull(snapshot: snapshot)
        }
        lastSignature = sig
        lastImage = rendered
        return rendered
    }

    @MainActor
    private static func renderMinimal(snapshot: SystemSnapshot) -> NSImage {
        let cpuText = String(format: "%2.0f%%", snapshot.cpuTotal)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 11.0, weight: .semibold),
            .foregroundColor: NSColor.labelColor
        ]
        let tSize = (cpuText as NSString).size(withAttributes: attrs)
        let width: CGFloat = ceil(20 + tSize.width + 4)
        let height: CGFloat = 20
        let img = NSImage(size: NSSize(width: width, height: height), flipped: false) { _ in
            drawPulseGlyph(origin: CGPoint(x: 2, y: 3), cpuPct: snapshot.cpuTotal)
            let yPos = floor((height - tSize.height) * 0.5)
            (cpuText as NSString).draw(at: CGPoint(x: 20, y: yPos), withAttributes: attrs)
            return true
        }
        img.isTemplate = false
        return img
    }

    @MainActor
    private static func renderCompact(snapshot: SystemSnapshot) -> NSImage {
        let text = String(format: "CPU %2.0f%%  RAM %2.0f%%", snapshot.cpuTotal, snapshot.memUsedPercent)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .semibold),
            .foregroundColor: NSColor.labelColor
        ]
        let textSize = (text as NSString).size(withAttributes: attrs)
        let width = ceil(22 + textSize.width + 4)
        let height: CGFloat = 20

        let img = NSImage(size: NSSize(width: width, height: height), flipped: false) { _ in
            drawDualMiniBars(x: 3, cpu: snapshot.cpuTotal, ram: snapshot.memUsedPercent, gpu: snapshot.gpu.deviceUtilization, height: height)
            let yPos = floor((height - textSize.height) * 0.5)
            (text as NSString).draw(at: CGPoint(x: 20, y: yPos), withAttributes: attrs)
            return true
        }
        img.isTemplate = false
        return img
    }

    @MainActor
    private static func renderFull(snapshot: SystemSnapshot) -> NSImage {
        let topFont = NSFont.monospacedDigitSystemFont(ofSize: 8.1, weight: .bold)
        let subFont = NSFont.monospacedDigitSystemFont(ofSize: 8.1, weight: .semibold)

        let col1Top = String(format: "CPU %2.0f%%", snapshot.cpuTotal)
        let col1Bot = String(format: "GPU %2.0f%%", snapshot.gpu.deviceUtilization)

        let col2Top = String(format: "RAM %2.0f%%", snapshot.memUsedPercent)
        let col2Bot = snapshot.power.systemWatts > 0.1
            ? String(format: "⚡%4.1fW", snapshot.power.systemWatts)
            : (snapshot.power.hasBattery ? String(format: "BAT %2.0f%%", snapshot.power.batteryPercent) : "NOMINAL")

        let col3Top = "↓" + ByteFmt.compactSpeed(snapshot.netDownBytesPerSec)
        let col3Bot = "↑" + ByteFmt.compactSpeed(snapshot.netUpBytesPerSec)

        let primaryAttrs: [NSAttributedString.Key: Any] = [
            .font: topFont,
            .foregroundColor: NSColor.labelColor
        ]
        let secondaryAttrs: [NSAttributedString.Key: Any] = [
            .font: subFont,
            .foregroundColor: NSColor.labelColor.withAlphaComponent(0.82)
        ]

        let width: CGFloat = 162
        // 19pt height sits centered inside macOS 22pt/24pt NSStatusBarButton with generous top & bottom padding so nothing clips
        let height: CGFloat = 19

        let img = NSImage(size: NSSize(width: width, height: height), flipped: false) { _ in
            drawDualMiniBars(x: 2, cpu: snapshot.cpuTotal, ram: snapshot.memUsedPercent, gpu: snapshot.gpu.deviceUtilization, height: height)

            let topY: CGFloat = 9.0
            let botY: CGFloat = 0.2

            (col1Top as NSString).draw(at: CGPoint(x: 18, y: topY), withAttributes: primaryAttrs)
            (col1Bot as NSString).draw(at: CGPoint(x: 18, y: botY), withAttributes: secondaryAttrs)

            (col2Top as NSString).draw(at: CGPoint(x: 66, y: topY), withAttributes: primaryAttrs)
            (col2Bot as NSString).draw(at: CGPoint(x: 66, y: botY), withAttributes: secondaryAttrs)

            (col3Top as NSString).draw(at: CGPoint(x: 116, y: topY), withAttributes: primaryAttrs)
            (col3Bot as NSString).draw(at: CGPoint(x: 116, y: botY), withAttributes: secondaryAttrs)
            return true
        }
        img.isTemplate = false
        return img
    }

    private static func drawDualMiniBars(x: CGFloat, cpu: Double, ram: Double, gpu: Double, height: CGFloat) {
        let values: [(Double, NSColor)] = [
            (cpu, NSColor(calibratedRed: 0.05, green: 0.85, blue: 0.98, alpha: 1.0)),
            (gpu, NSColor(calibratedRed: 0.72, green: 0.38, blue: 0.98, alpha: 1.0)),
            (ram, ram >= 85
                ? NSColor(calibratedRed: 0.98, green: 0.32, blue: 0.36, alpha: 1.0)
                : NSColor(calibratedRed: 0.16, green: 0.85, blue: 0.58, alpha: 1.0))
        ]
        let barW: CGFloat = 3.0
        let maxH: CGFloat = height - 5.0
        let yBase: CGFloat = 2.5

        for (idx, item) in values.enumerated() {
            let bx = x + CGFloat(idx) * 4.5
            let track = NSBezierPath(roundedRect: NSRect(x: bx, y: yBase, width: barW, height: maxH), xRadius: 1.5, yRadius: 1.5)
            NSColor.labelColor.withAlphaComponent(0.18).setFill()
            track.fill()

            let h = max(2.5, maxH * CGFloat(min(100, max(0, item.0)) / 100.0))
            let fill = NSBezierPath(roundedRect: NSRect(x: bx, y: yBase, width: barW, height: h), xRadius: 1.5, yRadius: 1.5)
            item.1.setFill()
            fill.fill()
        }
    }

    private static func drawPulseGlyph(origin: CGPoint, cpuPct: Double) {
        let path = NSBezierPath()
        path.lineWidth = 1.8
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        path.move(to: CGPoint(x: origin.x, y: origin.y + 7))
        path.line(to: CGPoint(x: origin.x + 3.5, y: origin.y + 7))
        path.line(to: CGPoint(x: origin.x + 6, y: origin.y + 13))
        path.line(to: CGPoint(x: origin.x + 9, y: origin.y + 1.5))
        path.line(to: CGPoint(x: origin.x + 11.5, y: origin.y + 9.5))
        path.line(to: CGPoint(x: origin.x + 14.5, y: origin.y + 7))

        let color = cpuPct >= 80
            ? NSColor(calibratedRed: 0.98, green: 0.32, blue: 0.36, alpha: 1)
            : NSColor(calibratedRed: 0.05, green: 0.85, blue: 0.98, alpha: 1)
        color.setStroke()
        path.stroke()
    }
}
