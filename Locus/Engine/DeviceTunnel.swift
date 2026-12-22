import Foundation

enum TunnelConfig {
    /// The embedded Packet Tunnel exposes exactly this loopback peer.
    static let defaultIP = "10.7.0.1"

    static var targetIP: String { defaultIP }
}
