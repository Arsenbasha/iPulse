import SwiftUI
import AppKit

// MARK: - Widget Definitions & Sizes

enum DesktopWidgetKind: String, CaseIterable, Identifiable, Codable {
    case allInOne = "allInOne"
    case cpuGpu = "cpuGpu"
    case networkDisk = "networkDisk"
    case memoryStorage = "memoryStorage"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .allInOne: return "Todo-en-Uno"
        case .cpuGpu: return "CPU & GPU Pro"
        case .networkDisk: return "Red & Disco I/O"
        case .memoryStorage: return "RAM, Swap & Discos"
        }
    }

    var subtitle: String {
        switch self {
        case .allInOne: return "CPU, GPU, RAM, Red y Vatios"
        case .cpuGpu: return "Gráficas, núcleos P/E y VRAM"
        case .networkDisk: return "Tráfico ↓/↑ en vivo y velocidad SSD"
        case .memoryStorage: return "Memoria, Swap dinámico y unidades"
        }
    }

    var iconName: String {
        switch self {
        case .allInOne: return "waveform.path.ecg"
        case .cpuGpu: return "cpu.fill"
        case .networkDisk: return "antenna.radiowaves.left.and.right"
        case .memoryStorage: return "externaldrive.fill.badge.checkmark"
        }
    }

    @MainActor
    var accentColor: Color {
        switch self {
        case .allInOne: return PulseTheme.cyan
        case .cpuGpu: return PulseTheme.purple
        case .networkDisk: return PulseTheme.orange
        case .memoryStorage: return PulseTheme.emerald
        }
    }

    var defaultSize: DesktopWidgetSize {
        switch self {
        case .allInOne: return .medium
        case .cpuGpu: return .large
        case .networkDisk: return .medium
        case .memoryStorage: return .small
        }
    }
}

enum DesktopWidgetSize: String, CaseIterable, Identifiable, Codable {
    case small = "S"
    case medium = "M"
    case large = "L"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .small: return "Pequeño"
        case .medium: return "Mediano"
        case .large: return "Grande"
        }
    }

    var dimensions: CGSize {
        switch self {
        case .small:  return CGSize(width: 184, height: 184)
        case .medium: return CGSize(width: 368, height: 184)
        case .large:  return CGSize(width: 368, height: 364)
        }
    }
}

struct DesktopWidgetConfig: Codable, Equatable {
    var enabled: Bool
    var size: DesktopWidgetSize
    var pinned: Bool
    var originX: Double?
    var originY: Double?

    init(enabled: Bool, size: DesktopWidgetSize, pinned: Bool = false, originX: Double? = nil, originY: Double? = nil) {
        self.enabled = enabled
        self.size = size
        self.pinned = pinned
        self.originX = originX
        self.originY = originY
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.enabled = try c.decode(Bool.self, forKey: .enabled)
        self.size = try c.decode(DesktopWidgetSize.self, forKey: .size)
        self.pinned = try c.decodeIfPresent(Bool.self, forKey: .pinned) ?? false
        self.originX = try c.decodeIfPresent(Double.self, forKey: .originX)
        self.originY = try c.decodeIfPresent(Double.self, forKey: .originY)
    }
}

// MARK: - NSVisualEffectView Blur Wrapper (Authentic macOS Desktop Widget Glass)

struct MacWidgetBlurBackground: NSViewRepresentable {
    let opacity: Double

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        view.appearance = NSAppearance(named: .darkAqua)
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.alphaValue = CGFloat(min(1.0, max(0.35, opacity)))
    }
}

// MARK: - Root Widget View Shell

struct DesktopWidgetRootView: View {
    let kind: DesktopWidgetKind
    @ObservedObject var vm: AppViewModel
    @ObservedObject var feed: TelemetryFeed

    private var snap: SystemSnapshot { feed.snapshot }
    private var config: DesktopWidgetConfig { vm.widgetConfig(for: kind) }
    private var size: DesktopWidgetSize { config.size }

    var body: some View {
        let dims = size.dimensions
        ZStack {
            MacWidgetBlurBackground(opacity: vm.widgetsOpacity)
            PulseTheme.bgCanvas.opacity(vm.widgetsOpacity * 0.62)
            RadialGradient(
                colors: [kind.accentColor.opacity(0.16), .clear],
                center: .topLeading,
                startRadius: 8,
                endRadius: dims.width * 0.75
            )

            VStack(alignment: .leading, spacing: 8) {
                widgetHeader
                widgetBody
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(13)
        }
        .frame(width: dims.width, height: dims.height)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: config.pinned
                            ? [kind.accentColor.opacity(0.65), Color.white.opacity(0.14)]
                            : [Color.white.opacity(0.24), Color.white.opacity(0.06)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: config.pinned ? 1.3 : 1
                )
        )
        .preferredColorScheme(.dark)
    }

    // MARK: - Widget Top Bar (Title + Pin + Live Size Switcher S/M/L + Close)

    private var widgetHeader: some View {
        HStack(spacing: 5) {
            if !vm.widgetsClickThrough {
                Image(systemName: "circle.grid.2x2.fill")
                    .font(.system(size: 8.5))
                    .foregroundStyle(.white.opacity(0.32))
            }
            Image(systemName: kind.iconName)
                .font(.system(size: 10.5, weight: .bold))
                .foregroundStyle(kind.accentColor)

            Text(kind.title)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(.white.opacity(0.9))
                .lineLimit(1)

            Spacer(minLength: 2)

            if !vm.widgetsClickThrough {
                HStack(spacing: 2.5) {
                    // Pin Always-On-Top Toggle Button
                    Button {
                        vm.toggleWidgetPinned(kind)
                    } label: {
                        Image(systemName: config.pinned ? "pin.fill" : "pin")
                            .font(.system(size: 8.5, weight: .bold))
                            .rotationEffect(.degrees(config.pinned ? 0 : 35))
                            .frame(width: 17, height: 17)
                            .background(
                                Circle().fill(config.pinned ? kind.accentColor : Color.white.opacity(0.08))
                            )
                            .foregroundStyle(config.pinned ? .black : .white.opacity(0.68))
                    }
                    .buttonStyle(.plain)
                    .help(config.pinned ? "Quitar Pin (devolver al nivel Escritorio)" : "Fijar encima de todas las ventanas (Pin)")

                    ForEach(DesktopWidgetSize.allCases) { sz in
                        let active = (sz == size)
                        Button {
                            vm.setWidgetSize(kind, size: sz)
                        } label: {
                            Text(sz.rawValue)
                                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                .frame(width: 16, height: 16)
                                .background(
                                    Circle().fill(active ? kind.accentColor.opacity(0.32) : Color.white.opacity(0.06))
                                )
                                .foregroundStyle(active ? kind.accentColor : .white.opacity(0.5))
                        }
                        .buttonStyle(.plain)
                    }

                    Button {
                        vm.setWidgetEnabled(kind, enabled: false)
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 7.5, weight: .bold))
                            .frame(width: 16, height: 16)
                            .background(Circle().fill(Color.white.opacity(0.07)))
                            .foregroundStyle(.white.opacity(0.5))
                    }
                    .buttonStyle(.plain)
                }
            } else if config.pinned {
                Image(systemName: "pin.fill")
                    .font(.system(size: 8.5, weight: .bold))
                    .foregroundStyle(kind.accentColor)
            }
        }
    }

    @ViewBuilder
    private var widgetBody: some View {
        switch kind {
        case .allInOne:
            allInOneContent
        case .cpuGpu:
            cpuGpuContent
        case .networkDisk:
            networkDiskContent
        case .memoryStorage:
            memoryStorageContent
        }
    }

    // MARK: - 1. All-In-One Widget (S / M / L)

    @ViewBuilder
    private var allInOneContent: some View {
        switch size {
        case .small:
            VStack(spacing: 7) {
                statMiniBarRow(label: "CPU", value: String(format: "%.0f%%", snap.cpuTotal), pct: snap.cpuTotal, color: PulseTheme.cyan)
                statMiniBarRow(label: "GPU", value: String(format: "%.0f%%", snap.gpu.deviceUtilization), pct: snap.gpu.deviceUtilization, color: PulseTheme.purple)
                let (_, ramColor) = PulseTheme.pressureInfo(snap.memPressureLevel, usedPct: snap.memUsedPercent)
                statMiniBarRow(label: "RAM", value: String(format: "%.0f%%", snap.memUsedPercent), pct: snap.memUsedPercent, color: ramColor)
                Divider().overlay(Color.white.opacity(0.08))
                HStack {
                    Text("↓" + ByteFmt.compactSpeed(snap.netDownBytesPerSec))
                        .foregroundStyle(PulseTheme.cyan)
                    Spacer()
                    Text("↑" + ByteFmt.compactSpeed(snap.netUpBytesPerSec))
                        .foregroundStyle(PulseTheme.orange)
                    if snap.power.systemWatts > 0.1 {
                        Spacer()
                        Text(String(format: "⚡%.0fW", snap.power.systemWatts))
                            .foregroundStyle(PulseTheme.amber)
                    }
                }
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
            }

        case .medium:
            VStack(spacing: 8) {
                HStack(spacing: 10) {
                    NeonArcGauge(
                        title: "CPU",
                        valueText: String(format: "%.0f%%", snap.cpuTotal),
                        subtitle: "\(snap.totalCores)C",
                        percent: snap.cpuTotal,
                        gradientColors: [PulseTheme.cyan, PulseTheme.blue],
                        size: 92,
                        lineWidth: 8
                    )
                    Spacer(minLength: 0)
                    NeonArcGauge(
                        title: "GPU",
                        valueText: String(format: "%.0f%%", snap.gpu.deviceUtilization),
                        subtitle: ByteFmt.memory(snap.gpu.inUseMemoryBytes),
                        percent: snap.gpu.deviceUtilization,
                        gradientColors: [PulseTheme.purple, PulseTheme.magenta],
                        size: 92,
                        lineWidth: 8
                    )
                    Spacer(minLength: 0)
                    let (_, ramColor) = PulseTheme.pressureInfo(snap.memPressureLevel, usedPct: snap.memUsedPercent)
                    NeonArcGauge(
                        title: "RAM",
                        valueText: String(format: "%.0f%%", snap.memUsedPercent),
                        subtitle: ByteFmt.memory(snap.memUsedBytes),
                        percent: snap.memUsedPercent,
                        gradientColors: [ramColor, PulseTheme.cyan],
                        size: 92,
                        lineWidth: 8
                    )
                }
                .padding(.horizontal, 4)

                HStack(spacing: 10) {
                    Text("↓ " + ByteFmt.speed(snap.netDownBytesPerSec))
                        .foregroundStyle(PulseTheme.cyan)
                    Text("↑ " + ByteFmt.speed(snap.netUpBytesPerSec))
                        .foregroundStyle(PulseTheme.orange)
                    Spacer()
                    if snap.power.systemWatts > 0.1 {
                        Text(String(format: "⚡ %.1f W", snap.power.systemWatts))
                            .foregroundStyle(PulseTheme.amber)
                    }
                    Text(snap.power.thermalStateLabel)
                        .foregroundStyle(PulseTheme.thermalColor(snap.power.thermalSeverity))
                }
                .font(.system(size: 10, weight: .bold, design: .monospaced))
            }

        case .large:
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 8) {
                    NeonArcGauge(
                        title: "CPU",
                        valueText: String(format: "%.0f%%", snap.cpuTotal),
                        subtitle: "\(snap.totalCores)C",
                        percent: snap.cpuTotal,
                        gradientColors: [PulseTheme.cyan, PulseTheme.blue],
                        size: 92,
                        lineWidth: 8
                    )
                    Spacer(minLength: 0)
                    NeonArcGauge(
                        title: "GPU",
                        valueText: String(format: "%.0f%%", snap.gpu.deviceUtilization),
                        subtitle: ByteFmt.memory(snap.gpu.inUseMemoryBytes),
                        percent: snap.gpu.deviceUtilization,
                        gradientColors: [PulseTheme.purple, PulseTheme.magenta],
                        size: 92,
                        lineWidth: 8
                    )
                    Spacer(minLength: 0)
                    let (_, ramColor) = PulseTheme.pressureInfo(snap.memPressureLevel, usedPct: snap.memUsedPercent)
                    NeonArcGauge(
                        title: "RAM",
                        valueText: String(format: "%.0f%%", snap.memUsedPercent),
                        subtitle: ByteFmt.memory(snap.memUsedBytes),
                        percent: snap.memUsedPercent,
                        gradientColors: [ramColor, PulseTheme.cyan],
                        size: 92,
                        lineWidth: 8
                    )
                }

                LiveAreaChart(
                    primary: snap.cpuHistory,
                    secondary: snap.gpuHistory,
                    primaryColor: PulseTheme.cyan,
                    secondaryColor: PulseTheme.purple,
                    fixedMax: 100.0
                )
                .frame(height: 62)

                Divider().overlay(Color.white.opacity(0.08))

                HStack {
                    Text("Red ↓ \(ByteFmt.speed(snap.netDownBytesPerSec))")
                        .foregroundStyle(PulseTheme.cyan)
                    Spacer()
                    Text("↑ \(ByteFmt.speed(snap.netUpBytesPerSec))")
                        .foregroundStyle(PulseTheme.orange)
                }
                .font(.system(size: 10.5, weight: .bold, design: .monospaced))

                HStack {
                    Text("SSD L: \(ByteFmt.speed(snap.diskReadBytesPerSec))")
                        .foregroundStyle(PulseTheme.emerald)
                    Spacer()
                    Text("E: \(ByteFmt.speed(snap.diskWriteBytesPerSec))")
                        .foregroundStyle(PulseTheme.magenta)
                }
                .font(.system(size: 10, weight: .semibold, design: .monospaced))

                Divider().overlay(Color.white.opacity(0.08))

                HStack {
                    if let top = snap.topCPUProcesses.first {
                        Image(nsImage: ProcessIconCache.shared.icon(for: top.pid))
                            .resizable()
                            .frame(width: 14, height: 14)
                        Text("Top: \(top.name)")
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.85))
                            .lineLimit(1)
                        Text(String(format: "%.1f%%", top.cpuPercent))
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundStyle(PulseTheme.cyan)
                    }
                    Spacer()
                    if snap.power.systemWatts > 0.1 {
                        Text(String(format: "⚡ %.1f W", snap.power.systemWatts))
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(PulseTheme.amber)
                    }
                }
            }
        }
    }

    // MARK: - 2. CPU & GPU Pro Widget (S / M / L)

    @ViewBuilder
    private var cpuGpuContent: some View {
        switch size {
        case .small:
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("CPU")
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .foregroundStyle(PulseTheme.cyan)
                        Text(String(format: "%.0f%%", snap.cpuTotal))
                            .font(.system(size: 20, weight: .heavy, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.white)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 1) {
                        Text("GPU")
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .foregroundStyle(PulseTheme.purple)
                        Text(String(format: "%.0f%%", snap.gpu.deviceUtilization))
                            .font(.system(size: 20, weight: .heavy, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.white)
                    }
                }

                LiveAreaChart(
                    primary: snap.cpuHistory,
                    secondary: snap.gpuHistory,
                    primaryColor: PulseTheme.cyan,
                    secondaryColor: PulseTheme.purple,
                    fixedMax: 100.0
                )
                .frame(maxHeight: .infinity)

                Text("\(snap.chipName) • Load \(String(format: "%.2f", snap.loadAvg1))")
                    .font(.system(size: 8.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.55))
                    .lineLimit(1)
            }

        case .medium:
            HStack(spacing: 12) {
                VStack(spacing: 4) {
                    NeonArcGauge(
                        title: "CPU",
                        valueText: String(format: "%.0f%%", snap.cpuTotal),
                        subtitle: String(format: "GPU %.0f%%", snap.gpu.deviceUtilization),
                        percent: snap.cpuTotal,
                        gradientColors: [PulseTheme.cyan, PulseTheme.blue],
                        size: 102,
                        lineWidth: 8.5
                    )
                    Text("VRAM \(ByteFmt.memory(snap.gpu.inUseMemoryBytes))")
                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        .foregroundStyle(PulseTheme.purple)
                }

                VStack(alignment: .leading, spacing: 6) {
                    LiveAreaChart(
                        primary: snap.cpuHistory,
                        secondary: snap.gpuHistory,
                        primaryColor: PulseTheme.cyan,
                        secondaryColor: PulseTheme.purple,
                        fixedMax: 100.0
                    )
                    .frame(height: 58)

                    if !snap.cores.isEmpty {
                        CompactCoresStrip(cores: snap.cores)
                    }
                }
            }

        case .large:
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("\(snap.chipName) • \(snap.pCoreCount)P + \(snap.eCoreCount)E")
                            .font(.system(size: 10.5, weight: .bold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.85))
                        Text(String(format: "Usr %.0f%% • Sys %.0f%% • Load %.2f", snap.cpuUser, snap.cpuSystem, snap.loadAvg1))
                            .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.55))
                    }
                    Spacer()
                    Text(String(format: "%.1f%%", snap.cpuTotal))
                        .font(.system(size: 22, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(PulseTheme.cyan)
                }

                LiveAreaChart(
                    primary: snap.cpuHistory,
                    secondary: snap.gpuHistory,
                    primaryColor: PulseTheme.cyan,
                    secondaryColor: PulseTheme.purple,
                    fixedMax: 100.0
                )
                .frame(height: 76)

                if !snap.cores.isEmpty {
                    CompactCoresStrip(cores: snap.cores)
                }

                Divider().overlay(Color.white.opacity(0.08))

                HStack {
                    Text("GPU \(snap.gpu.model)")
                        .font(.system(size: 10.5, weight: .bold, design: .rounded))
                        .foregroundStyle(PulseTheme.purple)
                    Spacer()
                    Text(String(format: "%.0f%% • VRAM %@", snap.gpu.deviceUtilization, ByteFmt.memory(snap.gpu.inUseMemoryBytes)))
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white)
                }

                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(String(format: "Renderer %.0f%%", snap.gpu.rendererUtilization))
                            .font(.system(size: 9, weight: .semibold, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.65))
                        NeonBar(percent: snap.gpu.rendererUtilization, colors: [PulseTheme.purple, PulseTheme.magenta], height: 5)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(String(format: "Tiler %.0f%%", snap.gpu.tilerUtilization))
                            .font(.system(size: 9, weight: .semibold, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.65))
                        NeonBar(percent: snap.gpu.tilerUtilization, colors: [PulseTheme.magenta, PulseTheme.orange], height: 5)
                    }
                }
            }
        }
    }

    // MARK: - 3. Network & Disk I/O Widget (S / M / L)

    @ViewBuilder
    private var networkDiskContent: some View {
        switch size {
        case .small:
            VStack(alignment: .leading, spacing: 5) {
                Text("↓ " + ByteFmt.speed(snap.netDownBytesPerSec))
                    .font(.system(size: 14.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(PulseTheme.cyan)
                    .lineLimit(1)
                Text("↑ " + ByteFmt.speed(snap.netUpBytesPerSec))
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                    .foregroundStyle(PulseTheme.orange)
                    .lineLimit(1)

                LiveAreaChart(
                    primary: snap.netDownHistory,
                    secondary: snap.netUpHistory,
                    primaryColor: PulseTheme.cyan,
                    secondaryColor: PulseTheme.orange,
                    fixedMax: nil,
                    minFloor: 8192
                )
                .frame(maxHeight: .infinity)

                Text("\(snap.primaryInterface) • \(snap.primaryIP)")
                    .font(.system(size: 8.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.5))
                    .lineLimit(1)
            }

        case .medium:
            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("↓ " + ByteFmt.speed(snap.netDownBytesPerSec))
                            .font(.system(size: 15, weight: .bold, design: .monospaced))
                            .foregroundStyle(PulseTheme.cyan)
                        Text("Pico \(ByteFmt.speed(snap.netPeakDownBytesPerSec))")
                            .font(.system(size: 8.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.48))
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 1) {
                        Text("↑ " + ByteFmt.speed(snap.netUpBytesPerSec))
                            .font(.system(size: 15, weight: .bold, design: .monospaced))
                            .foregroundStyle(PulseTheme.orange)
                        Text("\(snap.primaryInterface) • \(snap.primaryIP)")
                            .font(.system(size: 8.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.48))
                    }
                }

                LiveAreaChart(
                    primary: snap.netDownHistory,
                    secondary: snap.netUpHistory,
                    primaryColor: PulseTheme.cyan,
                    secondaryColor: PulseTheme.orange,
                    fixedMax: nil,
                    minFloor: 8192
                )
                .frame(height: 54)

                HStack {
                    Text("SSD L: \(ByteFmt.speed(snap.diskReadBytesPerSec))")
                        .foregroundStyle(PulseTheme.emerald)
                    Spacer()
                    Text("E: \(ByteFmt.speed(snap.diskWriteBytesPerSec))")
                        .foregroundStyle(PulseTheme.magenta)
                    Spacer()
                    Text(String(format: "%.0f IOPS", snap.diskReadIOPS + snap.diskWriteIOPS))
                        .foregroundStyle(.white.opacity(0.6))
                }
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
            }

        case .large:
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("BAJADA (\(snap.primaryInterface))")
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .foregroundStyle(PulseTheme.cyan.opacity(0.8))
                        Text("↓ " + ByteFmt.speed(snap.netDownBytesPerSec))
                            .font(.system(size: 17, weight: .bold, design: .monospaced))
                            .foregroundStyle(PulseTheme.cyan)
                        Text("Sesión: \(ByteFmt.memory(snap.netTotalDownBytes))")
                            .font(.system(size: 9, weight: .medium, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.5))
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("SUBIDA (\(snap.primaryIP))")
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .foregroundStyle(PulseTheme.orange.opacity(0.8))
                        Text("↑ " + ByteFmt.speed(snap.netUpBytesPerSec))
                            .font(.system(size: 17, weight: .bold, design: .monospaced))
                            .foregroundStyle(PulseTheme.orange)
                        Text("Sesión: \(ByteFmt.memory(snap.netTotalUpBytes))")
                            .font(.system(size: 9, weight: .medium, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.5))
                    }
                }

                LiveAreaChart(
                    primary: snap.netDownHistory,
                    secondary: snap.netUpHistory,
                    primaryColor: PulseTheme.cyan,
                    secondaryColor: PulseTheme.orange,
                    fixedMax: nil,
                    minFloor: 8192
                )
                .frame(height: 82)

                Divider().overlay(Color.white.opacity(0.08))

                HStack {
                    Text("Disco I/O en Tiempo Real")
                        .font(.system(size: 10.5, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.88))
                    Spacer()
                    Text(String(format: "%.0f / %.0f IOPS", snap.diskReadIOPS, snap.diskWriteIOPS))
                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.55))
                }

                HStack {
                    Text("Lectura: \(ByteFmt.speed(snap.diskReadBytesPerSec))")
                        .foregroundStyle(PulseTheme.emerald)
                    Spacer()
                    Text("Escritura: \(ByteFmt.speed(snap.diskWriteBytesPerSec))")
                        .foregroundStyle(PulseTheme.magenta)
                }
                .font(.system(size: 10.5, weight: .bold, design: .monospaced))

                LiveAreaChart(
                    primary: snap.diskReadHistory,
                    secondary: snap.diskWriteHistory,
                    primaryColor: PulseTheme.emerald,
                    secondaryColor: PulseTheme.magenta,
                    fixedMax: nil,
                    minFloor: 65536
                )
                .frame(height: 76)
            }
        }
    }

    // MARK: - 4. Memory, Swap & Storage Widget (S / M / L)

    @ViewBuilder
    private var memoryStorageContent: some View {
        let (pLabel, pColor) = PulseTheme.pressureInfo(snap.memPressureLevel, usedPct: snap.memUsedPercent, swapUsedBytes: snap.swapUsedBytes)
        switch size {
        case .small:
            VStack(spacing: 6) {
                NeonArcGauge(
                    title: "RAM",
                    valueText: String(format: "%.0f%%", snap.memUsedPercent),
                    subtitle: ByteFmt.memory(snap.memUsedBytes),
                    percent: snap.memUsedPercent,
                    gradientColors: [pColor, PulseTheme.cyan],
                    size: 96,
                    lineWidth: 8.5
                )

                HStack {
                    Text("Presión \(pLabel)")
                        .foregroundStyle(pColor)
                    Spacer()
                    Text("Swap \(ByteFmt.memory(snap.swapUsedBytes))")
                        .foregroundStyle(snap.swapUsedBytes > 0 ? PulseTheme.orange : .white.opacity(0.55))
                }
                .font(.system(size: 8.8, weight: .bold, design: .monospaced))
            }

        case .medium:
            let usedGB = Double(snap.memUsedBytes) / 1_073_741_824.0
            let totGB = Double(snap.memTotalBytes) / 1_073_741_824.0
            HStack(spacing: 12) {
                NeonArcGauge(
                    title: "USADA",
                    valueText: String(format: "%.0f%%", snap.memUsedPercent),
                    subtitle: String(format: "%.1f/%.0f GB", usedGB, totGB),
                    percent: snap.memUsedPercent,
                    gradientColors: [pColor, PulseTheme.cyan],
                    size: 102,
                    lineWidth: 8.5
                )

                VStack(alignment: .leading, spacing: 5) {
                    miniKV("Apps", ByteFmt.memoryAligned(snap.memAppBytes), PulseTheme.cyan)
                    miniKV("Wired", ByteFmt.memoryAligned(snap.memWiredBytes), PulseTheme.amber)
                    miniKV("Comp.", ByteFmt.memoryAligned(snap.memCompressedBytes), PulseTheme.purple)
                    miniKV("Swap", snap.swapCompactText, snap.swapUsedBytes > 0 ? PulseTheme.orange : PulseTheme.emerald)

                    MemoryBreakdownBar(
                        appBytes: snap.memAppBytes,
                        wiredBytes: snap.memWiredBytes,
                        compressedBytes: snap.memCompressedBytes,
                        cachedBytes: snap.memCachedBytes,
                        totalBytes: snap.memTotalBytes
                    )
                }
            }

        case .large:
            let usedGB = Double(snap.memUsedBytes) / 1_073_741_824.0
            let totGB = Double(snap.memTotalBytes) / 1_073_741_824.0
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 12) {
                    NeonArcGauge(
                        title: "USADA",
                        valueText: String(format: "%.0f%%", snap.memUsedPercent),
                        subtitle: String(format: "%.1f/%.0f GB", usedGB, totGB),
                        percent: snap.memUsedPercent,
                        gradientColors: [pColor, PulseTheme.cyan],
                        size: 94,
                        lineWidth: 8
                    )

                    VStack(alignment: .leading, spacing: 3.5) {
                        miniKV("Apps", ByteFmt.memoryAligned(snap.memAppBytes), PulseTheme.cyan)
                        miniKV("Wired", ByteFmt.memoryAligned(snap.memWiredBytes), PulseTheme.amber)
                        miniKV("Comprimida", ByteFmt.memoryAligned(snap.memCompressedBytes), PulseTheme.purple)
                        miniKV("Caché Purg.", ByteFmt.memoryAligned(snap.memCachedBytes), PulseTheme.blue)
                        miniKV("Disponible", ByteFmt.memoryAligned(snap.memFreeBytes), PulseTheme.emerald)
                        miniKV("Swap SSD", snap.swapCompactText, snap.swapUsedBytes > 0 ? PulseTheme.orange : PulseTheme.emerald)
                    }
                }

                MemoryBreakdownBar(
                    appBytes: snap.memAppBytes,
                    wiredBytes: snap.memWiredBytes,
                    compressedBytes: snap.memCompressedBytes,
                    cachedBytes: snap.memCachedBytes,
                    totalBytes: snap.memTotalBytes
                )

                Divider().overlay(Color.white.opacity(0.08))

                Text("Unidades Conectadas")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.75))

                VStack(spacing: 7) {
                    ForEach(snap.volumes.prefix(3)) { vol in
                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Image(systemName: vol.isInternal ? "internaldrive.fill" : "externaldrive.fill")
                                    .font(.system(size: 9.5))
                                    .foregroundStyle(vol.isInternal ? PulseTheme.cyan : PulseTheme.amber)
                                Text(vol.name)
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                Spacer()
                                Text("\(ByteFmt.disk(vol.availableBytes)) libres / \(ByteFmt.disk(vol.totalBytes))")
                                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.6))
                            }
                            NeonBar(
                                percent: vol.usedPercent,
                                colors: [PulseTheme.loadColor(vol.usedPercent), PulseTheme.loadColor(vol.usedPercent).opacity(0.75)],
                                height: 5
                            )
                        }
                    }
                }
            }
        }
    }

    // MARK: - Sub-components

    private func statMiniBarRow(label: String, value: String, pct: Double, color: Color) -> some View {
        VStack(spacing: 2.5) {
            HStack {
                Text(label)
                    .font(.system(size: 9.5, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.75))
                Spacer()
                Text(value)
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(color)
            }
            NeonBar(percent: pct, colors: [color.opacity(0.75), color], height: 4.5)
        }
    }

    private func miniKV(_ key: String, _ val: String, _ color: Color) -> some View {
        HStack {
            Circle().fill(color).frame(width: 5.5, height: 5.5)
            Text(key)
                .font(.system(size: 9.5, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.7))
            Spacer()
            Text(val)
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .foregroundStyle(.white)
        }
    }
}
