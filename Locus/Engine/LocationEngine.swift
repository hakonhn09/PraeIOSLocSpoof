import Foundation
import idevice

enum LocationEngineError: LocalizedError {
    case invalidIP
    case pairingRead
    case tunnelCreate
    case remoteServer
    case simulationCreate
    case locationSet
    case locationClear
    case notActive

    var errorDescription: String? {
        switch self {
        case .invalidIP: return "Tunnel IP is invalid. Check Settings → Tunnel IP (usually 10.7.0.1)."
        case .pairingRead: return "Could not read the RPPairing file. Generate one with idevice_pair in RPPairing mode."
        case .tunnelCreate: return "Could not open the developer tunnel. Approve Prae Spoof’s built-in VPN and try again."
        case .remoteServer: return "Connected to the built-in tunnel but the RemoteXPC handshake failed."
        case .simulationCreate: return "Could not open Apple’s location simulation service."
        case .locationSet: return "Failed to set simulated coordinates."
        case .locationClear: return "Failed to clear simulated location."
        case .notActive: return "No active simulation session."
        }
    }

    static func from(code: Int32) -> LocationEngineError {
        switch code {
        case 1: return .invalidIP
        case 2: return .pairingRead
        case 3: return .tunnelCreate
        case 9: return .remoteServer
        case 10: return .simulationCreate
        case 11: return .locationSet
        case 12: return .locationClear
        default: return .locationSet
        }
    }
}

/// Thin Swift wrapper around idevice’s DVT location simulation (injects into locationd).
enum LocationEngine {
    private static let queue = DispatchQueue(label: "com.epileptichurts.praespoof.location", qos: .userInitiated)

    private static var adapter: OpaquePointer?
    private static var handshake: OpaquePointer?
    private static var remoteServer: OpaquePointer?
    private static var locationSimulation: OpaquePointer?

    private static let ok: Int32 = 0
    private static let invalidIP: Int32 = 1
    private static let pairingRead: Int32 = 2
    private static let tunnelCreate: Int32 = 3
    private static let remoteServerCode: Int32 = 9
    private static let simulationCreate: Int32 = 10
    private static let locationSet: Int32 = 11
    private static let locationClear: Int32 = 12

    static var isSessionActive: Bool { locationSimulation != nil }

    static func set(latitude: Double, longitude: Double, pairingPath: String, deviceIP: String) -> Result<Void, LocationEngineError> {
        var result: Result<Void, LocationEngineError> = .failure(.locationSet)
        queue.sync {
            let code = setLocked(latitude: latitude, longitude: longitude, pairingPath: pairingPath, deviceIP: deviceIP)
            result = code == ok ? .success(()) : .failure(.from(code: code))
        }
        return result
    }

    static func clear() -> Result<Void, LocationEngineError> {
        var result: Result<Void, LocationEngineError> = .failure(.notActive)
        queue.sync {
            let code = clearLocked()
            result = code == ok ? .success(()) : .failure(.from(code: code))
        }
        return result
    }

    private static func cleanup() {
        if let locationSimulation {
            location_simulation_free(locationSimulation)
            self.locationSimulation = nil
        }
        if let remoteServer {
            remote_server_free(remoteServer)
            self.remoteServer = nil
        }
        if let handshake {
            rsd_handshake_free(handshake)
            self.handshake = nil
        }
        if let adapter {
            adapter_free(adapter)
            self.adapter = nil
        }
    }

    private static func setLocked(latitude: Double, longitude: Double, pairingPath: String, deviceIP: String) -> Int32 {
        if let locationSimulation {
            if let err = location_simulation_set(locationSimulation, latitude, longitude) {
                idevice_error_free(err)
                cleanup()
            } else {
                return ok
            }
        }

        // The RemoteXPC listener is Bonjour-advertised and does not always bind
        // to 49152. Discover the live port, then fall back to the last known and
        // finally the historical default. This keeps a cellular start working
        // once the phone has been connected over Wi-Fi.
        let ports = RemotePairingDiscovery.candidatePorts()
        var lastFailure = tunnelCreate
        for port in ports {
            let result = attempt(
                port: port,
                latitude: latitude,
                longitude: longitude,
                pairingPath: pairingPath,
                deviceIP: deviceIP
            )
            if result == ok { return ok }
            lastFailure = result
            // These are not port problems; retrying another port cannot help.
            if result != tunnelCreate && result != remoteServerCode {
                return result
            }
        }
        return lastFailure
    }

    private static func attempt(
        port: UInt16,
        latitude: Double,
        longitude: Double,
        pairingPath: String,
        deviceIP: String
    ) -> Int32 {
        var address = sockaddr_in()
        address.sin_family = sa_family_t(AF_INET)
        address.sin_port = port.bigEndian
        let inetResult = deviceIP.withCString { inet_pton(AF_INET, $0, &address.sin_addr) }
        guard inetResult == 1 else { return invalidIP }

        var pairingHandle: OpaquePointer?
        if let pairingError = pairingPath.withCString({ rp_pairing_file_read($0, &pairingHandle) }) {
            idevice_error_free(pairingError)
            return pairingRead
        }
        guard let pairingHandle else { return pairingRead }
        defer { rp_pairing_file_free(pairingHandle) }

        var localAdapter: OpaquePointer?
        var localHandshake: OpaquePointer?
        let providerError = withUnsafePointer(to: &address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                tunnel_create_rppairing(
                    $0,
                    socklen_t(MemoryLayout<sockaddr_in>.stride),
                    "PraeSpoofLocation",
                    pairingHandle,
                    nil,
                    nil,
                    &localAdapter,
                    &localHandshake
                )
            }
        }
        if let providerError {
            idevice_error_free(providerError)
            release(adapter: localAdapter, handshake: localHandshake, remoteServer: nil, simulation: nil)
            return tunnelCreate
        }

        var localRemoteServer: OpaquePointer?
        if let remoteServerError = remote_server_connect_rsd(localAdapter, localHandshake, &localRemoteServer) {
            idevice_error_free(remoteServerError)
            release(adapter: localAdapter, handshake: localHandshake, remoteServer: localRemoteServer, simulation: nil)
            return remoteServerCode
        }

        var localSimulation: OpaquePointer?
        if let simError = location_simulation_new(localRemoteServer, &localSimulation) {
            idevice_error_free(simError)
            release(adapter: localAdapter, handshake: localHandshake, remoteServer: localRemoteServer, simulation: localSimulation)
            return simulationCreate
        }
        // location_simulation_new consumes/owns the remote server lifecycle.
        localRemoteServer = nil

        if let setError = location_simulation_set(localSimulation, latitude, longitude) {
            idevice_error_free(setError)
            release(adapter: localAdapter, handshake: localHandshake, remoteServer: nil, simulation: localSimulation)
            return locationSet
        }

        adapter = localAdapter
        handshake = localHandshake
        remoteServer = nil
        locationSimulation = localSimulation
        return ok
    }

    private static func release(
        adapter: OpaquePointer?,
        handshake: OpaquePointer?,
        remoteServer: OpaquePointer?,
        simulation: OpaquePointer?
    ) {
        if let simulation { location_simulation_free(simulation) }
        if let remoteServer { remote_server_free(remoteServer) }
        if let handshake { rsd_handshake_free(handshake) }
        if let adapter { adapter_free(adapter) }
    }

    private static func clearLocked() -> Int32 {
        guard let locationSimulation else { return locationClear }
        let err = location_simulation_clear(locationSimulation)
        cleanup()
        if let err {
            idevice_error_free(err)
            return locationClear
        }
        return ok
    }
}
