import Foundation

enum SpeedTestPhase: String, Sendable {
    case idle = "Listo"
    case ping = "Midiendo Ping y Jitter..."
    case download = "Probando Bajada..."
    case upload = "Probando Subida..."
    case finished = "Completado"
    case failed = "Error de conexión"
}

struct SpeedTestState: Sendable {
    var phase: SpeedTestPhase = .idle
    var progress: Double = 0 // 0...1
    var downloadMbps: Double = 0
    var uploadMbps: Double = 0
    var pingMs: Double = 0
    var jitterMs: Double = 0
    var lastRunDate: Date? = nil
    var errorMessage: String? = nil

    var isRunning: Bool {
        phase == .ping || phase == .download || phase == .upload
    }
}

final class SpeedTestEngine: NSObject, URLSessionDataDelegate, URLSessionTaskDelegate, @unchecked Sendable {
    private let lock = NSLock()
    private var cancelled = false
    private var session: URLSession?
    private var activeTasks: [URLSessionTask] = []

    private var bytesReceivedInPhase: Int64 = 0
    private var bytesSentInPhase: Int64 = 0
    private var phaseStartTime: UInt64 = 0

    var onUpdate: (@Sendable (SpeedTestState) -> Void)?
    private var currentState = SpeedTestState()

    func start() {
        cancel()
        lock.lock()
        cancelled = false
        currentState = SpeedTestState(phase: .ping, progress: 0.05)
        lock.unlock()
        emit()

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            self?.runPipeline()
        }
    }

    func cancel() {
        lock.lock()
        cancelled = true
        let tasks = activeTasks
        activeTasks.removeAll()
        let sess = session
        session = nil
        lock.unlock()

        tasks.forEach { $0.cancel() }
        sess?.invalidateAndCancel()

        lock.lock()
        if currentState.isRunning {
            currentState.phase = .idle
            currentState.progress = 0
        }
        lock.unlock()
        emit()
    }

    private func isCancelled() -> Bool {
        lock.lock()
        let c = cancelled
        lock.unlock()
        return c
    }

    private func emit() {
        lock.lock()
        let st = currentState
        lock.unlock()
        onUpdate?(st)
    }

    private func runPipeline() {
        // 1. Ping & Jitter (6 probes to 1.1.1.1:443)
        var samples: [Double] = []
        for idx in 0..<6 {
            if isCancelled() { return }
            if let ms = measureSinglePingMs(host: "1.1.1.1", port: 443) {
                samples.append(ms)
            }
            lock.lock()
            currentState.progress = 0.04 + 0.14 * Double(idx + 1) / 6.0
            if !samples.isEmpty {
                currentState.pingMs = samples.min() ?? 0
                currentState.jitterMs = Self.computeJitter(samples)
            }
            lock.unlock()
            emit()
            Thread.sleep(forTimeInterval: 0.12)
        }

        if samples.isEmpty {
            lock.lock()
            currentState.phase = .failed
            currentState.errorMessage = "Sin conexión a Internet para ejecutar el test"
            lock.unlock()
            emit()
            return
        }

        // 2. Download Phase (~5.5 seconds, 4 parallel streams from Cloudflare Speedtest)
        if isCancelled() { return }
        runDownloadPhase(durationSeconds: 5.5)

        // 3. Upload Phase (~5.0 seconds, 2 parallel streams to Cloudflare Speedtest)
        if isCancelled() { return }
        runUploadPhase(durationSeconds: 5.0)

        if isCancelled() { return }
        lock.lock()
        currentState.phase = .finished
        currentState.progress = 1.0
        currentState.lastRunDate = Date()
        lock.unlock()
        emit()
    }

    private func runDownloadPhase(durationSeconds: TimeInterval) {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 10
        cfg.timeoutIntervalForResource = 12
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData

        let sess = URLSession(configuration: cfg, delegate: self, delegateQueue: nil)
        lock.lock()
        session = sess
        bytesReceivedInPhase = 0
        phaseStartTime = DispatchTime.now().uptimeNanoseconds
        currentState.phase = .download
        currentState.downloadMbps = 0
        activeTasks.removeAll()
        lock.unlock()
        emit()

        let streams = 4
        for _ in 0..<streams {
            if let url = URL(string: "https://speed.cloudflare.com/__down?bytes=40000000") {
                let task = sess.dataTask(with: url)
                lock.lock()
                activeTasks.append(task)
                lock.unlock()
                task.resume()
            }
        }

        let startWall = Date()
        while Date().timeIntervalSince(startWall) < durationSeconds {
            if isCancelled() {
                sess.invalidateAndCancel()
                return
            }
            Thread.sleep(forTimeInterval: 0.15)
            let elapsed = Double(DispatchTime.now().uptimeNanoseconds - phaseStartTime) / 1_000_000_000.0
            lock.lock()
            let bytes = bytesReceivedInPhase
            let frac = min(1.0, Date().timeIntervalSince(startWall) / durationSeconds)
            if elapsed > 0.25 {
                currentState.downloadMbps = (Double(bytes) * 8.0) / (elapsed * 1_000_000.0)
            }
            currentState.progress = 0.18 + 0.42 * frac
            lock.unlock()
            emit()
        }

        lock.lock()
        let tasks = activeTasks
        activeTasks.removeAll()
        session = nil
        lock.unlock()
        tasks.forEach { $0.cancel() }
        sess.invalidateAndCancel()
    }

    private func runUploadPhase(durationSeconds: TimeInterval) {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 10
        cfg.timeoutIntervalForResource = 12
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData

        let sess = URLSession(configuration: cfg, delegate: self, delegateQueue: nil)
        let payloadSize = 8 * 1024 * 1024 // 8 MB per upload stream
        let payload = Data((0..<payloadSize).map { UInt8($0 & 0xFF) })

        lock.lock()
        session = sess
        bytesSentInPhase = 0
        phaseStartTime = DispatchTime.now().uptimeNanoseconds
        currentState.phase = .upload
        currentState.uploadMbps = 0
        activeTasks.removeAll()
        lock.unlock()
        emit()

        let streams = 2
        for _ in 0..<streams {
            if let url = URL(string: "https://speed.cloudflare.com/__up") {
                var req = URLRequest(url: url)
                req.httpMethod = "POST"
                req.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
                let task = sess.uploadTask(with: req, from: payload)
                lock.lock()
                activeTasks.append(task)
                lock.unlock()
                task.resume()
            }
        }

        let startWall = Date()
        while Date().timeIntervalSince(startWall) < durationSeconds {
            if isCancelled() {
                sess.invalidateAndCancel()
                return
            }
            Thread.sleep(forTimeInterval: 0.15)
            let elapsed = Double(DispatchTime.now().uptimeNanoseconds - phaseStartTime) / 1_000_000_000.0
            lock.lock()
            let bytes = bytesSentInPhase
            let frac = min(1.0, Date().timeIntervalSince(startWall) / durationSeconds)
            if elapsed > 0.25 {
                currentState.uploadMbps = (Double(bytes) * 8.0) / (elapsed * 1_000_000.0)
            }
            currentState.progress = 0.60 + 0.40 * frac
            lock.unlock()
            emit()
        }

        lock.lock()
        let tasks = activeTasks
        activeTasks.removeAll()
        session = nil
        lock.unlock()
        tasks.forEach { $0.cancel() }
        sess.invalidateAndCancel()
    }

    // MARK: - URLSession Delegates (Stream byte counters in real time)

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        lock.lock()
        bytesReceivedInPhase += Int64(data.count)
        lock.unlock()
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didSendBodyData bytesSent: Int64,
        totalBytesSent: Int64,
        totalBytesExpectedToSend: Int64
    ) {
        lock.lock()
        bytesSentInPhase += bytesSent
        lock.unlock()
    }

    // MARK: - Fast POSIX Ping Helper

    private func measureSinglePingMs(host: String, port: UInt16) -> Double? {
        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = port.bigEndian
        inet_pton(AF_INET, host, &addr.sin_addr)

        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { return nil }
        defer { close(fd) }

        var tv = timeval(tv_sec: 1, tv_usec: 500_000)
        setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))

        let t0 = DispatchTime.now().uptimeNanoseconds
        let res = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                connect(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        let ms = Double(DispatchTime.now().uptimeNanoseconds - t0) / 1_000_000.0
        return res == 0 ? ms : nil
    }

    private static func computeJitter(_ samples: [Double]) -> Double {
        guard samples.count > 1 else { return 0 }
        var diffs = 0.0
        for i in 1..<samples.count {
            diffs += abs(samples[i] - samples[i - 1])
        }
        return diffs / Double(samples.count - 1)
    }
}
