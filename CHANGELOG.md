# Changelog

## 0.30.5

- Default new installs to the built-in Local VPN, since Shadowrocket 2.2.94+ no longer offers the 10.7.0.1/32 loopback switch.
- Clarify in Settings and the loopback card that a missing “Include Route 10.7.0.1/32” option means the proxy version does not support reflection, and warn that newer Shadowrocket can accept TCP connections without forwarding them to the local service.
- Recommend Local VPN or a proxy with 10.7.0.1 reflection (Loon, Egern, older Surge/Quantumult X) when the switch is unavailable.

## 0.30.4

- Show the underlying DeviceHub and native failure code/stage when a phone control test or reconnect fails, so loopback-VPN connection failures can be diagnosed precisely.

## 0.30.3

- External loopback check now performs a real TCP handshake against 10.7.0.1:49152 instead of only checking the utun route, so an ineffective Shadowrocket reflection no longer reports "ready".
- The Loopback VPN card shows the TCP probe result and troubleshooting steps when the route is active but the service is unreachable.
- Phone control test and session start now report distinct errors for "no loopback VPN", "route active but 10.7.0.1:49152 unreachable", "no paired device" and "connect timeout".

## 0.30.2

- Add External loopback (Shadowrocket) connection mode that uses an existing loopback VPN without creating one.
- Add Loopback VPN Active / Not Detected diagnostics with peer address, refresh control and interface list.
- Default fresh installs to external loopback routing, with guidance for Shadowrocket tunnel settings.

## 0.30.1

- Add Simplified Chinese localization for the app, Dynamic Island extension, permission prompts and shortcuts.
- Add a Connection mode setting: local loopback VPN or Wi-Fi Direct without a VPN.
- Release the local VPN automatically when a session ends or the app becomes idle, plus a manual disconnect control.

## 0.1.0-alpha.2

- Optional `CellUseTunnel` SwiftPM product with an embedded packet-tunnel provider
  and host connection controller.
- App-extension template, signing entitlements and standalone iOS host example
  for developers bundling the connection inside their own apps.
- IPv4 route validation, packet checksum/payload tests and unsigned iOS
  app/extension build checks.

## 0.1.0-alpha.1

Initial developer preview, derived from Phone Probe build 20.

- Root `CellUse` Swift package: observation/action protocol, ordered runner,
  bounded input delivery, replay/freshness checks and redacted diagnostics.
- Separate `CellUseRuntime` Apple adapter with native session ownership checks,
  cancellation, screenshots and tap/swipe/US-ASCII input.
- Reference iOS app branded cell-use (build 21), including local VPN routing,
  pairing, ordinary/continued background work and scripted experiments.
- Pinned, checksum-verified DeviceHub/idevice transport patches and build scripts.
- Apache-2.0 original source, retained upstream notices, setup and integration docs.
