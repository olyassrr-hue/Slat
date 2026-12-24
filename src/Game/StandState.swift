import Foundation

/// Stand on/off state plus the smooth manifestation value that drives the ghost model.
struct StandRuntimeState: Equatable {
    var isOn: Bool = true
    var manifestation: Double = 1.0

    var damageMultiplier: Double { isOn ? CombatRules.standOnDamageMultiplier : 1.0 }
    var speedMultiplier: Double { isOn ? 1.0 : CombatRules.standOffSpeedMultiplier }
    var damageTakenMultiplier: Double { isOn ? 1.0 : CombatRules.standOffGuardMultiplier }

    /// Advances the manifestation blend (0 = hidden, 1 = fully out) and returns it.
    mutating func tick(dt: Double, isOn: Bool) -> Double {
        self.isOn = isOn
        let target: Double = isOn ? 1.0 : 0.0
        let blend = min(1.0, max(0.0, dt * 14.0))
        manifestation += (target - manifestation) * blend
        return manifestation
    }
}

/// Result of a parry attempt against a telegraphed boss attack.
enum ParryResult: Equatable {
    case perfect
    case tooEarly
    case standOff
    case cooldown
    case outOfRange
}

/// Pure parry / clash timing rules.
/// The boss wind-up is the tell. Tap STAND inside the last 0.42 s of the wind-up.
enum ParryGate {
    static func evaluate(standOn: Bool, cooldownLeft: Double, telegraphRemaining: Double, distance: Float) -> ParryResult {
        if !standOn { return .standOff }
        if cooldownLeft > 0 { return .cooldown }
        if distance > CombatRules.parryRange { return .outOfRange }
        if telegraphRemaining > CombatRules.parryWindow { return .tooEarly }
        return .perfect
    }
}

/// Time-stop state shared by the TIME STOP button and by Jotaro's ultimate.
struct TimeStopState: Equatable {
    /// Remaining seconds of the SP-bought time stop.
    var activeLeft: Double = 0
    /// Remaining seconds until the TIME STOP button is ready again.
    var cooldownLeft: Double = 0
    /// Remaining seconds of the time freeze caused by a unit ultimate.
    var ultimateFreezeLeft: Double = 0

    var isVisualActive: Bool { activeLeft > 0 || ultimateFreezeLeft > 0 }
    var bossFrozen: Bool { isVisualActive }
    var displayRemaining: Double { activeLeft > 0 ? activeLeft : ultimateFreezeLeft }
}
