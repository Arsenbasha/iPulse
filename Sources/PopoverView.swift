import SwiftUI
import AppKit

struct PopoverView: View {
    @ObservedObject var vm: AppViewModel
    @ObservedObject var feed: TelemetryFeed

    private var snap: SystemSnapshot { feed.snapshot }

    var body: some View {
        VStack(spacing: 10) {
            headerBar
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 10) {
                    if vm.showPopoverWidgets {
                        WidgetGalleryCard(vm: vm, compact: true)
                    }
                    gaugesCard
                    coresAndHistoryCard
                    networkAndDiskCard
                    processesCard
                }
            }
            footerControls
        }
        .padding(14)
        .frame(width: 416, height: 610)
        .background(
            ZStack {
                PulseTheme.bgCanvas.opacity(0.94)
                RadialGradient(
                    colors: [PulseTheme.blue.opacity(0.14), .clear],
                    center: .topLeading,
                    startRadius: 10,
                    endRadius: 280
                )
                RadialGradient(
                    colors: [PulseTheme.purple.opacity(0.12), .clear],
                    center: .bottomTrailing,
                    startRadius: 10,
                    endRadius: 260
                )
            }
        )
        .preferredColorScheme(.dark)
    }

    // MARK: - Header

    private var headerBar: some View {
        HStack(spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [PulseTheme.cyan.opacity(0.25), PulseTheme.purple.opacity(0.25)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 32, height: 32)
                Image(systemName: "waveform.path.ecg")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(PulseTheme.cyan)
            }

            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 6) {
                    Text("iPulse")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text(snap.chipName)
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color.white.opacity(0.09)))
                        .foregroundStyle(PulseTheme.cyan)
                }
                HStack(spacing: 8) {
                    Label(ByteFmt.uptime(snap.uptimeSeconds), systemImage: "clock")
                    if snap.power.hasBattery {
                        Text(String(format: "🔋 %.0f%%", snap.power.batteryPercent))
                            .foregroundStyle(snap.power.batteryPercent < 20 ? PulseTheme.coral : PulseTheme.emerald)
                    }
                    if snap.power.systemWatts > 0.1 {
                        Text(String(format: "⚡ %.1f W", snap.power.systemWatts))
                            .foregroundStyle(PulseTheme.amber)
                    }
                    HStack(spacing: 4) {
                        Circle()
                            .fill(PulseTheme.thermalColor(snap.power.thermalSeverity))
                            .frame(width: 6, height: 6)
                        Text(snap.power.thermalStateLabel)
                    }
                }
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.62))
            }

            Spacer()

            Button(action: { vm.showPopoverWidgets.toggle() }) {
                HStack(spacing: 4) {
                    Image(systemName: "square.grid.2x2.fill")
                        .font(.system(size: 10, weight: .semibold))
                    Text("Widgets (\(vm.activeWidgetCount))")
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(
                    Capsule().fill(vm.showPopoverWidgets ? PulseTheme.cyan.opacity(0.28) : Color.white.opacity(0.09))
                )
                .foregroundStyle(vm.showPopoverWidgets ? PulseTheme.cyan : .white.opacity(0.88))
            }
            .buttonStyle(.plain)
            .help("Elegir y configurar widgets de escritorio (S / M / L)")

            Button(action: { vm.openDashboard() }) {
                HStack(spacing: 4) {
                    Image(systemName: "rectangle.3.group.fill")
                        .font(.system(size: 10.5, weight: .semibold))
                    Text("Dashboard")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [PulseTheme.blue, PulseTheme.purple],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                )
                .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
            .help("Abrir Dashboard completo en ventana")
        }
    }

    // MARK: - Top 3 Arc Gauges (CPU, GPU, RAM)

    private var gaugesCard: some View {
        GlassCard(padding: 12) {
            HStack(spacing: 12) {
                NeonArcGauge(
                    title: "CPU",
                    valueText: String(format: "%.0f%%", snap.cpuTotal),
                    subtitle: "\(snap.totalCores) Núcleos",
                    percent: snap.cpuTotal,
                    gradientColors: [PulseTheme.cyan, PulseTheme.blue],
                    size: 102
                )
                Spacer(minLength: 0)
                NeonArcGauge(
                    title: "GPU",
                    valueText: String(format: "%.0f%%", snap.gpu.deviceUtilization),
                    subtitle: ByteFmt.memory(snap.gpu.inUseMemoryBytes),
                    percent: snap.gpu.deviceUtilization,
                    gradientColors: [PulseTheme.purple, PulseTheme.magenta],
                    size: 102
                )
                Spacer(minLength: 0)
                let (_, ramColor) = PulseTheme.pressureInfo(snap.memPressureLevel, usedPct: snap.memUsedPercent, swapUsedBytes: snap.swapUsedBytes)
                NeonArcGauge(
                    title: "RAM",
                    valueText: String(format: "%.0f%%", snap.memUsedPercent),
                    subtitle: ByteFmt.memory(snap.memUsedBytes),
                    percent: snap.memUsedPercent,
                    gradientColors: [ramColor, PulseTheme.cyan],
                    size: 102
                )
            }
            .padding(.horizontal, 4)
        }
    }

    // MARK: - Per-Core Strip + CPU/GPU Live Graph + Memory Ribbon

    private var coresAndHistoryCard: some View {
        GlassCard(padding: 12) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("Núcleos en Vivo", systemImage: "cpu")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.88))
                    Spacer()
                    Text(String(format: "Usr %.0f%% • Sys %.0f%% • Load %.2f", snap.cpuUser, snap.cpuSystem, snap.loadAvg1))
                        .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.55))
                }

                if !snap.cores.isEmpty {
                    CompactCoresStrip(cores: snap.cores)
                }

                LiveAreaChart(
                    primary: snap.cpuHistory,
                    secondary: snap.gpuHistory,
                    primaryColor: PulseTheme.cyan,
                    secondaryColor: PulseTheme.purple,
                    fixedMax: 100.0
                )
                .frame(height: 52)

                Divider().overlay(Color.white.opacity(0.08))

                // Memory Ribbon
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        let (pLabel, pColor) = PulseTheme.pressureInfo(snap.memPressureLevel, usedPct: snap.memUsedPercent, swapUsedBytes: snap.swapUsedBytes)
                        Text("Memoria: \(ByteFmt.memoryPrecise(snap.memUsedBytes)) / \(ByteFmt.memory(snap.memTotalBytes))")
                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.88))
                        Spacer()
                        Text("Presión \(pLabel)")
                            .font(.system(size: 9.5, weight: .bold, design: .rounded))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1.5)
                            .background(Capsule().fill(pColor.opacity(0.18)))
                            .foregroundStyle(pColor)
                    }

                    MemoryBreakdownBar(
                        appBytes: snap.memAppBytes,
                        wiredBytes: snap.memWiredBytes,
                        compressedBytes: snap.memCompressedBytes,
                        cachedBytes: snap.memCachedBytes,
                        totalBytes: snap.memTotalBytes
                    )

                    HStack(spacing: 9) {
                        legendDot(color: PulseTheme.cyan, text: "Apps \(ByteFmt.memory(snap.memAppBytes))")
                        legendDot(color: PulseTheme.amber, text: "Wired \(ByteFmt.memory(snap.memWiredBytes))")
                        legendDot(color: PulseTheme.purple, text: "Comp \(ByteFmt.memory(snap.memCompressedBytes))")
                        legendDot(color: PulseTheme.blue, text: "Caché \(ByteFmt.memory(snap.memCachedBytes))")
                        Spacer()
                        Text("Swap \(snap.swapCompactText)")
                            .font(.system(size: 9, weight: .semibold, design: .monospaced))
                            .foregroundStyle(snap.swapUsedBytes > 0 ? PulseTheme.orange : PulseTheme.emerald.opacity(0.85))
                    }
                }
            }
        }
    }

    // MARK: - Network + Disk Card

    private var networkAndDiskCard: some View {
        GlassCard(padding: 12) {
            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    Label("Red (\(snap.primaryInterface))", systemImage: "network")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.88))
                    Text(snap.primaryIP)
                        .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.45))
                    Spacer()
                    HStack(spacing: 8) {
                        Text("↓ " + ByteFmt.speed(snap.netDownBytesPerSec))
                            .foregroundStyle(PulseTheme.cyan)
                        Text("↑ " + ByteFmt.speed(snap.netUpBytesPerSec))
                            .foregroundStyle(PulseTheme.orange)
                    }
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                }

                LiveAreaChart(
                    primary: snap.netDownHistory,
                    secondary: snap.netUpHistory,
                    primaryColor: PulseTheme.cyan,
                    secondaryColor: PulseTheme.orange,
                    fixedMax: nil,
                    minFloor: 8192
                )
                .frame(height: 44)

                Divider().overlay(Color.white.opacity(0.08))

                // Disk I/O + primary volumes
                HStack {
                    Label("Disco I/O", systemImage: "internaldrive.fill")
                        .font(.system(size: 10.5, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.85))
                    Spacer()
                    Text("L: \(ByteFmt.speed(snap.diskReadBytesPerSec))  •  E: \(ByteFmt.speed(snap.diskWriteBytesPerSec))")
                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(PulseTheme.emerald)
                }

                ForEach(snap.volumes.prefix(4)) { vol in
                    VStack(spacing: 3) {
                        HStack {
                            Text(vol.name)
                                .font(.system(size: 10, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white.opacity(0.85))
                            Spacer()
                            Text("\(ByteFmt.disk(vol.availableBytes)) libres de \(ByteFmt.disk(vol.totalBytes))")
                                .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.55))
                        }
                        NeonBar(
                            percent: vol.usedPercent,
                            colors: [PulseTheme.loadColor(vol.usedPercent), PulseTheme.loadColor(vol.usedPercent).opacity(0.8)],
                            height: 5
                        )
                    }
                }
            }
        }
    }

    // MARK: - Top Processes Compact List

    private var processesCard: some View {
        GlassCard(padding: 11) {
            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Label("Top Procesos", systemImage: "bolt.horizontal.circle.fill")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.88))
                    Spacer()
                    HStack(spacing: 4) {
                        pillToggle(title: "CPU", active: vm.popoverSortByCPU) { vm.popoverSortByCPU = true }
                        pillToggle(title: "RAM", active: !vm.popoverSortByCPU) { vm.popoverSortByCPU = false }
                    }
                }

                let list = vm.popoverSortByCPU ? snap.groupedCPUProcesses : snap.groupedMemProcesses
                ForEach(list.prefix(4)) { grp in
                    HStack(spacing: 7) {
                        Image(nsImage: ProcessIconCache.shared.icon(for: grp.representativePID, bundleID: grp.bundleIconID))
                            .resizable()
                            .frame(width: 15, height: 15)
                        Text(grp.processCount > 1 ? "\(grp.title) (\(grp.processCount))" : grp.title)
                            .font(.system(size: 10.5, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(0.9))
                            .lineLimit(1)
                        Spacer()
                        Text(String(format: "%.1f%%", grp.totalCPUPercent))
                            .font(.system(size: 10, weight: vm.popoverSortByCPU ? .bold : .regular, design: .monospaced))
                            .foregroundStyle(vm.popoverSortByCPU ? PulseTheme.cyan : .white.opacity(0.55))
                            .frame(width: 48, alignment: .trailing)
                        Text(ByteFmt.memory(grp.totalMemoryBytes))
                            .font(.system(size: 10, weight: !vm.popoverSortByCPU ? .bold : .regular, design: .monospaced))
                            .foregroundStyle(!vm.popoverSortByCPU ? PulseTheme.emerald : .white.opacity(0.55))
                            .frame(width: 58, alignment: .trailing)
                    }
                }
            }
        }
    }

    // MARK: - Footer Controls

    private var footerControls: some View {
        HStack(spacing: 8) {
            Menu {
                Section(L10n.lblLanguage) {
                    ForEach(AppLanguage.allCases) { lang in
                        Button {
                            vm.setLanguage(lang)
                        } label: {
                            if vm.appLanguage == lang {
                                Label(lang.displayName, systemImage: "checkmark")
                            } else {
                                Text(lang.displayName)
                            }
                        }
                    }
                }
                Section("Paleta de Color Pro") {
                    ForEach(ThemePresetID.allCases.filter { $0 != .custom }) { preset in
                        Button {
                            vm.selectThemePreset(preset)
                        } label: {
                            if vm.visualSettings.preset == preset {
                                Label(preset.displayName, systemImage: "checkmark")
                            } else {
                                Text(preset.displayName)
                            }
                        }
                    }
                    Button("Personalizar a medida...") {
                        vm.showStudioPanel = true
                        vm.openDashboard()
                    }
                }
                Section("Estilo en Barra de Menú") {
                    ForEach(MenuBarDisplayStyle.allCases) { style in
                        Button {
                            vm.setMenuBarStyle(style)
                        } label: {
                            if vm.menuBarStyle == style {
                                Label(style.rawValue, systemImage: "checkmark")
                            } else {
                                Text(style.rawValue)
                            }
                        }
                    }
                }
                Section("Frecuencia de refresco") {
                    Button(vm.refreshInterval == 0.5 ? "✓ Turbo (0.5s)" : "Turbo (0.5s)") { vm.setInterval(0.5) }
                    Button(vm.refreshInterval == 1.0 ? "✓ Ágil (1.0s)" : "Ágil (1.0s)") { vm.setInterval(1.0) }
                    Button(vm.refreshInterval == 2.0 ? "✓ Eco (2.0s)" : "Eco (2.0s)") { vm.setInterval(2.0) }
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "slider.horizontal.3")
                    Text("\(vm.menuBarStyle.rawValue) • \(String(format: "%.1fs", vm.refreshInterval))")
                }
                .font(.system(size: 10.5, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.75))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Capsule().fill(Color.white.opacity(0.08)))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()

            Spacer()

            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "power")
                    Text(L10n.btnQuit)
                }
                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                .foregroundStyle(PulseTheme.coral.opacity(0.9))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Capsule().fill(PulseTheme.coral.opacity(0.12)))
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Sub-helpers

    private func legendDot(color: Color, text: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(text)
                .font(.system(size: 9, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.65))
        }
    }

    private func pillToggle(title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                .padding(.horizontal, 8)
                .padding(.vertical, 2.5)
                .background(
                    Capsule().fill(active ? PulseTheme.blue.opacity(0.35) : Color.white.opacity(0.06))
                )
                .foregroundStyle(active ? PulseTheme.cyan : .white.opacity(0.55))
        }
        .buttonStyle(.plain)
    }
}
