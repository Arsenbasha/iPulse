import SwiftUI
import AppKit

struct DiskDetailView: View {
    @ObservedObject var vm: AppViewModel
    @ObservedObject var feed: TelemetryFeed

    private var snap: SystemSnapshot { feed.snapshot }

    var body: some View {
        VStack(spacing: 14) {
            diskIOHeroCard
            if let targetVol = vm.formattingVolume {
                DiskFormatAssistantCard(
                    vm: vm,
                    volume: targetVol,
                    topology: vm.diskTopologyCache[targetVol.mountPath]
                )
            }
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

                                Button {
                                    vm.toggleDiskTopology(for: vol)
                                } label: {
                                    HStack(spacing: 4) {
                                        Image(systemName: "square.split.2x1.fill")
                                        Text("Particiones")
                                    }
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .background(Capsule().fill(vm.expandedDiskTopologyPath == vol.mountPath ? PulseTheme.cyan.opacity(0.25) : Color.white.opacity(0.08)))
                                    .foregroundStyle(vm.expandedDiskTopologyPath == vol.mountPath ? PulseTheme.cyan : .white.opacity(0.85))
                                }
                                .buttonStyle(.plain)

                                if vol.mountPath != "/" {
                                    Button {
                                        vm.openFormatAssistant(for: vol)
                                    } label: {
                                        HStack(spacing: 4) {
                                            Image(systemName: "wrench.and.screwdriver.fill")
                                            Text("Formatear")
                                        }
                                        .font(.system(size: 10, weight: .bold, design: .rounded))
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 4)
                                        .background(Capsule().fill(PulseTheme.coral.opacity(0.2)))
                                        .foregroundStyle(PulseTheme.coral)
                                    }
                                    .buttonStyle(.plain)
                                    .help("Formatear o particionar este disco externo con confirmación de seguridad")
                                }
                                Spacer()
                            }

                            if vm.expandedDiskTopologyPath == vol.mountPath {
                                diskTopologyPanel(for: vol)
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

    private func diskTopologyPanel(for vol: DiskVolumeMetric) -> some View {
        let topo = vm.diskTopologyCache[vol.mountPath]
        return VStack(alignment: .leading, spacing: 6) {
            Divider().overlay(Color.white.opacity(0.08))
            if let topo {
                HStack {
                    Text("Disco físico: /dev/\(topo.wholeDiskIdentifier)  •  Volumen: /dev/\(topo.deviceIdentifier)")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(PulseTheme.cyan)
                    Spacer()
                    Button("Utilidad de Discos") {
                        NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Utilities/Disk Utility.app"))
                    }
                    .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.7))
                    .buttonStyle(.plain)
                }
                ForEach(topo.partitions) { p in
                    HStack {
                        Text(p.deviceIdentifier)
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.85))
                            .frame(width: 68, alignment: .leading)
                        Text(p.volumeName)
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text(p.contentType)
                            .font(.system(size: 9, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.5))
                            .lineLimit(1)
                        Spacer()
                        Text(ByteFmt.disk(p.sizeBytes))
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(PulseTheme.emerald)
                    }
                }
            } else {
                Text("Leyendo mapa de particiones...")
                    .font(.system(size: 10, design: .rounded))
                    .foregroundStyle(.white.opacity(0.55))
            }
        }
        .padding(.top, 4)
    }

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


// MARK: - Safe Format & Partition Assistant Card (External / Non-Root Volumes Only)

struct DiskFormatAssistantCard: View {
    @ObservedObject var vm: AppViewModel
    let volume: DiskVolumeMetric
    let topology: DiskTopologyInfo?

    @State private var modePartitionDisk: Bool = false
    @State private var volumeName: String = ""
    @State private var selectedFS: DiskFormatFilesystem = .exfat
    @State private var selectedScheme: DiskPartitionScheme = .gpt
    @State private var partitionCount: Int = 2
    @State private var p1Name: String = "Datos"
    @State private var p1FS: DiskFormatFilesystem = .exfat
    @State private var p1Percent: Int = 50
    @State private var p2Name: String = "MacBackup"
    @State private var p2FS: DiskFormatFilesystem = .apfs
    @State private var confirmationText: String = ""
    @State private var initializedName: Bool = false

    var body: some View {
        let canExecute = !vm.diskOperationRunning && confirmationText.trimmingCharacters(in: .whitespacesAndNewlines) == volume.name

        GlassCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(PulseTheme.coral)
                    Text("Formatear / Particionar: \(volume.name)")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    if let topo = topology {
                        Text("/dev/\(modePartitionDisk ? topo.wholeDiskIdentifier : topo.deviceIdentifier)")
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2.5)
                            .background(Capsule().fill(PulseTheme.coral.opacity(0.18)))
                            .foregroundStyle(PulseTheme.coral)
                    }
                    Spacer()
                    Button {
                        vm.formattingVolume = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 15))
                            .foregroundStyle(.white.opacity(0.5))
                    }
                    .buttonStyle(.plain)
                }

                // Mode Switch: Erase Single Volume vs Partition Whole Disk
                HStack(spacing: 8) {
                    modeButton("Formatear Volumen Actual", active: !modePartitionDisk) { modePartitionDisk = false }
                    modeButton("Particionar Disco Completo", active: modePartitionDisk) { modePartitionDisk = true }
                    Spacer()
                }

                if !modePartitionDisk {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("NOMBRE DEL VOLUMEN")
                                .font(.system(size: 9, weight: .bold, design: .rounded))
                                .foregroundStyle(.white.opacity(0.55))
                            TextField("Nombre", text: $volumeName)
                                .textFieldStyle(.plain)
                                .padding(7)
                                .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.07)))
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text("SISTEMA DE ARCHIVOS")
                                .font(.system(size: 9, weight: .bold, design: .rounded))
                                .foregroundStyle(.white.opacity(0.55))
                            Picker("", selection: $selectedFS) {
                                ForEach(DiskFormatFilesystem.allCases) { fs in
                                    Text(fs.label).tag(fs)
                                }
                            }
                            .labelsHidden()
                        }
                    }
                } else {
                    HStack(spacing: 14) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("ESQUEMA DE PARTICIONES")
                                .font(.system(size: 9, weight: .bold, design: .rounded))
                                .foregroundStyle(.white.opacity(0.55))
                            Picker("", selection: $selectedScheme) {
                                ForEach(DiskPartitionScheme.allCases) { sc in
                                    Text(sc.label).tag(sc)
                                }
                            }
                            .labelsHidden()
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text("NÚMERO DE PARTICIONES")
                                .font(.system(size: 9, weight: .bold, design: .rounded))
                                .foregroundStyle(.white.opacity(0.55))
                            Picker("", selection: $partitionCount) {
                                Text("1 Partición (100%)").tag(1)
                                Text("2 Particiones").tag(2)
                            }
                            .labelsHidden()
                        }
                    }

                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("Partición 1 (\(partitionCount == 1 ? 100 : p1Percent)%)")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundStyle(PulseTheme.cyan)
                            TextField("Nombre 1", text: $p1Name)
                                .textFieldStyle(.plain)
                                .padding(6)
                                .background(RoundedRectangle(cornerRadius: 7).fill(Color.white.opacity(0.07)))
                            Picker("", selection: $p1FS) {
                                ForEach(DiskFormatFilesystem.allCases) { fs in Text(fs.label).tag(fs) }
                            }
                            .labelsHidden()
                            if partitionCount == 2 {
                                Slider(
                                    value: Binding(get: { Double(p1Percent) }, set: { p1Percent = Int($0) }),
                                    in: 15...85,
                                    step: 5
                                )
                                .tint(PulseTheme.cyan)
                            }
                        }
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.035)))

                        if partitionCount == 2 {
                            VStack(alignment: .leading, spacing: 5) {
                                Text("Partición 2 (\(100 - p1Percent)%)")
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .foregroundStyle(PulseTheme.emerald)
                                TextField("Nombre 2", text: $p2Name)
                                    .textFieldStyle(.plain)
                                    .padding(6)
                                    .background(RoundedRectangle(cornerRadius: 7).fill(Color.white.opacity(0.07)))
                                Picker("", selection: $p2FS) {
                                    ForEach(DiskFormatFilesystem.allCases) { fs in Text(fs.label).tag(fs) }
                                }
                                .labelsHidden()
                                Text("Ocupa el espacio restante automáticamente")
                                    .font(.system(size: 9, design: .rounded))
                                    .foregroundStyle(.white.opacity(0.5))
                            }
                            .padding(10)
                            .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.035)))
                        }
                    }
                }

                // Safety Confirmation Bar
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("CONFIRMACIÓN DE SEGURIDAD: escribe exactamente \"\(volume.name)\" para habilitar el borrado")
                            .font(.system(size: 9.5, weight: .bold, design: .rounded))
                            .foregroundStyle(PulseTheme.coral)
                        TextField("Escribe \(volume.name)", text: $confirmationText)
                            .textFieldStyle(.plain)
                            .padding(7)
                            .frame(width: 260)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.07)))
                    }

                    Spacer()

                    Button {
                        executeFormat()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: vm.diskOperationRunning ? "hourglass" : "trash.slash.fill")
                            Text(vm.diskOperationRunning ? "Ejecutando diskutil..." : (modePartitionDisk ? "Particionar Disco" : "Formatear Volumen"))
                        }
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(canExecute ? PulseTheme.coral : Color.white.opacity(0.08)))
                        .foregroundStyle(canExecute ? .white : .white.opacity(0.35))
                    }
                    .buttonStyle(.plain)
                    .disabled(!canExecute)
                }

                if let out = vm.diskOperationOutput {
                    Text(out)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(PulseTheme.amber)
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.black.opacity(0.35)))
                }
            }
        }
        .onAppear {
            if !initializedName {
                volumeName = volume.name
                initializedName = true
            }
        }
    }

    private func modeButton(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                .padding(.horizontal, 11)
                .padding(.vertical, 5)
                .background(Capsule().fill(active ? PulseTheme.blue.opacity(0.35) : Color.white.opacity(0.07)))
                .foregroundStyle(active ? PulseTheme.cyan : .white.opacity(0.6))
        }
        .buttonStyle(.plain)
    }

    private func executeFormat() {
        guard let topo = topology else {
            vm.diskOperationOutput = "Esperando identificador de disco de diskutil..."
            return
        }
        vm.diskOperationRunning = true
        vm.diskOperationOutput = "Ejecutando operación en /dev/\(modePartitionDisk ? topo.wholeDiskIdentifier : topo.deviceIdentifier)..."

        if modePartitionDisk {
            var plans = [PartitionPlanItem(name: p1Name, filesystem: p1FS, sizePercent: partitionCount == 1 ? 100 : p1Percent)]
            if partitionCount == 2 {
                plans.append(PartitionPlanItem(name: p2Name, filesystem: p2FS, sizePercent: 100 - p1Percent))
            }
            DiskManagerService.partitionWholeDiskAsync(wholeDiskID: topo.wholeDiskIdentifier, scheme: selectedScheme, partitions: plans) { ok, msg in
                Task { @MainActor in
                    vm.diskOperationRunning = false
                    vm.diskOperationOutput = (ok ? "✅ Completado:\n" : "❌ Error:\n") + msg
                }
            }
        } else {
            DiskManagerService.eraseVolumeAsync(deviceID: topo.deviceIdentifier, filesystem: selectedFS, volumeName: volumeName) { ok, msg in
                Task { @MainActor in
                    vm.diskOperationRunning = false
                    vm.diskOperationOutput = (ok ? "✅ Completado:\n" : "❌ Error:\n") + msg
                }
            }
        }
    }
}
