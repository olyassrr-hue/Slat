import Foundation
import UIKit
import GameController

// MARK: - Haptic feedback

enum Haptics {
    static var enabled = true

    private static let light = UIImpactFeedbackGenerator(style: .light)
    private static let medium = UIImpactFeedbackGenerator(style: .medium)
    private static let heavy = UIImpactFeedbackGenerator(style: .heavy)
    private static let rigid = UIImpactFeedbackGenerator(style: .rigid)
    private static let notifier = UINotificationFeedbackGenerator()

    static func tap() {
        guard enabled else { return }
        light.impactOccurred(intensity: 0.6)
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
    }
}

// MARK: - Game controller (physical gamepad) support

/// Snapshot of the physical gamepad. Polled once per frame from the game loop.
struct GamepadSnapshot: Equatable {
    var moveX: Float = 0
    var moveY: Float = 0
    var attackHeld: Bool = false
    var dodgePressed: Bool = false
    var standPressed: Bool = false
    var skillPressed: Bool = false
    var timeStopPressed: Bool = false
    var ultimatePressed: Bool = false
    var pausePressed: Bool = false
}

final class GamepadManager {
    static let shared = GamepadManager()

    /// Called when a controller connects or disconnects.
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

    /// Reads the first connected extended gamepad. Returns nil when no gamepad is connected.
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
        snapshot.attackHeld = pad.buttonA.isPressed || pad.rightTrigger.isPressed
        snapshot.dodgePressed = pad.buttonB.isPressed
        snapshot.standPressed = pad.buttonX.isPressed
        snapshot.skillPressed = pad.buttonY.isPressed
        snapshot.timeStopPressed = pad.leftShoulder.isPressed
        snapshot.ultimatePressed = pad.rightShoulder.isPressed
        snapshot.pausePressed = pad.buttonMenu.isPressed
        return snapshot
    }
}
