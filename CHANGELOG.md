# Changelog

## 0.33.0

- Fix landscape touch mapping: the native screenshot probe now refreshes the device-reported orientation every frame, and screenshot metadata uses that display orientation instead of inferring landscape-left from pixel dimensions. Landscape right and mid-session rotation now map taps to the native portrait digitizer correctly.
- Reduce screenshot-probe interval from 65 ms to 16 ms for lower control latency.

## 0.32.0

- Remove local control restrictions: click/drag anywhere on screen, any mouse button, multi-click, long press, and arbitrary continuous scroll distances instead of fixed steps.
- Keyboard input now supports Unicode, emoji, newlines and arbitrary length, plus return/delete/space/tab/escape/arrow keys, modifier combinations and hardware buttons (home, lock, mute, Siri, volume).
- Live sessions no longer wait for fresh post-action screenshots, reject commands based on the previous frame, pause for safety checks, require the target app to be in the foreground, or gate on input readiness. Input events, swipe segments and typed characters are sent without artificial delays.
- Screen streaming is no longer throttled by frame pacing, duplicate suppression, or moving-screen detection; frames are rendered and sent continuously.
- Remove local upper limits on taps, inputs and decisions in the on-device runner; remove the three-action vision-agent limit and coordinate restrictions.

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
