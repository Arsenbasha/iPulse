import SwiftUI
import AppKit

struct DiskDetailView: View {
    @ObservedObject var vm: AppViewModel
    @ObservedObject var feed: TelemetryFeed

    private var snap: SystemSnapshot { feed.snapshot }

    var body: some View {
        VStack(spacing: 14) {
            diskIOHeroCard
            volumesGridCard
        }
    }

    // MARK: - 1. Disk I/O Hero Card & 60s Read/Write Graph

    private var diskIOHeroCard: some View {
        let totalCap = snap.volumes.reduce(0 as UInt64) { $0 + $1.totalBytes }
        let totalAvail = snap.volumes.reduce(0 as UInt64) { $0 + $1.availableBytes }
        let totalUsed = totalCap > totalAvail ? (totalCap - totalAvail) : 0

        return GlassCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 18) {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 8) {
                            Image(systemName: "internaldrive.fill")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(PulseTheme.emerald)
                            Text("Almacenamiento & Disco I/O")
                                .font(.system(size: 17, weight: .heavy, design: .rounded))
                                .foregroundStyle(.white)
                            pillBadge(text: "\(snap.volumes.count) Unidades", color: PulseTheme.cyan)
                            pillBadge(text: "Libre total: \(ByteFmt.disk(totalAvail)) de \(ByteFmt.disk(totalCap))", color: PulseTheme.emerald)
                        }

                        HStack(spacing: 24) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("LECTURA ACTUAL")
                                    .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(PulseTheme.emerald.opacity(0.85))
                                Text(ByteFmt.speed(snap.diskReadBytesPerSec))
                                    .font(.system(size: 22, weight: .heavy, design: .monospaced))
                                    .foregroundStyle(PulseTheme.emerald)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text("ESCRITURA ACTUAL")
                                    .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(PulseTheme.magenta.opacity(0.85))
                                Text(ByteFmt.speed(snap.diskWriteBytesPerSec))
                                    .font(.system(size: 22, weight: .heavy, design: .monospaced))
                                    .foregroundStyle(PulseTheme.magenta)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text("OPERACIONES / SEG")
                                    .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(.white.opacity(0.55))
                                Text(String(format: "%.0f L  •  %.0f E IOPS", snap.diskReadIOPS, snap.diskWriteIOPS))
                                    .font(.system(size: 15, weight: .bold, design: .monospaced))
                                    .foregroundStyle(.white)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text("ESPACIO USADO TOTAL")
                                    .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(.white.opacity(0.55))
                                Text(ByteFmt.disk(totalUsed))
                                    .font(.system(size: 15, weight: .bold, design: .monospaced))
                                    .foregroundStyle(PulseTheme.cyan)
                            }
                        }
                    }

                    Spacer()
                }

                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("Actividad de Lectura y Escritura en Tiempo Real (60s)")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.8))
                        Spacer()
                        HStack(spacing: 12) {
                            legendDot(PulseTheme.emerald, "Lectura")
                            legendDot(PulseTheme.magenta, "Escritura")
                        }
                    }

                    LiveAreaChart(
                        primary: snap.diskReadHistory,
                        secondary: snap.diskWriteHistory,
                        primaryColor: PulseTheme.emerald,
                        secondaryColor: PulseTheme.magenta,
                        fixedMax: nil,
                        minFloor: 65536
                    )
                    .frame(height: 112)
                }
            }
        }
    }

    // MARK: - 2. Mounted Volumes Grid (with Open in Finder & Eject)

    private var volumesGridCard: some View {
        GlassCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("Unidades Conectadas y Particiones", systemImage: "externaldrive.connected.to.line.below.fill")
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Spacer()
                    if let msg = vm.statusFeedback {
                        Text(msg)
                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(PulseTheme.amber)
                    }
                }

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    ForEach(snap.volumes) { vol in
                        let barColor = PulseTheme.loadColor(vol.usedPercent)
                        VStack(alignment: .leading, spacing: 9) {
                            HStack(spacing: 10) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .fill((vol.isInternal ? PulseTheme.cyan : PulseTheme.amber).opacity(0.16))
                                        .frame(width: 34, height: 34)
                                    Image(systemName: vol.isInternal ? "internaldrive.fill" : "externaldrive.fill")
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundStyle(vol.isInternal ? PulseTheme.cyan : PulseTheme.amber)
                                }

                                VStack(alignment: .leading, spacing: 1.5) {
                                    HStack(spacing: 6) {
                                        Text(vol.name)
                                            .font(.system(size: 13, weight: .bold, design: .rounded))
                                            .foregroundStyle(.white)
                                        Text(vol.isInternal ? "Interno" : "Externo")
                                            .font(.system(size: 9, weight: .bold, design: .rounded))
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 1.5)
                                            .background(Capsule().fill(Color.white.opacity(0.08)))
                                            .foregroundStyle(.white.opacity(0.65))
                                        Text(vol.fileSystemFormat)
                                            .font(.system(size: 9, weight: .semibold, design: .monospaced))
                                            .foregroundStyle(.white.opacity(0.45))
                                            .lineLimit(1)
                                    }
                                    Text(vol.mountPath)
                                        .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                                        .foregroundStyle(.white.opacity(0.48))
                                        .lineLimit(1)
                                }

                                Spacer()

                                Text(String(format: "%.0f%%", vol.usedPercent))
                                    .font(.system(size: 16, weight: .heavy, design: .monospaced))
                                    .foregroundStyle(barColor)
                            }

                            NeonBar(percent: vol.usedPercent, colors: [barColor.opacity(0.8), barColor], height: 7)

                            HStack {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text("USADO")
                                        .font(.system(size: 8.5, weight: .bold, design: .rounded))
                                        .foregroundStyle(.white.opacity(0.45))
                                    Text(ByteFmt.disk(vol.usedBytes))
                                        .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                                        .foregroundStyle(.white)
                                }
                                Spacer()
                                VStack(alignment: .center, spacing: 1) {
                                    Text("DISPONIBLE")
                                        .font(.system(size: 8.5, weight: .bold, design: .rounded))
                                        .foregroundStyle(.white.opacity(0.45))
                                    Text(ByteFmt.disk(vol.availableBytes))
                                        .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                                        .foregroundStyle(PulseTheme.emerald)
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 1) {
                                    Text("CAPACIDAD TOTAL")
                                        .font(.system(size: 8.5, weight: .bold, design: .rounded))
                                        .foregroundStyle(.white.opacity(0.45))
                                    Text(ByteFmt.disk(vol.totalBytes))
                                        .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                                        .foregroundStyle(.white.opacity(0.8))
                                }
                            }

                            HStack(spacing: 8) {
                                Button {
                                    NSWorkspace.shared.open(URL(fileURLWithPath: vol.mountPath))
                                } label: {
                                    HStack(spacing: 4) {
                                        Image(systemName: "folder.fill")
                                        Text("Abrir en Finder")
                                    }
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .background(Capsule().fill(Color.white.opacity(0.08)))
                                    .foregroundStyle(.white.opacity(0.85))
                                }
                                .buttonStyle(.plain)

                                if vol.isEjectable {
                                    Button {
                                        ejectVolume(vol)
                                    } label: {
                                        HStack(spacing: 4) {
                                            Image(systemName: "eject.fill")
                                            Text("Expulsar")
                                        }
                                        .font(.system(size: 10, weight: .bold, design: .rounded))
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 4)
                                        .background(Capsule().fill(PulseTheme.amber.opacity(0.2)))
                                        .foregroundStyle(PulseTheme.amber)
                                    }
                                    .buttonStyle(.plain)
                                }
                                Spacer()
                            }
                        }
                        .padding(12)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(Color.white.opacity(0.035))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .strokeBorder(Color.white.opacity(0.06), lineWidth: 1)
                                )
                        )
                    }
                }
            }
        }
    }

    // MARK: - Helpers

    private func ejectVolume(_ vol: DiskVolumeMetric) {
        let url = URL(fileURLWithPath: vol.mountPath)
        do {
            try NSWorkspace.shared.unmountAndEjectDevice(at: url)
            vm.statusFeedback = "Unidad \(vol.name) expulsada correctamente"
        } catch {
            vm.statusFeedback = "No se pudo expulsar \(vol.name): \(error.localizedDescription)"
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) {
            vm.statusFeedback = nil
        }
    }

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
}
