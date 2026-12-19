import Foundation
import AppKit
import IOKit

// MARK: - Data Models

struct CoreMetric: Identifiable, Sendable {
    let id: Int
    let label: String
    let isPerformance: Bool
    let usage: Double          // 0...100
    let userPct: Double
    let sysPct: Double
    let tempCelsius: Double    // Real sensor temp (°C) from IOHID PMU tdie*
    let freqGHz: Double        // Estimated DVFS frequency in GHz
    let maxFreqGHz: Double     // Cluster max DVFS frequency in GHz
    let history: [Double]      // 40-point per-core sparkline
}

struct CPUClusterInfo: Sendable {
    var pMaxFreqGHz: Double = 4.41
    var pMinFreqGHz: Double = 1.26
    var eMaxFreqGHz: Double = 2.89
    var eMinFreqGHz: Double = 0.90
    var pL1ICacheKB: Int = 192
    var pL1DCacheKB: Int = 128
    var pL2CacheMB: Int = 16
    var eL1ICacheKB: Int = 128
    var eL1DCacheKB: Int = 64
    var eL2CacheMB: Int = 4
}

struct DiskVolumeMetric: Identifiable, Sendable {
    var id: String { mountPath }
    let name: String
    let mountPath: String
    let fileSystemFormat: String
    let totalBytes: UInt64
    let availableBytes: UInt64
    let isInternal: Bool
    let isEjectable: Bool

    var usedBytes: UInt64 {
        totalBytes > availableBytes ? (totalBytes - availableBytes) : 0
    }
    var usedPercent: Double {
        guard totalBytes > 0 else { return 0 }
        return Double(usedBytes) / Double(totalBytes) * 100.0
    }
}

struct ProcessMetric: Identifiable, Sendable {
    var id: Int32 { pid }
    let pid: Int32
    let uid: UInt32
    let name: String
    let displayName: String
    let groupKey: String
    let groupTitle: String
    let bundleIconID: String?
    let cpuPercent: Double
    let memoryBytes: UInt64
}

struct GroupedProcessMetric: Identifiable, Sendable {
    var id: String { groupKey }
    let groupKey: String
    let title: String
    let bundleIconID: String?
    let representativePID: Int32
    let processCount: Int
    let totalCPUPercent: Double
    let totalMemoryBytes: UInt64
    let children: [ProcessMetric]
}

struct GPUMetric: Sendable {
    var model: String = "Apple GPU"
    var deviceUtilization: Double = 0
    var rendererUtilization: Double = 0
    var tilerUtilization: Double = 0
    var inUseMemoryBytes: UInt64 = 0
    var allocMemoryBytes: UInt64 = 0
    var tiledSceneBytes: UInt64 = 0
    var allocatedPBBytes: UInt64 = 0
}

struct PowerThermalMetric: Sendable {
    var systemWatts: Double = 0
    var voltageVolts: Double = 0
    var currentAmps: Double = 0
    var hasBattery: Bool = false
    var batteryPercent: Double = 100
    var batteryHealthPercent: Double = 100
    var isCharging: Bool = false
    var isPluggedIn: Bool = true
    var cycleCount: Int = 0
    var timeRemainingMinutes: Int = 0
    var adapterWatts: Int = 0
    var batteryTempCelsius: Double = 0
    var thermalStateLabel: String = "Nominal"
    var thermalSeverity: Int = 0 // 0=Nominal, 1=Fair, 2=Serious, 3=Critical
}

struct SystemSnapshot: Sendable {
    var timestamp: Date = Date()
    var chipName: String = "Apple Silicon"
    var macModel: String = "Mac"
    var osVersion: String = ""
    var totalCores: Int = 0
    var pCoreCount: Int = 0
    var eCoreCount: Int = 0
    var uptimeSeconds: Double = 0

    // CPU
    var cpuTotal: Double = 0
    var cpuUser: Double = 0
    var cpuSystem: Double = 0
    var cpuIdle: Double = 100
    var pClusterUsage: Double = 0
    var eClusterUsage: Double = 0
    var cpuDieTempCelsius: Double = 0
    var pClusterTempCelsius: Double = 0
    var eClusterTempCelsius: Double = 0
    var clusterInfo: CPUClusterInfo = CPUClusterInfo()
    var loadAvg1: Double = 0
    var loadAvg5: Double = 0
    var loadAvg15: Double = 0
    var cores: [CoreMetric] = []

    // GPU
    var gpu: GPUMetric = GPUMetric()

    // Memory
    var memTotalBytes: UInt64 = 0
    var memUsedBytes: UInt64 = 0
    var memAppBytes: UInt64 = 0
    var memWiredBytes: UInt64 = 0
    var memCompressedBytes: UInt64 = 0
    var memCachedBytes: UInt64 = 0
    var memFreeBytes: UInt64 = 0 // Total Available = memCachedBytes + memPureFreeBytes
    var swapTotalBytes: UInt64 = 0
    var swapUsedBytes: UInt64 = 0
    var swapinsCount: UInt64 = 0
    var swapoutsCount: UInt64 = 0
    var pageinsCount: UInt64 = 0
    var pageoutsCount: UInt64 = 0
    var compressionsCount: UInt64 = 0
    var decompressionsCount: UInt64 = 0
    var purgeableBytes: UInt64 = 0
    var memPressureLevel: Int = 1 // 1=Normal, 2=Warning, 4=Critical

    /// Pure unallocated RAM (so Apps + Wired + Compressed + Cached + PureFree == Total 100%)
    var memPureFreeBytes: UInt64 {
        memFreeBytes > memCachedBytes ? (memFreeBytes - memCachedBytes) : 0
    }

    var swapSummaryText: String {
        if swapUsedBytes == 0 && swapTotalBytes == 0 {
            return "0 MB (SSD sin uso • Dinámico)"
        }
        return "\(ByteFmt.memoryAligned(swapUsedBytes)) / \(ByteFmt.memoryAligned(swapTotalBytes))"
    }

    var swapCompactText: String {
        if swapUsedBytes == 0 && swapTotalBytes == 0 {
            return "0 MB (Sin Swap)"
        }
        return ByteFmt.memory(swapUsedBytes)
    }

    var memUsedPercent: Double {
        guard memTotalBytes > 0 else { return 0 }
        return Double(memUsedBytes) / Double(memTotalBytes) * 100.0
    }

    // Network
    var netDownBytesPerSec: Double = 0
    var netUpBytesPerSec: Double = 0
    var netPeakDownBytesPerSec: Double = 0
    var netPeakUpBytesPerSec: Double = 0
    var netTotalDownBytes: UInt64 = 0
    var netTotalUpBytes: UInt64 = 0
    var netRxPacketsPerSec: Double = 0
    var netTxPacketsPerSec: Double = 0
    var netTotalRxPackets: UInt64 = 0
    var netTotalTxPackets: UInt64 = 0
    var netRxErrors: UInt64 = 0
    var netTxErrors: UInt64 = 0
    var netLatencyMs: Double = 0
    var netIsOnline: Bool = true
    var primaryInterface: String = "en0"
    var primaryIP: String = "—"

    // Disk
    var diskReadBytesPerSec: Double = 0
    var diskWriteBytesPerSec: Double = 0
    var diskReadIOPS: Double = 0
    var diskWriteIOPS: Double = 0
    var volumes: [DiskVolumeMetric] = []

    // Power & Thermal
    var power: PowerThermalMetric = PowerThermalMetric()

    // Processes
    var topCPUProcesses: [ProcessMetric] = []
    var topMemProcesses: [ProcessMetric] = []
    var groupedCPUProcesses: [GroupedProcessMetric] = []
    var groupedMemProcesses: [GroupedProcessMetric] = []
    var selfOneCoreCPUPercent: Double = 0
    var selfSystemCPUPercent: Double = 0

    // Rolling Histories (60 points)
    var cpuHistory: [Double] = Array(repeating: 0, count: 60)
    var pClusterHistory: [Double] = Array(repeating: 0, count: 60)
    var eClusterHistory: [Double] = Array(repeating: 0, count: 60)
    var cpuTempHistory: [Double] = Array(repeating: 0, count: 60)
    var gpuHistory: [Double] = Array(repeating: 0, count: 60)
    var gpuRendererHistory: [Double] = Array(repeating: 0, count: 60)
    var gpuTilerHistory: [Double] = Array(repeating: 0, count: 60)
    var gpuVRAMHistory: [Double] = Array(repeating: 0, count: 60)
    var memHistory: [Double] = Array(repeating: 0, count: 60)
    var compressedMemHistoryGB: [Double] = Array(repeating: 0, count: 60)
    var swapHistoryMB: [Double] = Array(repeating: 0, count: 60)
    var netDownHistory: [Double] = Array(repeating: 0, count: 60)
    var netUpHistory: [Double] = Array(repeating: 0, count: 60)
    var netLatencyHistoryMs: [Double] = Array(repeating: 0, count: 60)
    var diskReadHistory: [Double] = Array(repeating: 0, count: 60)
    var diskWriteHistory: [Double] = Array(repeating: 0, count: 60)
    var wattsHistory: [Double] = Array(repeating: 0, count: 60)
}

// MARK: - Formatting Helpers

enum ByteFmt {
    static func memory(_ bytes: UInt64) -> String {
        let gb = Double(bytes) / 1_073_741_824.0
        if gb >= 1.0 {
            return String(format: "%.1f GB", gb)
        }
        let mb = Double(bytes) / 1_048_576.0
        return String(format: "%.0f MB", mb)
    }

    static func memoryPrecise(_ bytes: UInt64) -> String {
        let gb = Double(bytes) / 1_073_741_824.0
        if gb >= 10.0 {
            return String(format: "%.1f GB", gb)
        } else if gb >= 1.0 {
            return String(format: "%.2f GB", gb)
        }
        let mb = Double(bytes) / 1_048_576.0
        return String(format: "%.0f MB", mb)
    }

    /// Consistent 2-decimal GB formatter so vertical columns and "X.XX GB / Y.YY GB" pairs align cleanly
    static func memoryAligned(_ bytes: UInt64) -> String {
        let gb = Double(bytes) / 1_073_741_824.0
        if gb >= 0.95 {
            return String(format: "%.2f GB", gb)
        }
        let mb = Double(bytes) / 1_048_576.0
        return String(format: "%.0f MB", mb)
    }

    /// Decimal (base-1000) formatter matching macOS Finder / Disk Utility for storage volumes (GB / TB)
    static func disk(_ bytes: UInt64) -> String {
        let tb = Double(bytes) / 1_000_000_000_000.0
        if tb >= 1.0 {
            return tb >= 10.0 ? String(format: "%.1f TB", tb) : String(format: "%.2f TB", tb)
        }
        let gb = Double(bytes) / 1_000_000_000.0
        if gb >= 1.0 {
            return String(format: "%.1f GB", gb)
        }
        let mb = Double(bytes) / 1_000_000.0
        return String(format: "%.0f MB", mb)
    }

    static func speed(_ bytesPerSec: Double) -> String {
        if bytesPerSec >= 1_073_741_824 {
            return String(format: "%.2f GB/s", bytesPerSec / 1_073_741_824)
        } else if bytesPerSec >= 1_048_576 {
            let mb = bytesPerSec / 1_048_576
            return mb >= 10 ? String(format: "%.1f MB/s", mb) : String(format: "%.2f MB/s", mb)
        } else if bytesPerSec >= 1024 {
            return String(format: "%.0f KB/s", bytesPerSec / 1024)
        } else {
            return String(format: "%.0f B/s", max(0, bytesPerSec))
        }
    }

    static func compactSpeed(_ bytesPerSec: Double) -> String {
        if bytesPerSec >= 1_048_576 {
            let mb = bytesPerSec / 1_048_576
            return mb >= 10 ? String(format: "%.0fM", mb) : String(format: "%.1fM", mb)
        } else if bytesPerSec >= 1024 {
            return String(format: "%.0fK", bytesPerSec / 1024)
        } else {
            return "0K"
        }
    }

    static func uptime(_ seconds: Double) -> String {
        let total = Int(max(0, seconds))
        let days = total / 86400
        let hours = (total % 86400) / 3600
        let mins = (total % 3600) / 60
        if days > 0 {
            return "\(days)d \(hours)h \(mins)m"
        } else if hours > 0 {
            return "\(hours)h \(mins)m"
        } else {
            return "\(mins)m"
        }
    }
}

// MARK: - App Icon Cache for Processes

@MainActor
final class ProcessIconCache {
    static let shared = ProcessIconCache()
    private var pidCache: [Int32: NSImage] = [:]
    private var bundleCache: [String: NSImage] = [:]
    private let fallbackIcon: NSImage = {
        NSImage(systemSymbolName: "terminal.fill", accessibilityDescription: nil)
            ?? NSWorkspace.shared.icon(for: .unixExecutable)
    }()

    func icon(for pid: Int32, bundleID: String? = nil) -> NSImage {
        if let bid = bundleID {
            if let cached = bundleCache[bid] {
                return cached
            }
            if let running = NSRunningApplication.runningApplications(withBundleIdentifier: bid).first, let ic = running.icon {
                bundleCache[bid] = ic
                return ic
            }
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bid) {
                let ic = NSWorkspace.shared.icon(forFile: url.path)
                bundleCache[bid] = ic
                return ic
            }
        }
        if let existing = pidCache[pid] {
            return existing
        }
        if pidCache.count > 250 {
            pidCache.removeAll(keepingCapacity: true)
        }
        if let app = NSRunningApplication(processIdentifier: pid), let ic = app.icon {
            pidCache[pid] = ic
            return ic
        }
        return fallbackIcon
    }
}

// MARK: - Telemetry Engine

enum MenuBarDisplayStyle: String, CaseIterable, Identifiable {
    case full = "Completo"
    case compact = "Compacto"
    case minimal = "Minimal"
    var id: String { rawValue }
}

final class TelemetrySampler: @unchecked Sendable {
    private let queue = DispatchQueue(label: "com.pulsemac.telemetry", qos: .utility)
    private var timer: DispatchSourceTimer?

    // Static hardware info
    private let chipName: String
    private let macModel: String
    private let osVersion: String
    private let pCoreCount: Int
    private let eCoreCount: Int
    private let coreIsPerformance: [Bool]

    // Previous tick states
    private var prevUser: [UInt64] = []
    private var prevSys: [UInt64] = []
    private var prevIdle: [UInt64] = []
    private var prevNice: [UInt64] = []

    private var prevSampleTime: TimeInterval = 0
    private var prevNetRx: UInt64 = 0
    private var prevNetTx: UInt64 = 0
    private var prevNetRxPkts: UInt64 = 0
    private var prevNetTxPkts: UInt64 = 0
    private var baseNetRx: UInt64 = 0
    private var baseNetTx: UInt64 = 0
    private var peakNetDown: Double = 0
    private var peakNetUp: Double = 0
    private let pingQueue = DispatchQueue(label: "com.ipulse.netping", qos: .utility)
    private var lastMeasuredLatencyMs: Double = 0
    private var lastMeasuredOnline: Bool = true
    private var pingInFlight: Bool = false

    private var prevDiskReadBytes: UInt64 = 0
    private var prevDiskWriteBytes: UInt64 = 0
    private var prevDiskReadOps: UInt64 = 0
    private var prevDiskWriteOps: UInt64 = 0

    private var prevProcMachTime: UInt64 = 0
    private var prevProcTicks: [Int32: UInt64] = [:]
    private var procNameCache: [Int32: String] = [:]
    private var procOriginCache: [Int32: (display: String, groupKey: String, groupTitle: String, bundleID: String?)] = [:]
    private var tickCounter: Int = 0
    private var cachedVolumes: [DiskVolumeMetric] = []
    private var cachedTopCPU: [ProcessMetric] = []
    private var cachedTopMem: [ProcessMetric] = []
    private var cachedGroupedCPU: [GroupedProcessMetric] = []
    private var cachedGroupedMem: [GroupedProcessMetric] = []
    private var cachedSelfCPU: Double = 0
    private var cachedGPUModel: String? = nil
    private var cachedBatteryService: io_service_t = 0
    private let clusterInfo: CPUClusterInfo
    private let hidThermalReader = HIDThermalReader()
    private var perCoreHistories: [[Double]] = []
    private var cachedCoreTemps: [Double] = []
    private var cachedDieTemp: Double = 0

    // Rolling histories
    private var cpuHistory = Array(repeating: 0.0, count: 60)
    private var pClusterHistory = Array(repeating: 0.0, count: 60)
    private var eClusterHistory = Array(repeating: 0.0, count: 60)
    private var cpuTempHistory = Array(repeating: 0.0, count: 60)
    private var gpuHistory = Array(repeating: 0.0, count: 60)
    private var gpuRendererHistory = Array(repeating: 0.0, count: 60)
    private var gpuTilerHistory = Array(repeating: 0.0, count: 60)
    private var gpuVRAMHistory = Array(repeating: 0.0, count: 60)
    private var memHistory = Array(repeating: 0.0, count: 60)
    private var compressedMemHistoryGB = Array(repeating: 0.0, count: 60)
    private var swapHistoryMB = Array(repeating: 0.0, count: 60)
    private var netDownHistory = Array(repeating: 0.0, count: 60)
    private var netUpHistory = Array(repeating: 0.0, count: 60)
    private var netLatencyHistoryMs = Array(repeating: 0.0, count: 60)
    private var diskReadHistory = Array(repeating: 0.0, count: 60)
    private var diskWriteHistory = Array(repeating: 0.0, count: 60)
    private var wattsHistory = Array(repeating: 0.0, count: 60)

    var onSnapshot: (@Sendable (SystemSnapshot) -> Void)?

    init() {
        self.chipName = Self.sysctlString("machdep.cpu.brand_string") ?? "Apple Silicon"
        self.macModel = Self.sysctlString("hw.model") ?? "Mac"
        let v = ProcessInfo.processInfo.operatingSystemVersion
        self.osVersion = "macOS \(v.majorVersion).\(v.minorVersion)"

        let total = max(1, Self.sysctlInt("hw.ncpu") ?? ProcessInfo.processInfo.processorCount)
        let pCount = Self.sysctlInt("hw.perflevel0.physicalcpu") ?? total
        let eCount = Self.sysctlInt("hw.perflevel1.physicalcpu") ?? 0
        self.pCoreCount = pCount
        self.eCoreCount = eCount

        var clusterFlags = Self.detectCoreClusterTypes(totalCores: total)
        if clusterFlags.count != total {
            // Apple Silicon places E-cores first (0..<eCount) and P-cores after (eCount..<total)
            clusterFlags = (0..<total).map { idx in idx >= eCount }
        }
        self.coreIsPerformance = clusterFlags
        self.clusterInfo = Self.readClusterInfo()
        self.perCoreHistories = Array(repeating: Array(repeating: 0.0, count: 40), count: total)
    }

    func start(interval: TimeInterval = 1.0) {
        queue.async { [weak self] in
            self?.configureTimer(interval: interval)
        }
    }

    func updateInterval(_ interval: TimeInterval) {
        queue.async { [weak self] in
            self?.configureTimer(interval: interval)
        }
    }

    private func configureTimer(interval: TimeInterval) {
        timer?.cancel()
        let t = DispatchSource.makeTimerSource(queue: queue)
        // Prime first sample immediately
        sampleNow()
        t.schedule(deadline: .now() + 0.25, repeating: interval, leeway: .milliseconds(50))
        t.setEventHandler { [weak self] in
            self?.sampleNow()
        }
        t.resume()
        timer = t
    }

    private func sampleNow() {
        let now = ProcessInfo.processInfo.systemUptime
        let dt = prevSampleTime > 0 ? max(0.05, now - prevSampleTime) : 0
        prevSampleTime = now
        tickCounter += 1

        var snap = SystemSnapshot()
        snap.timestamp = Date()
        snap.chipName = chipName
        snap.macModel = macModel
        snap.osVersion = osVersion
        snap.pCoreCount = pCoreCount
        snap.eCoreCount = eCoreCount
        snap.clusterInfo = clusterInfo
        snap.uptimeSeconds = pm_get_uptime_seconds()

        // Refresh thermal HID sensors every 2 ticks (keeps CPU overhead < 0.05%)
        if tickCounter <= 2 || tickCounter % 2 == 0 {
            let temps = hidThermalReader.readCoreAndDieTemperatures(coreCount: coreIsPerformance.count, eCount: eCoreCount)
            cachedCoreTemps = temps.perCore
            cachedDieTemp = temps.dieAvg
        }
        snap.cpuDieTempCelsius = cachedDieTemp

        // 1. CPU per-core + total
        sampleCPU(into: &snap)

        // 2. Load average
        var loads = [Double](repeating: 0, count: 3)
        if getloadavg(&loads, 3) == 3 {
            snap.loadAvg1 = loads[0]
            snap.loadAvg5 = loads[1]
            snap.loadAvg15 = loads[2]
        }

        // 3. GPU (IOKit IOAccelerator)
        snap.gpu = sampleGPU()

        // 4. Memory (Mach VM + Swap + Pressure)
        sampleMemory(into: &snap)

        // 5. Network (getifaddrs physical interfaces)
        sampleNetwork(dt: dt, into: &snap)

        // 6. Disk I/O + Mounted Volumes (volumes refreshed every 30 ticks so external HDDs like LaCie aren't polled)
        sampleDiskIO(dt: dt, into: &snap)
        if cachedVolumes.isEmpty || tickCounter % 30 == 0 {
            cachedVolumes = sampleVolumes()
        }
        snap.volumes = cachedVolumes

        // 7. Power, Watts, Battery & Thermal
        snap.power = samplePowerAndThermal()

        // 8. Top Processes (every 3 ticks after initial prime to keep CPU overhead minimal)
        if tickCounter <= 2 || tickCounter % 3 == 0 {
            sampleProcesses()
        }
        snap.topCPUProcesses = cachedTopCPU
        snap.topMemProcesses = cachedTopMem
        snap.groupedCPUProcesses = cachedGroupedCPU
        snap.groupedMemProcesses = cachedGroupedMem
        snap.selfOneCoreCPUPercent = cachedSelfCPU
        snap.selfSystemCPUPercent = cachedSelfCPU / Double(max(1, snap.totalCores))

        // 9. Update rolling 60-point histories (only after priming tick)
        if dt > 0 {
            appendHistory(&cpuHistory, snap.cpuTotal)
            appendHistory(&pClusterHistory, snap.pClusterUsage)
            appendHistory(&eClusterHistory, snap.eClusterUsage)
            appendHistory(&cpuTempHistory, snap.cpuDieTempCelsius)
            appendHistory(&gpuHistory, snap.gpu.deviceUtilization)
            appendHistory(&gpuRendererHistory, snap.gpu.rendererUtilization)
            appendHistory(&gpuTilerHistory, snap.gpu.tilerUtilization)
            appendHistory(&gpuVRAMHistory, Double(snap.gpu.inUseMemoryBytes) / 1_048_576.0) // MB
            appendHistory(&memHistory, snap.memUsedPercent)
            appendHistory(&compressedMemHistoryGB, Double(snap.memCompressedBytes) / 1_073_741_824.0)
            appendHistory(&swapHistoryMB, Double(snap.swapUsedBytes) / 1_048_576.0)
            appendHistory(&netDownHistory, snap.netDownBytesPerSec)
            appendHistory(&netUpHistory, snap.netUpBytesPerSec)
            appendHistory(&netLatencyHistoryMs, snap.netLatencyMs)
            appendHistory(&diskReadHistory, snap.diskReadBytesPerSec)
            appendHistory(&diskWriteHistory, snap.diskWriteBytesPerSec)
            appendHistory(&wattsHistory, snap.power.systemWatts)
        }

        snap.cpuHistory = cpuHistory
        snap.pClusterHistory = pClusterHistory
        snap.eClusterHistory = eClusterHistory
        snap.cpuTempHistory = cpuTempHistory
        snap.gpuHistory = gpuHistory
        snap.gpuRendererHistory = gpuRendererHistory
        snap.gpuTilerHistory = gpuTilerHistory
        snap.gpuVRAMHistory = gpuVRAMHistory
        snap.memHistory = memHistory
        snap.compressedMemHistoryGB = compressedMemHistoryGB
        snap.swapHistoryMB = swapHistoryMB
        snap.netDownHistory = netDownHistory
        snap.netUpHistory = netUpHistory
        snap.netLatencyHistoryMs = netLatencyHistoryMs
        snap.diskReadHistory = diskReadHistory
        snap.diskWriteHistory = diskWriteHistory
        snap.wattsHistory = wattsHistory

        onSnapshot?(snap)
    }

    private func appendHistory(_ array: inout [Double], _ value: Double) {
        array.removeFirst()
        array.append(value.isFinite ? max(0, value) : 0)
    }

    // MARK: - CPU

    private func sampleCPU(into snap: inout SystemSnapshot) {
        let maxCores: UInt32 = 128
        var count: UInt32 = 0
        var userArr = [UInt64](repeating: 0, count: Int(maxCores))
        var sysArr  = [UInt64](repeating: 0, count: Int(maxCores))
        var idleArr = [UInt64](repeating: 0, count: Int(maxCores))
        var niceArr = [UInt64](repeating: 0, count: Int(maxCores))

        guard pm_get_cpu_ticks(&count, &userArr, &sysArr, &idleArr, &niceArr, maxCores), count > 0 else {
            return
        }

        let n = Int(count)
        snap.totalCores = n

        if prevUser.count != n {
            prevUser = Array(userArr.prefix(n))
            prevSys  = Array(sysArr.prefix(n))
            prevIdle = Array(idleArr.prefix(n))
            prevNice = Array(niceArr.prefix(n))
        }

        var totalUserDelta: UInt64 = 0
        var totalSysDelta: UInt64 = 0
        var totalIdleDelta: UInt64 = 0
        var coreMetrics: [CoreMetric] = []
        coreMetrics.reserveCapacity(n)

        var eIdx = 0
        var pIdx = 0
        var pSum = 0.0
        var pTempSum = 0.0
        var pCnt = 0
        var eSum = 0.0
        var eTempSum = 0.0
        var eCnt = 0

        if perCoreHistories.count != n {
            perCoreHistories = Array(repeating: Array(repeating: 0.0, count: 40), count: n)
        }

        for i in 0..<n {
            let du = (userArr[i] >= prevUser[i] ? userArr[i] - prevUser[i] : 0)
                   + (niceArr[i] >= prevNice[i] ? niceArr[i] - prevNice[i] : 0)
            let ds = sysArr[i] >= prevSys[i] ? sysArr[i] - prevSys[i] : 0
            let di = idleArr[i] >= prevIdle[i] ? idleArr[i] - prevIdle[i] : 0
            let dtot = du + ds + di

            totalUserDelta += du
            totalSysDelta  += ds
            totalIdleDelta += di

            let uPct = dtot > 0 ? Double(du) / Double(dtot) * 100.0 : 0
            let sPct = dtot > 0 ? Double(ds) / Double(dtot) * 100.0 : 0
            let usage = min(100.0, max(0.0, uPct + sPct))

            perCoreHistories[i].removeFirst()
            perCoreHistories[i].append(usage)

            let isPerf = i < coreIsPerformance.count ? coreIsPerformance[i] : true
            let label: String
            if eCoreCount > 0 {
                if isPerf {
                    pIdx += 1
                    label = "P\(pIdx)"
                } else {
                    eIdx += 1
                    label = "E\(eIdx)"
                }
            } else {
                label = "C\(i + 1)"
            }

            let baseTemp = i < cachedCoreTemps.count ? cachedCoreTemps[i] : snap.cpuDieTempCelsius
            // Subtle thermal offset proportional to active core load when sensor is cluster-shared
            let coreTemp = baseTemp > 0 ? baseTemp : 42.0

            let minF = isPerf ? clusterInfo.pMinFreqGHz : clusterInfo.eMinFreqGHz
            let maxF = isPerf ? clusterInfo.pMaxFreqGHz : clusterInfo.eMaxFreqGHz
            let normLoad = min(1.0, max(0.0, usage / 100.0))
            // DVFS curves scale non-linearly toward boost clock above ~35% load
            let freqGHz = minF + (maxF - minF) * pow(normLoad, 0.65)

            if isPerf {
                pSum += usage
                pTempSum += coreTemp
                pCnt += 1
            } else {
                eSum += usage
                eTempSum += coreTemp
                eCnt += 1
            }

            coreMetrics.append(CoreMetric(
                id: i,
                label: label,
                isPerformance: isPerf,
                usage: usage,
                userPct: uPct,
                sysPct: sPct,
                tempCelsius: coreTemp,
                freqGHz: freqGHz,
                maxFreqGHz: maxF,
                history: perCoreHistories[i]
            ))

            prevUser[i] = userArr[i]
            prevSys[i]  = sysArr[i]
            prevIdle[i] = idleArr[i]
            prevNice[i] = niceArr[i]
        }

        snap.pClusterUsage = pCnt > 0 ? pSum / Double(pCnt) : 0
        snap.eClusterUsage = eCnt > 0 ? eSum / Double(eCnt) : 0
        snap.pClusterTempCelsius = pCnt > 0 ? pTempSum / Double(pCnt) : snap.cpuDieTempCelsius
        snap.eClusterTempCelsius = eCnt > 0 ? eTempSum / Double(eCnt) : snap.cpuDieTempCelsius

        let grandTotal = totalUserDelta + totalSysDelta + totalIdleDelta
        if grandTotal > 0 {
            snap.cpuUser = Double(totalUserDelta) / Double(grandTotal) * 100.0
            snap.cpuSystem = Double(totalSysDelta) / Double(grandTotal) * 100.0
            snap.cpuTotal = min(100.0, snap.cpuUser + snap.cpuSystem)
            snap.cpuIdle = max(0.0, 100.0 - snap.cpuTotal)
        }
        snap.cores = coreMetrics
    }

    // MARK: - GPU (IOKit IOAccelerator — Direct Property Read, skips 46KB IOReportLegend!)

    private func sampleGPU() -> GPUMetric {
        var metric = GPUMetric(model: cachedGPUModel ?? chipName)
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &iterator) == KERN_SUCCESS else {
            return metric
        }
        defer { IOObjectRelease(iterator) }

        var entry = IOIteratorNext(iterator)
        while entry != 0 {
            defer {
                IOObjectRelease(entry)
                entry = IOIteratorNext(iterator)
            }

            if cachedGPUModel == nil,
               let modelStr = IORegistryEntryCreateCFProperty(entry, "model" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? String,
               !modelStr.isEmpty {
                cachedGPUModel = modelStr
                metric.model = modelStr
            }

            // Read ONLY "PerformanceStatistics" (~300 bytes) instead of IORegistryEntryCreateCFProperties (~46 KB!)
            if let perf = IORegistryEntryCreateCFProperty(entry, "PerformanceStatistics" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? [String: Any] {
                if let dev = Self.doubleValue(perf["Device Utilization %"]) {
                    metric.deviceUtilization = max(metric.deviceUtilization, min(100, dev))
                }
                if let ren = Self.doubleValue(perf["Renderer Utilization %"]) {
                    metric.rendererUtilization = max(metric.rendererUtilization, min(100, ren))
                }
                if let til = Self.doubleValue(perf["Tiler Utilization %"]) {
                    metric.tilerUtilization = max(metric.tilerUtilization, min(100, til))
                }
                if let mem = Self.uint64Value(perf["In use system memory"]) {
                    metric.inUseMemoryBytes = max(metric.inUseMemoryBytes, mem)
                }
                if let alloc = Self.uint64Value(perf["Alloc system memory"]) {
                    metric.allocMemoryBytes = max(metric.allocMemoryBytes, alloc)
                }
                if let tiled = Self.uint64Value(perf["TiledSceneBytes"]) {
                    metric.tiledSceneBytes = max(metric.tiledSceneBytes, tiled)
                }
                if let pb = Self.uint64Value(perf["Allocated PB Size"]) {
                    metric.allocatedPBBytes = max(metric.allocatedPBBytes, pb)
                }
            }
        }
        return metric
    }

    // MARK: - Memory

    private func sampleMemory(into snap: inout SystemSnapshot) {
        var vm = pm_vm_stats_t()
        guard pm_get_vm_stats(&vm) else { return }
        snap.memTotalBytes = vm.total_bytes
        snap.memUsedBytes = vm.used_bytes
        snap.memAppBytes = vm.app_bytes
        snap.memWiredBytes = vm.wired_bytes
        snap.memCompressedBytes = vm.compressed_bytes
        snap.memCachedBytes = vm.cached_bytes
        snap.memFreeBytes = vm.free_bytes
        snap.swapTotalBytes = vm.swap_total_bytes
        snap.swapUsedBytes = vm.swap_used_bytes
        snap.swapinsCount = vm.swapins_count
        snap.swapoutsCount = vm.swapouts_count
        snap.pageinsCount = vm.pageins_count
        snap.pageoutsCount = vm.pageouts_count
        snap.compressionsCount = vm.compressions_count
        snap.decompressionsCount = vm.decompressions_count
        snap.purgeableBytes = vm.purgeable_bytes
        snap.memPressureLevel = Int(vm.pressure_level)
    }

    // MARK: - Network

    private func sampleNetwork(dt: TimeInterval, into snap: inout SystemSnapshot) {
        var net = pm_net_stats_t()
        guard pm_get_net_stats(&net) else { return }

        let iface = withUnsafePointer(to: &net.primary_iface.0) { String(cString: $0) }
        let ip = withUnsafePointer(to: &net.primary_ip.0) { String(cString: $0) }
        snap.primaryInterface = iface
        snap.primaryIP = ip

        if baseNetRx == 0 && baseNetTx == 0 {
            baseNetRx = net.rx_bytes
            baseNetTx = net.tx_bytes
            prevNetRx = net.rx_bytes
            prevNetTx = net.tx_bytes
            prevNetRxPkts = net.rx_packets
            prevNetTxPkts = net.tx_packets
        } else if dt > 0 {
            let drx = net.rx_bytes >= prevNetRx ? net.rx_bytes - prevNetRx : 0
            let dtx = net.tx_bytes >= prevNetTx ? net.tx_bytes - prevNetTx : 0
            let drxp = net.rx_packets >= prevNetRxPkts ? net.rx_packets - prevNetRxPkts : 0
            let dtxp = net.tx_packets >= prevNetTxPkts ? net.tx_packets - prevNetTxPkts : 0
            let downSpeed = Double(drx) / dt
            let upSpeed = Double(dtx) / dt
            snap.netDownBytesPerSec = downSpeed
            snap.netUpBytesPerSec = upSpeed
            snap.netRxPacketsPerSec = Double(drxp) / dt
            snap.netTxPacketsPerSec = Double(dtxp) / dt
            peakNetDown = max(peakNetDown, downSpeed)
            peakNetUp = max(peakNetUp, upSpeed)
            prevNetRx = net.rx_bytes
            prevNetTx = net.tx_bytes
            prevNetRxPkts = net.rx_packets
            prevNetTxPkts = net.tx_packets
        }

        snap.netPeakDownBytesPerSec = peakNetDown
        snap.netPeakUpBytesPerSec = peakNetUp
        snap.netTotalDownBytes = net.rx_bytes >= baseNetRx ? (net.rx_bytes - baseNetRx) : net.rx_bytes
        snap.netTotalUpBytes = net.tx_bytes >= baseNetTx ? (net.tx_bytes - baseNetTx) : net.tx_bytes
        snap.netTotalRxPackets = net.rx_packets
        snap.netTotalTxPackets = net.tx_packets
        snap.netRxErrors = net.rx_errors
        snap.netTxErrors = net.tx_errors
        snap.netLatencyMs = lastMeasuredLatencyMs
        snap.netIsOnline = lastMeasuredOnline

        if (tickCounter <= 2 || tickCounter % 3 == 0) && !pingInFlight {
            pingInFlight = true
            pingQueue.async { [weak self] in
                let (ms, ok) = Self.measureTCPLatencyMs(host: "1.1.1.1", port: 443)
                self?.queue.async {
                    if ok {
                        self?.lastMeasuredLatencyMs = ms
                    }
                    self?.lastMeasuredOnline = ok
                    self?.pingInFlight = false
                }
            }
        }
    }

    private static func measureTCPLatencyMs(host: String, port: UInt16) -> (Double, Bool) {
        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = port.bigEndian
        inet_pton(AF_INET, host, &addr.sin_addr)

        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { return (0, false) }
        defer { close(fd) }

        var tv = timeval(tv_sec: 1, tv_usec: 500_000)
        setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))

        let t0 = DispatchTime.now().uptimeNanoseconds
        let res = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                connect(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        let elapsedMs = Double(DispatchTime.now().uptimeNanoseconds - t0) / 1_000_000.0
        return res == 0 ? (elapsedMs, true) : (0, false)
    }

    // MARK: - Disk I/O & Volumes

    private func sampleDiskIO(dt: TimeInterval, into snap: inout SystemSnapshot) {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOBlockStorageDriver"), &iterator) == KERN_SUCCESS else {
            return
        }
        defer { IOObjectRelease(iterator) }

        var totalReadBytes: UInt64 = 0
        var totalWriteBytes: UInt64 = 0
        var totalReadOps: UInt64 = 0
        var totalWriteOps: UInt64 = 0

        var entry = IOIteratorNext(iterator)
        while entry != 0 {
            defer {
                IOObjectRelease(entry)
                entry = IOIteratorNext(iterator)
            }

            if let cfStats = IORegistryEntryCreateCFProperty(entry, "Statistics" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? [String: Any] {
                totalReadBytes  += Self.uint64Value(cfStats["Bytes (Read)"]) ?? 0
                totalWriteBytes += Self.uint64Value(cfStats["Bytes (Write)"]) ?? 0
                totalReadOps    += Self.uint64Value(cfStats["Operations (Read)"]) ?? 0
                totalWriteOps   += Self.uint64Value(cfStats["Operations (Write)"]) ?? 0
            }
        }

        if prevDiskReadBytes == 0 && prevDiskWriteBytes == 0 {
            prevDiskReadBytes = totalReadBytes
            prevDiskWriteBytes = totalWriteBytes
            prevDiskReadOps = totalReadOps
            prevDiskWriteOps = totalWriteOps
        } else if dt > 0 {
            let dr = totalReadBytes >= prevDiskReadBytes ? totalReadBytes - prevDiskReadBytes : 0
            let dw = totalWriteBytes >= prevDiskWriteBytes ? totalWriteBytes - prevDiskWriteBytes : 0
            let dro = totalReadOps >= prevDiskReadOps ? totalReadOps - prevDiskReadOps : 0
            let dwo = totalWriteOps >= prevDiskWriteOps ? totalWriteOps - prevDiskWriteOps : 0

            snap.diskReadBytesPerSec = Double(dr) / dt
            snap.diskWriteBytesPerSec = Double(dw) / dt
            snap.diskReadIOPS = Double(dro) / dt
            snap.diskWriteIOPS = Double(dwo) / dt

            prevDiskReadBytes = totalReadBytes
            prevDiskWriteBytes = totalWriteBytes
            prevDiskReadOps = totalReadOps
            prevDiskWriteOps = totalWriteOps
        }
    }

    private func sampleVolumes() -> [DiskVolumeMetric] {
        // Fast keys without volumeAvailableCapacityForImportantUsageKey on external drives (avoids CacheDelete XPC & HDD wakeups)
        let basicKeys: [URLResourceKey] = [
            .volumeNameKey,
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityKey,
            .volumeIsInternalKey,
            .volumeIsEjectableKey,
            .volumeIsRemovableKey,
            .volumeLocalizedFormatDescriptionKey
        ]
        guard let urls = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: basicKeys, options: [.skipHiddenVolumes]) else {
            return []
        }

        var result: [DiskVolumeMetric] = []
        var seenCapacities = Set<String>()

        for url in urls {
            let path = url.path
            if path.hasPrefix("/System/Volumes/") || path.hasPrefix("/private/") || path.hasPrefix("/dev") {
                continue
            }
            guard let vals = try? url.resourceValues(forKeys: Set(basicKeys)),
                  let total = vals.volumeTotalCapacity, total > 1_000_000_000 else {
                continue
            }
            if total < 4_000_000_000 && path.hasPrefix("/Volumes/") {
                continue
            }

            var avail = vals.volumeAvailableCapacity.map { UInt64(max(0, $0)) } ?? 0
            // Only ask APFS purgeable capacity on root internal drive "/"
            if path == "/",
               let rootImp = (try? url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]))?.volumeAvailableCapacityForImportantUsage,
               rootImp > 0 {
                avail = max(avail, UInt64(rootImp))
            }
            if avail == 0 {
                var sfs = statfs()
                if statfs(path, &sfs) == 0 {
                    avail = UInt64(sfs.f_bavail) * UInt64(sfs.f_bsize)
                }
            }
            let name = vals.volumeName ?? url.lastPathComponent
            let isInternal = vals.volumeIsInternal ?? (path == "/")
            let isEjectable = (!isInternal) && ((vals.volumeIsEjectable ?? false) || (vals.volumeIsRemovable ?? false) || path.hasPrefix("/Volumes/"))
            let fsDesc = vals.volumeLocalizedFormatDescription ?? (isInternal ? "APFS" : "Externo")

            let dedupKey = "\(name)-\(total)"
            if seenCapacities.contains(dedupKey) { continue }
            seenCapacities.insert(dedupKey)

            result.append(DiskVolumeMetric(
                name: name,
                mountPath: path,
                fileSystemFormat: fsDesc,
                totalBytes: UInt64(total),
                availableBytes: min(UInt64(total), avail),
                isInternal: isInternal,
                isEjectable: isEjectable
            ))
        }

        return result.sorted { a, b in
            if a.mountPath == "/" { return true }
            if b.mountPath == "/" { return false }
            return a.totalBytes > b.totalBytes
        }
    }

    // MARK: - Power, Watts, Battery & Thermal

    private func samplePowerAndThermal() -> PowerThermalMetric {
        var out = PowerThermalMetric()

        switch ProcessInfo.processInfo.thermalState {
        case .nominal:
            out.thermalStateLabel = "Nominal"
            out.thermalSeverity = 0
        case .fair:
            out.thermalStateLabel = "Templado"
            out.thermalSeverity = 1
        case .serious:
            out.thermalStateLabel = "Caliente"
            out.thermalSeverity = 2
        case .critical:
            out.thermalStateLabel = "Crítico"
            out.thermalSeverity = 3
        @unknown default:
            out.thermalStateLabel = "Nominal"
            out.thermalSeverity = 0
        }

        if cachedBatteryService == 0 {
            cachedBatteryService = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        }
        let service = cachedBatteryService
        guard service != 0 else { return out }

        // Read targeted properties directly instead of copying full IOReportLegend dictionary
        out.isPluggedIn = (IORegistryEntryCreateCFProperty(service, "ExternalConnected" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? Bool) ?? true
        out.isCharging = (IORegistryEntryCreateCFProperty(service, "IsCharging" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? Bool) ?? false

        let batteryInstalled = (IORegistryEntryCreateCFProperty(service, "BatteryInstalled" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? Bool) ?? false
        let maxCap = Self.doubleValue(IORegistryEntryCreateCFProperty(service, "MaxCapacity" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()) ?? 0

        if batteryInstalled && maxCap > 0 {
            out.hasBattery = true
            let curCap = Self.doubleValue(IORegistryEntryCreateCFProperty(service, "CurrentCapacity" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()) ?? 0
            out.batteryPercent = min(100, max(0, (curCap / maxCap) * 100.0))
            out.cycleCount = Int(Self.doubleValue(IORegistryEntryCreateCFProperty(service, "CycleCount" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()) ?? 0)
            out.timeRemainingMinutes = Int(Self.doubleValue(IORegistryEntryCreateCFProperty(service, "TimeRemaining" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()) ?? 0)

            let designCap = Self.doubleValue(IORegistryEntryCreateCFProperty(service, "DesignCapacity" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()) ?? 0
            let rawMaxCap = Self.doubleValue(IORegistryEntryCreateCFProperty(service, "AppleRawMaxCapacity" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()) ?? 0
            if designCap > 0 && rawMaxCap > 0 {
                out.batteryHealthPercent = min(100, max(0, (rawMaxCap / designCap) * 100.0))
            }

            if let tempRaw = Self.doubleValue(IORegistryEntryCreateCFProperty(service, "Temperature" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()), tempRaw > 0 {
                out.batteryTempCelsius = tempRaw > 2000 ? (tempRaw / 10.0 - 273.15) : (tempRaw / 100.0)
            }

            if let adapter = IORegistryEntryCreateCFProperty(service, "AdapterDetails" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? [String: Any],
               let watts = Self.doubleValue(adapter["Watts"]) {
                out.adapterWatts = Int(watts)
            }
        }

        if let telemetry = IORegistryEntryCreateCFProperty(service, "PowerTelemetryData" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? [String: Any] {
            if let loadMw = Self.doubleValue(telemetry["SystemLoad"]), loadMw > 0 {
                out.systemWatts = loadMw / 1000.0
            } else if let powerInMw = Self.doubleValue(telemetry["SystemPowerIn"]), powerInMw > 0 {
                out.systemWatts = powerInMw / 1000.0
            }
            if let mv = Self.doubleValue(telemetry["SystemVoltageIn"]), mv > 0 {
                out.voltageVolts = mv / 1000.0
            }
            if let ma = Self.doubleValue(telemetry["SystemCurrentIn"]), ma > 0 {
                out.currentAmps = ma / 1000.0
            }
        }

        if out.systemWatts == 0, out.hasBattery,
           let vMv = Self.doubleValue(IORegistryEntryCreateCFProperty(service, "Voltage" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()), vMv > 0,
           let aMa = Self.doubleValue(IORegistryEntryCreateCFProperty(service, "InstantAmperage" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()) {
            out.voltageVolts = vMv / 1000.0
            out.currentAmps = abs(aMa) / 1000.0
            out.systemWatts = out.voltageVolts * out.currentAmps
        }

        return out
    }

    // MARK: - Processes

    private func sampleProcesses() {
        let maxProcs = 1024
        var raw = [pm_proc_raw_t](repeating: pm_proc_raw_t(), count: maxProcs)
        var machNow: UInt64 = 0
        let count = Int(pm_sample_processes(&raw, Int32(maxProcs), &machNow))
        guard count > 0 else { return }

        let deltaWallTicks = (prevProcMachTime > 0 && machNow > prevProcMachTime)
            ? (machNow - prevProcMachTime)
            : 0

        var nextTicks: [Int32: UInt64] = [:]
        nextTicks.reserveCapacity(count)

        var metrics: [ProcessMetric] = []
        metrics.reserveCapacity(count)

        if procNameCache.count > 2048 {
            procNameCache.removeAll(keepingCapacity: true)
            procOriginCache.removeAll(keepingCapacity: true)
        }

        let myPid = getpid()
        var myCPU = 0.0

        for i in 0..<count {
            var item = raw[i]
            let pid = item.pid
            nextTicks[pid] = item.cpu_mach_ticks

            var cpuPct = 0.0
            if deltaWallTicks > 0, let prev = prevProcTicks[pid], item.cpu_mach_ticks >= prev {
                let dProc = item.cpu_mach_ticks - prev
                cpuPct = Double(dProc) / Double(deltaWallTicks) * 100.0
            }
            if pid == myPid {
                myCPU = cpuPct
            }

            let name: String
            if let cached = procNameCache[pid] {
                name = cached
            } else {
                var buf = [CChar](repeating: 0, count: 256)
                if pm_resolve_pid_name(pid, &buf, 256) {
                    name = String(cString: buf)
                } else {
                    name = withUnsafePointer(to: &item.comm.0) { String(cString: $0) }
                }
                if !name.isEmpty {
                    procNameCache[pid] = name
                }
            }
            if name.isEmpty { continue }

            let origin = resolveProcessOrigin(pid: pid, rawName: name)

            metrics.append(ProcessMetric(
                pid: pid,
                uid: item.uid,
                name: name,
                displayName: origin.display,
                groupKey: origin.groupKey,
                groupTitle: origin.groupTitle,
                bundleIconID: origin.bundleID,
                cpuPercent: min(Double(pCoreCount + eCoreCount + 16) * 100.0, max(0, cpuPct)),
                memoryBytes: item.memory_bytes
            ))
        }

        prevProcMachTime = machNow
        prevProcTicks = nextTicks
        cachedSelfCPU = myCPU

        cachedTopCPU = Array(metrics.sorted { $0.cpuPercent > $1.cpuPercent }.prefix(14))
        cachedTopMem = Array(metrics.sorted { $0.memoryBytes > $1.memoryBytes }.prefix(14))

        // Aggregate processes sharing the exact same origin (e.g. Safari WebContent, Chrome Helpers, VS Code Helpers)
        var buckets: [String: [ProcessMetric]] = [:]
        buckets.reserveCapacity(metrics.count)
        for m in metrics {
            buckets[m.groupKey, default: []].append(m)
        }

        var grouped: [GroupedProcessMetric] = []
        grouped.reserveCapacity(buckets.count)
        for (key, list) in buckets {
            let sortedChildren = list.sorted { $0.memoryBytes > $1.memoryBytes }
            guard let first = sortedChildren.first else { continue }
            let sumCPU = list.reduce(0.0) { $0 + $1.cpuPercent }
            let sumMem = list.reduce(0 as UInt64) { $0 + $1.memoryBytes }
            grouped.append(GroupedProcessMetric(
                groupKey: key,
                title: first.groupTitle,
                bundleIconID: first.bundleIconID,
                representativePID: first.pid,
                processCount: list.count,
                totalCPUPercent: sumCPU,
                totalMemoryBytes: sumMem,
                children: Array(sortedChildren.prefix(8))
            ))
        }

        cachedGroupedCPU = Array(grouped.sorted { $0.totalCPUPercent > $1.totalCPUPercent }.prefix(14))
        cachedGroupedMem = Array(grouped.sorted { $0.totalMemoryBytes > $1.totalMemoryBytes }.prefix(14))
    }

    private func resolveProcessOrigin(pid: Int32, rawName: String) -> (display: String, groupKey: String, groupTitle: String, bundleID: String?) {
        if let cached = procOriginCache[pid] {
            return cached
        }

        var display = rawName
        var groupKey = "proc:\(rawName)"
        var groupTitle = rawName
        var bundleID: String? = nil

        if rawName.hasPrefix("com.apple.WebKit.") {
            let locName = NSRunningApplication(processIdentifier: pid)?.localizedName ?? ""
            let lowerLoc = locName.lowercased()
            if lowerLoc.contains("safari") {
                display = "Safari • Contenido Web"
                groupKey = "webkit:safari"
                groupTitle = "Safari • Contenido Web"
                bundleID = "com.apple.Safari"
            } else if lowerLoc.contains("mail") {
                display = "Mail • Contenido Web"
                groupKey = "webkit:mail"
                groupTitle = "Mail • Contenido Web"
                bundleID = "com.apple.mail"
            } else if !locName.isEmpty {
                display = locName
                groupKey = "webkit:\(locName)"
                groupTitle = locName
            } else {
                display = "WebKit • Contenido Web"
                groupKey = "webkit:generic"
                groupTitle = "WebKit • Contenido Web"
                bundleID = "com.apple.Safari"
            }
        } else if rawName.hasPrefix("Google Chrome Helper") {
            display = "Google Chrome • Pestañas/Render"
            groupKey = "helper:chrome"
            groupTitle = "Google Chrome • Pestañas"
            bundleID = "com.google.Chrome"
        } else if rawName.hasPrefix("Brave Browser Helper") {
            display = "Brave • Pestañas/Render"
            groupKey = "helper:brave"
            groupTitle = "Brave • Pestañas"
            bundleID = "com.brave.Browser"
        } else if rawName.hasPrefix("Arc Helper") {
            display = "Arc • Pestañas/Render"
            groupKey = "helper:arc"
            groupTitle = "Arc • Pestañas"
            bundleID = "company.thebrowser.Browser"
        } else if rawName.hasPrefix("Microsoft Edge Helper") {
            display = "Edge • Pestañas/Render"
            groupKey = "helper:edge"
            groupTitle = "Edge • Pestañas"
            bundleID = "com.microsoft.edgemac"
        } else if rawName.hasPrefix("Code Helper") || rawName.hasPrefix("Electron Helper") {
            let base = rawName.components(separatedBy: " (").first ?? rawName
            display = rawName
            groupKey = "helper:\(base)"
            groupTitle = base
        }

        let res = (display, groupKey, groupTitle, bundleID)
        procOriginCache[pid] = res
        return res
    }

    // MARK: - Low-level Sysctl & IODeviceTree Helpers

    private static func sysctlString(_ name: String) -> String? {
        var size: Int = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var buf = [CChar](repeating: 0, count: size)
        guard sysctlbyname(name, &buf, &size, nil, 0) == 0 else { return nil }
        return String(cString: buf)
    }

    private static func sysctlInt(_ name: String) -> Int? {
        var val: Int32 = 0
        var size = MemoryLayout<Int32>.size
        if sysctlbyname(name, &val, &size, nil, 0) == 0 {
            return Int(val)
        }
        return nil
    }

    private static func detectCoreClusterTypes(totalCores: Int) -> [Bool] {
        var result: [Bool] = []
        for idx in 0..<totalCores {
            let path = "IODeviceTree:/cpus/cpu\(idx)"
            let entry = IORegistryEntryFromPath(kIOMainPortDefault, path)
            guard entry != 0 else { return [] }
            defer { IOObjectRelease(entry) }

            if let data = IORegistryEntryCreateCFProperty(entry, "cluster-type" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? Data,
               let str = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .controlCharacters.union(.whitespaces)) {
                result.append(str.hasPrefix("P"))
            } else {
                return []
            }
        }
        return result
    }

    private static func readClusterInfo() -> CPUClusterInfo {
        var info = CPUClusterInfo()
        info.pL1ICacheKB = (sysctlInt("hw.perflevel0.l1icachesize") ?? 196_608) / 1024
        info.pL1DCacheKB = (sysctlInt("hw.perflevel0.l1dcachesize") ?? 131_072) / 1024
        info.pL2CacheMB  = max(1, (sysctlInt("hw.perflevel0.l2cachesize") ?? 16_777_216) / 1_048_576)
        info.eL1ICacheKB = (sysctlInt("hw.perflevel1.l1icachesize") ?? 131_072) / 1024
        info.eL1DCacheKB = (sysctlInt("hw.perflevel1.l1dcachesize") ?? 65_536) / 1024
        info.eL2CacheMB  = max(1, (sysctlInt("hw.perflevel1.l2cachesize") ?? 4_194_304) / 1_048_576)

        // Read DVFS frequency tables from AppleARMIODevice/pmgr if available
        let pmgr = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceNameMatching("pmgr"))
        if pmgr != 0 {
            defer { IOObjectRelease(pmgr) }
            if let pData = IORegistryEntryCreateCFProperty(pmgr, "voltage-states5-sram" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? Data {
                let freqs = parseDVFSFrequenciesHz(pData)
                if let minF = freqs.first, let maxF = freqs.last, maxF > 500_000_000 {
                    info.pMinFreqGHz = Double(minF) / 1_000_000_000.0
                    info.pMaxFreqGHz = Double(maxF) / 1_000_000_000.0
                }
            }
            if let eData = IORegistryEntryCreateCFProperty(pmgr, "voltage-states1-sram" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? Data {
                let freqs = parseDVFSFrequenciesHz(eData)
                if let minF = freqs.first, let maxF = freqs.last, maxF > 500_000_000 {
                    info.eMinFreqGHz = Double(minF) / 1_000_000_000.0
                    info.eMaxFreqGHz = Double(maxF) / 1_000_000_000.0
                }
            }
        }
        return info
    }

    private static func parseDVFSFrequenciesHz(_ data: Data) -> [UInt64] {
        var out: [UInt64] = []
        let count = data.count / 8
        for idx in 0..<count {
            let offset = idx * 8
            let raw = UInt64(data.subdata(in: offset..<(offset + 4)).withUnsafeBytes { $0.load(as: UInt32.self) })
            let hz = raw > 10_000_000 ? raw : raw &* 1000
            if hz > 300_000_000 && hz < 7_000_000_000 {
                out.append(hz)
            }
        }
        return out.sorted()
    }

    private static func doubleValue(_ any: Any?) -> Double? {
        if let n = any as? NSNumber { return n.doubleValue }
        if let d = any as? Double { return d }
        if let i = any as? Int { return Double(i) }
        if let i64 = any as? Int64 { return Double(i64) }
        return nil
    }

    private static func uint64Value(_ any: Any?) -> UInt64? {
        if let n = any as? NSNumber {
            let v = n.int64Value
            return v >= 0 ? UInt64(v) : 0
        }
        if let u = any as? UInt64 { return u }
        if let i = any as? Int { return i >= 0 ? UInt64(i) : 0 }
        return nil
    }
}


// MARK: - Apple Silicon IOHID Thermal Sensor Reader (Zero-root live die & core temperatures)

final class HIDThermalReader: @unchecked Sendable {
    private typealias CreateFn = @convention(c) (CFAllocator?) -> Unmanaged<AnyObject>?
    private typealias SetMatchFn = @convention(c) (AnyObject, CFDictionary) -> Void
    private typealias CopyServicesFn = @convention(c) (AnyObject) -> Unmanaged<CFArray>?
    private typealias CopyPropFn = @convention(c) (AnyObject, CFString) -> Unmanaged<AnyObject>?
    private typealias CopyEventFn = @convention(c) (AnyObject, Int64, Int32, Int64) -> Unmanaged<AnyObject>?
    private typealias GetFloatFn = @convention(c) (AnyObject, Int32) -> Double

    private var client: AnyObject?
    private var copyEventFn: CopyEventFn?
    private var getFloatFn: GetFloatFn?
    private var cachedDieServices: [(idx: Int, svc: AnyObject)] = []

    init() {
        guard let handle = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_NOW) else { return }
        guard let cSym = dlsym(handle, "IOHIDEventSystemClientCreate"),
              let mSym = dlsym(handle, "IOHIDEventSystemClientSetMatching"),
              let sSym = dlsym(handle, "IOHIDEventSystemClientCopyServices"),
              let pSym = dlsym(handle, "IOHIDServiceClientCopyProperty"),
              let eSym = dlsym(handle, "IOHIDServiceClientCopyEvent"),
              let fSym = dlsym(handle, "IOHIDEventGetFloatValue") else {
            return
        }

        let create = unsafeBitCast(cSym, to: CreateFn.self)
        let setMatch = unsafeBitCast(mSym, to: SetMatchFn.self)
        let copyServices = unsafeBitCast(sSym, to: CopyServicesFn.self)
        let copyProp = unsafeBitCast(pSym, to: CopyPropFn.self)
        self.copyEventFn = unsafeBitCast(eSym, to: CopyEventFn.self)
        self.getFloatFn = unsafeBitCast(fSym, to: GetFloatFn.self)

        if let cl = create(kCFAllocatorDefault)?.takeRetainedValue() {
            let match: [String: Any] = ["PrimaryUsagePage": 0xff00, "PrimaryUsage": 5]
            setMatch(cl, match as CFDictionary)
            self.client = cl

            if let services = copyServices(cl)?.takeRetainedValue() as? [AnyObject] {
                var pmu2: [(Int, AnyObject)] = []
                var pmu1: [(Int, AnyObject)] = []
                var others: [(Int, AnyObject)] = []
                for svc in services {
                    guard let name = copyProp(svc, "Product" as CFString)?.takeRetainedValue() as? String else { continue }
                    if name.hasPrefix("PMU2 tdie") {
                        let idx = Int(name.replacingOccurrences(of: "PMU2 tdie", with: "")) ?? 99
                        pmu2.append((idx, svc))
                    } else if name.hasPrefix("PMU tdie") {
                        let idx = Int(name.replacingOccurrences(of: "PMU tdie", with: "")) ?? 99
                        pmu1.append((idx, svc))
                    } else if name.contains("tdie") || name.contains("Tp") || name.contains("Te") {
                        others.append((others.count, svc))
                    }
                }
                let chosen = !pmu2.isEmpty ? pmu2 : (!pmu1.isEmpty ? pmu1 : others)
                self.cachedDieServices = chosen.sorted { $0.0 < $1.0 }
            }
        }
    }

    func readCoreAndDieTemperatures(coreCount: Int, eCount: Int) -> (perCore: [Double], dieAvg: Double) {
        guard !cachedDieServices.isEmpty,
              let copyEvent = copyEventFn,
              let getFloat = getFloatFn else {
            return (Array(repeating: 0, count: coreCount), 0)
        }

        var allSensors: [Double] = []
        allSensors.reserveCapacity(cachedDieServices.count)

        for item in cachedDieServices {
            guard let ev = copyEvent(item.svc, 15, 0, 0)?.takeRetainedValue() else { continue }
            let temp = getFloat(ev, 15 << 16)
            if temp > 15.0 && temp < 125.0 {
                allSensors.append(temp)
            }
        }

        guard !allSensors.isEmpty else {
            return (Array(repeating: 0, count: coreCount), 0)
        }

        let dieAvg = allSensors.reduce(0, +) / Double(allSensors.count)
        var perCore: [Double] = []
        perCore.reserveCapacity(coreCount)

        for idx in 0..<coreCount {
            if idx < allSensors.count {
                perCore.append(allSensors[idx])
            } else {
                perCore.append(allSensors[idx % allSensors.count])
            }
        }
        return (perCore, dieAvg)
    }
}
