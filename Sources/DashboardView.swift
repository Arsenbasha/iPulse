import SwiftUI
import AppKit

struct DashboardView: View {
    @ObservedObject var vm: AppViewModel
    @ObservedObject var feed: TelemetryFeed

    private var snap: SystemSnapshot { feed.snapshot }

    var body: some View {
        ZStack {
            // Ambient background
            PulseTheme.bgCanvas.ignoresSafeArea()
            RadialGradient(
                colors: [PulseTheme.blue.opacity(0.16), .clear],
                center: .topLeading,
                startRadius: 30,
                endRadius: 520
            )
            .ignoresSafeArea()
            RadialGradient(
                colors: [PulseTheme.purple.opacity(0.14), .clear],
                center: .bottomTrailing,
                startRadius: 30,
                endRadius: 520
            )
            .ignoresSafeArea()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 14) {
                    topHeaderBar
                    if vm.showStudioPanel {
                        StudioCustomizerCard(vm: vm).equatable()
                    }
                    if vm.selectedTab == .cpu {
                        CPUDetailView(vm: vm, feed: feed)
                    } else if vm.selectedTab == .gpu {
                        GPUDetailView(vm: vm, feed: feed)
                    } else if vm.selectedTab == .memory {
                        MemoryDetailView(vm: vm, feed: feed)
                    } else if vm.selectedTab == .network {
                        NetworkDetailView(vm: vm, feed: feed)
                    } else if vm.selectedTab == .disks {
                        DiskDetailView(vm: vm, feed: feed)
                    } else {
                        WidgetGalleryCard(vm: vm, compact: false).equatable()
                        heroRow
                        middleRow
                        bottomRow
                    }
                }
                .padding(18)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .preferredColorScheme(.dark)
    }

    // MARK: - Top Command Bar (Clean Adaptive 3-Tier Pro Header)

    private var topHeaderBar: some View {
        GlassCard(padding: 13) {
            VStack(spacing: 10) {
                // Row 1: Brand + Clean Right Controls (Never crowds tabs)
                HStack(spacing: 12) {
                    HStack(spacing: 10) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [PulseTheme.cyan, PulseTheme.blue, PulseTheme.purple],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .frame(width: 34, height: 34)
                            Image(systemName: "waveform.path.ecg")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(.white)
                        }

                        VStack(alignment: .leading, spacing: 1) {
                            HStack(spacing: 6) {
                                Text("iPulse")
                                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                                    .foregroundStyle(.white)
                                Text(snap.chipName)
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(PulseTheme.cyan.opacity(0.16)))
                                    .foregroundStyle(PulseTheme.cyan)
                                HStack(spacing: 4) {
                                    Circle()
                                        .fill(PulseTheme.emerald)
                                        .frame(width: 6, height: 6)
                                        .opacity(Int(snap.timestamp.timeIntervalSince1970) % 2 == 0 ? 1.0 : 0.45)
                                        .animation(.easeInOut(duration: 0.45), value: snap.timestamp)
                                    Text("LIVE")
                                        .font(.system(size: 8.5, weight: .heavy, design: .monospaced))
                                        .foregroundStyle(PulseTheme.emerald)
                                }
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(PulseTheme.emerald.opacity(0.14)))
                            }
                            Text("\(snap.pCoreCount)P + \(snap.eCoreCount)E Cores • \(snap.osVersion)")
                                .font(.system(size: 10, weight: .medium, design: .rounded))
                                .foregroundStyle(.white.opacity(0.55))
                        }
                    }

                    Spacer()

                    // Right Controls: Speed + Themes + Pin HUD
                    HStack(spacing: 8) {
                        HStack(spacing: 2) {
                            speedButton("0.5s", val: 0.5)
                            speedButton("1s", val: 1.0)
                            speedButton("2s", val: 2.0)
                        }
                        .padding(3)
                        .background(Capsule().fill(Color.white.opacity(0.07)))

                        Button {
                            vm.showStudioPanel.toggle()
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "paintpalette.fill")
                                Text(L10n.btnThemes)
                            }
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                Capsule().fill(vm.showStudioPanel ? PulseTheme.purple.opacity(0.32) : Color.white.opacity(0.08))
                            )
                            .foregroundStyle(vm.showStudioPanel ? PulseTheme.cyan : .white.opacity(0.88))
                        }
                        .buttonStyle(.plain)
                        .help("Abrir Estudio Visual Pro: paletas de colores, gráficas y barra de menú")

                        Button {
                            vm.toggleAlwaysOnTop()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: vm.alwaysOnTop ? "pin.fill" : "pin")
                                Text(vm.alwaysOnTop ? L10n.btnPinned : L10n.btnPin)
                            }
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                Capsule().fill(vm.alwaysOnTop ? PulseTheme.cyan.opacity(0.26) : Color.white.opacity(0.08))
                            )
                            .foregroundStyle(vm.alwaysOnTop ? PulseTheme.cyan : .white.opacity(0.82))
                        }
                        .buttonStyle(.plain)
                        .help("Mantener Dashboard flotando encima de todas las ventanas")
                    }
                }

                // Row 2: Dedicated Full-Width Segmented Tab Bar (Scrollable if window is narrow)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 5) {
                        ForEach(DashboardTab.allCases) { tab in
                            let active = (vm.selectedTab == tab)
                            Button {
                                withAnimation(.easeOut(duration: 0.16)) {
                                    vm.selectedTab = tab
                                }
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: tab.icon)
                                        .font(.system(size: 11, weight: .bold))
                                    Text(tab.title)
                                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6.5)
                                .background(
                                    Capsule().fill(
                                        active
                                            ? LinearGradient(colors: [PulseTheme.blue, PulseTheme.cyan.opacity(0.85)], startPoint: .leading, endPoint: .trailing)
                                            : LinearGradient(colors: [.clear, .clear], startPoint: .leading, endPoint: .trailing)
                                    )
                                )
                                .foregroundStyle(active ? .white : .white.opacity(0.65))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(3)
                    .background(Capsule().fill(Color.white.opacity(0.06)))
                }

                Divider().overlay(Color.white.opacity(0.07))

                // Row 3: Clean Telemetry Status Strip
                HStack(spacing: 14) {
                    Label("\(L10n.lblUptime): \(ByteFmt.uptime(snap.uptimeSeconds))", systemImage: "clock")
                    Label(String(format: "%@: %.2f / %.2f / %.2f", L10n.lblLoad, snap.loadAvg1, snap.loadAvg5, snap.loadAvg15), systemImage: "chart.bar.xaxis")
                    Label("\(snap.primaryInterface) • \(snap.primaryIP)", systemImage: "wifi")
                    if snap.cpuDieTempCelsius > 0 {
                        Label(String(format: "Die: %.1f °C", snap.cpuDieTempCelsius), systemImage: "thermometer.medium")
                            .foregroundStyle(snap.cpuDieTempCelsius >= 80 ? PulseTheme.coral : PulseTheme.cyan)
                    }

                    Spacer()

                    if snap.power.systemWatts > 0.1 {
                        HStack(spacing: 4) {
                            Image(systemName: "bolt.fill")
                                .foregroundStyle(PulseTheme.amber)
                            Text(String(format: "%.1f W", snap.power.systemWatts))
                                .foregroundStyle(.white)
                        }
                    }

                    let tColor = PulseTheme.thermalColor(snap.power.thermalSeverity)
                    HStack(spacing: 5) {
                        Circle().fill(tColor).frame(width: 6.5, height: 6.5)
                        Text(snap.power.thermalStateLabel)
                            .foregroundStyle(tColor)
                    }

                    Text(String(format: "iPulse: %.2f%% Mac", snap.selfSystemCPUPercent))
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(PulseTheme.emerald)
                }
                .font(.system(size: 10.5, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.62))
                .lineLimit(1)
            }
        }
    }

    // MARK: - Row 1: CPU Multi-Core Matrix + GPU & Power Telemetry

    private var heroRow: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 14) {
                cpuOverviewCard
                    .frame(minWidth: 520, maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                gpuOverviewCard
                    .frame(width: 350)
                    .frame(maxHeight: .infinity, alignment: .top)
            }
            .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 14) {
                cpuOverviewCard
                gpuOverviewCard
            }
        }
    }

    private var cpuOverviewCard: some View {
        // CPU Card (Equal height with GPU Card)
        GlassCard(padding: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 7) {
                                Label(L10n.cpuTitle, systemImage: "cpu.fill")
                                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(.white)
                                Text(L10n.openTabHint)
                                    .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(PulseTheme.cyan.opacity(0.16)))
                                    .foregroundStyle(PulseTheme.cyan)
                            }
                            Text(String(format: "%@ %.1f%%  •  %@ %.1f%%  •  %@ %.1f%%  •  Die %.1f°C", L10n.lblUser, snap.cpuUser, L10n.lblSystem, snap.cpuSystem, L10n.lblIdle, snap.cpuIdle, snap.cpuDieTempCelsius))
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.58))
                        }
                        Spacer()
                        Text(String(format: "%.1f%%", snap.cpuTotal))
                            .font(.system(size: 28, weight: .heavy, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [PulseTheme.cyan, PulseTheme.blue],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        withAnimation(.easeOut(duration: 0.16)) {
                            vm.selectedTab = .cpu
                        }
                    }

                    LiveAreaChart(
                        primary: snap.cpuHistory,
                        primaryColor: PulseTheme.cyan,
                        fixedMax: 100.0
                    )
                    .frame(height: 92)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        withAnimation(.easeOut(duration: 0.16)) {
                            vm.selectedTab = .cpu
                        }
                    }

                    // Per-core cards grid with live Hover Popover (Temperature + Processing Force)
                    let cols = Array(repeating: GridItem(.flexible(), spacing: 8), count: min(5, max(2, snap.cores.count)))
                    LazyVGrid(columns: cols, spacing: 8) {
                        ForEach(snap.cores) { core in
                            coreTileItem(core: core)
                        }
                    }

                    Spacer(minLength: 0)
                }
            }
    }

    private var gpuOverviewCard: some View {
        // GPU & Power Card (Equal height, Click opens GPU & Energy tab, Hover for live Popover)
        GlassCard(padding: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 7) {
                                Label(L10n.gpuTitle, systemImage: "sparkles.tv.fill")
                                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(.white)
                                Text(L10n.openTabHint)
                                    .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(PulseTheme.purple.opacity(0.18)))
                                    .foregroundStyle(PulseTheme.purple)
                            }
                            Text("\(snap.gpu.model) • VRAM Activa \(ByteFmt.memory(snap.gpu.inUseMemoryBytes))")
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                                .foregroundStyle(.white.opacity(0.58))
                        }
                        Spacer()
                        Text(String(format: "%.0f%%", snap.gpu.deviceUtilization))
                            .font(.system(size: 28, weight: .heavy, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [PulseTheme.purple, PulseTheme.magenta],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        withAnimation(.easeOut(duration: 0.16)) {
                            vm.selectedTab = .gpu
                        }
                    }

                    LiveAreaChart(
                        primary: snap.gpuHistory,
                        primaryColor: PulseTheme.purple,
                        fixedMax: 100.0
                    )
                    .frame(height: 82)
                    .contentShape(Rectangle())
                    .onHover { hovering in
                        vm.hoveredGPUInspector = hovering
                    }
                    .onTapGesture {
                        withAnimation(.easeOut(duration: 0.16)) {
                            vm.selectedTab = .gpu
                        }
                    }
                    .popover(isPresented: Binding(
                        get: { vm.hoveredGPUInspector },
                        set: { _ in }
                    ), arrowEdge: .leading) {
                        gpuHoverInspector()
                    }

                    HStack(spacing: 10) {
                        rendererTileItem()
                        tilerTileItem()
                    }

                    Divider().overlay(Color.white.opacity(0.08))

                    // Power / Watts Live Section with Hover Inspector
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Label(snap.power.hasBattery ? "Batería & Consumo" : "Consumo Eléctrico en Vivo", systemImage: "bolt.circle.fill")
                                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                .foregroundStyle(PulseTheme.amber)
                            Spacer()
                            if snap.power.systemWatts > 0.1 {
                                Text(String(format: "%.2f W", snap.power.systemWatts))
                                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                                    .foregroundStyle(PulseTheme.amber)
                            }
                        }

                        LiveAreaChart(
                            primary: snap.wattsHistory,
                            primaryColor: PulseTheme.amber,
                            fixedMax: nil,
                            minFloor: 25.0
                        )
                        .frame(height: 44)

                        HStack {
                            if snap.power.voltageVolts > 0 {
                                Text(String(format: "%.2f V • %.2f A", snap.power.voltageVolts, snap.power.currentAmps))
                            }
                            Spacer()
                            if snap.power.hasBattery {
                                Text(String(format: "Bat %.0f%% (%@) • %d ciclos",
                                            snap.power.batteryPercent,
                                            snap.power.isCharging ? "Cargando" : "Batería",
                                            snap.power.cycleCount))
                            } else {
                                Text("Alimentación CA directa")
                            }
                        }
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.55))
                    }
                    .contentShape(Rectangle())
                    .onHover { hovering in
                        vm.hoveredPowerInspector = hovering
                    }
                    .onTapGesture {
                        withAnimation(.easeOut(duration: 0.16)) {
                            vm.selectedTab = .gpu
                        }
                    }
                    .popover(isPresented: Binding(
                        get: { vm.hoveredPowerInspector },
                        set: { _ in }
                    ), arrowEdge: .leading) {
                        powerHoverInspector()
                    }
                }
            }
    }

    // MARK: - Row 2: Responsive Memory Architecture + Live Network Traffic

    private var middleRow: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 14) {
                memoryOverviewCard
                    .frame(minWidth: 420, maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                networkOverviewCard
                    .frame(minWidth: 400, maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 14) {
                memoryOverviewCard
                networkOverviewCard
            }
        }
    }

    private var memoryOverviewCard: some View {
        // Memory Card (Exact 100%-sum breakdown: Apps + Wired + Compressed + Purgable Cache + Pure Free == Total RAM)
        GlassCard(padding: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    let (pLabel, pColor) = PulseTheme.pressureInfo(snap.memPressureLevel, usedPct: snap.memUsedPercent, swapUsedBytes: snap.swapUsedBytes)
                    HStack {
                        HStack(spacing: 7) {
                            Label(L10n.memTitle, systemImage: "memorychip.fill")
                                .font(.system(size: 13.5, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                            Text(L10n.openTabHint)
                                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(PulseTheme.emerald.opacity(0.16)))
                                .foregroundStyle(PulseTheme.emerald)
                        }
                        Spacer()
                        Text("\(L10n.lblAvailable): \(ByteFmt.memoryAligned(snap.memFreeBytes))")
                            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.55))
                        badgePill(text: "\(L10n.lblPressure) \(pLabel)", color: pColor)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        withAnimation(.easeOut(duration: 0.16)) {
                            vm.selectedTab = .memory
                        }
                    }

                    HStack(spacing: 18) {
                        let usedGB = Double(snap.memUsedBytes) / 1_073_741_824.0
                        let totGB = Double(snap.memTotalBytes) / 1_073_741_824.0
                        NeonArcGauge(
                            title: L10n.lblUsed,
                            valueText: String(format: "%.0f%%", snap.memUsedPercent),
                            subtitle: String(format: "%.1f/%.0f GB", usedGB, totGB),
                            percent: snap.memUsedPercent,
                            gradientColors: [pColor, PulseTheme.cyan],
                            size: 114,
                            lineWidth: 10
                        )
                        .contentShape(Circle())
                        .onTapGesture {
                            withAnimation(.easeOut(duration: 0.16)) {
                                vm.selectedTab = .memory
                            }
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            memInteractiveRow(id: "apps", label: L10n.memApps, value: ByteFmt.memoryAligned(snap.memAppBytes), color: PulseTheme.cyan)
                            memInteractiveRow(id: "wired", label: L10n.memWired, value: ByteFmt.memoryAligned(snap.memWiredBytes), color: PulseTheme.amber)
                            memInteractiveRow(id: "comp", label: L10n.memCompressed, value: ByteFmt.memoryAligned(snap.memCompressedBytes), color: PulseTheme.purple)
                            memInteractiveRow(id: "cache", label: L10n.memCached, value: ByteFmt.memoryAligned(snap.memCachedBytes), color: PulseTheme.blue)
                            memInteractiveRow(id: "free", label: L10n.memPureFree, value: ByteFmt.memoryAligned(snap.memPureFreeBytes), color: PulseTheme.emerald)
                            memInteractiveRow(id: "swap", label: L10n.memSwapSSD, value: snap.swapSummaryText, color: snap.swapUsedBytes > 0 ? PulseTheme.orange : PulseTheme.emerald)
                        }
                    }

                    MemoryBreakdownBar(
                        appBytes: snap.memAppBytes,
                        wiredBytes: snap.memWiredBytes,
                        compressedBytes: snap.memCompressedBytes,
                        cachedBytes: snap.memCachedBytes,
                        totalBytes: snap.memTotalBytes
                    )
                }
            }
    }

    private var networkOverviewCard: some View {
        // Network Card (Click opens Network tab, hover Down/Up for live Popover)
        GlassCard(padding: 16) {
                VStack(alignment: .leading, spacing: 11) {
                    HStack {
                        HStack(spacing: 7) {
                            Label(L10n.netTitle, systemImage: "antenna.radiowaves.left.and.right")
                                .font(.system(size: 13.5, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                            Text(L10n.openTabHint)
                                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(PulseTheme.cyan.opacity(0.16)))
                                .foregroundStyle(PulseTheme.cyan)
                        }
                        Spacer()
                        HStack(spacing: 8) {
                            if snap.netLatencyMs > 0 {
                                Text(String(format: "%.0f ms", snap.netLatencyMs))
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundStyle(snap.netLatencyMs > 80 ? PulseTheme.amber : PulseTheme.emerald)
                            }
                            Text("\(snap.primaryInterface) • \(snap.primaryIP)")
                                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.55))
                        }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        withAnimation(.easeOut(duration: 0.16)) {
                            vm.selectedTab = .network
                        }
                    }

                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L10n.netDownNow)
                                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                .foregroundStyle(PulseTheme.cyan.opacity(0.8))
                            Text("↓ " + ByteFmt.speed(snap.netDownBytesPerSec))
                                .font(.system(size: 19, weight: .bold, design: .monospaced))
                                .foregroundStyle(PulseTheme.cyan)
                            Text("\(L10n.netPeak): \(ByteFmt.speed(snap.netPeakDownBytesPerSec)) • \(L10n.netSession): \(ByteFmt.memory(snap.netTotalDownBytes))")
                                .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.5))
                        }
                        .padding(7)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(vm.hoveredNetSide == "down" ? PulseTheme.cyan.opacity(0.13) : Color.clear)
                        )
                        .scaleEffect(vm.hoveredNetSide == "down" ? 1.03 : 1.0)
                        .animation(.easeOut(duration: 0.13), value: vm.hoveredNetSide)
                        .contentShape(Rectangle())
                        .onHover { h in
                            vm.hoveredNetSide = h ? "down" : (vm.hoveredNetSide == "down" ? nil : vm.hoveredNetSide)
                        }
                        .onTapGesture {
                            withAnimation(.easeOut(duration: 0.16)) { vm.selectedTab = .network }
                        }
                        .popover(isPresented: Binding(get: { vm.hoveredNetSide == "down" }, set: { _ in }), arrowEdge: .top) {
                            networkHoverInspector(isDown: true)
                        }

                        Spacer()

                        VStack(alignment: .trailing, spacing: 2) {
                            Text(L10n.netUpNow)
                                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                .foregroundStyle(PulseTheme.orange.opacity(0.8))
                            Text("↑ " + ByteFmt.speed(snap.netUpBytesPerSec))
                                .font(.system(size: 19, weight: .bold, design: .monospaced))
                                .foregroundStyle(PulseTheme.orange)
                            Text("\(L10n.netPeak): \(ByteFmt.speed(snap.netPeakUpBytesPerSec)) • \(L10n.netSession): \(ByteFmt.memory(snap.netTotalUpBytes))")
                                .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.5))
                        }
                        .padding(7)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(vm.hoveredNetSide == "up" ? PulseTheme.orange.opacity(0.13) : Color.clear)
                        )
                        .scaleEffect(vm.hoveredNetSide == "up" ? 1.03 : 1.0)
                        .animation(.easeOut(duration: 0.13), value: vm.hoveredNetSide)
                        .contentShape(Rectangle())
                        .onHover { h in
                            vm.hoveredNetSide = h ? "up" : (vm.hoveredNetSide == "up" ? nil : vm.hoveredNetSide)
                        }
                        .onTapGesture {
                            withAnimation(.easeOut(duration: 0.16)) { vm.selectedTab = .network }
                        }
                        .popover(isPresented: Binding(get: { vm.hoveredNetSide == "up" }, set: { _ in }), arrowEdge: .top) {
                            networkHoverInspector(isDown: false)
                        }
                    }

                    LiveAreaChart(
                        primary: snap.netDownHistory,
                        secondary: snap.netUpHistory,
                        primaryColor: PulseTheme.cyan,
                        secondaryColor: PulseTheme.orange,
                        fixedMax: nil,
                        minFloor: 16384
                    )
                    .frame(height: 82)

                    Spacer(minLength: 0)
                }
            }
    }

    // MARK: - Row 3: Responsive Disk Storage & Live I/O + Interactive Process Manager

    private var bottomRow: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 14) {
                diskOverviewCard
                    .frame(width: 350)
                    .frame(maxHeight: .infinity, alignment: .top)
                processesOverviewCard
                    .frame(minWidth: 500, maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 14) {
                diskOverviewCard
                processesOverviewCard
            }
        }
    }

    private var diskOverviewCard: some View {
        // Disk Storage & I/O Card
        GlassCard(padding: 16) {
                VStack(alignment: .leading, spacing: 11) {
                    HStack {
                        HStack(spacing: 7) {
                            Label(L10n.diskTitle, systemImage: "internaldrive.fill")
                                .font(.system(size: 13.5, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                            Text(L10n.openTabHint)
                                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(PulseTheme.emerald.opacity(0.16)))
                                .foregroundStyle(PulseTheme.emerald)
                        }
                        Spacer()
                        Text(String(format: "%.0f / %.0f IOPS", snap.diskReadIOPS, snap.diskWriteIOPS))
                            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.55))
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        withAnimation(.easeOut(duration: 0.16)) {
                            vm.selectedTab = .disks
                        }
                    }

                    HStack {
                        Text("\(L10n.diskRead): \(ByteFmt.speed(snap.diskReadBytesPerSec))")
                            .foregroundStyle(PulseTheme.emerald)
                        Spacer()
                        Text("\(L10n.diskWrite): \(ByteFmt.speed(snap.diskWriteBytesPerSec))")
                            .foregroundStyle(PulseTheme.magenta)
                    }
                    .font(.system(size: 11, weight: .bold, design: .monospaced))

                    LiveAreaChart(
                        primary: snap.diskReadHistory,
                        secondary: snap.diskWriteHistory,
                        primaryColor: PulseTheme.emerald,
                        secondaryColor: PulseTheme.magenta,
                        fixedMax: nil,
                        minFloor: 65536
                    )
                    .frame(height: 62)

                    Divider().overlay(Color.white.opacity(0.08))

                    VStack(spacing: 10) {
                        ForEach(snap.volumes) { vol in
                            volumeTileItem(vol: vol)
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
    }

    private var processesOverviewCard: some View {
        // Live Process Monitor Table
        GlassCard(padding: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        Label(L10n.procTitle, systemImage: "list.bullet.rectangle.portrait.fill")
                            .font(.system(size: 13.5, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)

                        if let msg = vm.statusFeedback {
                            Text(msg)
                                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                                .foregroundStyle(PulseTheme.amber)
                        }

                        Spacer()

                        HStack(spacing: 5) {
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 10))
                                .foregroundStyle(.white.opacity(0.45))
                            TextField(L10n.procFilter, text: $vm.searchText)
                                .textFieldStyle(.plain)
                                .font(.system(size: 11, design: .rounded))
                                .frame(width: 120)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color.white.opacity(0.07)))

                        HStack(spacing: 4) {
                            sortPill(vm.detectBrowserTabs ? L10n.procTabsOn : L10n.procTabsOff, active: vm.detectBrowserTabs) {
                                vm.toggleBrowserTabDetection()
                            }
                            sortPill(vm.groupProcessesByOrigin ? L10n.procGrouped : L10n.procIndividual, active: vm.groupProcessesByOrigin) {
                                vm.groupProcessesByOrigin.toggle()
                            }
                            sortPill("Top CPU", active: vm.dashboardSortByCPU) { vm.dashboardSortByCPU = true }
                            sortPill("Top RAM", active: !vm.dashboardSortByCPU) { vm.dashboardSortByCPU = false }
                        }
                    }

                    // Table header
                    HStack {
                        Text("PROCESO / ORIGEN")
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(vm.groupProcessesByOrigin ? "INST." : "PID")
                            .frame(width: 56, alignment: .trailing)
                        Text("CPU %")
                            .frame(width: 72, alignment: .trailing)
                        Text("MEMORIA")
                            .frame(width: 86, alignment: .trailing)
                        Text("ACCIÓN")
                            .frame(width: 48, alignment: .center)
                    }
                    .font(.system(size: 9.5, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.45))
                    .padding(.horizontal, 6)

                    if vm.groupProcessesByOrigin {
                        let rawGroups = vm.dashboardSortByCPU ? snap.groupedCPUProcesses : snap.groupedMemProcesses
                        let filteredGroups = vm.searchText.trimmingCharacters(in: .whitespaces).isEmpty
                            ? rawGroups
                            : rawGroups.filter { $0.title.localizedCaseInsensitiveContains(vm.searchText) }

                        VStack(spacing: 4) {
                            ForEach(filteredGroups.prefix(10)) { grp in
                                groupedProcessRow(grp: grp, accentCPU: vm.dashboardSortByCPU)
                            }
                        }
                    } else {
                        let rawList = vm.dashboardSortByCPU ? snap.topCPUProcesses : snap.topMemProcesses
                        let filtered = vm.searchText.trimmingCharacters(in: .whitespaces).isEmpty
                            ? rawList
                            : rawList.filter { $0.displayName.localizedCaseInsensitiveContains(vm.searchText) || $0.name.localizedCaseInsensitiveContains(vm.searchText) || "\($0.pid)".contains(vm.searchText) }

                        VStack(spacing: 4) {
                            ForEach(filtered.prefix(10)) { proc in
                                HStack(spacing: 8) {
                                    HStack(spacing: 7) {
                                        Image(nsImage: ProcessIconCache.shared.icon(for: proc.pid, bundleID: proc.bundleIconID))
                                            .resizable()
                                            .frame(width: 16, height: 16)
                                        Text(proc.displayName)
                                            .font(.system(size: 11.5, weight: .medium, design: .rounded))
                                            .foregroundStyle(.white.opacity(0.92))
                                            .lineLimit(1)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)

                                    Text("\(proc.pid)")
                                        .font(.system(size: 10.5, weight: .regular, design: .monospaced))
                                        .foregroundStyle(.white.opacity(0.48))
                                        .frame(width: 56, alignment: .trailing)

                                    let dispCPU = vm.visualSettings.processTotalSystemScale
                                        ? (proc.cpuPercent / Double(max(1, snap.totalCores)))
                                        : proc.cpuPercent
                                    Text(String(format: "%.1f%%", dispCPU))
                                        .font(.system(size: 11, weight: vm.dashboardSortByCPU ? .bold : .medium, design: .monospaced))
                                        .foregroundStyle(proc.cpuPercent > 80 ? PulseTheme.coral : (vm.dashboardSortByCPU ? PulseTheme.cyan : .white.opacity(0.75)))
                                        .frame(width: 72, alignment: .trailing)

                                    Text(ByteFmt.memoryPrecise(proc.memoryBytes))
                                        .font(.system(size: 11, weight: !vm.dashboardSortByCPU ? .bold : .medium, design: .monospaced))
                                        .foregroundStyle(!vm.dashboardSortByCPU ? PulseTheme.emerald : .white.opacity(0.75))
                                        .frame(width: 86, alignment: .trailing)

                                    HStack {
                                        if proc.uid == getuid() && proc.pid != getpid() {
                                            Button {
                                                vm.terminateProcess(proc)
                                            } label: {
                                                Image(systemName: "xmark.circle.fill")
                                                    .font(.system(size: 12))
                                                    .foregroundStyle(PulseTheme.coral.opacity(0.8))
                                            }
                                            .buttonStyle(.plain)
                                            .help("Cerrar proceso \(proc.displayName) (SIGTERM)")
                                        } else {
                                            Image(systemName: "lock.fill")
                                                .font(.system(size: 10))
                                                .foregroundStyle(.white.opacity(0.2))
                                                .help("Proceso del sistema o actual")
                                        }
                                    }
                                    .frame(width: 48, alignment: .center)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(Color.white.opacity(0.035))
                                )
                            }
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
    }

    // MARK: - Helpers

    private func coreTileItem(core: CoreMetric) -> some View {
        let isHovered = (vm.hoveredCoreID == core.id)
        let accent = core.isPerformance ? PulseTheme.cyan : PulseTheme.emerald
        return VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(core.label)
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(accent)
                Spacer()
                Text(String(format: "%.0f%%", core.usage))
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.9))
            }
            NeonBar(
                percent: core.usage,
                colors: core.isPerformance
                    ? [PulseTheme.blue, PulseTheme.cyan]
                    : [PulseTheme.emerald.opacity(0.75), PulseTheme.emerald],
                height: 5
            )
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(isHovered ? accent.opacity(0.14) : Color.white.opacity(0.04))
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(isHovered ? accent.opacity(0.7) : Color.clear, lineWidth: 1)
                )
        )
        .contentShape(Rectangle())
        .onHover { hovering in
            vm.hoveredCoreID = hovering ? core.id : (vm.hoveredCoreID == core.id ? nil : vm.hoveredCoreID)
        }
        .onTapGesture {
            withAnimation(.easeOut(duration: 0.16)) {
                vm.selectedTab = .cpu
            }
        }
        .popover(isPresented: Binding(
            get: { vm.hoveredCoreID == core.id },
            set: { _ in }
        ), arrowEdge: .top) {
            coreHoverInspector(core: core)
        }
    }

    private func groupedProcessRow(grp: GroupedProcessMetric, accentCPU: Bool) -> some View {
        let hovered = (vm.hoveredProcessGroupKey == grp.groupKey && grp.processCount > 1)
        let dispCPU = vm.visualSettings.processTotalSystemScale
            ? (grp.totalCPUPercent / Double(max(1, snap.totalCores)))
            : grp.totalCPUPercent
        let domainGroups = vm.detectBrowserTabs ? (vm.browserTabsByGroup[grp.groupKey] ?? []) : []
        let domainPreview = domainGroups.prefix(3).map { $0.tabCount > 1 ? "\($0.domain) (×\($0.tabCount))" : $0.domain }.joined(separator: " • ")

        return HStack(spacing: 8) {
            HStack(spacing: 7) {
                Image(nsImage: ProcessIconCache.shared.icon(for: grp.representativePID, bundleID: grp.bundleIconID))
                    .resizable()
                    .frame(width: 16, height: 16)
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 6) {
                        Text(grp.title)
                            .font(.system(size: 11.5, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(0.92))
                            .lineLimit(1)
                        if grp.processCount > 1 {
                            Text("\(grp.processCount) proc")
                                .font(.system(size: 9, weight: .bold, design: .rounded))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(Capsule().fill(PulseTheme.cyan.opacity(0.16)))
                                .foregroundStyle(PulseTheme.cyan)
                        }
                    }
                    if !domainPreview.isEmpty {
                        Text(domainPreview)
                            .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(PulseTheme.emerald)
                            .lineLimit(1)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(grp.processCount > 1 ? "×\(grp.processCount)" : "\(grp.representativePID)")
                .font(.system(size: 10.5, weight: .regular, design: .monospaced))
                .foregroundStyle(.white.opacity(0.48))
                .frame(width: 56, alignment: .trailing)

            Text(String(format: "%.1f%%", dispCPU))
                .font(.system(size: 11, weight: accentCPU ? .bold : .medium, design: .monospaced))
                .foregroundStyle(grp.totalCPUPercent > 80 ? PulseTheme.coral : (accentCPU ? PulseTheme.cyan : .white.opacity(0.75)))
                .frame(width: 72, alignment: .trailing)

            Text(ByteFmt.memoryAligned(grp.totalMemoryBytes))
                .font(.system(size: 11, weight: !accentCPU ? .bold : .medium, design: .monospaced))
                .foregroundStyle(!accentCPU ? PulseTheme.emerald : .white.opacity(0.75))
                .frame(width: 86, alignment: .trailing)

            HStack {
                if let first = grp.children.first, first.uid == getuid() && first.pid != getpid() {
                    Button {
                        vm.terminateProcess(first)
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(PulseTheme.coral.opacity(0.8))
                    }
                    .buttonStyle(.plain)
                    .help(grp.processCount > 1 ? "Cerrar proceso principal (\(first.pid))" : "Cerrar proceso (SIGTERM)")
                } else {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.2))
                }
            }
            .frame(width: 48, alignment: .center)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(hovered ? PulseTheme.cyan.opacity(0.10) : Color.white.opacity(0.035))
        )
        .contentShape(Rectangle())
        .onHover { h in
            if grp.processCount > 1 {
                vm.hoveredProcessGroupKey = h ? grp.groupKey : (vm.hoveredProcessGroupKey == grp.groupKey ? nil : vm.hoveredProcessGroupKey)
            }
        }
        .popover(isPresented: Binding(
            get: { vm.hoveredProcessGroupKey == grp.groupKey && grp.processCount > 1 },
            set: { _ in }
        ), arrowEdge: .top) {
            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Image(nsImage: ProcessIconCache.shared.icon(for: grp.representativePID, bundleID: grp.bundleIconID))
                        .resizable()
                        .frame(width: 16, height: 16)
                    Text("\(grp.title) — \(grp.processCount) procesos")
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Spacer()
                    Text(ByteFmt.memoryAligned(grp.totalMemoryBytes))
                        .font(.system(size: 11.5, weight: .heavy, design: .monospaced))
                        .foregroundStyle(PulseTheme.emerald)
                }
                Divider().overlay(Color.white.opacity(0.1))

                if !domainGroups.isEmpty {
                    Text("Páginas abiertas por dominio")
                        .font(.system(size: 9.5, weight: .bold, design: .rounded))
                        .foregroundStyle(PulseTheme.emerald)
                    ForEach(domainGroups.prefix(6)) { dg in
                        HStack(spacing: 6) {
                            Circle()
                                .fill(dg.hasActiveTab ? PulseTheme.emerald : .white.opacity(0.35))
                                .frame(width: 6, height: 6)
                            Text(dg.domain)
                                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            if dg.tabCount > 1 {
                                Text("×\(dg.tabCount)")
                                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                                    .foregroundStyle(PulseTheme.cyan)
                            }
                            Spacer()
                            if let title = dg.titles.first {
                                Text(title)
                                    .font(.system(size: 9, design: .rounded))
                                    .foregroundStyle(.white.opacity(0.55))
                                    .lineLimit(1)
                                    .frame(maxWidth: 115, alignment: .trailing)
                            }
                        }
                    }
                    Divider().overlay(Color.white.opacity(0.1))
                } else if grp.groupKey.hasPrefix("webkit:") || grp.groupKey.hasPrefix("helper:") {
                    Button {
                        vm.toggleBrowserTabDetection()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "globe")
                            Text("Activar detección de páginas web (Safari/Chrome)")
                        }
                        .font(.system(size: 9.5, weight: .bold, design: .rounded))
                        .foregroundStyle(PulseTheme.cyan)
                    }
                    .buttonStyle(.plain)
                    Divider().overlay(Color.white.opacity(0.1))
                }

                ForEach(grp.children.prefix(5)) { child in
                    HStack {
                        Text("PID \(child.pid)")
                            .font(.system(size: 9.5, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.55))
                        Spacer()
                        Text(String(format: "%.1f%% CPU", child.cpuPercent))
                            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(PulseTheme.cyan)
                        Text(ByteFmt.memoryAligned(child.memoryBytes))
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundStyle(PulseTheme.emerald)
                            .frame(width: 68, alignment: .trailing)
                    }
                }
            }
            .padding(12)
            .frame(width: 270)
            .background(PulseTheme.cardBg)
            .preferredColorScheme(.dark)
        }
    }

    private func coreHoverInspector(core: CoreMetric) -> some View {
        let accent = core.isPerformance ? PulseTheme.cyan : PulseTheme.emerald
        let tColor: Color = core.tempCelsius >= 82 ? PulseTheme.coral : (core.tempCelsius >= 65 ? PulseTheme.amber : PulseTheme.emerald)
        let forceRatio = core.maxFreqGHz > 0 ? min(100.0, (core.freqGHz / core.maxFreqGHz) * 100.0) : core.usage

        return VStack(alignment: .leading, spacing: 9) {
            HStack {
                Circle().fill(accent).frame(width: 8, height: 8)
                Text("\(core.label) — \(core.isPerformance ? "Núcleo Performance" : "Núcleo Eficiencia")")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Spacer()
                Text(String(format: "%.1f%%", core.usage))
                    .font(.system(size: 12, weight: .heavy, design: .monospaced))
                    .foregroundStyle(accent)
            }

            Divider().overlay(Color.white.opacity(0.1))

            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("TEMPERATURA")
                        .font(.system(size: 8.5, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.5))
                    HStack(spacing: 4) {
                        Image(systemName: "thermometer.medium")
                            .foregroundStyle(tColor)
                        Text(String(format: "%.1f °C", core.tempCelsius))
                            .font(.system(size: 14, weight: .heavy, design: .monospaced))
                            .foregroundStyle(tColor)
                    }
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 3) {
                    Text("FUERZA DE PROCESO")
                        .font(.system(size: 8.5, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.5))
                    Text(String(format: "%.2f / %.2f GHz", core.freqGHz, core.maxFreqGHz))
                        .font(.system(size: 13, weight: .heavy, design: .monospaced))
                        .foregroundStyle(accent)
                }
            }

            NeonBar(percent: forceRatio, colors: [accent.opacity(0.75), accent], height: 5)

            HStack {
                Text(String(format: "Usuario: %.1f%%", core.userPct))
                Spacer()
                Text(String(format: "Sistema: %.1f%%", core.sysPct))
                Spacer()
                Text(String(format: "Libre: %.1f%%", max(0, 100 - core.usage)))
            }
            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
            .foregroundStyle(.white.opacity(0.7))

            Text("Clic para abrir pestaña CPU & Núcleos completa")
                .font(.system(size: 9, weight: .medium, design: .rounded))
                .foregroundStyle(accent.opacity(0.85))
        }
        .padding(12)
        .frame(width: 268)
        .background(PulseTheme.cardBg)
        .preferredColorScheme(.dark)
    }

    private func rendererTileItem() -> some View {
        let hovered = vm.hoveredRendererInspector
        let color = PulseTheme.purple
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Renderer")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(hovered ? .white : .white.opacity(0.7))
                Spacer()
                Text(String(format: "%.0f%%", snap.gpu.rendererUtilization))
                    .font(.system(size: 10.5, weight: .heavy, design: .monospaced))
                    .foregroundStyle(color)
            }
            NeonBar(percent: snap.gpu.rendererUtilization, colors: [color.opacity(0.75), color], height: 5)
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(hovered ? color.opacity(0.16) : Color.white.opacity(0.035))
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(hovered ? color.opacity(0.75) : Color.clear, lineWidth: 1)
                )
        )
        .scaleEffect(hovered ? 1.04 : 1.0)
        .animation(.easeOut(duration: 0.14), value: hovered)
        .contentShape(Rectangle())
        .onHover { hovering in
            vm.hoveredRendererInspector = hovering
        }
        .onTapGesture {
            withAnimation(.easeOut(duration: 0.16)) {
                vm.selectedTab = .gpu
            }
        }
        .popover(isPresented: Binding(
            get: { vm.hoveredRendererInspector },
            set: { _ in }
        ), arrowEdge: .leading) {
            rendererHoverInspector()
        }
    }

    private func tilerTileItem() -> some View {
        let hovered = vm.hoveredTilerInspector
        let color = PulseTheme.magenta
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Tiler")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(hovered ? .white : .white.opacity(0.7))
                Spacer()
                Text(String(format: "%.0f%%", snap.gpu.tilerUtilization))
                    .font(.system(size: 10.5, weight: .heavy, design: .monospaced))
                    .foregroundStyle(color)
            }
            NeonBar(percent: snap.gpu.tilerUtilization, colors: [color.opacity(0.75), color], height: 5)
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(hovered ? color.opacity(0.16) : Color.white.opacity(0.035))
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(hovered ? color.opacity(0.75) : Color.clear, lineWidth: 1)
                )
        )
        .scaleEffect(hovered ? 1.04 : 1.0)
        .animation(.easeOut(duration: 0.14), value: hovered)
        .contentShape(Rectangle())
        .onHover { hovering in
            vm.hoveredTilerInspector = hovering
        }
        .onTapGesture {
            withAnimation(.easeOut(duration: 0.16)) {
                vm.selectedTab = .gpu
            }
        }
        .popover(isPresented: Binding(
            get: { vm.hoveredTilerInspector },
            set: { _ in }
        ), arrowEdge: .leading) {
            tilerHoverInspector()
        }
    }

    private func rendererHoverInspector() -> some View {
        let color = PulseTheme.purple
        return VStack(alignment: .leading, spacing: 9) {
            HStack {
                Circle().fill(color).frame(width: 8, height: 8)
                Text("Renderer — Motor de Píxeles & Metal")
                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Spacer()
                Text(String(format: "%.0f%%", snap.gpu.rendererUtilization))
                    .font(.system(size: 12.5, weight: .heavy, design: .monospaced))
                    .foregroundStyle(color)
            }
            Text("Ejecuta shaders de fragmento, texturas, efectos visuales y cómputo Metal/IA.")
                .font(.system(size: 9.5, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.62))

            LiveAreaChart(primary: snap.gpuRendererHistory, primaryColor: color, fixedMax: 100.0)
                .frame(height: 44)

            HStack {
                Text("GPU Global: \(String(format: "%.0f%%", snap.gpu.deviceUtilization))")
                    .foregroundStyle(.white.opacity(0.8))
                Spacer()
                Text("VRAM Activa: \(ByteFmt.memoryAligned(snap.gpu.inUseMemoryBytes))")
                    .foregroundStyle(PulseTheme.cyan)
            }
            .font(.system(size: 9.5, weight: .bold, design: .monospaced))

            HStack {
                Text("Driver Alloc: \(ByteFmt.memoryAligned(snap.gpu.allocMemoryBytes))")
                Spacer()
                Text("PB: \(ByteFmt.memory(snap.gpu.allocatedPBBytes))")
            }
            .font(.system(size: 9, weight: .medium, design: .monospaced))
            .foregroundStyle(.white.opacity(0.55))
        }
        .padding(12)
        .frame(width: 282)
        .background(PulseTheme.cardBg)
        .preferredColorScheme(.dark)
    }

    private func tilerHoverInspector() -> some View {
        let color = PulseTheme.magenta
        return VStack(alignment: .leading, spacing: 9) {
            HStack {
                Circle().fill(color).frame(width: 8, height: 8)
                Text("Tiler — Geometría & Mosaicos (TBDR)")
                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Spacer()
                Text(String(format: "%.0f%%", snap.gpu.tilerUtilization))
                    .font(.system(size: 12.5, weight: .heavy, design: .monospaced))
                    .foregroundStyle(color)
            }
            Text("Procesa vértices 3D y divide cada fotograma en mosaicos (tiles) antes de renderizar.")
                .font(.system(size: 9.5, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.62))

            LiveAreaChart(primary: snap.gpuTilerHistory, primaryColor: color, fixedMax: 100.0)
                .frame(height: 44)

            HStack {
                Text("Tiled Scene: \(ByteFmt.memory(snap.gpu.tiledSceneBytes))")
                    .foregroundStyle(PulseTheme.cyan)
                Spacer()
                Text("Renderer: \(String(format: "%.0f%%", snap.gpu.rendererUtilization))")
                    .foregroundStyle(PulseTheme.purple)
            }
            .font(.system(size: 9.5, weight: .bold, design: .monospaced))

            HStack {
                Text("GPU Global: \(String(format: "%.0f%%", snap.gpu.deviceUtilization))")
                Spacer()
                Text("Clic para pestaña GPU & Energía")
            }
            .font(.system(size: 9, weight: .medium, design: .monospaced))
            .foregroundStyle(.white.opacity(0.55))
        }
        .padding(12)
        .frame(width: 282)
        .background(PulseTheme.cardBg)
        .preferredColorScheme(.dark)
    }

    private func gpuHoverInspector() -> some View {
        let alloc = max(1, snap.gpu.allocMemoryBytes)
        let vramPct = min(100.0, Double(snap.gpu.inUseMemoryBytes) / Double(alloc) * 100.0)
        return VStack(alignment: .leading, spacing: 9) {
            HStack {
                Circle().fill(PulseTheme.purple).frame(width: 8, height: 8)
                Text("GPU \(snap.gpu.model)")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Spacer()
                Text(String(format: "%.0f%%", snap.gpu.deviceUtilization))
                    .font(.system(size: 12, weight: .heavy, design: .monospaced))
                    .foregroundStyle(PulseTheme.purple)
            }
            Divider().overlay(Color.white.opacity(0.1))
            HStack {
                Text("Renderer: \(String(format: "%.0f%%", snap.gpu.rendererUtilization))")
                    .foregroundStyle(PulseTheme.cyan)
                Spacer()
                Text("Tiler: \(String(format: "%.0f%%", snap.gpu.tilerUtilization))")
                    .foregroundStyle(PulseTheme.magenta)
            }
            .font(.system(size: 10.5, weight: .bold, design: .monospaced))

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("VRAM Activa / Driver Alloc")
                        .foregroundStyle(.white.opacity(0.65))
                    Spacer()
                    Text("\(ByteFmt.memoryAligned(snap.gpu.inUseMemoryBytes)) / \(ByteFmt.memoryAligned(snap.gpu.allocMemoryBytes))")
                        .foregroundStyle(.white)
                }
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                NeonBar(percent: vramPct, colors: [PulseTheme.purple, PulseTheme.magenta], height: 5)
            }

            HStack {
                Text("Tiled Scene: \(ByteFmt.memory(snap.gpu.tiledSceneBytes))")
                Spacer()
                Text("PB: \(ByteFmt.memory(snap.gpu.allocatedPBBytes))")
            }
            .font(.system(size: 9.5, weight: .medium, design: .monospaced))
            .foregroundStyle(.white.opacity(0.6))

            Text("Clic para abrir pestaña GPU & Energía completa")
                .font(.system(size: 9, weight: .medium, design: .rounded))
                .foregroundStyle(PulseTheme.purple)
        }
        .padding(12)
        .frame(width: 274)
        .background(PulseTheme.cardBg)
        .preferredColorScheme(.dark)
    }

    private func powerHoverInspector() -> some View {
        let tColor = PulseTheme.thermalColor(snap.power.thermalSeverity)
        return VStack(alignment: .leading, spacing: 9) {
            HStack {
                Image(systemName: "bolt.fill")
                    .foregroundStyle(PulseTheme.amber)
                Text("Energía & Estado Térmico")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Spacer()
                Text(snap.power.systemWatts > 0.1 ? String(format: "%.2f W", snap.power.systemWatts) : "CA")
                    .font(.system(size: 12.5, weight: .heavy, design: .monospaced))
                    .foregroundStyle(PulseTheme.amber)
            }
            Divider().overlay(Color.white.opacity(0.1))
            HStack {
                Text(String(format: "Voltaje: %.2f V", snap.power.voltageVolts))
                    .foregroundStyle(PulseTheme.cyan)
                Spacer()
                Text(String(format: "Corriente: %.2f A", snap.power.currentAmps))
                    .foregroundStyle(PulseTheme.emerald)
            }
            .font(.system(size: 10.5, weight: .bold, design: .monospaced))

            HStack {
                Text("Térmico: \(snap.power.thermalStateLabel)")
                    .foregroundStyle(tColor)
                Spacer()
                Text("SoC Die: \(String(format: "%.1f °C", snap.cpuDieTempCelsius))")
                    .foregroundStyle(.white.opacity(0.8))
            }
            .font(.system(size: 10, weight: .semibold, design: .monospaced))

            Text("Clic para abrir pestaña GPU & Energía completa")
                .font(.system(size: 9, weight: .medium, design: .rounded))
                .foregroundStyle(PulseTheme.amber)
        }
        .padding(12)
        .frame(width: 266)
        .background(PulseTheme.cardBg)
        .preferredColorScheme(.dark)
    }

    private func badgePill(text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .bold, design: .rounded))
            .padding(.horizontal, 8)
            .padding(.vertical, 2.5)
            .background(Capsule().fill(color.opacity(0.16)))
            .foregroundStyle(color)
    }

    private func speedButton(_ label: String, val: Double) -> some View {
        let active = abs(vm.refreshInterval - val) < 0.05
        return Button {
            vm.setInterval(val)
        } label: {
            Text(label)
                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Capsule().fill(active ? PulseTheme.blue : .clear))
                .foregroundStyle(active ? .white : .white.opacity(0.6))
        }
        .buttonStyle(.plain)
    }

    private func sortPill(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Capsule().fill(active ? PulseTheme.blue.opacity(0.35) : Color.white.opacity(0.07)))
                .foregroundStyle(active ? PulseTheme.cyan : .white.opacity(0.6))
        }
        .buttonStyle(.plain)
    }

    private func miniSubBar(title: String, pct: Double, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.65))
                Spacer()
                Text(String(format: "%.0f%%", pct))
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(color)
            }
            NeonBar(percent: pct, colors: [color.opacity(0.8), color], height: 5)
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.white.opacity(0.035)))
    }

    private func memInteractiveRow(id: String, label: String, value: String, color: Color) -> some View {
        let hovered = (vm.hoveredMemorySegment == id)
        return HStack {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(label)
                .font(.system(size: 11, weight: hovered ? .bold : .medium, design: .rounded))
                .foregroundStyle(hovered ? .white : .white.opacity(0.75))
            Spacer()
            Text(value)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(hovered ? color : .white)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(hovered ? color.opacity(0.14) : Color.clear)
        )
        .scaleEffect(hovered ? 1.02 : 1.0)
        .animation(.easeOut(duration: 0.12), value: hovered)
        .contentShape(Rectangle())
        .onHover { h in
            vm.hoveredMemorySegment = h ? id : (vm.hoveredMemorySegment == id ? nil : vm.hoveredMemorySegment)
        }
        .onTapGesture {
            withAnimation(.easeOut(duration: 0.16)) {
                vm.selectedTab = .memory
            }
        }
        .popover(isPresented: Binding(
            get: { vm.hoveredMemorySegment == id },
            set: { _ in }
        ), arrowEdge: .trailing) {
            memoryHoverInspector(id: id, title: label, color: color)
        }
    }

    private func memoryHoverInspector(id: String, title: String, color: Color) -> some View {
        let total = Double(max(1, snap.memTotalBytes))
        let (bytes, desc, extra): (UInt64, String, String) = {
            switch id {
            case "apps":
                return (snap.memAppBytes, "Memoria asignada por tus aplicaciones y procesos abiertos.", "Top: \(snap.topMemProcesses.first?.name ?? "—") (\(ByteFmt.memoryAligned(snap.topMemProcesses.first?.memoryBytes ?? 0)))")
            case "wired":
                return (snap.memWiredBytes, "Memoria bloqueada por el kernel de macOS y drivers (no se puede comprimir ni enviar a Swap).", "Uso fijo del sistema")
            case "comp":
                return (snap.memCompressedBytes, "Páginas inactivas comprimidas en RAM por el coprocesador Apple Silicon.", "Compresiones: \(snap.compressionsCount / 1000)K")
            case "cache":
                return (snap.memCachedBytes, "Archivos recientes guardados en caché para abrir más rápido; macOS la libera al instante si hace falta.", "Purgable: \(ByteFmt.memoryAligned(snap.purgeableBytes))")
            case "free":
                return (snap.memPureFreeBytes, "RAM física completamente vacía y sin asignar en este instante.", "Disponible total: \(ByteFmt.memoryAligned(snap.memFreeBytes))")
            default:
                return (snap.swapUsedBytes, "Archivo dinámico swapfile en tu SSD para desbordamiento de memoria.", "Swap-ins/outs: \(snap.swapinsCount) / \(snap.swapoutsCount)")
            }
        }()
        let pct = id == "swap"
            ? (snap.swapTotalBytes > 0 ? Double(snap.swapUsedBytes) / Double(snap.swapTotalBytes) * 100.0 : 0)
            : (Double(bytes) / total * 100.0)

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Circle().fill(color).frame(width: 8, height: 8)
                Text(title)
                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Spacer()
                Text(id == "swap" ? snap.swapCompactText : "\(ByteFmt.memoryAligned(bytes)) (\(String(format: "%.0f%%", pct)))")
                    .font(.system(size: 11.5, weight: .heavy, design: .monospaced))
                    .foregroundStyle(color)
            }
            Text(desc)
                .font(.system(size: 9.5, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.65))
            NeonBar(percent: pct, colors: [color.opacity(0.75), color], height: 5)
            HStack {
                Text(extra)
                Spacer()
                Text("Clic para Memoria & Swap")
            }
            .font(.system(size: 9, weight: .semibold, design: .monospaced))
            .foregroundStyle(.white.opacity(0.55))
        }
        .padding(12)
        .frame(width: 278)
        .background(PulseTheme.cardBg)
        .preferredColorScheme(.dark)
    }

    private func volumeTileItem(vol: DiskVolumeMetric) -> some View {
        let hovered = (vm.hoveredVolumePath == vol.mountPath)
        let accent = vol.isInternal ? PulseTheme.cyan : PulseTheme.amber
        let barColor = PulseTheme.loadColor(vol.usedPercent)
        return VStack(alignment: .leading, spacing: 5) {
            HStack {
                Image(systemName: vol.isInternal ? "internaldrive.fill" : "externaldrive.fill")
                    .foregroundStyle(accent)
                    .font(.system(size: 11))
                Text(vol.name)
                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text(vol.isInternal ? "Interno" : "Externo")
                    .font(.system(size: 9, weight: .semibold, design: .rounded))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(Capsule().fill(Color.white.opacity(0.08)))
                    .foregroundStyle(.white.opacity(0.6))
                Spacer()
                Text(String(format: "%.0f%%", vol.usedPercent))
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(barColor)
            }

            NeonBar(
                percent: vol.usedPercent,
                colors: [barColor, barColor.opacity(0.8)],
                height: 6
            )

            HStack {
                Text("Usado: \(ByteFmt.disk(vol.usedBytes))")
                Spacer()
                Text("Libre: \(ByteFmt.disk(vol.availableBytes)) de \(ByteFmt.disk(vol.totalBytes))")
            }
            .font(.system(size: 9.5, weight: .medium, design: .monospaced))
            .foregroundStyle(.white.opacity(0.55))
        }
        .padding(9)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(hovered ? accent.opacity(0.12) : Color.white.opacity(0.035))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(hovered ? accent.opacity(0.6) : Color.clear, lineWidth: 1)
                )
        )
        .scaleEffect(hovered ? 1.02 : 1.0)
        .animation(.easeOut(duration: 0.13), value: hovered)
        .contentShape(Rectangle())
        .onHover { h in
            vm.hoveredVolumePath = h ? vol.mountPath : (vm.hoveredVolumePath == vol.mountPath ? nil : vm.hoveredVolumePath)
        }
        .onTapGesture {
            withAnimation(.easeOut(duration: 0.16)) {
                vm.selectedTab = .disks
            }
        }
        .popover(isPresented: Binding(
            get: { vm.hoveredVolumePath == vol.mountPath },
            set: { _ in }
        ), arrowEdge: .trailing) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: vol.isInternal ? "internaldrive.fill" : "externaldrive.fill")
                        .foregroundStyle(accent)
                    Text(vol.name)
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Spacer()
                    Text(vol.fileSystemFormat)
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(accent)
                }
                Text(vol.mountPath)
                    .font(.system(size: 9.5, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.5))
                Divider().overlay(Color.white.opacity(0.1))
                HStack {
                    Text("Usado: \(ByteFmt.disk(vol.usedBytes))")
                    Spacer()
                    Text("Libre: \(ByteFmt.disk(vol.availableBytes))")
                        .foregroundStyle(PulseTheme.emerald)
                }
                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                Text("Clic para abrir pestaña Discos (Finder / Expulsar)")
                    .font(.system(size: 9, weight: .medium, design: .rounded))
                    .foregroundStyle(accent)
            }
            .padding(12)
            .frame(width: 268)
            .background(PulseTheme.cardBg)
            .preferredColorScheme(.dark)
        }
    }

    private func networkHoverInspector(isDown: Bool) -> some View {
        let color = isDown ? PulseTheme.cyan : PulseTheme.orange
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Circle().fill(color).frame(width: 8, height: 8)
                Text(isDown ? "Bajada (RX) — \(snap.primaryInterface)" : "Subida (TX) — \(snap.primaryInterface)")
                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Spacer()
                Text(ByteFmt.speed(isDown ? snap.netDownBytesPerSec : snap.netUpBytesPerSec))
                    .font(.system(size: 12, weight: .heavy, design: .monospaced))
                    .foregroundStyle(color)
            }
            Divider().overlay(Color.white.opacity(0.1))
            HStack {
                Text("Paquetes/s: \(String(format: "%.0f", isDown ? snap.netRxPacketsPerSec : snap.netTxPacketsPerSec))")
                Spacer()
                Text("Errores: \(isDown ? snap.netRxErrors : snap.netTxErrors)")
            }
            .font(.system(size: 10, weight: .semibold, design: .monospaced))
            .foregroundStyle(.white.opacity(0.75))

            HStack {
                Text("Pico: \(ByteFmt.speed(isDown ? snap.netPeakDownBytesPerSec : snap.netPeakUpBytesPerSec))")
                Spacer()
                Text(snap.netLatencyMs > 0 ? String(format: "Ping: %.1f ms", snap.netLatencyMs) : "Offline")
                    .foregroundStyle(PulseTheme.emerald)
            }
            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
            .foregroundStyle(.white.opacity(0.65))
        }
        .padding(12)
        .frame(width: 268)
        .background(PulseTheme.cardBg)
        .preferredColorScheme(.dark)
    }

    private func memDetailRow(label: String, value: String, color: Color) -> some View {
        HStack {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(label)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.75))
            Spacer()
            Text(value)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(.white)
        }
    }
}
