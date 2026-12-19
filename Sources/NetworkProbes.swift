import Darwin
import Foundation

struct ProbeTarget: Identifiable, Equatable, Sendable {
    let address: String
    let name: String

    var id: String { address }

    static let ipv4 = [
        Self(address: "1.1.1.1", name: "Cloudflare"),
        Self(address: "8.8.8.8", name: "Google"),
        Self(address: "9.9.9.9", name: "Quad9")
    ]
    static let ipv6 = [
        Self(address: "2606:4700:4700::1111", name: "Cloudflare"),
        Self(address: "2001:4860:4860::8888", name: "Google"),
        Self(address: "2620:fe::fe", name: "Quad9")
    ]

    static func custom(_ input: String) -> [Self]? {
        let addresses = input.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        guard addresses.count == 3 else { return nil }
        var canonical: [String] = []
        for address in addresses {
            var v4 = in_addr()
            var v6 = in6_addr()
            var buffer = [CChar](repeating: 0, count: Int(INET6_ADDRSTRLEN))
            if inet_pton(AF_INET, address, &v4) == 1 {
                guard inet_ntop(AF_INET, &v4, &buffer, socklen_t(buffer.count)) != nil else { return nil }
            } else if inet_pton(AF_INET6, address, &v6) == 1 {
                guard inet_ntop(AF_INET6, &v6, &buffer, socklen_t(buffer.count)) != nil else { return nil }
            } else {
                return nil
            }
            canonical.append(String(cString: buffer))
        }
        guard Set(canonical).count == 3 else { return nil }
        return canonical.map { address in
            (ipv4 + ipv6).first { $0.address == address } ?? Self(address: address, name: address)
        }
    }
}

struct EchoResult: Equatable, Sendable {
    var sent = 0
    var received = 0
    var latency: Double?
    var replies: Set<Int> = []

    static func parse(_ output: String) -> Self {
        var result = Self()
        for line in output.split(separator: "\n") {
            if line.contains("packets transmitted") {
                let fields = line.split(separator: ",")
                guard fields.count >= 2 else { continue }
                result.sent = fields[0].split(separator: " ").first.flatMap { Int($0) } ?? 0
                result.received = fields[1].split(separator: " ").first.flatMap { Int($0) } ?? 0
            } else if let measurement = line.split(separator: "=").last, line.contains("min/avg/max") {
                let fields = measurement.trimmingCharacters(in: .whitespaces).split(separator: "/")
                if fields.count > 1 { result.latency = Double(fields[1]) }
            } else if line.contains("bytes from"), let sequence = line.range(of: "icmp_seq=") {
                let digits = line[sequence.upperBound...].prefix(while: \.isNumber)
                if let number = Int(digits) { result.replies.insert(number) }
            }
        }
        return result
    }
}

@MainActor
enum EchoProbe {
    static func run(_ target: ProbeTarget, count: Int = 1) async -> EchoResult {
        let ipv6 = target.address.contains(":")
        let process = Process()
        let output = Pipe()
        let deadline = Double(count - 1) * 0.2 + 2
        process.executableURL = URL(fileURLWithPath: ipv6 ? "/sbin/ping6" : "/sbin/ping")
        let common = ["-n", "-c", String(count), "-i", "0.2"]
        process.arguments = common + (ipv6 ? [] : ["-W", "1000"]) + [target.address]
        process.environment = ["LC_ALL": "C"]
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice

        let timeout = Task { @MainActor in
            try await Task.sleep(for: .seconds(deadline))
            if process.isRunning { process.interrupt() }
        }
        defer { timeout.cancel() }

        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                guard !Task.isCancelled else {
                    continuation.resume(returning: EchoResult())
                    return
                }
                do {
                    try process.run()
                    DispatchQueue.global(qos: .utility).async {
                        let data = (try? output.fileHandleForReading.readToEnd()) ?? Data()
                        continuation.resume(returning: EchoResult.parse(String(decoding: data, as: UTF8.self)))
                    }
                } catch {
                    continuation.resume(returning: EchoResult())
                }
            }
        } onCancel: {
            Task { @MainActor in
                if process.isRunning { process.interrupt() }
            }
        }
    }
}

struct WebTarget: Identifiable, Sendable {
    let name: String
    let url: URL
    var id: URL { url }

    // Keep these endpoints, the GET method and the sample count in sync with NL Speed Test.
    static let references = [
        Self(name: "Google", url: URL(string: "https://www.google.com/generate_204")!),
        Self(name: "Cloudflare", url: URL(string: "https://www.cloudflare.com/cdn-cgi/trace")!),
        Self(name: "UOL", url: URL(string: "https://www.uol.com.br/robots.txt")!)
    ]
}

struct WebRound {
    enum Grade { case fast, normal, slow }

    var readings: [URL: Double] = [:]

    var referenceMilliseconds: Double? {
        let values = WebTarget.references.compactMap { readings[$0.url] }.sorted()
        // A single high value must never set the classification.
        return values.count >= 2 ? values[values.count - 2] : nil
    }

    var grade: Grade? {
        guard let value = referenceMilliseconds else { return nil }
        if value <= 300 { return .fast }
        return value <= 800 ? .normal : .slow
    }

    var hasResponse: Bool { WebTarget.references.contains { readings[$0.url] != nil } }
}

enum WebProbe {
    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.httpShouldSetCookies = false
        config.urlCredentialStorage = nil
        config.timeoutIntervalForRequest = 6
        config.timeoutIntervalForResource = 6
        return URLSession(configuration: config)
    }()

    static func measure(_ url: URL, samples: Int) async -> Double? {
        var values: [Double] = []
        for _ in 0..<samples {
            guard !Task.isCancelled else { return nil }
            let start = ContinuousClock.now
            let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 6)
            guard let (bytes, response) = try? await session.bytes(for: request) else { return nil }
            let elapsed = (ContinuousClock.now - start).components
            bytes.task.cancel()
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else { return nil }
            values.append(Double(elapsed.seconds) * 1000 + Double(elapsed.attoseconds) / 1e15)
        }
        return values.sorted()[values.count / 2]
    }

    static func captivePortal() async -> Bool {
        let url = URL(string: "http://www.gstatic.com/generate_204")!
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 3)
        guard let (bytes, response) = try? await session.bytes(for: request) else { return false }
        bytes.task.cancel()
        guard let http = response as? HTTPURLResponse else { return false }
        return http.statusCode == 200 &&
            (http.url?.host != url.host || http.mimeType == "text/html")
    }

    static func round(targets: [WebTarget] = WebTarget.references, samples: Int = 3) async -> WebRound {
        await withTaskGroup(of: (URL, Double?).self) { group in
            for target in targets {
                group.addTask { (target.url, await measure(target.url, samples: samples)) }
            }
            var result = WebRound()
            for await (url, value) in group { result.readings[url] = value }
            return result
        }
    }
}
