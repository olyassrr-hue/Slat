import Foundation
import UIKit

/// Stand on/off state plus the smooth manifestation value that drives the Stand model.
struct StandRuntimeState: Equatable {
    var isOn: Bool = true
    var manifestation: Double = 1.0

    /// Advances the manifestation blend (0 = hidden, 1 = fully out) and returns it.
    mutating func tick(dt: Double, isOn: Bool) -> Double {
        self.isOn = isOn
        let target: Double = isOn ? 1.0 : 0.0
        let blend = min(1.0, max(0.0, dt * 14.0))
        manifestation += (target - manifestation) * blend
        return manifestation
    }
}

/// Toggleable training-mode settings.
struct TrainingFlags: Equatable {
    var dummyStandOn: Bool = true
    var guardAll: Bool = false
    var guardAfterFirst: Bool = false
    var jump: Bool = false
    var attackBack: Bool = false
    var cpuAI: Bool = false
    var infiniteHP: Bool = false
    var infiniteHeat: Bool = false
}

/// One row of the training input history display.
struct InputLogEntry: Identifiable, Equatable {
    let id = UUID()
    let text: String
    let isButton: Bool
}

/// Cinematic title card shown for Heart Heat Attacks.
struct TitleCard: Equatable {
    let fighterName: String
    let moveName: String
    let subtitle: String
    let isGreat: Bool
    let tint: UIColor
}
