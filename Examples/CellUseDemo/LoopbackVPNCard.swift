import SwiftUI
import UIKit

/// Mirrors the loopback-VPN diagnostic shown before phone control is used:
/// active / not detected, the peer address, a refresh control and the current
/// IPv4 interface list. It also probes TCP 49152 because a route through utun
/// alone does not prove that Shadowrocket reflects traffic back to this iPhone.
struct LoopbackVPNCard: View {
    let status: LoopbackVPNStatus
    let peer: String
    let onRefresh: () -> Void

    private var host: String {
        peer.split(separator: "/").first.map(String.init) ?? peer
    }

    private var title: String {
        status.active ? "Loopback VPN Active" : "Loopback VPN Not Detected"
    }

    private var subtitle: String {
        if status.ready { return "RSD tunnel ready — Skydive can connect." }
        if status.active { return "Loopback route is active, but 10.7.0.1:49152 did not answer a TCP handshake." }
        return "Turn on Shadowrocket loopback routing before connecting."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: status.ready ? "checkmark.shield.fill" : "exclamationmark.triangle.fill")
                    .font(.title2)
                    .foregroundStyle(status.ready ? Color.green : Color.orange)
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10nKey(title))
                        .font(.headline)
                    Text(L10nKey(subtitle))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 10) {
                Text("Device IP:")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(peer)
                    .font(.subheadline.monospaced())
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10))
                Spacer(minLength: 4)
                Button(action: onRefresh) {
                    Image(systemName: "arrow.clockwise")
                        .font(.headline)
                        .frame(width: 36, height: 36)
                        .background(Color.accentColor.opacity(0.12), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Refresh loopback VPN check")
            }
            HStack(spacing: 8) {
                Image(systemName: status.tcpReachable ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .foregroundStyle(status.tcpReachable ? Color.green : Color.orange)
                Text(verbatim: "TCP \(host):\(String(LoopbackVPNStatus.servicePort))")
                    .font(.caption.monospaced())
                Spacer(minLength: 6)
                Text(L10nKey(status.tcp.label))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(status.tcpReachable ? Color.green : Color.orange)
            }
            Text(status.interfaceSummary)
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if !status.active {
                instructions(title: "Set up Shadowrocket loopback", steps: [
                    "1. In Shadowrocket, enable “Include Route 10.7.0.1/32” (Settings → Other). If that option is missing, this Shadowrocket version removed loopback reflection (2.2.94 and later).",
                    "2. In Tunnel, turn on “Force Route” and “Include Local Network”.",
                    "3. Turn off “Include All Networks”, “Include APNs” and “Include Cellular Services”.",
                    "4. Return here and tap refresh. Without the 10.7.0.1/32 option, use Local VPN or a proxy that supports 10.7.0.1 reflection.",
                ])
            } else if !status.ready {
                instructions(title: "Fix Shadowrocket loopback reflection", steps: [
                    "1. Use Shadowrocket 2.2.93; later versions removed the 10.7.0.1 reflection and may accept connections without reaching the service.",
                    "2. Settings → Other → turn on “Include Route 10.7.0.1/32”, then reconnect the VPN.",
                    "3. Make sure no rule sends 10.7.0.1 to a proxy or REJECT, and no bypass-tun entry excludes 10.7.0.1.",
                    "4. If it still fails, switch Connection mode back to Local VPN.",
                ])
            } else if status.active && status.ready && status.tcpReachable {
                Text("If the connection still fails while TCP looks reachable, Shadowrocket may be accepting it inside its tunnel without reaching the local service (versions after 2.2.93 do this). Switch to Local VPN or a proxy with 10.7.0.1 reflection.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
    }

    private func instructions(title: String, steps: [String]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L10nKey(title))
                .font(.subheadline.weight(.semibold))
            ForEach(steps, id: \.self) { step in
                Text(L10nKey(step))
            }
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.orange.opacity(0.10), in: RoundedRectangle(cornerRadius: 12))
    }
}
