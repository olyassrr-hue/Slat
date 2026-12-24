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
/// The boss wind-up is the tell. Tap CLASH (or STAND) inside the last 0.42 s of the wind-up.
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
    /// Remaining seconds of the SP-bought time stop (damage is queued while it runs).
    var activeLeft: Double = 0
    /// Remaining seconds until the TIME STOP button is ready again.
    var cooldownLeft: Double = 0
    /// Remaining seconds of the time freeze caused by a unit ultimate (damage lands live).
    var ultimateFreezeLeft: Double = 0

    var isVisualActive: Bool { activeLeft > 0 || ultimateFreezeLeft > 0 }
    var bossFrozen: Bool { isVisualActive }
    var displayRemaining: Double { activeLeft > 0 ? activeLeft : ultimateFreezeLeft }
}

/// "ORA ORA vs MUDA MUDA" clash quick-time event.
/// `advantage` is a tug-of-war bar: 0.5 at the start, 1.0 = player wins, 0.0 = boss wins.
struct ClashState: Equatable {
    var active: Bool = false
    var advantage: Double = 0.5
    var timeLeft: Double = CombatRules.clashDuration
    var totalTime: Double = CombatRules.clashDuration
    var taps: Int = 0

    mutating func start() {
        active = true
        advantage = 0.5
        timeLeft = CombatRules.clashDuration
        totalTime = CombatRules.clashDuration
        taps = 0
    }

    mutating func mash(power: Double) {
        guard active else { return }
        taps += 1
        advantage = min(1.0, advantage + power)
    }

    mutating func tick(dt: Double, bossPull: Double) {
        guard active else { return }
        timeLeft = max(0, timeLeft - dt)
        advantage = max(0, advantage - bossPull * dt)
    }

    mutating func finish() {
        active = false
    }
}

// MARK: - Status effects

enum StatusKind: String, CaseIterable, Codable {
    case poison
    case burn
    case emerald
    case weight

    var title: String {
        switch self {
        case .poison: return "POISON"
        case .burn: return "BURN"
        case .emerald: return "EMERALD"
        case .weight: return "WEIGHT"
        }
    }

    var systemImage: String {
        switch self {
        case .poison: return "drop.triangle.fill"
        case .burn: return "flame.fill"
        case .emerald: return "sparkles"
        case .weight: return "arrow.down.circle.fill"
        }
    }

    var duration: Double {
        switch self {
        case .poison: return 6.0
        case .burn: return 4.5
        case .emerald: return 8.0
        case .weight: return 6.0
        }
    }

    /// Damage per second applied to the boss.
    var damagePerSecond: Double {
        switch self {
        case .poison: return 3.2
        case .burn: return 5.0
        case .emerald: return 2.0
        case .weight: return 0.0
        }
    }
}

struct StatusEffect: Equatable {
    let kind: StatusKind
    var remaining: Double
    var tickAccum: Double = 0

    /// Boss movement / recovery speed multiplier. The lowest value wins.
    var slowFactor: Double {
        switch kind {
        case .weight: return 0.6
        case .emerald: return 0.85
        default: return 1.0
        }
    }

    static func slowMultiplier(_ statuses: [StatusEffect]) -> Double {
        var factor = 1.0
        for status in statuses {
            factor = min(factor, status.slowFactor)
        }
        return factor
    }
}
