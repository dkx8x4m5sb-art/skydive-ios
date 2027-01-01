import Darwin
import Foundation
import PhoneProbeCore

/// Result of a direct TCP handshake against the loopback developer service.
/// A routed utun alone proves nothing: Shadowrocket must actually reflect
/// 10.7.0.1:49152 back to the local RemotePairing listener.
enum LoopbackTCPProbe: String, Sendable, Equatable {
    case reachable
    case refused
    case timeout
    case unreachable
    case skipped

    /// Localized explanation for the diagnostics card.
    var label: String {
        switch self {
        case .reachable: return "Reachable"
        case .refused: return "Refused"
        case .timeout: return "Timed out"
        case .unreachable: return "Unreachable"
        case .skipped: return "Not checked"
        }
    }
}

/// Snapshot used by the "Loopback VPN Active / Not Detected" checks.
/// A utun interface alone is not enough, and neither is a route through it:
/// the loopback peer must also answer a TCP handshake on 49152, matching what
/// the native session requires.
struct LoopbackVPNStatus: Equatable, Sendable {
    static let servicePort: UInt16 = 49152

    let active: Bool
    let route: VPNRouteStatus
    let interfaces: [String]
    let tcp: LoopbackTCPProbe

    /// The developer service actually answered on the loopback endpoint.
    var tcpReachable: Bool { tcp == .reachable }

    /// Both the route and the TCP handshake work, so the runtime can connect.
    var ready: Bool { active && tcpReachable }

    var interfaceSummary: String {
        interfaces.isEmpty ? "—" : interfaces.joined(separator: ", ")
    }

    static func detect(peer: String = "10.7.0.1") -> LoopbackVPNStatus {
        let host = peer.split(separator: "/").first.map(String.init) ?? peer
        let status: VPNRouteStatus
        if let route = try? ConnectionRoute(mode: .externalLoopback, peer: peer) {
            status = VPNRouteCheck.status(for: route)
        } else {
            status = .unavailable
        }
        let probe: LoopbackTCPProbe = status == .tunnel
            ? probeTCP(host: host, port: servicePort)
            : .skipped
        return LoopbackVPNStatus(active: status == .tunnel, route: status,
                                 interfaces: interfaceAddresses(), tcp: probe)
    }

    /// Non-blocking TCP connect with a short poll so a broken reflection path
    /// fails fast instead of reaching the native session's 20-second timeout.
    static func probeTCP(host: String, port: UInt16, timeout: TimeInterval = 0.4) -> LoopbackTCPProbe {
        var hints = addrinfo()
        hints.ai_family = AF_INET
        hints.ai_socktype = SOCK_STREAM
        var list: UnsafeMutablePointer<addrinfo>?
        guard getaddrinfo(host, String(port), &hints, &list) == 0, let first = list else {
            return .unreachable
        }
        defer { freeaddrinfo(list) }
        let descriptor = socket(first.pointee.ai_family, first.pointee.ai_socktype, first.pointee.ai_protocol)
        guard descriptor >= 0 else { return .unreachable }
        defer { close(descriptor) }
        let flags = fcntl(descriptor, F_GETFL, 0)
        guard flags >= 0 else { return .unreachable }
        _ = fcntl(descriptor, F_SETFL, flags | O_NONBLOCK)
        let connected = connect(descriptor, first.pointee.ai_addr, first.pointee.ai_addrlen)
        if connected == 0 { return .reachable }
        guard errno == EINPROGRESS else {
            return errno == ECONNREFUSED ? .refused : .unreachable
        }
        var descriptorEvent = pollfd(fd: descriptor, events: Int16(POLLOUT), revents: 0)
        let milliseconds = Int32(max(1, timeout * 1000))
        let ready = poll(&descriptorEvent, 1, milliseconds)
        if ready == 0 { return .timeout }
        guard ready > 0 else { return .unreachable }
        var socketError: Int32 = 0
        var length = socklen_t(MemoryLayout<Int32>.size)
        guard getsockopt(descriptor, SOL_SOCKET, SO_ERROR, &socketError, &length) == 0 else {
            return .unreachable
        }
        switch socketError {
        case 0: return .reachable
        case ECONNREFUSED: return .refused
        case ETIMEDOUT: return .timeout
        default: return .unreachable
        }
    }

    private static func interfaceAddresses() -> [String] {
        var result: [String] = []
        var head: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&head) == 0 else { return [] }
        defer { freeifaddrs(head) }
        var cursor = head
        while let item = cursor {
            defer { cursor = item.pointee.ifa_next }
            guard let address = item.pointee.ifa_addr,
                  address.pointee.sa_family == UInt8(AF_INET) else { continue }
            let name = String(cString: item.pointee.ifa_name)
            var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            let length = socklen_t(address.pointee.sa_len)
            if getnameinfo(address, length, &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0 {
                result.append("\(name)=\(String(cString: host))")
            }
        }
        func priority(_ label: String) -> Int {
            if label.hasPrefix("lo0=") { return 0 }
            if label.hasPrefix("en0=") { return 1 }
            if label.hasPrefix("pdp_ip0=") { return 2 }
            if label.hasPrefix("utun") { return 3 }
            return 4
        }
        return result.enumerated().sorted { left, right in
            let lp = priority(left.element)
            let rp = priority(right.element)
            return lp == rp ? left.offset < right.offset : lp < rp
        }.map(\.element)
    }
}
