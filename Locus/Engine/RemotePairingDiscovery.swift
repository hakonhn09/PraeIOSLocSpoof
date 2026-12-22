import Foundation
import Network

/// Finds the current Bonjour-advertised port for the on-device
/// `_remotepairing._tcp` service. The RemoteXPC/RSD listener is not guaranteed
/// to stay on 49152, and it is often invisible while the phone is using
/// cellular data, so the last working port is cached and 49152 remains the
/// final fallback.
enum RemotePairingDiscovery {
    private static let serviceType = "_remotepairing._tcp"
    private static let cachedPortKey = "locus.remotePairingPort"
    private static let fallbackPort: UInt16 = 49152

    /// Ports to try, best first. Deduplicated.
    static func candidatePorts(timeout: TimeInterval = 2.5) -> [UInt16] {
        var ports: [UInt16] = []
        if let live = browsePort(timeout: timeout) {
            store(live)
            ports.append(live)
        }
        if let cached = cachedPort(), !ports.contains(cached) {
            ports.append(cached)
        }
        if !ports.contains(fallbackPort) {
            ports.append(fallbackPort)
        }
        return ports
    }

    /// Kept for callers that only need the current best guess.
    static func resolvePort(timeout: TimeInterval = 2.5) -> UInt16 {
        candidatePorts(timeout: timeout).first ?? fallbackPort
    }

    static func forgetCachedPort() {
        UserDefaults.standard.removeObject(forKey: cachedPortKey)
    }

    private static func cachedPort() -> UInt16? {
        let value = UserDefaults.standard.integer(forKey: cachedPortKey)
        guard value > 0, value <= Int(UInt16.max) else { return nil }
        return UInt16(value)
    }

    private static func store(_ port: UInt16) {
        guard port > 0 else { return }
        UserDefaults.standard.set(Int(port), forKey: cachedPortKey)
    }

    private static func browsePort(timeout: TimeInterval) -> UInt16? {
        let semaphore = DispatchSemaphore(value: 0)
        var resolvedPort: UInt16?
        let lock = NSLock()

        let browser = NWBrowser(for: .bonjour(type: serviceType, domain: nil), using: .tcp)
        var connection: NWConnection?
        var finished = false

        func finish(_ port: UInt16?) {
            lock.lock()
            guard !finished else {
                lock.unlock()
                return
            }
            finished = true
            resolvedPort = port
            lock.unlock()
            semaphore.signal()
        }

        browser.browseResultsChangedHandler = { results, _ in
            guard connection == nil, let result = results.first else { return }
            let candidate = NWConnection(to: result.endpoint, using: .tcp)
            connection = candidate
            candidate.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    if case let .hostPort(_, port) = candidate.currentPath?.remoteEndpoint {
                        finish(port.rawValue)
                    } else {
                        finish(nil)
                    }
                    candidate.cancel()
                case .failed, .cancelled:
                    finish(nil)
                default:
                    break
                }
            }
            candidate.start(queue: .global(qos: .userInitiated))
        }
        browser.start(queue: .global(qos: .userInitiated))

        _ = semaphore.wait(timeout: .now() + timeout)
        browser.cancel()
        connection?.cancel()

        lock.lock()
        let result = resolvedPort
        lock.unlock()
        return result
    }
}
