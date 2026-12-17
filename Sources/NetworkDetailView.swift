import SwiftUI
import AppKit

struct NetworkDetailView: View {
    @ObservedObject var vm: AppViewModel
    @ObservedObject var feed: TelemetryFeed

    private var snap: SystemSnapshot { feed.snapshot }

    var body: some View {
        VStack(spacing: 14) {
            networkHeroCard
            speedTestCard
            latencyAndCountersRow
            sessionAndBrowsersCard
        }
    }

    // MARK: - Speedtest Card

    private var speedTestCard: some View {
        let st = vm.speedTest
        return GlassCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("Test de Velocidad de Internet", systemImage: "speedometer")
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    pillBadge(
                        text: st.phase.rawValue,
                        color: st.phase == .failed ? PulseTheme.coral : (st.isRunning ? PulseTheme.amber : (st.phase == .finished ? PulseTheme.emerald : PulseTheme.cyan))
                    )
                    Spacer()

                    if let err = st.errorMessage, st.phase == .failed {
                        Text(err)
                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(PulseTheme.coral)
                    } else if let dt = st.lastRunDate, st.phase == .finished {
                        Text("Último test: \(dt.formatted(date: .omitted, time: .shortened))")
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.5))
                    }

                    Button {
                        vm.toggleSpeedTest()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: st.isRunning ? "stop.fill" : "play.fill")
                                .font(.system(size: 10, weight: .bold))
                            Text(st.isRunning ? "Detener" : (st.phase == .finished ? "Repetir Test" : "Iniciar Test"))
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            Capsule().fill(
                                st.isRunning
                                    ? LinearGradient(colors: [PulseTheme.coral, PulseTheme.orange], startPoint: .leading, endPoint: .trailing)
                                    : LinearGradient(colors: [PulseTheme.blue, PulseTheme.cyan], startPoint: .leading, endPoint: .trailing)
                            )
                        )
                        .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                }

                if st.isRunning {
                    NeonBar(percent: st.progress * 100.0, colors: [PulseTheme.cyan, PulseTheme.purple], height: 6)
                }

                HStack(spacing: 12) {
                    speedResultTile(
                        title: "BAJADA",
                        value: st.downloadMbps > 0 ? String(format: "%.1f", st.downloadMbps) : "—",
                        unit: "Mbps",
                        color: PulseTheme.cyan
                    )
                    speedResultTile(
                        title: "SUBIDA",
                        value: st.uploadMbps > 0 ? String(format: "%.1f", st.uploadMbps) : "—",
                        unit: "Mbps",
                        color: PulseTheme.orange
                    )
                    speedResultTile(
                        title: "PING",
                        value: st.pingMs > 0 ? String(format: "%.1f", st.pingMs) : "—",
                        unit: "ms",
                        color: PulseTheme.emerald
                    )
                    speedResultTile(
                        title: "JITTER",
                        value: st.jitterMs > 0 ? String(format: "%.1f", st.jitterMs) : "—",
                        unit: "ms",
                        color: PulseTheme.purple
                    )
                }
            }
        }
    }

    // MARK: - 1. Network Hero Card (Live Down/Up + Ping Latency + 60s Dual Chart)

    private var networkHeroCard: some View {
        let pingColor: Color = !snap.netIsOnline ? PulseTheme.coral : (snap.netLatencyMs > 80 ? PulseTheme.amber : PulseTheme.emerald)
        return GlassCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 18) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            Image(systemName: "antenna.radiowaves.left.and.right")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(PulseTheme.cyan)
                            Text("Tráfico de Red (\(snap.primaryInterface))")
                                .font(.system(size: 17, weight: .heavy, design: .rounded))
                                .foregroundStyle(.white)
                            pillBadge(
                                text: snap.netIsOnline ? "En línea • \(snap.primaryIP)" : "Sin conexión",
                                color: snap.netIsOnline ? PulseTheme.emerald : PulseTheme.coral
                            )
                            if snap.netLatencyMs > 0 {
                                pillBadge(
                                    text: String(format: "Ping %.1f ms", snap.netLatencyMs),
                                    color: pingColor
                                )
                            }
                        }

                        HStack(spacing: 24) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("BAJADA ACTUAL")
                                    .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(PulseTheme.cyan.opacity(0.85))
                                Text("↓ " + ByteFmt.speed(snap.netDownBytesPerSec))
                                    .font(.system(size: 24, weight: .heavy, design: .monospaced))
                                    .foregroundStyle(PulseTheme.cyan)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text("SUBIDA ACTUAL")
                                    .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(PulseTheme.orange.opacity(0.85))
                                Text("↑ " + ByteFmt.speed(snap.netUpBytesPerSec))
                                    .font(.system(size: 24, weight: .heavy, design: .monospaced))
                                    .foregroundStyle(PulseTheme.orange)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text("PAQUETES / SEG")
                                    .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(.white.opacity(0.55))
                                Text(String(format: "%.0f ↓  •  %.0f ↑", snap.netRxPacketsPerSec, snap.netTxPacketsPerSec))
                                    .font(.system(size: 15, weight: .bold, design: .monospaced))
                                    .foregroundStyle(.white)
                            }
                        }
                    }

                    Spacer()
                }

                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("Ancho de Banda en Tiempo Real (60s)")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.8))
                        Spacer()
                        HStack(spacing: 12) {
                            legendDot(PulseTheme.cyan, "Bajada (RX)")
                            legendDot(PulseTheme.orange, "Subida (TX)")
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
                    .frame(height: 112)
                }
            }
        }
    }

    // MARK: - 2. Aligned Row: Latency Graph + Session/Packet Counters

    private var latencyAndCountersRow: some View {
        let pingColor: Color = !snap.netIsOnline ? PulseTheme.coral : (snap.netLatencyMs > 80 ? PulseTheme.amber : PulseTheme.emerald)
        return HStack(alignment: .top, spacing: 14) {
            // Left: Live Ping Latency Chart
            GlassCard(padding: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label("Latencia a Internet (1.1.1.1:443)", systemImage: "waveform.path.ecg")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Spacer()
                        Text(snap.netLatencyMs > 0 ? String(format: "%.1f ms", snap.netLatencyMs) : "—")
                            .font(.system(size: 14, weight: .heavy, design: .monospaced))
                            .foregroundStyle(pingColor)
                    }

                    LiveAreaChart(
                        primary: snap.netLatencyHistoryMs,
                        primaryColor: pingColor,
                        fixedMax: nil,
                        minFloor: 30.0
                    )
                    .frame(height: 86)

                    HStack {
                        let validPings = snap.netLatencyHistoryMs.filter { $0 > 0 }
                        let minPing = validPings.min() ?? 0
                        let maxPing = validPings.max() ?? 0
                        Text(String(format: "Mín: %.1f ms", minPing))
                        Spacer()
                        Text(String(format: "Máx (60s): %.1f ms", maxPing))
                    }
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.6))

                    Spacer(minLength: 0)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            // Right: Session Totals, Peaks & Packet Integrity
            GlassCard(padding: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    Label("Estadísticas de Sesión & Paquetes", systemImage: "arrow.up.arrow.down.circle.fill")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)

                    HStack(spacing: 10) {
                        netTile("TOTAL DESCARGADO", ByteFmt.memoryAligned(snap.netTotalDownBytes), "Pico: \(ByteFmt.speed(snap.netPeakDownBytesPerSec))", PulseTheme.cyan)
                        netTile("TOTAL SUBIDO", ByteFmt.memoryAligned(snap.netTotalUpBytes), "Pico: \(ByteFmt.speed(snap.netPeakUpBytesPerSec))", PulseTheme.orange)
                    }

                    HStack(spacing: 10) {
                        netTile("PAQUETES RECIBIDOS", formatCount(snap.netTotalRxPackets), "Errores RX: \(snap.netRxErrors)", PulseTheme.emerald)
                        netTile("PAQUETES ENVIADOS", formatCount(snap.netTotalTxPackets), "Errores TX: \(snap.netTxErrors)", PulseTheme.purple)
                    }

                    Spacer(minLength: 0)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - 3. Connected Browsers & Open Domains (if enabled)

    private var sessionAndBrowsersCard: some View {
        GlassCard(padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("Navegadores y Dominios Conectados", systemImage: "globe")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Spacer()
                    Button {
                        vm.toggleBrowserTabDetection()
                    } label: {
                        Text(vm.detectBrowserTabs ? "🌐 Pestañas: ON" : "🌐 Activar Detección de Páginas")
                            .font(.system(size: 10.5, weight: .bold, design: .rounded))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(vm.detectBrowserTabs ? PulseTheme.emerald.opacity(0.28) : Color.white.opacity(0.08)))
                            .foregroundStyle(vm.detectBrowserTabs ? PulseTheme.emerald : .white.opacity(0.75))
                    }
                    .buttonStyle(.plain)
                }

                if vm.detectBrowserTabs && !vm.browserTabsByGroup.isEmpty {
                    let allDomains = vm.browserTabsByGroup.values.flatMap { $0 }
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 8) {
                        ForEach(allDomains.prefix(10)) { dg in
                            HStack(spacing: 8) {
                                Image(nsImage: ProcessIconCache.shared.icon(for: 0, bundleID: dg.bundleID))
                                    .resizable()
                                    .frame(width: 16, height: 16)
                                VStack(alignment: .leading, spacing: 1) {
                                    HStack(spacing: 5) {
                                        Text(dg.domain)
                                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                            .foregroundStyle(.white)
                                        if dg.tabCount > 1 {
                                            Text("×\(dg.tabCount)")
                                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                                .foregroundStyle(PulseTheme.cyan)
                                        }
                                        if dg.hasActiveTab {
                                            Circle().fill(PulseTheme.emerald).frame(width: 6, height: 6)
                                        }
                                    }
                                    if let title = dg.titles.first {
                                        Text(title)
                                            .font(.system(size: 9.5, design: .rounded))
                                            .foregroundStyle(.white.opacity(0.55))
                                            .lineLimit(1)
                                    }
                                }
                                Spacer()
                                Text(dg.browser)
                                    .font(.system(size: 9, weight: .semibold, design: .rounded))
                                    .foregroundStyle(.white.opacity(0.45))
                            }
                            .padding(9)
                            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.white.opacity(0.035)))
                        }
                    }
                } else {
                    Text(vm.detectBrowserTabs
                         ? "Escaneando pestañas abiertas en Safari, Chrome, Brave o Arc..."
                         : "Activa 'Detección de Páginas' para listar aquí todos los dominios web abiertos en Safari, Chrome, Brave o Arc.")
                        .font(.system(size: 10.5, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.55))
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

    private func legendDot(_ color: Color, _ label: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(label)
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.7))
        }
    }

    private func netTile(_ title: String, _ value: String, _ sub: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 8.5, weight: .bold, design: .rounded))
                .foregroundStyle(.white.opacity(0.5))
            Text(value)
                .font(.system(size: 15, weight: .heavy, design: .monospaced))
                .foregroundStyle(color)
            Text(sub)
                .font(.system(size: 9, weight: .medium, design: .monospaced))
                .foregroundStyle(.white.opacity(0.55))
                .lineLimit(1)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white.opacity(0.035)))
    }

    private func speedResultTile(title: String, value: String, unit: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .foregroundStyle(.white.opacity(0.5))
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value)
                    .font(.system(size: 20, weight: .heavy, design: .monospaced))
                    .foregroundStyle(color)
                Text(unit)
                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Color.white.opacity(0.035)))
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
