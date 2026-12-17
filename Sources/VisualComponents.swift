import SwiftUI
import AppKit

// MARK: - Dynamic Pro Theme & Palette Bridge

@MainActor
enum PulseTheme {
    static var settings: ProVisualSettings = ProVisualSettings()

    private static var pal: ThemePalette { settings.activePalette }

    static var bgCanvas: Color { pal.canvasBg.color }
    static var cardBg: Color { pal.cardBg.color.opacity(settings.cardGlassOpacity) }
    static var cardBorder: Color { Color.white.opacity(0.10) }

    static var cyan: Color { pal.primary.color }
    static var blue: Color { pal.primaryAlt.color }
    static var purple: Color { pal.secondary.color }
    static var magenta: Color { pal.secondaryAlt.color }
    static var emerald: Color { pal.positive.color }
    static var amber: Color { pal.warning.color }
    static var orange: Color { pal.warning.color }
    static var coral: Color { pal.critical.color }

    static func loadColor(_ pct: Double) -> Color {
        if pct >= 85 { return coral }
        if pct >= 65 { return amber }
        return emerald
    }

    static func pressureInfo(_ level: Int, usedPct: Double, swapUsedBytes: UInt64 = 0) -> (String, Color) {
        if level >= 4 || usedPct >= 92 {
            return (L10n.lblPressureCrit, coral)
        } else if level >= 2 || usedPct >= 82 || swapUsedBytes >= 1_610_612_736 {
            return (L10n.lblPressureMod, amber)
        } else {
            return (L10n.lblPressureOpt, emerald)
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
                                    colors: [Color.white.opacity(0.17), Color.white.opacity(0.04)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1
                            )
                    )
            )
    }
}

// MARK: - Seamless Neon Arc Gauge (Fixed 50°..310° AngularGradient — zero wrap seam!)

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
        let glowEnabled = PulseTheme.settings.neonGlow
        ZStack {
            Circle()
                .trim(from: 0.14, to: 0.86)
                .stroke(
                    Color.white.opacity(0.08),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(90))

            // trim(0.14..0.86) spans 50.4°..309.6° in local unrotated space.
            // Mapping AngularGradient to 48°..312° places the wrap seam inside the hidden bottom gap!
            Circle()
                .trim(from: 0.14, to: 0.14 + 0.72 * clamped)
                .stroke(
                    AngularGradient(
                        gradient: Gradient(colors: gradientColors),
                        center: .center,
                        startAngle: .degrees(48),
                        endAngle: .degrees(312)
                    ),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(90))
                .shadow(
                    color: glowEnabled ? (gradientColors.last ?? .cyan).opacity(0.42) : .clear,
                    radius: glowEnabled ? 6 : 0
                )

            VStack(spacing: 1.5) {
                Text(valueText)
                    .font(.system(size: size * 0.21, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .animation(.easeOut(duration: 0.22), value: valueText)
                    .foregroundStyle(.white)
                Text(title)
                    .font(.system(size: size * 0.105, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.65))
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: size * 0.095, weight: .semibold, design: .monospaced))
                        .foregroundStyle(gradientColors.first ?? .cyan)
                        .lineLimit(1)
                }
            }
            .offset(y: 2)
        }
        .frame(width: size, height: size)
    }
}

// MARK: - High-Performance GPU Canvas Live Chart (Smooth Bezier / Technical Sharp / Digital Bars)

struct LiveAreaChart: View {
    let primary: [Double]
    var secondary: [Double]? = nil
    let primaryColor: Color
    var secondaryColor: Color = .orange
    var fixedMax: Double? = 100.0
    var minFloor: Double = 1024.0

    var body: some View {
        let renderStyle = PulseTheme.settings.chartStyle
        let showGrid = PulseTheme.settings.showChartGrid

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

            if renderStyle == .bars {
                if let sec = secondary, sec.count > 1 {
                    drawBars(context: &context, values: sec, maxVal: maxVal, size: size, color: secondaryColor.opacity(0.55))
                }
                if primary.count > 1 {
                    drawBars(context: &context, values: primary, maxVal: maxVal, size: size, color: primaryColor)
                }
            } else {
                let smooth = (renderStyle == .smooth)
                if let sec = secondary, sec.count > 1 {
                    drawSeries(
                        context: &context,
                        values: sec,
                        maxVal: maxVal,
                        size: size,
                        color: secondaryColor,
                        fillTopOpacity: 0.22,
                        lineWidth: 1.7,
                        smooth: smooth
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
                        lineWidth: 2.1,
                        smooth: smooth
                    )
                }
            }
        }
    }

    private func drawBars(
        context: inout GraphicsContext,
        values: [Double],
        maxVal: Double,
        size: CGSize,
        color: Color
    ) {
        let count = values.count
        let gap: CGFloat = 1.5
        let barW = max(1.5, (size.width - gap * CGFloat(max(0, count - 1))) / CGFloat(count))
        for (i, v) in values.enumerated() {
            let norm = min(1.0, max(0.0, v / maxVal))
            let bh = max(1.5, CGFloat(norm) * (size.height - 2))
            let x = CGFloat(i) * (barW + gap)
            let rect = CGRect(x: x, y: size.height - bh, width: barW, height: bh)
            context.fill(
                Path(roundedRect: rect, cornerRadius: min(2, barW * 0.45)),
                with: .linearGradient(
                    Gradient(colors: [color, color.opacity(0.35)]),
                    startPoint: CGPoint(x: x, y: size.height - bh),
                    endPoint: CGPoint(x: x, y: size.height)
                )
            )
        }
    }

    private func drawSeries(
        context: inout GraphicsContext,
        values: [Double],
        maxVal: Double,
        size: CGSize,
        color: Color,
        fillTopOpacity: Double,
        lineWidth: CGFloat,
        smooth: Bool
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
        if smooth {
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
        } else {
            for i in 1..<points.count {
                linePath.addLine(to: points[i])
            }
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

// MARK: - Per-Core Mini Equalizer Bar Strip (Single Canvas)

struct CompactCoresStrip: View {
    let cores: [CoreMetric]

    var body: some View {
        let pTop = PulseTheme.cyan
        let pBot = PulseTheme.blue
        let eColor = PulseTheme.emerald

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
                        ? [pTop, pBot]
                        : [eColor, eColor.opacity(0.75)]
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
                        .foregroundStyle(core.isPerformance ? pTop : eColor)
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }
}

// MARK: - Exact 100%-Sum Stacked Memory Ribbon (Apps + Wired + Compressed + Purgable Cache + Pure Free)

struct MemoryBreakdownBar: View {
    let appBytes: UInt64
    let wiredBytes: UInt64
    let compressedBytes: UInt64
    var cachedBytes: UInt64 = 0
    let totalBytes: UInt64

    var body: some View {
        let cApp = PulseTheme.cyan
        let cWired = PulseTheme.amber
        let cComp = PulseTheme.purple
        let cCache = PulseTheme.blue.opacity(0.45)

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
            let cacheW = size.width * CGFloat(min(1.0, Double(cachedBytes) / total))

            var cursor: CGFloat = 0
            if appW > 0.5 {
                ctx.fill(Path(CGRect(x: cursor, y: 0, width: appW, height: size.height)), with: .color(cApp))
                cursor += appW + 1
            }
            if wiredW > 0.5 {
                ctx.fill(Path(CGRect(x: cursor, y: 0, width: wiredW, height: size.height)), with: .color(cWired))
                cursor += wiredW + 1
            }
            if compW > 0.5 {
                ctx.fill(Path(CGRect(x: cursor, y: 0, width: compW, height: size.height)), with: .color(cComp))
                cursor += compW + 1
            }
            if cacheW > 0.5, cursor < size.width {
                let rem = min(cacheW, size.width - cursor)
                ctx.fill(Path(CGRect(x: cursor, y: 0, width: rem, height: size.height)), with: .color(cCache))
            }
        }
        .frame(height: 8)
    }
}

// MARK: - Menu Bar Retina Renderer (Dynamic Modules + Theme Palette + Memoized Bitmap)

enum MenuBarRenderer {
    @MainActor private static var lastSignature: String = ""
    @MainActor private static var lastImage: NSImage? = nil

    @MainActor
    static func invalidateCache() {
        lastSignature = ""
        lastImage = nil
    }

    @MainActor
    static func renderStatusImage(snapshot: SystemSnapshot, style: MenuBarDisplayStyle) -> NSImage {
        let pal = PulseTheme.settings.activePalette
        let mbCfg = PulseTheme.settings.menuBarConfig
        let palKey = "\(PulseTheme.settings.preset.rawValue):\(Int(pal.primary.r*100)):\(Int(pal.secondary.r*100))"

        let sig: String
        switch style {
        case .minimal:
            sig = "\(palKey):min:\(Int(snapshot.cpuTotal.rounded()))"
        case .compact:
            sig = "\(palKey):cmp:\(Int(snapshot.cpuTotal.rounded())):\(Int(snapshot.memUsedPercent.rounded())):\(Int(snapshot.gpu.deviceUtilization.rounded()))"
        case .full:
            sig = String(
                format: "%@:ful:%d%d%d%d%d%d:%2.0f:%2.0f:%2.0f:%4.1f:%@:%@",
                palKey,
                mbCfg.showMiniBars ? 1 : 0,
                mbCfg.showCPU ? 1 : 0,
                mbCfg.showGPU ? 1 : 0,
                mbCfg.showRAM ? 1 : 0,
                mbCfg.showPower ? 1 : 0,
                mbCfg.showNetwork ? 1 : 0,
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
            rendered = renderMinimal(snapshot: snapshot, pal: pal)
        case .compact:
            rendered = renderCompact(snapshot: snapshot, pal: pal)
        case .full:
            rendered = renderFull(snapshot: snapshot, pal: pal, cfg: mbCfg)
        }
        lastSignature = sig
        lastImage = rendered
        return rendered
    }

    @MainActor
    private static func renderMinimal(snapshot: SystemSnapshot, pal: ThemePalette) -> NSImage {
        let cpuText = String(format: "%2.0f%%", snapshot.cpuTotal)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 11.0, weight: .semibold),
            .foregroundColor: NSColor.labelColor
        ]
        let tSize = (cpuText as NSString).size(withAttributes: attrs)
        let width: CGFloat = ceil(20 + tSize.width + 4)
        let height: CGFloat = 20
        let img = NSImage(size: NSSize(width: width, height: height), flipped: false) { _ in
            drawPulseGlyph(origin: CGPoint(x: 2, y: 3), cpuPct: snapshot.cpuTotal, pal: pal)
            let yPos = floor((height - tSize.height) * 0.5)
            (cpuText as NSString).draw(at: CGPoint(x: 20, y: yPos), withAttributes: attrs)
            return true
        }
        img.isTemplate = false
        return img
    }

    @MainActor
    private static func renderCompact(snapshot: SystemSnapshot, pal: ThemePalette) -> NSImage {
        let text = String(format: "CPU %2.0f%%  RAM %2.0f%%", snapshot.cpuTotal, snapshot.memUsedPercent)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .semibold),
            .foregroundColor: NSColor.labelColor
        ]
        let textSize = (text as NSString).size(withAttributes: attrs)
        let width = ceil(22 + textSize.width + 4)
        let height: CGFloat = 20

        let img = NSImage(size: NSSize(width: width, height: height), flipped: false) { _ in
            drawDualMiniBars(x: 3, cpu: snapshot.cpuTotal, ram: snapshot.memUsedPercent, gpu: snapshot.gpu.deviceUtilization, height: height, pal: pal)
            let yPos = floor((height - textSize.height) * 0.5)
            (text as NSString).draw(at: CGPoint(x: 20, y: yPos), withAttributes: attrs)
            return true
        }
        img.isTemplate = false
        return img
    }

    @MainActor
    private static func renderFull(snapshot: SystemSnapshot, pal: ThemePalette, cfg: MenuBarComponentsConfig) -> NSImage {
        let topFont = NSFont.monospacedDigitSystemFont(ofSize: 8.1, weight: .bold)
        let subFont = NSFont.monospacedDigitSystemFont(ofSize: 8.1, weight: .semibold)
        let singleFont = NSFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .semibold)

        let primaryAttrs: [NSAttributedString.Key: Any] = [.font: topFont, .foregroundColor: NSColor.labelColor]
        let secondaryAttrs: [NSAttributedString.Key: Any] = [.font: subFont, .foregroundColor: NSColor.labelColor.withAlphaComponent(0.82)]
        let singleAttrs: [NSAttributedString.Key: Any] = [.font: singleFont, .foregroundColor: NSColor.labelColor]

        // Build dynamic columns based on enabled menu bar modules
        var columns: [(top: String?, bot: String?)] = []
        if cfg.showCPU || cfg.showGPU {
            let t = cfg.showCPU ? String(format: "CPU %2.0f%%", snapshot.cpuTotal) : nil
            let b = cfg.showGPU ? String(format: "GPU %2.0f%%", snapshot.gpu.deviceUtilization) : nil
            columns.append((t, b))
        }
        if cfg.showRAM || cfg.showPower {
            let t = cfg.showRAM ? String(format: "RAM %2.0f%%", snapshot.memUsedPercent) : nil
            let pwrStr = snapshot.power.systemWatts > 0.1
                ? String(format: "⚡%4.1fW", snapshot.power.systemWatts)
                : (snapshot.power.hasBattery ? String(format: "BAT %2.0f%%", snapshot.power.batteryPercent) : "NOMINAL")
            let b = cfg.showPower ? pwrStr : nil
            columns.append((t, b))
        }
        if cfg.showNetwork {
            columns.append(("↓" + ByteFmt.compactSpeed(snapshot.netDownBytesPerSec), "↑" + ByteFmt.compactSpeed(snapshot.netUpBytesPerSec)))
        }

        if columns.isEmpty && !cfg.showMiniBars {
            return renderMinimal(snapshot: snapshot, pal: pal)
        }

        let height: CGFloat = 19
        var xCursor: CGFloat = 2
        let barsOffset: CGFloat = cfg.showMiniBars ? 16 : 0
        xCursor += barsOffset

        var colWidths: [CGFloat] = []
        for col in columns {
            if let t = col.top, let b = col.bot {
                let w1 = (t as NSString).size(withAttributes: primaryAttrs).width
                let w2 = (b as NSString).size(withAttributes: secondaryAttrs).width
                colWidths.append(ceil(max(w1, w2)) + 7)
            } else if let single = col.top ?? col.bot {
                let w1 = (single as NSString).size(withAttributes: singleAttrs).width
                colWidths.append(ceil(w1) + 7)
            }
        }

        let totalWidth = max(20, xCursor + colWidths.reduce(0, +) - (columns.isEmpty ? 0 : 3))

        let img = NSImage(size: NSSize(width: totalWidth, height: height), flipped: false) { _ in
            if cfg.showMiniBars {
                drawDualMiniBars(x: 2, cpu: snapshot.cpuTotal, ram: snapshot.memUsedPercent, gpu: snapshot.gpu.deviceUtilization, height: height, pal: pal)
            }

            var drawX: CGFloat = 2 + barsOffset
            let topY: CGFloat = 9.0
            let botY: CGFloat = 0.2

            for (idx, col) in columns.enumerated() {
                if let t = col.top, let b = col.bot {
                    (t as NSString).draw(at: CGPoint(x: drawX, y: topY), withAttributes: primaryAttrs)
                    (b as NSString).draw(at: CGPoint(x: drawX, y: botY), withAttributes: secondaryAttrs)
                } else if let single = col.top ?? col.bot {
                    let sSize = (single as NSString).size(withAttributes: singleAttrs)
                    let yMid = floor((height - sSize.height) * 0.5)
                    (single as NSString).draw(at: CGPoint(x: drawX, y: yMid), withAttributes: singleAttrs)
                }
                drawX += colWidths[idx]
            }
            return true
        }
        img.isTemplate = false
        return img
    }

    private static func drawDualMiniBars(x: CGFloat, cpu: Double, ram: Double, gpu: Double, height: CGFloat, pal: ThemePalette) {
        let values: [(Double, NSColor)] = [
            (cpu, pal.primary.nsColor),
            (gpu, pal.secondary.nsColor),
            (ram, ram >= 85 ? pal.critical.nsColor : pal.positive.nsColor)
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

    private static func drawPulseGlyph(origin: CGPoint, cpuPct: Double, pal: ThemePalette) {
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

        let color = cpuPct >= 80 ? pal.critical.nsColor : pal.primary.nsColor
        color.setStroke()
        path.stroke()
    }
}
