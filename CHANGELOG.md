# Changelog

## 0.31.0

- Support portrait and landscape throughout the app. The iPhone UI now rotates, home, setup, settings, history, diagnostics and panels adapt to compact landscape heights, and the screen stream follows rotation mid-session.
- Control pipeline: frames carry their display orientation and every tap/swipe coordinate is mapped from the displayed frame into the device's native portrait digitizer space (portrait, upside-down, landscape left and right). Rotation resets frame accumulation instead of ending the run.
- Remove portrait-only gates from live sessions, reconnect, readiness checks, self-tap verification, target selection, step sequences and the vision agent; only the Calculator OCR demo remains portrait-specific.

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
