import Foundation
import UIKit
import GameController
import CoreHaptics

// MARK: - Haptic feedback

/// Tactile feedback: light tap on jabs, heavy thud on parries / finishers and a sustained
/// Core Haptics rumble during supers and K.O. slow motion.
enum Haptics {
    static var enabled = true

    private static let light = UIImpactFeedbackGenerator(style: .light)
    private static let medium = UIImpactFeedbackGenerator(style: .medium)
    private static let heavy = UIImpactFeedbackGenerator(style: .heavy)
    private static let rigid = UIImpactFeedbackGenerator(style: .rigid)
    private static let notifier = UINotificationFeedbackGenerator()

    private static var engine: CHHapticEngine?
    private static var continuousPlayer: CHHapticAdvancedPatternPlayer?

    private static func ensureEngine() -> CHHapticEngine? {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return nil }
        if let existing = engine { return existing }
        do {
            let created = try CHHapticEngine()
            created.isAutoShutdownEnabled = true
            created.stoppedHandler = { _ in
                continuousPlayer = nil
            }
            created.resetHandler = { [weak created] in
                try? created?.start()
            }
            engine = created
            return created
        } catch {
            return nil
        }
    }

    static func tap() {
        guard enabled else { return }
        light.impactOccurred(intensity: 0.55)
    }

    static func hit() {
        guard enabled else { return }
        medium.impactOccurred(intensity: 0.8)
    }

    static func clash() {
        guard enabled else { return }
        heavy.impactOccurred(intensity: 1.0)
    }

    static func parry() {
        guard enabled else { return }
        rigid.impactOccurred(intensity: 1.0)
    }

    static func finisher() {
        guard enabled else { return }
        heavy.impactOccurred(intensity: 1.0)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.07) {
            if enabled { rigid.impactOccurred(intensity: 0.9) }
        }
    }

    static func success() {
        guard enabled else { return }
        notifier.notificationOccurred(.success)
    }

    static func failure() {
        guard enabled else { return }
        notifier.notificationOccurred(.error)
    }

    static func prepare() {
        light.prepare()
        medium.prepare()
        heavy.prepare()
        rigid.prepare()
        notifier.prepare()
        _ = ensureEngine()
    }

    static func startRumble(intensity: Float = 0.7, duration: Double = 2.5) {
        guard enabled, let engine = ensureEngine() else { return }
        stopRumble()
        do {
            try engine.start()
            let event = CHHapticEvent(
                eventType: .hapticContinuous,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: min(1, max(0, intensity))),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.35)
                ],
                relativeTime: 0,
                duration: duration
            )
            let rumble = try CHHapticPattern(events: [event], parameters: [])
            let player = try engine.makeAdvancedPlayer(with: rumble)
            try player.start(atTime: CHHapticTimeImmediate)
            continuousPlayer = player
        } catch {
            continuousPlayer = nil
        }
    }

    static func stopRumble() {
        if let player = continuousPlayer {
            try? player.stop(atTime: CHHapticTimeImmediate)
        }
        continuousPlayer = nil
    }
}

// MARK: - Gamepad support

/// Snapshot of the physical gamepad. Polled once per frame from the game loop.
struct GamepadSnapshot: Equatable {
    var moveX: Float = 0
    var moveY: Float = 0
    var lightPressed: Bool = false
    var lightHeld: Bool = false
    var mediumPressed: Bool = false
    var heavyPressed: Bool = false
    var standPressed: Bool = false
    var dodgePressed: Bool = false
    var hhaPressed: Bool = false
    var ghaPressed: Bool = false
    var flashPressed: Bool = false
    var pausePressed: Bool = false
}

final class GamepadManager {
    static let shared = GamepadManager()

    var onConnectionChange: ((Bool) -> Void)?

    private(set) var isConnected = false

    private init() {
        let center = NotificationCenter.default
        center.addObserver(forName: .GCControllerDidConnect, object: nil, queue: .main) { [weak self] _ in
            self?.refreshConnection()
        }
        center.addObserver(forName: .GCControllerDidDisconnect, object: nil, queue: .main) { [weak self] _ in
            self?.refreshConnection()
        }
    }

    func start() {
        refreshConnection()
    }

    private func refreshConnection() {
        let connected = !GCController.controllers().isEmpty
        if connected != isConnected {
            isConnected = connected
            onConnectionChange?(connected)
        }
    }

    func read() -> GamepadSnapshot? {
        guard let pad = GCController.controllers().first(where: { $0.extendedGamepad != nil })?.extendedGamepad else {
            if isConnected {
                refreshConnection()
            }
            return nil
        }
        if !isConnected {
            isConnected = true
            onConnectionChange?(true)
        }
        var snapshot = GamepadSnapshot()
        snapshot.moveX = pad.leftThumbstick.xAxis.value
        snapshot.moveY = pad.leftThumbstick.yAxis.value
        snapshot.lightPressed = pad.buttonA.isPressed
        snapshot.lightHeld = pad.buttonA.isPressed
        snapshot.mediumPressed = pad.buttonB.isPressed
        snapshot.heavyPressed = pad.buttonX.isPressed
        snapshot.standPressed = pad.buttonY.isPressed
        snapshot.dodgePressed = pad.leftShoulder.isPressed
        snapshot.hhaPressed = pad.rightShoulder.isPressed
        snapshot.ghaPressed = pad.rightTrigger.isPressed
        snapshot.flashPressed = pad.leftTrigger.isPressed
        snapshot.pausePressed = pad.buttonMenu.isPressed
        return snapshot
    }
}
