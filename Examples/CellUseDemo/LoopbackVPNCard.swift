import SwiftUI
import UIKit

/// Mirrors the loopback-VPN diagnostic shown before phone control is used:
/// active / not detected, the peer address, a refresh control and the current
/// IPv4 interface list.
struct LoopbackVPNCard: View {
    let status: LoopbackVPNStatus
    let peer: String
    let onRefresh: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: status.active ? "checkmark.shield.fill" : "exclamationmark.triangle.fill")
                    .font(.title2)
                    .foregroundStyle(status.active ? Color.green : Color.orange)
                VStack(alignment: .leading, spacing: 4) {
                    Text(status.active ? "Loopback VPN Active" : "Loopback VPN Not Detected")
                        .font(.headline)
                    Text(status.active
                        ? "RSD tunnel ready — Skydive can connect."
                        : "Turn on Shadowrocket loopback routing before connecting.")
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
            Text(status.interfaceSummary)
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if !status.active {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Set up Shadowrocket loopback")
                        .font(.subheadline.weight(.semibold))
                    Text("1. In Shadowrocket, enable “Include Route 10.7.0.1/32” (Settings → Other).")
                    Text("2. In Tunnel, turn on “Force Route” and “Include Local Network”.")
                    Text("3. Turn off “Include All Networks”, “Include APNs” and “Include Cellular Services”.")
                    Text("4. Return here and tap refresh.")
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.orange.opacity(0.10), in: RoundedRectangle(cornerRadius: 12))
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
    }
}
