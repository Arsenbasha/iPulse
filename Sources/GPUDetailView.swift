import SwiftUI
import AppKit

struct GPUDetailView: View {
    @ObservedObject var vm: AppViewModel
    @ObservedObject var feed: TelemetryFeed

    private var snap: SystemSnapshot { feed.snapshot }

    var body: some View {
        VStack(spacing: 14) {
            gpuHeroCard
            gpuMemoryAndPipelinesRow
            powerAndThermalCard
        }
    }

    // MARK: - 1. GPU Hero Overview & 60s Live Chart

    private var gpuHeroCard: some View {
        GlassCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 18) {
                    NeonArcGauge(
                        title: "GPU TOTAL",
                        valueText: String(format: "%.0f%%", snap.gpu.deviceUtilization),
                        subtitle: ByteFmt.memory(snap.gpu.inUseMemoryBytes),
                        percent: snap.gpu.deviceUtilization,
                        gradientColors: [PulseTheme.purple, PulseTheme.magenta],
                        size: 112,
                        lineWidth: 10
                    )

                    VStack(alignment: .leading, spacing: 7) {
                        HStack(spacing: 8) {
                            Text("GPU \(snap.gpu.model)")
                                .font(.system(size: 17, weight: .heavy, design: .rounded))
                                .foregroundStyle(.white)
                            pillBadge(
                                text: "VRAM Activa: \(ByteFmt.memoryAligned(snap.gpu.inUseMemoryBytes))",
                                color: PulseTheme.purple
                            )
                            if snap.power.systemWatts > 0.1 {
                                pillBadge(
                                    text: String(format: "⚡ %.1f W", snap.power.systemWatts),
                                    color: PulseTheme.amber
                                )
                            }
                        }

                        HStack(spacing: 20) {
                            metricStat("Device (General)", String(format: "%.0f%%", snap.gpu.deviceUtilization), PulseTheme.purple)
                            metricStat("Renderer (Shaders)", String(format: "%.0f%%", snap.gpu.rendererUtilization), PulseTheme.cyan)
                            metricStat("Tiler (Geometría)", String(format: "%.0f%%", snap.gpu.tilerUtilization), PulseTheme.magenta)
                            metricStat("Memoria Driver Alloc", ByteFmt.memoryAligned(snap.gpu.allocMemoryBytes), PulseTheme.blue)
                        }
                    }

                    Spacer()
                }

                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("Actividad GPU en Tiempo Real (60s)")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.8))
                        Spacer()
                        Text("IOAccelerator • Metal / CoreGraphics")
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.5))
                    }

                    LiveAreaChart(
                        primary: snap.gpuHistory,
                        primaryColor: PulseTheme.purple,
                        fixedMax: 100.0
                    )
                    .frame(height: 110)
                }
            }
        }
    }

    // MARK: - 2. Pipelines & Unified VRAM Breakdown

    private var gpuMemoryAndPipelinesRow: some View {
        HStack(alignment: .top, spacing: 14) {
            // Pipelines Card
            GlassCard(padding: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    Label("Motores de Renderizado GPU", systemImage: "cpu.fill")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)

                    pipelineRow(
                        title: "Device Utilization",
                        subtitle: "Carga global de núcleos gráficos Apple GPU",
                        pct: snap.gpu.deviceUtilization,
                        color: PulseTheme.purple
                    )
                    pipelineRow(
                        title: "Renderer Utilization",
                        subtitle: "Cómputo de shaders, píxeles y Metal Compute",
                        pct: snap.gpu.rendererUtilization,
                        color: PulseTheme.cyan
                    )
                    pipelineRow(
                        title: "Tiler Utilization",
                        subtitle: "Procesado de vértices, mosaicos (TBDR) y geometría",
                        pct: snap.gpu.tilerUtilization,
                        color: PulseTheme.magenta
                    )
                    Spacer(minLength: 0)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            // Unified VRAM Card (Live VRAM Chart + 2x2 Metric Grid)
            GlassCard(padding: 16) {
                VStack(alignment: .leading, spacing: 11) {
                    let alloc = max(1, snap.gpu.allocMemoryBytes)
                    let inUsePct = min(100.0, Double(snap.gpu.inUseMemoryBytes) / Double(alloc) * 100.0)
                    let ramSharePct = snap.memTotalBytes > 0 ? (Double(snap.gpu.inUseMemoryBytes) / Double(snap.memTotalBytes) * 100.0) : 0

                    HStack {
                        Label("Memoria Gráfica Unificada (Metal)", systemImage: "memorychip.fill")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Spacer()
                        Text(String(format: "%.1f%% de RAM", ramSharePct))
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2.5)
                            .background(Capsule().fill(PulseTheme.purple.opacity(0.18)))
                            .foregroundStyle(PulseTheme.purple)
                    }

                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Text("VRAM Activa vs Asignada (\(String(format: "%.0f%%", inUsePct)))")
                                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white.opacity(0.7))
                            Spacer()
                            Text("\(ByteFmt.memoryAligned(snap.gpu.inUseMemoryBytes)) / \(ByteFmt.memoryAligned(snap.gpu.allocMemoryBytes))")
                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(.white)
                        }
                        NeonBar(percent: inUsePct, colors: [PulseTheme.purple, PulseTheme.magenta], height: 6)
                    }

                    LiveAreaChart(
                        primary: snap.gpuVRAMHistory,
                        primaryColor: PulseTheme.purple,
                        fixedMax: nil,
                        minFloor: 512.0
                    )
                    .frame(height: 62)

                    HStack(spacing: 8) {
                        vramMiniBox("VRAM EN USO", ByteFmt.memoryAligned(snap.gpu.inUseMemoryBytes), PulseTheme.purple)
                        vramMiniBox("DRIVER ALLOC", ByteFmt.memoryAligned(snap.gpu.allocMemoryBytes), PulseTheme.blue)
                    }
                    HStack(spacing: 8) {
                        vramMiniBox("TILED SCENE", ByteFmt.memory(snap.gpu.tiledSceneBytes), PulseTheme.cyan)
                        vramMiniBox("PARAM BUFFER", ByteFmt.memory(snap.gpu.allocatedPBBytes), PulseTheme.emerald)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - 3. System Power, Voltage, Current & Thermal State

    private var powerAndThermalCard: some View {
        GlassCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("Energía del Sistema, Voltaje & Estado Térmico", systemImage: "bolt.circle.fill")
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        .foregroundStyle(PulseTheme.amber)
                    Spacer()
                    let tColor = PulseTheme.thermalColor(snap.power.thermalSeverity)
                    pillBadge(text: "Térmico: \(snap.power.thermalStateLabel)", color: tColor)
                }

                HStack(spacing: 12) {
                    energyTile(
                        title: "CONSUMO ACTUAL",
                        value: snap.power.systemWatts > 0.1 ? String(format: "%.2f W", snap.power.systemWatts) : "—",
                        sub: snap.power.hasBattery
                            ? (snap.power.isPluggedIn
                                ? (snap.power.adapterWatts > 0 ? "Cargador \(snap.power.adapterWatts)W" : L10n.powerACDirect)
                                : L10n.batOnBattery)
                            : L10n.powerACDirect,
                        color: PulseTheme.amber
                    )
                    energyTile(
                        title: "VOLTAJE DE ENTRADA",
                        value: snap.power.voltageVolts > 0 ? String(format: "%.2f V", snap.power.voltageVolts) : "—",
                        sub: "Regulador PMU",
                        color: PulseTheme.cyan
                    )
                    energyTile(
                        title: "CORRIENTE",
                        value: snap.power.currentAmps > 0 ? String(format: "%.2f A", snap.power.currentAmps) : "—",
                        sub: "Intensidad instantánea",
                        color: PulseTheme.emerald
                    )
                    if snap.power.hasBattery {
                        let rem = snap.power.timeRemainingMinutes
                        let remStr = (rem > 0 && rem < 6000) ? " • \(rem / 60)h \(rem % 60)m" : ""
                        energyTile(
                            title: L10n.batTitle.uppercased(),
                            value: String(format: "%.0f%%", snap.power.batteryPercent),
                            sub: "\(snap.power.isCharging ? L10n.batCharging : L10n.batOnBattery)\(remStr)",
                            color: snap.power.batteryPercent < 20 ? PulseTheme.coral : PulseTheme.emerald
                        )
                        energyTile(
                            title: "\(L10n.batHealth.uppercased()) • \(snap.power.cycleCount) \(L10n.batCycles)",
                            value: String(format: "%.0f%%", snap.power.batteryHealthPercent),
                            sub: snap.power.batteryTempCelsius > 0 ? String(format: "Temp: %.1f °C", snap.power.batteryTempCelsius) : "AppleSmartBattery",
                            color: snap.power.batteryHealthPercent >= 80 ? PulseTheme.cyan : PulseTheme.amber
                        )
                    } else {
                        energyTile(
                            title: "SOC TEMP DIE",
                            value: snap.cpuDieTempCelsius > 0 ? String(format: "%.1f °C", snap.cpuDieTempCelsius) : "—",
                            sub: L10n.powerNoBattery,
                            color: PulseTheme.purple
                        )
                    }
                }

                LiveAreaChart(
                    primary: snap.wattsHistory,
                    primaryColor: PulseTheme.amber,
                    fixedMax: nil,
                    minFloor: 25.0
                )
                .frame(height: 92)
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

    private func metricStat(_ label: String, _ value: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.55))
            Text(value)
                .font(.system(size: 13.5, weight: .bold, design: .monospaced))
                .foregroundStyle(color)
        }
    }

    private func pipelineRow(title: String, subtitle: String, pct: Double, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text(subtitle)
                        .font(.system(size: 9.5, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.5))
                }
                Spacer()
                Text(String(format: "%.0f%%", pct))
                    .font(.system(size: 13, weight: .heavy, design: .monospaced))
                    .foregroundStyle(color)
            }
            NeonBar(percent: pct, colors: [color.opacity(0.75), color], height: 6)
        }
        .padding(9)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white.opacity(0.035)))
    }

    private func kvRow(_ key: String, _ value: String, _ color: Color) -> some View {
        HStack {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(key)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.75))
            Spacer()
            Text(value)
                .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                .foregroundStyle(.white)
        }
    }

    private func vramMiniBox(_ label: String, _ value: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 8.5, weight: .bold, design: .rounded))
                .foregroundStyle(.white.opacity(0.5))
            Text(value)
                .font(.system(size: 13, weight: .heavy, design: .monospaced))
                .foregroundStyle(color)
        }
        .padding(9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.white.opacity(0.035)))
    }

    private func energyTile(title: String, value: String, sub: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .foregroundStyle(.white.opacity(0.5))
            Text(value)
                .font(.system(size: 17, weight: .heavy, design: .monospaced))
                .foregroundStyle(color)
            Text(sub)
                .font(.system(size: 9.5, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.55))
                .lineLimit(1)
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Color.white.opacity(0.035)))
    }
}
