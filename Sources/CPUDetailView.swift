import SwiftUI
import AppKit

struct CPUDetailView: View {
    @ObservedObject var vm: AppViewModel
    @ObservedObject var feed: TelemetryFeed

    private var snap: SystemSnapshot { feed.snapshot }

    var body: some View {
        VStack(spacing: 14) {
            cpuOverviewHero
            clustersAndThermalRow
            perCoreMatrixCard
            cpuProcessesCard
        }
    }

    // MARK: - 1. Hero Summary & Live Multi-Series Chart

    private var cpuOverviewHero: some View {
        GlassCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 16) {
                    NeonArcGauge(
                        title: "CPU TOTAL",
                        valueText: String(format: "%.0f%%", snap.cpuTotal),
                        subtitle: "\(snap.pCoreCount)P + \(snap.eCoreCount)E",
                        percent: snap.cpuTotal,
                        gradientColors: [PulseTheme.cyan, PulseTheme.blue],
                        size: 112,
                        lineWidth: 10
                    )

                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) {
                            Text(snap.chipName)
                                .font(.system(size: 17, weight: .heavy, design: .rounded))
                                .foregroundStyle(.white)
                            pillBadge(
                                text: String(format: "Die %.1f °C", snap.cpuDieTempCelsius),
                                color: tempColor(snap.cpuDieTempCelsius)
                            )
                            pillBadge(
                                text: String(format: "Load %.2f / %.2f / %.2f", snap.loadAvg1, snap.loadAvg5, snap.loadAvg15),
                                color: PulseTheme.blue
                            )
                        }

                        HStack(spacing: 18) {
                            metricStatBlock("Usuario", String(format: "%.1f%%", snap.cpuUser), PulseTheme.cyan)
                            metricStatBlock("Sistema (Kernel)", String(format: "%.1f%%", snap.cpuSystem), PulseTheme.amber)
                            metricStatBlock("Inactivo / Libre", String(format: "%.1f%%", snap.cpuIdle), PulseTheme.emerald)
                            metricStatBlock("Clúster P (Max \(String(format: "%.2f", snap.clusterInfo.pMaxFreqGHz)) GHz)", String(format: "%.1f%%", snap.pClusterUsage), PulseTheme.cyan)
                            metricStatBlock("Clúster E (Max \(String(format: "%.2f", snap.clusterInfo.eMaxFreqGHz)) GHz)", String(format: "%.1f%%", snap.eClusterUsage), PulseTheme.emerald)
                        }
                    }

                    Spacer()
                }

                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("Historial en Vivo (60s): Clúster P vs Clúster E")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.8))
                        Spacer()
                        HStack(spacing: 12) {
                            legendDot(PulseTheme.cyan, "Rendimiento (P-Cores)")
                            legendDot(PulseTheme.emerald, "Eficiencia (E-Cores)")
                        }
                    }

                    LiveAreaChart(
                        primary: snap.pClusterHistory,
                        secondary: snap.eClusterHistory,
                        primaryColor: PulseTheme.cyan,
                        secondaryColor: PulseTheme.emerald,
                        fixedMax: 100.0
                    )
                    .frame(height: 105)
                }
            }
        }
    }

    // MARK: - 2. Cluster Architecture & Thermal Curve

    private var clustersAndThermalRow: some View {
        HStack(spacing: 14) {
            GlassCard(padding: 14) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label("Arquitectura de Clústeres", systemImage: "square.stack.3d.up.fill")
                            .font(.system(size: 12.5, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Spacer()
                        Text("\(snap.totalCores) Núcleos Físicos")
                            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.55))
                    }

                    HStack(spacing: 10) {
                        clusterBox(
                            title: "Performance (\(snap.pCoreCount)P)",
                            usage: snap.pClusterUsage,
                            temp: snap.pClusterTempCelsius,
                            freqRange: String(format: "%.2f – %.2f GHz", snap.clusterInfo.pMinFreqGHz, snap.clusterInfo.pMaxFreqGHz),
                            cacheText: "L1I \(snap.clusterInfo.pL1ICacheKB)KB • L1D \(snap.clusterInfo.pL1DCacheKB)KB • L2 \(snap.clusterInfo.pL2CacheMB)MB",
                            color: PulseTheme.cyan
                        )

                        if snap.eCoreCount > 0 {
                            clusterBox(
                                title: "Efficiency (\(snap.eCoreCount)E)",
                                usage: snap.eClusterUsage,
                                temp: snap.eClusterTempCelsius,
                                freqRange: String(format: "%.2f – %.2f GHz", snap.clusterInfo.eMinFreqGHz, snap.clusterInfo.eMaxFreqGHz),
                                cacheText: "L1I \(snap.clusterInfo.eL1ICacheKB)KB • L1D \(snap.clusterInfo.eL1DCacheKB)KB • L2 \(snap.clusterInfo.eL2CacheMB)MB",
                                color: PulseTheme.emerald
                            )
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity)

            GlassCard(padding: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Label("Temperatura del Die CPU", systemImage: "thermometer.medium")
                            .font(.system(size: 12.5, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Spacer()
                        Text(String(format: "%.1f °C", snap.cpuDieTempCelsius))
                            .font(.system(size: 14, weight: .heavy, design: .monospaced))
                            .foregroundStyle(tempColor(snap.cpuDieTempCelsius))
                    }

                    LiveAreaChart(
                        primary: snap.cpuTempHistory,
                        primaryColor: tempColor(snap.cpuDieTempCelsius),
                        fixedMax: 105.0
                    )
                    .frame(height: 78)

                    HStack {
                        Text("Estado térmico: \(snap.power.thermalStateLabel)")
                            .foregroundStyle(PulseTheme.thermalColor(snap.power.thermalSeverity))
                        Spacer()
                        if snap.power.systemWatts > 0.1 {
                            Text(String(format: "Consumo Sistema: %.1f W", snap.power.systemWatts))
                                .foregroundStyle(PulseTheme.amber)
                        }
                    }
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                }
            }
            .frame(width: 360)
        }
    }

    // MARK: - 3. Detailed Per-Core Matrix (Sparkline + Temp + Frequency + User/Sys)

    private var perCoreMatrixCard: some View {
        GlassCard(padding: 16) {
            VStack(alignment: .leading, spacing: 11) {
                HStack {
                    Label("Telemetría Individual por Núcleo (Temperatura, Fuerza & Historial)", systemImage: "cpu")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Spacer()
                    Text("Fuerza calculada vía DVFS real + carga Mach")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.5))
                }

                let cols = Array(repeating: GridItem(.flexible(), spacing: 10), count: min(5, max(2, snap.cores.count)))
                LazyVGrid(columns: cols, spacing: 10) {
                    ForEach(snap.cores) { core in
                        let accent = core.isPerformance ? PulseTheme.cyan : PulseTheme.emerald
                        let tColor = tempColor(core.tempCelsius)

                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(core.label)
                                    .font(.system(size: 12, weight: .heavy, design: .monospaced))
                                    .foregroundStyle(accent)
                                Text(core.isPerformance ? "PERF" : "EFF")
                                    .font(.system(size: 8, weight: .bold, design: .rounded))
                                    .padding(.horizontal, 4)
                                    .padding(.vertical, 1)
                                    .background(Capsule().fill(accent.opacity(0.16)))
                                    .foregroundStyle(accent)
                                Spacer()
                                Text(String(format: "%.0f%%", core.usage))
                                    .font(.system(size: 12.5, weight: .heavy, design: .monospaced))
                                    .foregroundStyle(.white)
                            }

                            LiveAreaChart(
                                primary: core.history,
                                primaryColor: accent,
                                fixedMax: 100.0
                            )
                            .frame(height: 36)

                            NeonBar(
                                percent: core.usage,
                                colors: [accent.opacity(0.75), accent],
                                height: 5
                            )

                            HStack {
                                HStack(spacing: 3) {
                                    Image(systemName: "thermometer.medium")
                                        .font(.system(size: 9))
                                        .foregroundStyle(tColor)
                                    Text(String(format: "%.1f°C", core.tempCelsius))
                                        .foregroundStyle(tColor)
                                }
                                Spacer()
                                Text(String(format: "%.2f GHz", core.freqGHz))
                                    .foregroundStyle(.white.opacity(0.85))
                            }
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))

                            HStack {
                                Text(String(format: "Usr %.0f%%", core.userPct))
                                Spacer()
                                Text(String(format: "Sys %.0f%%", core.sysPct))
                            }
                            .font(.system(size: 8.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.5))
                        }
                        .padding(10)
                        .background(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(Color.white.opacity(0.04))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .strokeBorder(accent.opacity(core.usage > 65 ? 0.45 : 0.12), lineWidth: 1)
                                )
                        )
                    }
                }
            }
        }
    }

    // MARK: - 4. Top CPU Consumers

    private var cpuProcessesCard: some View {
        GlassCard(padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("Procesos que más CPU consumen ahora", systemImage: "bolt.circle.fill")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Spacer()
                    Button {
                        vm.groupProcessesByOrigin.toggle()
                    } label: {
                        Text(vm.groupProcessesByOrigin ? "Agrupado" : "Individual")
                            .font(.system(size: 10.5, weight: .bold, design: .rounded))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(vm.groupProcessesByOrigin ? PulseTheme.blue.opacity(0.35) : Color.white.opacity(0.07)))
                            .foregroundStyle(vm.groupProcessesByOrigin ? PulseTheme.cyan : .white.opacity(0.6))
                    }
                    .buttonStyle(.plain)
                    HStack(spacing: 5) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 10))
                            .foregroundStyle(.white.opacity(0.45))
                        TextField("Filtrar proceso...", text: $vm.cpuFilterText)
                            .textFieldStyle(.plain)
                            .font(.system(size: 11, design: .rounded))
                            .frame(width: 140)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color.white.opacity(0.07)))
                }

                if vm.groupProcessesByOrigin {
                    let list = vm.cpuFilterText.trimmingCharacters(in: .whitespaces).isEmpty
                        ? snap.groupedCPUProcesses
                        : snap.groupedCPUProcesses.filter { $0.title.localizedCaseInsensitiveContains(vm.cpuFilterText) }

                    VStack(spacing: 4) {
                        ForEach(list.prefix(8)) { grp in
                            let dispCPU = vm.visualSettings.processTotalSystemScale
                                ? (grp.totalCPUPercent / Double(max(1, snap.totalCores)))
                                : grp.totalCPUPercent
                            HStack(spacing: 10) {
                                Image(nsImage: ProcessIconCache.shared.icon(for: grp.representativePID, bundleID: grp.bundleIconID))
                                    .resizable()
                                    .frame(width: 16, height: 16)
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
                                Spacer()
                                Text(grp.processCount > 1 ? "×\(grp.processCount)" : "PID \(grp.representativePID)")
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.45))
                                    .frame(width: 72, alignment: .trailing)
                                Text(String(format: "%.1f%%", dispCPU))
                                    .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                                    .foregroundStyle(grp.totalCPUPercent > 80 ? PulseTheme.coral : PulseTheme.cyan)
                                    .frame(width: 68, alignment: .trailing)
                                Text(ByteFmt.memoryAligned(grp.totalMemoryBytes))
                                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.65))
                                    .frame(width: 74, alignment: .trailing)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.white.opacity(0.035)))
                        }
                    }
                } else {
                    let list = vm.cpuFilterText.trimmingCharacters(in: .whitespaces).isEmpty
                        ? snap.topCPUProcesses
                        : snap.topCPUProcesses.filter { $0.displayName.localizedCaseInsensitiveContains(vm.cpuFilterText) || $0.name.localizedCaseInsensitiveContains(vm.cpuFilterText) }

                    VStack(spacing: 4) {
                        ForEach(list.prefix(8)) { proc in
                            let dispCPU = vm.visualSettings.processTotalSystemScale
                                ? (proc.cpuPercent / Double(max(1, snap.totalCores)))
                                : proc.cpuPercent
                            HStack(spacing: 10) {
                                Image(nsImage: ProcessIconCache.shared.icon(for: proc.pid, bundleID: proc.bundleIconID))
                                    .resizable()
                                    .frame(width: 16, height: 16)
                                Text(proc.displayName)
                                    .font(.system(size: 11.5, weight: .medium, design: .rounded))
                                    .foregroundStyle(.white.opacity(0.92))
                                    .lineLimit(1)
                                Spacer()
                                Text("PID \(proc.pid)")
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.45))
                                    .frame(width: 72, alignment: .trailing)
                                Text(String(format: "%.1f%%", dispCPU))
                                    .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                                    .foregroundStyle(proc.cpuPercent > 80 ? PulseTheme.coral : PulseTheme.cyan)
                                    .frame(width: 68, alignment: .trailing)
                                Text(ByteFmt.memoryPrecise(proc.memoryBytes))
                                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.65))
                                    .frame(width: 74, alignment: .trailing)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.white.opacity(0.035)))
                        }
                    }
                }
            }
        }
    }

    // MARK: - Helpers

    private func tempColor(_ celsius: Double) -> Color {
        if celsius >= 82 { return PulseTheme.coral }
        if celsius >= 65 { return PulseTheme.amber }
        return PulseTheme.emerald
    }

    private func pillBadge(text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .bold, design: .rounded))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().fill(color.opacity(0.16)))
            .foregroundStyle(color)
    }

    private func metricStatBlock(_ label: String, _ value: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.55))
            Text(value)
                .font(.system(size: 13.5, weight: .bold, design: .monospaced))
                .foregroundStyle(color)
        }
    }

    private func legendDot(_ color: Color, _ label: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(label)
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.7))
        }
    }

    private func clusterBox(
        title: String,
        usage: Double,
        temp: Double,
        freqRange: String,
        cacheText: String,
        color: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    .foregroundStyle(color)
                Spacer()
                Text(String(format: "%.1f%%", usage))
                    .font(.system(size: 12, weight: .heavy, design: .monospaced))
                    .foregroundStyle(.white)
            }
            NeonBar(percent: usage, colors: [color.opacity(0.75), color], height: 6)
            HStack {
                Text("Temp: \(String(format: "%.1f°C", temp))")
                    .foregroundStyle(tempColor(temp))
                Spacer()
                Text(freqRange)
                    .foregroundStyle(.white.opacity(0.7))
            }
            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
            Text(cacheText)
                .font(.system(size: 9, weight: .medium, design: .monospaced))
                .foregroundStyle(.white.opacity(0.5))
        }
        .padding(10)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white.opacity(0.035)))
    }
}
