import CoreGraphics
import DeviceHubClient
import DeviceHubCore
import Foundation
import CellUse
import CellUseRuntime
import Testing

private actor Commands {
    var values: [DeviceCommand] = []
    func record(_ value: DeviceCommand) { values.append(value) }
}

private func session(_ commands: Commands) -> DeviceSession {
    DeviceSession(id: DeviceSessionID(rawValue: UUID()), device: DeviceSummary(
        id: DeviceID(rawValue: "fixture"), name: "Fixture", productType: "Fixture",
        operatingSystemVersion: nil, pairingState: .paired, reachability: .reachable),
        events: AsyncThrowingStream { $0.finish() }, frames: AsyncStream { $0.finish() },
        command: { await commands.record($0) }, disconnect: {})
}

private func frame(_ generation: UUID, width: Int = 100, height: Int = 200,
                   orientation: ScreenOrientation = .portrait) throws -> RemoteDisplayFrame {
    let context = try #require(CGContext(data: nil, width: width, height: height,
        bitsPerComponent: 8, bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    let image = try #require(context.makeImage())
    return RemoteDisplayFrame(metadata: .screenshot(ScreenshotMetadata(
        generation: SessionGeneration(rawValue: generation), receivedAt: Date(),
        pixelSize: PixelSize(width: width, height: height), orientation: orientation)), image: image)
}

private func configuration() -> PhoneActionRunner.Configuration {
    var config = PhoneActionRunner.Configuration()
    config.initialDelay = 0.001; config.requiredFrames = 1; config.afterTapDelay = 0.001
    return config
}

@Test @MainActor func runtimeRejectsForeignSessionFramesThenDeliversFromOwnedSession() async throws {
    let commands = Commands(), native = session(Commands())
    // Use one observable transport for the test runtime.
    let owned = session(commands)
    let runtime = CellUseRuntime(runID: UUID(), session: owned,
        agent: ScriptedPhoneAgent(actions: [.tap(x: 0.25, y: 0.75), .finish]), configuration: configuration())
    runtime.start(at: ProcessInfo.processInfo.systemUptime - 0.01)
    runtime.receive(try frame(native.id.rawValue), inputReady: true)
    #expect(runtime.snapshot.observations.isEmpty)
    runtime.receive(try frame(owned.id.rawValue), inputReady: true)
    for _ in 0..<100 where runtime.snapshot.acceptedInputCount == 0 { try await Task.sleep(for: .milliseconds(5)) }
    let recorded = await commands.values
    #expect(recorded == [.tap(TargetPixelPoint(x: 25, y: 150))])
    #expect(runtime.snapshot.acceptedInputCount == 1)
    runtime.receive(try frame(owned.id.rawValue), inputReady: true)
    for _ in 0..<100 where runtime.snapshot.status != .completed { try await Task.sleep(for: .milliseconds(5)) }
    #expect(runtime.snapshot.status == .completed)
    runtime.cancel("testEnded", notify: false)
    await owned.disconnect(); await native.disconnect()
}

@Test @MainActor func runtimeMapsLandscapeTapIntoNativePortraitCoordinates() async throws {
    let commands = Commands()
    let owned = session(commands)
    let runtime = CellUseRuntime(runID: UUID(), session: owned,
        agent: ScriptedPhoneAgent(actions: [.tap(x: 0.25, y: 0.75), .finish]), configuration: configuration())
    runtime.start(at: ProcessInfo.processInfo.systemUptime - 0.01)
    runtime.receive(try frame(owned.id.rawValue, width: 200, height: 100, orientation: .landscapeLeft), inputReady: true)
    for _ in 0..<100 where runtime.snapshot.acceptedInputCount == 0 { try await Task.sleep(for: .milliseconds(5)) }
    let recorded = await commands.values
    #expect(recorded == [.tap(TargetPixelPoint(x: 25, y: 50))])
    #expect(runtime.snapshot.acceptedInputCount == 1)
    runtime.receive(try frame(owned.id.rawValue, width: 200, height: 100, orientation: .landscapeLeft), inputReady: true)
    for _ in 0..<100 where runtime.snapshot.status != .completed { try await Task.sleep(for: .milliseconds(5)) }
    #expect(runtime.snapshot.status == .completed)
    runtime.cancel("testEnded", notify: false)
    await owned.disconnect()
}

@Test @MainActor func nativePixelPointMapsEveryScreenOrientation() {
    #expect(CellUseRuntime.nativePixelPoint(x: 0.25, y: 0.75, displayWidth: 100, displayHeight: 200,
        orientation: .portrait) == TargetPixelPoint(x: 25, y: 150))
    #expect(CellUseRuntime.nativePixelPoint(x: 0.25, y: 0.75, displayWidth: 100, displayHeight: 200,
        orientation: .portraitUpsideDown) == TargetPixelPoint(x: 75, y: 50))
    #expect(CellUseRuntime.nativePixelPoint(x: 0.25, y: 0.75, displayWidth: 200, displayHeight: 100,
        orientation: .landscapeLeft) == TargetPixelPoint(x: 25, y: 50))
    #expect(CellUseRuntime.nativePixelPoint(x: 0.25, y: 0.75, displayWidth: 200, displayHeight: 100,
        orientation: .landscapeRight) == TargetPixelPoint(x: 75, y: 150))
    #expect(CellUseRuntime.isPortrait(.portrait) && CellUseRuntime.isPortrait(.portraitUpsideDown))
    #expect(!CellUseRuntime.isPortrait(.landscapeLeft) && !CellUseRuntime.isPortrait(.landscapeRight))
}

@Test @MainActor func nativeCommandMapsKeyboardHardwareAndRotation() {
    #expect(CellUseRuntime.nativeCommand(.key(.returnKey, modifiers: []), width: 100, height: 200) == .keyTap(.return, modifiers: []))
    #expect(CellUseRuntime.nativeCommand(.key(.character("a"), modifiers: .command), width: 100, height: 200)
        == .keyTap(.character("a"), modifiers: .command))
    #expect(CellUseRuntime.nativeCommand(.key(.character("a"), modifiers: [.control, .option, .shift]), width: 100, height: 200)
        == .keyTap(.character("a"), modifiers: [.control, .option, .shift]))
    #expect(CellUseRuntime.nativeCommand(.key(.delete, modifiers: []), width: 100, height: 200) == .keyTap(.delete, modifiers: []))
    #expect(CellUseRuntime.nativeCommand(.key(.up, modifiers: []), width: 100, height: 200) == .keyTap(.upArrow, modifiers: []))
    #expect(CellUseRuntime.nativeCommand(.key(.right, modifiers: []), width: 100, height: 200) == .keyTap(.rightArrow, modifiers: []))
    #expect(CellUseRuntime.nativeCommand(.character("\n"), width: 100, height: 200) == .keyTap(.return, modifiers: []))
    #expect(CellUseRuntime.nativeCommand(.character("\r"), width: 100, height: 200) == .keyTap(.return, modifiers: []))
    #expect(CellUseRuntime.nativeCommand(.character("\t"), width: 100, height: 200) == .keyTap(.tab, modifiers: []))
    #expect(CellUseRuntime.nativeCommand(.character("好"), width: 100, height: 200)
        == .keyTap(.character("好"), modifiers: []))
    #expect(CellUseRuntime.nativeCommand(.button(.home), width: 100, height: 200) == .buttonTap(.home))
    #expect(CellUseRuntime.nativeCommand(.button(.lock), width: 100, height: 200) == .buttonTap(.lock))
    #expect(CellUseRuntime.nativeCommand(.button(.mute), width: 100, height: 200) == .buttonTap(.mute))
    #expect(CellUseRuntime.nativeCommand(.button(.siri), width: 100, height: 200) == .buttonTap(.siri))
    #expect(CellUseRuntime.nativeCommand(.button(.volumeDown), width: 100, height: 200) == .buttonTap(.volumeDown))
    #expect(CellUseRuntime.nativeCommand(.button(.volumeUp), width: 100, height: 200) == .buttonTap(.volumeUp))
    #expect(CellUseRuntime.nativeCommand(.rotation(.rotateLeft), width: 100, height: 200) == .rotation(.rotateLeft))
    #expect(CellUseRuntime.nativeCommand(.rotation(.rotateRight), width: 100, height: 200) == .rotation(.rotateRight))
    #expect(CellUseRuntime.nativeCommand(.releaseAll, width: 100, height: 200) == .releaseAllInput)
}

@Test @MainActor func nativeCommandClampsOutOfRangeTapCoordinates() {
    #expect(CellUseRuntime.nativeCommand(.tap(x: 1.5, y: -0.25), width: 100, height: 200)
        == .tap(TargetPixelPoint(x: 100, y: 0)))
    #expect(CellUseRuntime.nativeCommand(.tap(x: -0.5, y: 2), width: 100, height: 200,
        orientation: PhoneScreenOrientation.landscapeLeft) == .tap(TargetPixelPoint(x: 0, y: 0)))
    #expect(CellUseRuntime.nativeCommand(.tap(x: 0.25, y: 0.75), width: 200, height: 100,
        orientation: PhoneScreenOrientation.landscapeLeft) == .tap(TargetPixelPoint(x: 25, y: 50)))
}

private actor GatedAgent: PhoneAgent {
    private var continuation: CheckedContinuation<Void, Never>?
    private var pendingObservation: PhoneObservation?
    private let action: PhoneAction
    var hasRequested: Bool { pendingObservation != nil }
    init(action: PhoneAction) { self.action = action }
    func nextAction(for observation: PhoneObservation) async throws -> PhoneDecision {
        pendingObservation = observation
        await withCheckedContinuation { continuation = $0 }
        return PhoneDecision(observation: observation, action: action)
    }
    func reply() { continuation?.resume(); continuation = nil }
}

@Test @MainActor func agentInputIsDeliveredAfterInputReadinessChanges() async throws {
    let commands = Commands(), agent = GatedAgent(action: .tap(x: 0.25, y: 0.75))
    let owned = session(commands)
    let runtime = CellUseRuntime(runID: UUID(), session: owned, agent: agent, configuration: configuration())
    runtime.start(at: ProcessInfo.processInfo.systemUptime - 0.01)
    runtime.receive(try frame(owned.id.rawValue), inputReady: true)
    for _ in 0..<100 {
        if await agent.hasRequested { break }
        try await Task.sleep(for: .milliseconds(5))
    }
    let requested = await agent.hasRequested
    #expect(requested)
    runtime.updateInputReadiness(false)
    runtime.receive(try frame(owned.id.rawValue, width: 200, height: 100, orientation: .landscapeLeft), inputReady: false)
    await agent.reply()
    for _ in 0..<100 where runtime.snapshot.acceptedInputCount == 0 { try await Task.sleep(for: .milliseconds(5)) }
    let recorded = await commands.values
    // The pending command keeps its own observation's portrait coordinate space.
    #expect(recorded == [.tap(TargetPixelPoint(x: 25, y: 150))])
    #expect(runtime.snapshot.acceptedInputCount == 1)
    runtime.cancel("testEnded", notify: false)
    await owned.disconnect()
}

private actor DelayedAgent: PhoneAgent {
    private var continuation: CheckedContinuation<Void, Never>?
    var requested = false
    func nextAction(for observation: PhoneObservation) async throws -> PhoneDecision {
        await withCheckedContinuation { continuation = $0; requested = true }
        // Deliberately ignores task cancellation to emulate a late provider.
        return PhoneDecision(observation: observation, action: .typeText("do not type"))
    }
    func reply() { continuation?.resume(); continuation = nil }
}

@Test @MainActor func cancelledRuntimeRejectsLateProviderReply() async throws {
    let commands = Commands(), agent = DelayedAgent()
    let owned = session(commands)
    let runtime = CellUseRuntime(runID: UUID(), session: owned, agent: agent, configuration: configuration())
    runtime.start(at: ProcessInfo.processInfo.systemUptime - 0.01)
    runtime.receive(try frame(owned.id.rawValue), inputReady: true)
    for _ in 0..<100 {
        if await agent.requested { break }
        try await Task.sleep(for: .milliseconds(5))
    }
    let requested = await agent.requested
    #expect(requested)
    runtime.cancel("hostStopped")
    await agent.reply()
    try await Task.sleep(for: .milliseconds(30))
    let recorded = await commands.values
    #expect(recorded.isEmpty && runtime.snapshot.inputs.isEmpty)
    #expect(runtime.snapshot.stopReason == "hostStopped")
    await owned.disconnect()
}
