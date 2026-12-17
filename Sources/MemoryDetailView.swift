import SwiftUI
import AppKit

struct MemoryDetailView: View {
    @ObservedObject var vm: AppViewModel
    @ObservedObject var feed: TelemetryFeed

    private var snap: SystemSnapshot { feed.snapshot }

    var body: some View {
        VStack(spacing: 14) {
            memoryHeroCard
            breakdownAndSwapRow
            topMemoryProcessesCard
        }
    }

    // MARK: - 1. Memory Hero Card & 60s Live Usage Graph

    private var memoryHeroCard: some View {
        let (pLabel, pColor) = PulseTheme.pressureInfo(snap.memPressureLevel, usedPct: snap.memUsedPercent, swapUsedBytes: snap.swapUsedBytes)
        let usedGB = Double(snap.memUsedBytes) / 1_073_741_824.0
        let totGB = Double(snap.memTotalBytes) / 1_073_741_824.0

        return GlassCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 18) {
                    NeonArcGauge(
                        title: "USADA",
                        valueText: String(format: "%.0f%%", snap.memUsedPercent),
                        subtitle: String(format: "%.1f/%.0f GB", usedGB, totGB),
                        percent: snap.memUsedPercent,
                        gradientColors: [pColor, PulseTheme.cyan],
                        size: 112,
                        lineWidth: 10
                    )

                    VStack(alignment: .leading, spacing: 7) {
                        HStack(spacing: 8) {
                            Text("Memoria Unificada (\(ByteFmt.memory(snap.memTotalBytes)))")
                                .font(.system(size: 17, weight: .heavy, design: .rounded))
                                .foregroundStyle(.white)
                            pillBadge(text: "Presión \(pLabel)", color: pColor)
                            pillBadge(text: "Disponible: \(ByteFmt.memoryAligned(snap.memFreeBytes))", color: PulseTheme.emerald)
                        }

                        HStack(spacing: 20) {
                            statBlock("Apps", ByteFmt.memoryAligned(snap.memAppBytes), PulseTheme.cyan)
                            statBlock("Wired (Kernel)", ByteFmt.memoryAligned(snap.memWiredBytes), PulseTheme.amber)
                            statBlock("Comprimida", ByteFmt.memoryAligned(snap.memCompressedBytes), PulseTheme.purple)
                            statBlock("Caché Purgable", ByteFmt.memoryAligned(snap.memCachedBytes), PulseTheme.blue)
                            statBlock("Swap en SSD", snap.swapCompactText, snap.swapUsedBytes > 0 ? PulseTheme.orange : PulseTheme.emerald)
                        }
                    }

                    Spacer()
                }

                MemoryBreakdownBar(
                    appBytes: snap.memAppBytes,
                    wiredBytes: snap.memWiredBytes,
                    compressedBytes: snap.memCompressedBytes,
                    cachedBytes: snap.memCachedBytes,
                    totalBytes: snap.memTotalBytes
                )

                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("Uso de Memoria Unificada en Tiempo Real (60s)")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.8))
                        Spacer()
                        Text("0% – 100% de \(ByteFmt.memory(snap.memTotalBytes))")
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.5))
                    }

                    LiveAreaChart(
                        primary: snap.memHistory,
                        primaryColor: PulseTheme.cyan,
                        fixedMax: 100.0
                    )
                    .frame(height: 92)
                }
            }
        }
    }

    // MARK: - 2. Aligned Row: Detailed Segments + Dynamic SSD Swap & Compressor

    private var breakdownAndSwapRow: some View {
        HStack(alignment: .top, spacing: 14) {
            // Left: Exact 100%-sum Segments + Compressor Counters
            GlassCard(padding: 16) {
                VStack(alignment: .leading, spacing: 11) {
                    Label("Distribución Exacta (100% RAM Física)", systemImage: "chart.pie.fill")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)

                    let total = Double(max(1, snap.memTotalBytes))
                    segmentBarRow("Memoria de Apps", "Procesos activos y datos anónimos", snap.memAppBytes, total, PulseTheme.cyan)
                    segmentBarRow("Memoria Wired (Kernel)", "Bloqueada por macOS y drivers (no paginable)", snap.memWiredBytes, total, PulseTheme.amber)
                    segmentBarRow("Memoria Comprimida", "Páginas inactivas comprimidas en RAM", snap.memCompressedBytes, total, PulseTheme.purple)
                    segmentBarRow("Caché Purgable", "Archivos en caché reclamables al instante", snap.memCachedBytes, total, PulseTheme.blue)
                    segmentBarRow("RAM Libre (Sin asignar)", "Disponible inmediata sin liberar caché", snap.memPureFreeBytes, total, PulseTheme.emerald)

                    Divider().overlay(Color.white.opacity(0.08))

                    HStack {
                        Text("Compresiones: \(formatCount(snap.compressionsCount))")
                        Spacer()
                        Text("Descompresiones: \(formatCount(snap.decompressionsCount))")
                    }
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.6))

                    Spacer(minLength: 0)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            // Right: Dynamic SSD Swap + Paging Activity
            GlassCard(padding: 16) {
                VStack(alignment: .leading, spacing: 11) {
                    HStack {
                        Label("Swap Dinámico en SSD & Paginación", systemImage: "internaldrive.fill")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(snap.swapUsedBytes > 0 ? PulseTheme.orange : PulseTheme.emerald)
                        Spacer()
                        pillBadge(
                            text: snap.swapUsedBytes > 0 ? "Swap Activo" : "SSD Sin Swap",
                            color: snap.swapUsedBytes > 0 ? PulseTheme.orange : PulseTheme.emerald
                        )
                    }

                    HStack(spacing: 10) {
                        swapTile("SWAP USADA", ByteFmt.memoryAligned(snap.swapUsedBytes), "Escrita en SSD", snap.swapUsedBytes > 0 ? PulseTheme.orange : PulseTheme.emerald)
                        swapTile("SWAP ASIGNADA", snap.swapTotalBytes > 0 ? ByteFmt.memoryAligned(snap.swapTotalBytes) : "0 MB", "Dinámico (macOS)", PulseTheme.cyan)
                    }

                    HStack(spacing: 10) {
                        swapTile("SWAP-INS / OUTS", "\(formatCount(snap.swapinsCount)) / \(formatCount(snap.swapoutsCount))", "Lecturas / Escrituras Swap", PulseTheme.purple)
                        swapTile("PAGE-INS / OUTS", "\(formatCount(snap.pageinsCount)) / \(formatCount(snap.pageoutsCount))", "Paginación de memoria", PulseTheme.blue)
                    }

                    VStack(alignment: .leading, spacing: 5) {
                        Text("Historial Swap en SSD (MB • últimos 60s)")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.75))

                        LiveAreaChart(
                            primary: snap.swapHistoryMB,
                            primaryColor: snap.swapUsedBytes > 0 ? PulseTheme.orange : PulseTheme.emerald,
                            fixedMax: nil,
                            minFloor: 256.0
                        )
                        .frame(height: 68)
                    }

                    Text("macOS gestiona el Swap de forma dinámica: solo crea archivos swapfile en el SSD cuando el compresor hardware de RAM necesita espacio adicional.")
                        .font(.system(size: 9.5, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.5))

                    Spacer(minLength: 0)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - 3. Top RAM Consumers Interactive List

    private var topMemoryProcessesCard: some View {
        GlassCard(padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("Procesos que más Memoria RAM consumen", systemImage: "list.bullet.rectangle.portrait.fill")
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    if let msg = vm.statusFeedback {
                        Text(msg)
                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(PulseTheme.amber)
                    }
                    Spacer()
                    Button {
                        vm.toggleBrowserTabDetection()
                    } label: {
                        Text(vm.detectBrowserTabs ? "🌐 Pestañas: ON" : "🌐 Ver Pestañas")
                            .font(.system(size: 10.5, weight: .bold, design: .rounded))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(vm.detectBrowserTabs ? PulseTheme.emerald.opacity(0.28) : Color.white.opacity(0.07)))
                            .foregroundStyle(vm.detectBrowserTabs ? PulseTheme.emerald : .white.opacity(0.6))
                    }
                    .buttonStyle(.plain)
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
                        TextField("Filtrar proceso...", text: $vm.memFilterText)
                            .textFieldStyle(.plain)
                            .font(.system(size: 11, design: .rounded))
                            .frame(width: 150)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color.white.opacity(0.07)))
                }

                let totalMem = Double(max(1, snap.memTotalBytes))

                if vm.groupProcessesByOrigin {
                    let list = vm.memFilterText.trimmingCharacters(in: .whitespaces).isEmpty
                        ? snap.groupedMemProcesses
                        : snap.groupedMemProcesses.filter { $0.title.localizedCaseInsensitiveContains(vm.memFilterText) }

                    VStack(spacing: 4) {
                        ForEach(list.prefix(10)) { grp in
                            let memPct = min(100.0, Double(grp.totalMemoryBytes) / totalMem * 100.0)
                            let domainGroups = vm.detectBrowserTabs ? (vm.browserTabsByGroup[grp.groupKey] ?? []) : []
                            let domainPreview = domainGroups.prefix(3).map { $0.tabCount > 1 ? "\($0.domain) (×\($0.tabCount))" : $0.domain }.joined(separator: " • ")
                            HStack(spacing: 10) {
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
                                Spacer()
                                Text(grp.processCount > 1 ? "×\(grp.processCount)" : "PID \(grp.representativePID)")
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.45))
                                    .frame(width: 72, alignment: .trailing)
                                Text(String(format: "%.1f%%", memPct))
                                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.65))
                                    .frame(width: 56, alignment: .trailing)
                                Text(ByteFmt.memoryAligned(grp.totalMemoryBytes))
                                    .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                                    .foregroundStyle(PulseTheme.emerald)
                                    .frame(width: 82, alignment: .trailing)
                                if let first = grp.children.first, first.uid == getuid() && first.pid != getpid() {
                                    Button {
                                        vm.terminateProcess(first)
                                    } label: {
                                        Image(systemName: "xmark.circle.fill")
                                            .font(.system(size: 12))
                                            .foregroundStyle(PulseTheme.coral.opacity(0.8))
                                    }
                                    .buttonStyle(.plain)
                                    .help("Cerrar proceso principal (\(first.pid))")
                                } else {
                                    Image(systemName: "lock.fill")
                                        .font(.system(size: 10))
                                        .foregroundStyle(.white.opacity(0.2))
                                }
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.white.opacity(0.035)))
                        }
                    }
                } else {
                    let list = vm.memFilterText.trimmingCharacters(in: .whitespaces).isEmpty
                        ? snap.topMemProcesses
                        : snap.topMemProcesses.filter { $0.displayName.localizedCaseInsensitiveContains(vm.memFilterText) || $0.name.localizedCaseInsensitiveContains(vm.memFilterText) || "\($0.pid)".contains(vm.memFilterText) }

                    VStack(spacing: 4) {
                        ForEach(list.prefix(10)) { proc in
                            let memPct = min(100.0, Double(proc.memoryBytes) / totalMem * 100.0)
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
                                Text(String(format: "%.1f%%", memPct))
                                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.65))
                                    .frame(width: 56, alignment: .trailing)
                                Text(ByteFmt.memoryAligned(proc.memoryBytes))
                                    .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                                    .foregroundStyle(PulseTheme.emerald)
                                    .frame(width: 82, alignment: .trailing)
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
                                }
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

    private func pillBadge(text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .bold, design: .rounded))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().fill(color.opacity(0.16)))
            .foregroundStyle(color)
    }

    private func statBlock(_ label: String, _ value: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.55))
            Text(value)
                .font(.system(size: 13.5, weight: .bold, design: .monospaced))
                .foregroundStyle(color)
        }
    }

    private func segmentBarRow(_ title: String, _ sub: String, _ bytes: UInt64, _ total: Double, _ color: Color) -> some View {
        let pct = min(100.0, Double(bytes) / total * 100.0)
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                VStack(alignment: .leading, spacing: 0.5) {
                    Text(title)
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text(sub)
                        .font(.system(size: 9, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.5))
                }
                Spacer()
                Text("\(ByteFmt.memoryAligned(bytes)) (\(String(format: "%.0f%%", pct)))")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(color)
            }
            NeonBar(percent: pct, colors: [color.opacity(0.75), color], height: 5)
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.white.opacity(0.035)))
    }

    private func swapTile(_ title: String, _ value: String, _ sub: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 8.5, weight: .bold, design: .rounded))
                .foregroundStyle(.white.opacity(0.5))
            Text(value)
                .font(.system(size: 14, weight: .heavy, design: .monospaced))
                .foregroundStyle(color)
            Text(sub)
                .font(.system(size: 9, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.55))
                .lineLimit(1)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white.opacity(0.035)))
    }

    private func formatCount(_ count: UInt64) -> String {
        if count >= 1_000_000 {
            return String(format: "%.1fM", Double(count) / 1_000_000.0)
        } else if count >= 1_000 {
            return String(format: "%.1fK", Double(count) / 1_000.0)
        }
        return "\(count)"
    }
}
