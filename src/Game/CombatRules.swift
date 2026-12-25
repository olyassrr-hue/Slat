import SwiftUI
import UIKit

// MARK: - Game phase

enum GamePhase: Equatable {
    case title
    case roundIntro
    case fighting
    case ko
    case victory
    case defeat
}

// MARK: - Move data

enum MoveKind: String, CaseIterable {
    case light
    case medium
    case heavy
    case flourish
    case barrage
    case hha
    case gha
}

/// Frame data for one attack. Times are in seconds. `damage` is in HP points (max HP = 1000).
struct MoveSpec {
    let name: String
    let startup: Double
    let active: Double
    let recovery: Double
    let damage: Double
    let hitstun: Double
    let blockstun: Double
    let range: Float
    let guardDamage: Double
    let meterGain: Double
    let pushback: Float
    let knockdown: Bool

    var total: Double { startup + active + recovery }
}

// MARK: - Fighter definitions

/// One playable fighter or opponent with its exact model keys (`ModelCatalog`).
struct FighterDef: Identifiable, Equatable {
    let id: String
    let displayName: String
    let standName: String
    let rigKey: String
    let standKey: String?
    let oraCry: String
    let hhaName: String
    let ghaName: String
    let bodyColor: UIColor
    let coatColor: UIColor
    let accentColor: UIColor
    let auraColor: UIColor
    let hairColor: UIColor
    let walkSpeed: Float
    let hp: Double
    let power: Double
}

enum FighterCatalog {
    static let jotaro = FighterDef(
        id: "jotaro", displayName: "JOTARO KUJO", standName: "STAR PLATINUM",
        rigKey: "jotaro", standKey: "jotaro",
        oraCry: "ORA ORA ORA!", hhaName: "STAR PLATINUM: THE WORLD", ghaName: "ORA ORA ORA BEATDOWN",
        bodyColor: UIColor(red: 0.12, green: 0.11, blue: 0.22, alpha: 1),
        coatColor: UIColor(red: 0.06, green: 0.06, blue: 0.14, alpha: 1),
        accentColor: UIColor(red: 0.95, green: 0.78, blue: 0.25, alpha: 1),
        auraColor: UIColor(red: 0.56, green: 0.38, blue: 1.0, alpha: 1),
        hairColor: UIColor(red: 0.05, green: 0.05, blue: 0.10, alpha: 1),
        walkSpeed: 3.1, hp: 1000, power: 1.0
    )
    static let polnareff = FighterDef(
        id: "polnareff", displayName: "JEAN PIERRE POLNAREFF", standName: "SILVER CHARIOT",
        rigKey: "polnareff", standKey: "polnareff",
        oraCry: "HORA HORA HORA!", hhaName: "ARMOR PIERCING RUSH", ghaName: "CHARIOT REQUIEM SLASH",
        bodyColor: UIColor(red: 0.80, green: 0.84, blue: 0.92, alpha: 1),
        coatColor: UIColor(red: 0.12, green: 0.13, blue: 0.22, alpha: 1),
        accentColor: UIColor(red: 0.35, green: 0.75, blue: 1.0, alpha: 1),
        auraColor: UIColor(red: 0.55, green: 0.86, blue: 1.0, alpha: 1),
        hairColor: UIColor(red: 0.93, green: 0.93, blue: 0.97, alpha: 1),
        walkSpeed: 2.85, hp: 960, power: 1.06
    )
    static let kakyoin = FighterDef(
        id: "kakyoin", displayName: "NORIAKI KAKYOIN", standName: "HIEROPHANT GREEN",
        rigKey: "kakyoin", standKey: "kakyoin",
        oraCry: "EMERALD SPLASH!", hhaName: "20M EMERALD SPLASH", ghaName: "EMERALD WATER DRAGON",
        bodyColor: UIColor(red: 0.08, green: 0.24, blue: 0.17, alpha: 1),
        coatColor: UIColor(red: 0.05, green: 0.13, blue: 0.10, alpha: 1),
        accentColor: UIColor(red: 0.55, green: 1.0, blue: 0.45, alpha: 1),
        auraColor: UIColor(red: 0.20, green: 0.95, blue: 0.55, alpha: 1),
        hairColor: UIColor(red: 0.62, green: 0.10, blue: 0.12, alpha: 1),
        walkSpeed: 3.0, hp: 930, power: 1.02
    )
    static let vampireDIO = FighterDef(
        id: "dio", displayName: "VAMPIRE DIO", standName: "THE WORLD",
        rigKey: "dio", standKey: nil,
        oraCry: "MUDA MUDA MUDA!", hhaName: "THE WORLD: TIME STOP", ghaName: "ROAD ROLLER DA",
        bodyColor: UIColor(red: 0.92, green: 0.78, blue: 0.18, alpha: 1),
        coatColor: UIColor(red: 0.14, green: 0.12, blue: 0.09, alpha: 1),
        accentColor: UIColor(red: 1.0, green: 0.85, blue: 0.35, alpha: 1),
        auraColor: UIColor(red: 1.0, green: 0.62, blue: 0.2, alpha: 1),
        hairColor: UIColor(red: 0.95, green: 0.82, blue: 0.3, alpha: 1),
        walkSpeed: 2.9, hp: 1000, power: 1.0
    )
    static let dioOverHeaven = FighterDef(
        id: "dio_over_heaven", displayName: "DIO OVER HEAVEN", standName: "THE WORLD OVER HEAVEN",
        rigKey: "dio_over_heaven", standKey: "dio_over_heaven",
        oraCry: "MUDA MUDA MUDA!", hhaName: "REALITY OVERWRITE", ghaName: "HEAVEN ASCENDED",
        bodyColor: UIColor(red: 0.92, green: 0.86, blue: 0.62, alpha: 1),
        coatColor: UIColor(red: 0.96, green: 0.94, blue: 0.86, alpha: 1),
        accentColor: UIColor(red: 1.0, green: 0.82, blue: 0.28, alpha: 1),
        auraColor: UIColor(red: 1.0, green: 0.82, blue: 0.25, alpha: 1),
        hairColor: UIColor(red: 0.95, green: 0.92, blue: 0.42, alpha: 1),
        walkSpeed: 2.95, hp: 1040, power: 1.08
    )

    static let playable: [FighterDef] = [jotaro, polnareff, kakyoin]
    static let dummyChoices: [FighterDef] = [vampireDIO, dioOverHeaven]

    static func fighter(id: String) -> FighterDef? {
        ([jotaro, polnareff, kakyoin, vampireDIO, dioOverHeaven]).first { $0.id == id }
    }

    /// Opponent for a story / arcade stage. Only stages whose boss has an exact GLB get that GLB.
    /// Other stages use a procedural opponent: no other character's model is borrowed.
    static func opponent(for spec: StageSpec) -> FighterDef {
        if spec.mode == .raid || spec.mode == .duel || spec.mode == .tower || spec.mode == .dungeon {
            return dioOverHeaven
        }
        if spec.id == "part1" || spec.id == "part3" {
            return vampireDIO
        }
        let theme = spec.theme
        return FighterDef(
            id: "procedural_boss", displayName: spec.bossName, standName: "UNKNOWN STAND",
            rigKey: "boss", standKey: nil,
            oraCry: "MUDA MUDA!", hhaName: "DARK PULSE", ghaName: "FINAL CURSE",
            bodyColor: UIColor(red: 0.16, green: 0.05, blue: 0.09, alpha: 1),
            coatColor: UIColor(red: 0.08, green: 0.02, blue: 0.05, alpha: 1),
            accentColor: theme.accentColor,
            auraColor: theme.bossAura,
            hairColor: UIColor(red: 0.95, green: 0.85, blue: 0.4, alpha: 1),
            walkSpeed: 2.75, hp: 1000, power: 1.0
        )
    }
}

// MARK: - Move tables

enum FighterMoves {
    /// Light chain step 1...3.
    static func light(step: Int, def: FighterDef, standOn: Bool) -> MoveSpec {
        let reach: Float = standOn ? 1.95 : 1.60
        let mult: Double = standOn ? 1.0 : 0.86
        let names = ["JAB", "DOUBLE JAB", "STAND JAB"]
        let s = min(max(step, 1), 3)
        let damage = [34.0, 36.0, 44.0][s - 1] * def.power * mult
        let recovery = [0.17, 0.19, 0.24][s - 1]
        return MoveSpec(
            name: names[s - 1], startup: 0.10, active: 0.07, recovery: recovery,
            damage: damage, hitstun: 0.40, blockstun: 0.22, range: reach,
            guardDamage: 12, meterGain: 6, pushback: 0.18, knockdown: false
        )
    }

    static func medium(def: FighterDef, standOn: Bool) -> MoveSpec {
        let reach: Float = standOn ? 2.10 : 1.75
        let mult: Double = standOn ? 1.0 : 0.9
        return MoveSpec(
            name: standOn ? "STAND HOOK" : "HEAVY PALM", startup: 0.17, active: 0.08, recovery: 0.27,
            damage: 60 * def.power * mult, hitstun: 0.52, blockstun: 0.30, range: reach,
            guardDamage: 22, meterGain: 10, pushback: 0.32, knockdown: false
        )
    }

    static func heavy(def: FighterDef, standOn: Bool) -> MoveSpec {
        let reach: Float = standOn ? 2.30 : 1.90
        let mult: Double = standOn ? 1.0 : 0.92
        return MoveSpec(
            name: standOn ? "STAND SMASH" : "USER KNEE", startup: 0.24, active: 0.09, recovery: 0.38,
            damage: 96 * def.power * mult, hitstun: 0.72, blockstun: 0.34, range: reach,
            guardDamage: 36, meterGain: 14, pushback: 0.60, knockdown: true
        )
    }

    /// Easy Beat finisher: the automatic heavy that ends the L-L-L chain.
    static func flourish(def: FighterDef, standOn: Bool) -> MoveSpec {
        let reach: Float = standOn ? 2.35 : 2.0
        return MoveSpec(
            name: "EASY BEAT", startup: 0.18, active: 0.10, recovery: 0.36,
            damage: 128 * def.power, hitstun: 0.95, blockstun: 0.36, range: reach,
            guardDamage: 48, meterGain: 18, pushback: 0.85, knockdown: true
        )
    }

    static func barrage(def: FighterDef, standOn: Bool) -> MoveSpec {
        MoveSpec(
            name: standOn ? "STAND BARRAGE" : "RUSH FLURRY", startup: 0.12, active: 1.15, recovery: 0.24,
            damage: 9 * def.power, hitstun: 0.20, blockstun: 0.14, range: standOn ? 2.25 : 1.85,
            guardDamage: 4, meterGain: 2, pushback: 0.05, knockdown: false
        )
    }

    static func hha(def: FighterDef, standOn: Bool) -> MoveSpec {
        MoveSpec(
            name: def.hhaName, startup: 0.32, active: 0.12, recovery: 0.50,
            damage: 190 * def.power, hitstun: 1.1, blockstun: 0.44, range: standOn ? 2.7 : 2.2,
            guardDamage: 70, meterGain: 0, pushback: 1.0, knockdown: true
        )
    }

    static func gha(def: FighterDef, standOn: Bool) -> MoveSpec {
        MoveSpec(
            name: def.ghaName, startup: 0.42, active: 0.14, recovery: 0.62,
            damage: 310 * def.power, hitstun: 1.3, blockstun: 0.5, range: standOn ? 3.2 : 2.6,
            guardDamage: 120, meterGain: 0, pushback: 1.3, knockdown: true
        )
    }
}

// MARK: - Combat constants

enum CombatRules {
    // Health / guard / heart heat
    static let maxHP: Double = 1000
    static let maxGuard: Double = 100
    static let guardRefillPerSecond: Double = 16
    static let guardCrushStagger: Double = 1.4
    static let guardCrushRecover: Double = 55
    static let maxHeat: Double = 300
    static let heatPerBar: Double = 100
    static let hhaCost: Double = 100
    static let ghaCost: Double = 200
    static let flashCancelCost: Double = 100
    static let maxBars: Int = 3

    // Rounds
    static let roundsToWin: Int = 2
    static let roundTime: Double = 60
    static let roundIntroTime: Double = 1.1
    static let fightBannerTime: Double = 0.7
    static let koSlowMoTime: Double = 1.2
    static let koSlowMoScale: Double = 0.32
    static let retiredBannerTime: Double = 1.25

    // Movement / arena (side-view 2.5D: X = left/right, Z = sidestep depth)
    static let arenaMinX: Float = -4.4
    static let arenaMaxX: Float = 4.4
    static let arenaMinZ: Float = -0.95
    static let arenaMaxZ: Float = 0.95
    static let startPlayer = SIMD3<Float>(-2.3, 0, 0.0)
    static let startOpponent = SIMD3<Float>(2.3, 0, 0.0)
    static let pushbox: Float = 0.92
    static let sidestepSpeed: Float = 2.4
    static let dashSpeed: Float = 9.5

    // Defence
    static let dodgeDuration: Double = 0.30
    static let dodgeInvuln: Double = 0.22
    static let dodgeCooldown: Double = 0.55
    static let stylishEvadeWindow: Double = 0.18
    static let attackerSlowMoTime: Double = 0.5
    static let attackerSlowMoScale: Double = 0.25
    static let counterMultiplier: Double = 1.25

    // Combo / chain
    static let comboWindow: Double = 1.1
    static let chainWindow: Double = 0.34
    static let inputBufferTime: Double = 0.16
    static let barrageTick: Double = 0.085
    static let barrageHoldToStart: Double = 0.30

    // Hit-stop
    static let hitStopLight: Double = 0.035
    static let hitStopMedium: Double = 0.055
    static let hitStopHeavy: Double = 0.085

    // Progression
    static let xpPerLevel: Int = 1000
}

// MARK: - Callouts

enum CalloutStyle: String, Codable {
    case roundStart
    case fight
    case counter
    case guardCrush
    case hha
    case gha
    case retired
    case combo
    case ora
    case muda
    case hit
    case status
    case system
}

struct SFXCallout: Identifiable, Equatable {
    let id = UUID()
    let text: String
    let style: CalloutStyle
    let isLarge: Bool
    let seed: Int

    var xFraction: CGFloat { isLarge ? 0.5 : 0.30 + CGFloat(seed % 40) / 100.0 }
    var yFraction: CGFloat { isLarge ? 0.38 : 0.26 + CGFloat((seed / 41) % 22) / 100.0 }
}

extension CalloutStyle {
    var gradientColors: [Color] {
        switch self {
        case .roundStart:
            return [Color.white, Color(red: 1.0, green: 0.85, blue: 0.35)]
        case .fight:
            return [Color(red: 1.0, green: 0.95, blue: 0.55), Color(red: 1.0, green: 0.30, blue: 0.15)]
        case .counter:
            return [Color(red: 1.0, green: 0.95, blue: 0.4), Color(red: 1.0, green: 0.25, blue: 0.3)]
        case .guardCrush:
            return [Color(red: 0.7, green: 1.0, blue: 1.0), Color(red: 0.25, green: 0.6, blue: 1.0)]
        case .hha:
            return [Color(red: 1.0, green: 0.9, blue: 0.4), Color(red: 1.0, green: 0.4, blue: 0.2)]
        case .gha:
            return [Color.white, Color(red: 1.0, green: 0.95, blue: 0.4), Color(red: 1.0, green: 0.25, blue: 0.5)]
        case .retired:
            return [Color(red: 1.0, green: 0.95, blue: 0.9), Color(red: 1.0, green: 0.35, blue: 0.25)]
        case .combo:
            return [Color(red: 1.0, green: 0.92, blue: 0.45), Color(red: 1.0, green: 0.45, blue: 0.15)]
        case .ora:
            return [Color(red: 1.0, green: 0.92, blue: 0.5), Color(red: 1.0, green: 0.45, blue: 0.15)]
        case .muda:
            return [Color(red: 1.0, green: 0.4, blue: 0.55), Color(red: 0.65, green: 0.1, blue: 0.5)]
        case .hit:
            return [Color.white, Color(red: 1.0, green: 0.35, blue: 0.35)]
        case .status:
            return [Color(red: 0.7, green: 1.0, blue: 0.5), Color(red: 0.3, green: 0.85, blue: 0.55)]
        case .system:
            return [Color.white, Color(red: 0.65, green: 0.8, blue: 1.0)]
        }
    }
}
