import Foundation

struct DiskPartitionEntry: Identifiable, Sendable {
    var id: String { deviceIdentifier }
    let deviceIdentifier: String
    let volumeName: String
    let contentType: String
    let sizeBytes: UInt64
}

struct DiskTopologyInfo: Sendable {
    let mountPath: String
    let deviceIdentifier: String
    let wholeDiskIdentifier: String
    let filesystemName: String
    let partitions: [DiskPartitionEntry]
}

enum DiskFormatFilesystem: String, CaseIterable, Identifiable {
    case apfs = "APFS"
    case exfat = "ExFAT"
    case fat32 = "FAT32"
    case hfsPlus = "JHFS+"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .apfs: return "APFS (macOS moderno)"
        case .exfat: return "ExFAT (Mac + Windows)"
        case .fat32: return "MS-DOS (FAT32)"
        case .hfsPlus: return "Mac OS Plus (HFS+)"
        }
    }
}

enum DiskPartitionScheme: String, CaseIterable, Identifiable {
    case gpt = "GPT"
    case mbr = "MBR"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .gpt: return "Mapa de Particiones GUID (GPT)"
        case .mbr: return "Registro Maestro (MBR)"
        }
    }
}

struct PartitionPlanItem: Identifiable {
    let id = UUID()
    var name: String
    var filesystem: DiskFormatFilesystem
    var sizePercent: Int // 10...100
}

enum DiskManagerService {
    static func inspectTopologyAsync(mountPath: String, completion: @escaping @Sendable (DiskTopologyInfo?) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            guard let infoDict = runDiskutilPlist(["info", "-plist", mountPath]) else {
                completion(nil)
                return
            }
            let devID = (infoDict["DeviceIdentifier"] as? String) ?? ""
            let wholeID = (infoDict["ParentWholeDisk"] as? String) ?? devID
            let fsName = (infoDict["FilesystemName"] as? String) ?? "Desconocido"

            var partitions: [DiskPartitionEntry] = []
            if !wholeID.isEmpty, let listDict = runDiskutilPlist(["list", "-plist", wholeID]),
               let allDisks = listDict["AllDisksAndPartitions"] as? [[String: Any]] {
                for disk in allDisks {
                    if let parts = disk["Partitions"] as? [[String: Any]] {
                        for p in parts {
                            let pid = (p["DeviceIdentifier"] as? String) ?? ""
                            let pname = (p["VolumeName"] as? String) ?? "Sin título"
                            let pcontent = (p["Content"] as? String) ?? ""
                            let psize = (p["Size"] as? NSNumber)?.uint64Value ?? 0
                            if !pid.isEmpty {
                                partitions.append(DiskPartitionEntry(
                                    deviceIdentifier: pid,
                                    volumeName: pname,
                                    contentType: pcontent,
                                    sizeBytes: psize
                                ))
                            }
                        }
                    }
                    if let apfsVols = disk["APFSVolumes"] as? [[String: Any]] {
                        for v in apfsVols {
                            let vid = (v["DeviceIdentifier"] as? String) ?? ""
                            let vname = (v["VolumeName"] as? String) ?? "APFS Volume"
                            let vsize = (v["Size"] as? NSNumber)?.uint64Value ?? 0
                            if !vid.isEmpty {
                                partitions.append(DiskPartitionEntry(
                                    deviceIdentifier: vid,
                                    volumeName: vname,
                                    contentType: "APFS Volume",
                                    sizeBytes: vsize
                                ))
                            }
                        }
                    }
                }
            }

            completion(DiskTopologyInfo(
                mountPath: mountPath,
                deviceIdentifier: devID,
                wholeDiskIdentifier: wholeID,
                filesystemName: fsName,
                partitions: partitions
            ))
        }
    }

    static func eraseVolumeAsync(
        deviceID: String,
        filesystem: DiskFormatFilesystem,
        volumeName: String,
        completion: @escaping @Sendable (Bool, String) -> Void
    ) {
        let safeName = sanitizedVolumeName(volumeName)
        runDiskutilCommandAsync(["eraseVolume", filesystem.rawValue, safeName, deviceID], completion: completion)
    }

    static func partitionWholeDiskAsync(
        wholeDiskID: String,
        scheme: DiskPartitionScheme,
        partitions: [PartitionPlanItem],
        completion: @escaping @Sendable (Bool, String) -> Void
    ) {
        var args = ["partitionDisk", wholeDiskID, "\(partitions.count)", scheme.rawValue]
        for (idx, part) in partitions.enumerated() {
            args.append(part.filesystem.rawValue)
            args.append(sanitizedVolumeName(part.name))
            if idx == partitions.count - 1 {
                args.append("R") // Remainder fills 100% cleanly without rounding errors
            } else {
                args.append("\(max(5, part.sizePercent))%")
            }
        }
        runDiskutilCommandAsync(args, completion: completion)
    }

    private static func sanitizedVolumeName(_ name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "SinTitulo" : trimmed
    }

    private static func runDiskutilPlist(_ args: [String]) -> [String: Any]? {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/sbin/diskutil")
        proc.arguments = args
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = Pipe()
        do {
            try proc.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            proc.waitUntilExit()
            guard proc.terminationStatus == 0 else { return nil }
            return try PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any]
        } catch {
            return nil
        }
    }

    private static func runDiskutilCommandAsync(_ args: [String], completion: @escaping @Sendable (Bool, String) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/sbin/diskutil")
            proc.arguments = args
            let outPipe = Pipe()
            let errPipe = Pipe()
            proc.standardOutput = outPipe
            proc.standardError = errPipe
            do {
                try proc.run()
                let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
                let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
                proc.waitUntilExit()
                let outStr = String(data: outData, encoding: .utf8) ?? ""
                let errStr = String(data: errData, encoding: .utf8) ?? ""
                let combined = (outStr + "\n" + errStr).trimmingCharacters(in: .whitespacesAndNewlines)
                completion(proc.terminationStatus == 0, combined)
            } catch {
                completion(false, error.localizedDescription)
            }
        }
    }
}
