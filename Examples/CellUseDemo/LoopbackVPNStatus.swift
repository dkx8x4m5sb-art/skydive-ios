import Darwin
import Foundation
import PhoneProbeCore

/// Snapshot used by the "Loopback VPN Active / Not Detected" checks.
/// A utun interface alone is not enough: the route to the loopback peer must
/// actually use that tunnel, matching what the native session requires.
struct LoopbackVPNStatus: Equatable, Sendable {
    let active: Bool
    let route: VPNRouteStatus
    let interfaces: [String]

    var interfaceSummary: String {
        interfaces.isEmpty ? "—" : interfaces.joined(separator: ", ")
    }

    static func detect(peer: String = "10.7.0.1") -> LoopbackVPNStatus {
        let status: VPNRouteStatus
        if let route = try? ConnectionRoute(mode: .externalLoopback, peer: peer) {
            status = VPNRouteCheck.status(for: route)
        } else {
            status = .unavailable
        }
        return LoopbackVPNStatus(active: status == .tunnel, route: status, interfaces: interfaceAddresses())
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
