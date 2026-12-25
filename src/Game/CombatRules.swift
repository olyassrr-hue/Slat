import SwiftUI
import UIKit

// MARK: - Game phase

enum GamePhase: Equatable {
    case title
    case fighting
    case victory
    case defeat
}

// MARK: - Squad unit

enum UnitTrait: String, Codable {
    case rush
    case pierce
    case splash
    case burn
    case poison
    case weight
    case restore

    /// Status applied by the unit's skill and ultimate. `nil` = pure damage / support.
    var status: StatusKind? {
        switch self {
        case .rush, .pierce, .restore: return nil
        case .splash: return .emerald
        case .burn: return .burn
        case .poison: return .poison
        case .weight: return .weight
        }
    }

    var title: String {
        switch self {
        case .rush: return "ORA RUSH"
        case .pierce: return "PIERCING"
        case .splash: return "EMERALD SPLASH"
        case .burn: return "FLAME BURN"
        case .poison: return "VIRUS POISON"
        case .weight: return "GRAVITY WEIGHT"
        case .restore: return "RESTORATION"
        }
    }

    var summary: String {
        switch self {
        case .rush: return "No status. Raw barrage damage and time freeze."
        case .pierce: return "No status. Highest single-target rush damage."
        case .splash: return "Applies EMERALD: damage over time and slowed boss."
        case .burn: return "Applies BURN: heavy damage over time."
        case .poison: return "Applies POISON: long damage over time."
        case .weight: return "Applies WEIGHT: the boss moves and recovers slower."
        case .restore: return "Restoration: heals the squad when the ultimate lands."
        }
    }
}

/// Per-character combat kit used by the Stand Rush button and the boss AI.
enum FighterKit: String, Codable {
    case ora
    case fencing
    case emerald
    case knives
    case overwrite
    case ripple

    var skillButtonTitle: String {
        switch self {
        case .ora: return "FINGER"
        case .fencing: return "ARMOR"
        case .emerald: return "SPLASH"
        case .knives: return "KNIVES"
        case .overwrite: return "REWRITE"
        case .ripple: return "RUSH"
        }
    }
}

struct SquadUnit: Identifiable, Equatable {
    let id: Int
    let name: String
    let standName: String
    let oraCry: String
    let skillName: String
    let skillCry: String
    let ultimateName: String
    let ultimateCry: String
    let trait: UnitTrait
    let bodyColor: UIColor
    let coatColor: UIColor
    let accentColor: UIColor
    let auraColor: UIColor
    let hairColor: UIColor
    let maxHP: Double
    let oraDamage: Double
    let moveSpeed: Double
    let skillDamage: Double
    let skillCooldown: Double
    let ultimateDuration: Double
    let ultimateDamage: Double
    let freezesTime: Bool
    let rigKey: String
    let standModelKey: String?
    let kit: FighterKit
}

enum SquadCatalog {
    /// Seven playable Stand masters. Pick any three for the active team.
    static let units: [SquadUnit] = [
        SquadUnit(
            id: 0, name: "JOTARO", standName: "STAR PLATINUM",
            oraCry: "ORA ORA ORA!", skillName: "STAND RUSH", skillCry: "ORA!",
            ultimateName: "STAR PLATINUM: THE WORLD", ultimateCry: "THE WORLD!",
            trait: .rush,
            bodyColor: UIColor(red: 0.12, green: 0.11, blue: 0.22, alpha: 1),
            coatColor: UIColor(red: 0.06, green: 0.06, blue: 0.14, alpha: 1),
            accentColor: UIColor(red: 0.95, green: 0.78, blue: 0.25, alpha: 1),
            auraColor: UIColor(red: 0.56, green: 0.38, blue: 1.0, alpha: 1),
            hairColor: UIColor(red: 0.05, green: 0.05, blue: 0.10, alpha: 1),
            maxHP: 110, oraDamage: 5.6, moveSpeed: 3.0,
            skillDamage: 48, skillCooldown: 6.0,
            ultimateDuration: 2.4, ultimateDamage: 270, freezesTime: true, rigKey: "jotaro", standModelKey: "jotaro", kit: .ora
        ),
        SquadUnit(
            id: 1, name: "POLNAREFF", standName: "SILVER CHARIOT",
            oraCry: "HORA HORA!", skillName: "SWORD VOLLEY", skillCry: "HORA!",
            ultimateName: "ARMOR PIERCING RUSH", ultimateCry: "PIERCE!!",
            trait: .pierce,
            bodyColor: UIColor(red: 0.80, green: 0.84, blue: 0.92, alpha: 1),
            coatColor: UIColor(red: 0.12, green: 0.13, blue: 0.22, alpha: 1),
            accentColor: UIColor(red: 0.35, green: 0.75, blue: 1.0, alpha: 1),
            auraColor: UIColor(red: 0.55, green: 0.86, blue: 1.0, alpha: 1),
            hairColor: UIColor(red: 0.93, green: 0.93, blue: 0.97, alpha: 1),
            maxHP: 95, oraDamage: 6.2, moveSpeed: 2.65,
            skillDamage: 58, skillCooldown: 5.0,
            ultimateDuration: 2.2, ultimateDamage: 300, freezesTime: false, rigKey: "polnareff", standModelKey: "polnareff", kit: .fencing
        ),
        SquadUnit(
            id: 2, name: "KAKYOIN", standName: "HIEROPHANT GREEN",
            oraCry: "EMERALD!", skillName: "EMERALD SPLASH", skillCry: "SPLASH!",
            ultimateName: "20M EMERALD SPLASH", ultimateCry: "EMERALD WAVE!",
            trait: .splash,
            bodyColor: UIColor(red: 0.08, green: 0.24, blue: 0.17, alpha: 1),
            coatColor: UIColor(red: 0.05, green: 0.13, blue: 0.10, alpha: 1),
            accentColor: UIColor(red: 0.55, green: 1.0, blue: 0.45, alpha: 1),
            auraColor: UIColor(red: 0.20, green: 0.95, blue: 0.55, alpha: 1),
            hairColor: UIColor(red: 0.62, green: 0.10, blue: 0.12, alpha: 1),
            maxHP: 90, oraDamage: 5.1, moveSpeed: 2.85,
            skillDamage: 44, skillCooldown: 6.0,
            ultimateDuration: 2.3, ultimateDamage: 285, freezesTime: false, rigKey: "kakyoin", standModelKey: "kakyoin", kit: .emerald
        ),
        SquadUnit(
            id: 3, name: "AVDOL", standName: "MAGICIAN'S RED",
            oraCry: "CROSS FIRE!", skillName: "CROSSFIRE", skillCry: "BURN!",
            ultimateName: "CROSSFIRE HURRICANE", ultimateCry: "HURRICANE!",
            trait: .burn,
            bodyColor: UIColor(red: 0.55, green: 0.18, blue: 0.08, alpha: 1),
            coatColor: UIColor(red: 0.24, green: 0.07, blue: 0.05, alpha: 1),
            accentColor: UIColor(red: 1.0, green: 0.75, blue: 0.25, alpha: 1),
            auraColor: UIColor(red: 1.0, green: 0.42, blue: 0.14, alpha: 1),
            hairColor: UIColor(red: 0.08, green: 0.06, blue: 0.06, alpha: 1),
            maxHP: 100, oraDamage: 5.4, moveSpeed: 2.75,
            skillDamage: 46, skillCooldown: 6.0,
            ultimateDuration: 2.3, ultimateDamage: 290, freezesTime: false, rigKey: "avdol", standModelKey: nil, kit: .ripple
        ),
        SquadUnit(
            id: 4, name: "FUGO", standName: "PURPLE HAZE",
            oraCry: "HAZE!", skillName: "HAZE FANG", skillCry: "FANG!",
            ultimateName: "PURPLE HAZE DISTORTION", ultimateCry: "DISTORTION!",
            trait: .poison,
            bodyColor: UIColor(red: 0.88, green: 0.86, blue: 0.94, alpha: 1),
            coatColor: UIColor(red: 0.45, green: 0.28, blue: 0.68, alpha: 1),
            accentColor: UIColor(red: 0.85, green: 0.35, blue: 0.95, alpha: 1),
            auraColor: UIColor(red: 0.74, green: 0.32, blue: 1.0, alpha: 1),
            hairColor: UIColor(red: 0.82, green: 0.76, blue: 0.3, alpha: 1),
            maxHP: 92, oraDamage: 5.3, moveSpeed: 2.8,
            skillDamage: 45, skillCooldown: 6.5,
            ultimateDuration: 2.4, ultimateDamage: 280, freezesTime: false, rigKey: "fugo", standModelKey: nil, kit: .ripple
        ),
        SquadUnit(
            id: 5, name: "KOICHI", standName: "ECHOES ACT 3",
            oraCry: "3 FREEZE!", skillName: "3 FREEZE", skillCry: "S-H-I-T!",
            ultimateName: "ECHOES ACT 3: HEAVY WEIGHT", ultimateCry: "3 FREEZE!!",
            trait: .weight,
            bodyColor: UIColor(red: 0.20, green: 0.30, blue: 0.65, alpha: 1),
            coatColor: UIColor(red: 0.10, green: 0.15, blue: 0.40, alpha: 1),
            accentColor: UIColor(red: 0.30, green: 0.80, blue: 0.95, alpha: 1),
            auraColor: UIColor(red: 0.35, green: 0.80, blue: 1.0, alpha: 1),
            hairColor: UIColor(red: 0.25, green: 0.30, blue: 0.55, alpha: 1),
            maxHP: 96, oraDamage: 4.8, moveSpeed: 2.95,
            skillDamage: 40, skillCooldown: 5.5,
            ultimateDuration: 2.2, ultimateDamage: 250, freezesTime: false, rigKey: "koichi", standModelKey: nil, kit: .ripple
        ),
        SquadUnit(
            id: 6, name: "JOSUKE", standName: "CRAZY DIAMOND",
            oraCry: "DORA!", skillName: "DORA SMASH", skillCry: "DORARARA!",
            ultimateName: "CRAZY DIAMOND: GREAT DORA RUSH", ultimateCry: "DORA!!",
            trait: .restore,
            bodyColor: UIColor(red: 0.10, green: 0.14, blue: 0.30, alpha: 1),
            coatColor: UIColor(red: 0.06, green: 0.08, blue: 0.20, alpha: 1),
            accentColor: UIColor(red: 0.95, green: 0.80, blue: 0.30, alpha: 1),
            auraColor: UIColor(red: 0.40, green: 0.75, blue: 1.0, alpha: 1),
            hairColor: UIColor(red: 0.06, green: 0.06, blue: 0.10, alpha: 1),
            maxHP: 115, oraDamage: 5.8, moveSpeed: 2.8,
            skillDamage: 50, skillCooldown: 6.0,
            ultimateDuration: 2.4, ultimateDamage: 265, freezesTime: false, rigKey: "josuke", standModelKey: nil, kit: .ripple
        )        ,
        SquadUnit(
            id: 7, name: "DIO", standName: "THE WORLD",
            oraCry: "MUDA MUDA MUDA!", skillName: "KNIFE VOLLEY", skillCry: "MUDA!",
            ultimateName: "ROAD ROLLER", ultimateCry: "WRYYY!",
            trait: .restore,
            bodyColor: UIColor(red: 0.92, green: 0.78, blue: 0.18, alpha: 1),
            coatColor: UIColor(red: 0.14, green: 0.12, blue: 0.09, alpha: 1),
            accentColor: UIColor(red: 1.0, green: 0.85, blue: 0.35, alpha: 1),
            auraColor: UIColor(red: 1.0, green: 0.62, blue: 0.2, alpha: 1),
            hairColor: UIColor(red: 0.95, green: 0.82, blue: 0.3, alpha: 1),
            maxHP: 105, oraDamage: 5.9, moveSpeed: 2.9,
            skillDamage: 52, skillCooldown: 5.5,
            ultimateDuration: 2.3, ultimateDamage: 290, freezesTime: true,
            rigKey: "dio", standModelKey: nil, kit: .knives
        ),
        SquadUnit(
            id: 8, name: "DIO OVER HEAVEN", standName: "THE WORLD OVER HEAVEN",
            oraCry: "MUDA MUDA MUDA!", skillName: "REALITY OVERWRITE", skillCry: "OVERWRITE!",
            ultimateName: "HEAVEN ASCENDED", ultimateCry: "I AM HEAVEN!",
            trait: .weight,
            bodyColor: UIColor(red: 0.92, green: 0.86, blue: 0.62, alpha: 1),
            coatColor: UIColor(red: 0.96, green: 0.94, blue: 0.86, alpha: 1),
            accentColor: UIColor(red: 1.0, green: 0.82, blue: 0.28, alpha: 1),
            auraColor: UIColor(red: 1.0, green: 0.82, blue: 0.25, alpha: 1),
            hairColor: UIColor(red: 0.95, green: 0.92, blue: 0.42, alpha: 1),
            maxHP: 120, oraDamage: 6.4, moveSpeed: 2.85,
            skillDamage: 68, skillCooldown: 6.5,
            ultimateDuration: 2.5, ultimateDamage: 320, freezesTime: true,
            rigKey: "dio_over_heaven", standModelKey: "dio_over_heaven", kit: .overwrite
        )
    ]

    static let defaultTeam = [0, 1, 2]
}

// MARK: - Combat rules

enum CombatRules {
    // Boss
    static let bossBaseHP: Double = 1600
    static let bossArmorLayers: Int = 3
    static let bossStrikeDamage: Double = 22
    static let bossFlurryDamage: Double = 7
    static let bossClashHit: Double = 26
    static let bossStrikeRange: Float = 1.95
    static let bossClashRange: Float = 2.7
    static let bossStrikeTelegraph: Double = 0.95

    // Spirit power (SP)
    static let maxSP: Double = 100

    // Stand on / off
    static let standOnDamageMultiplier: Double = 1.4
    static let standOffSpeedMultiplier: Double = 1.25
    static let standOffGuardMultiplier: Double = 0.8
    /// User Mode (Stand OFF) physical strike multiplier.
    static let rippleStrikeMultiplier: Double = 2.2
    static let rippleStrikeCooldown: Double = 0.38

    // ORA barrage
    static let oraTick: Double = 0.09
    static let oraEngageRange: Float = 1.28
    static let oraDashSpeed: Float = 8.0
    static let spPerPunch: Double = 1.8
    static let staggerDamageMultiplier: Double = 1.25
    static let comboWindow: Double = 2.2

    // Parry / clash
    static let parryWindow: Double = 0.42
    static let parryCooldown: Double = 0.3
    static let parryRange: Float = 2.5
    static let clashStagger: Double = 1.9
    static let spPerParry: Double = 24
    static let clashWinDamage: Double = 115
    static let clashWinSP: Double = 20

    // Clash QTE
    static let clashDuration: Double = 6.0
    static let clashMashPower: Double = 0.06
    static let clashBossPull: Double = 0.05
    static let clashTimeoutWinAdvantage: Double = 0.7

    // Kits
    static let armorOffDuration: Double = 6.0
    static let armorOffSpeedMultiplier: Double = 1.32
    static let emeraldBarrierDuration: Double = 6.5
    static let emeraldBarrierRadius: Float = 1.05
    static let starFingerRange: Float = 3.2
    static let starFingerDamageMultiplier: Double = 1.9
    static let dioRegenPerSecond: Double = 0.7
    static let knifeVolleyHits: Int = 5
    static let overwriteDamageMultiplier: Double = 1.6

    // Boss patterns
    static let bossRushSpeed: Float = 7.5
    static let bossRushDamage: Double = 26
    static let bossKnifeDamage: Double = 8
    static let bossUltimateDamage: Double = 42
    static let bossUltimateTelegraph: Double = 1.45
    static let bossRushTelegraph: Double = 0.8
    static let bossKnifeTelegraph: Double = 0.7

    // Dodge
    static let dodgeDuration: Double = 0.26
    static let dodgeSpeed: Float = 8.5
    static let dodgeCooldown: Double = 0.85
    static let dodgeStaminaCost: Double = 0

    // Time stop
    static let timeStopCost: Double = 60
    static let timeStopDuration: Double = 4.2
    static let timeStopCooldown: Double = 7.0
    static let timeStopDamageMultiplier: Double = 1.6

    // Ultimate
    static let ultimateCost: Double = 100
    static let ultimateTick: Double = 0.085
    static let synergyBonus: Double = 0.25

    // Squad swap / tag assist
    static let swapCooldown: Double = 1.2
    static let tagAssistDamage: Double = 22
    static let tagStatusDuration: Double = 3.5

    // Arena bounds (X = left/right, Z = depth). Larger for the landscape arena.
    static let arenaMinX: Float = -2.7
    static let arenaMaxX: Float = 2.7
    static let arenaMinZ: Float = -2.6
    static let arenaMaxZ: Float = 1.7
    // Start positions: fighters face each other with clear space between them.
    static let startPlayer = SIMD3<Float>(-1.55, 0, 0.75)
    static let startBoss = SIMD3<Float>(1.55, 0, -0.85)

    // Progression
    static let xpPerLevel: Int = 1000
    static let maxTeamSize: Int = 3
}

// MARK: - Manga SFX callouts

enum CalloutStyle: String, Codable {
    case ora
    case muda
    case menacing
    case clash
    case timeStop
    case ultimate
    case hit
    case status
}

struct SFXCallout: Identifiable, Equatable {
    let id = UUID()
    let text: String
    let style: CalloutStyle
    let isLarge: Bool
    let seed: Int

    /// Screen position in unit coordinates. Large callouts sit in the middle,
    /// small ones scatter around the arena so they stay clear of the HUD.
    var xFraction: CGFloat { isLarge ? 0.5 : 0.24 + CGFloat(seed % 53) / 100.0 }
    var yFraction: CGFloat { isLarge ? 0.40 : 0.28 + CGFloat((seed / 53) % 22) / 100.0 }
}

extension CalloutStyle {
    var gradientColors: [Color] {
        switch self {
        case .ora:
            return [Color(red: 1.0, green: 0.9, blue: 0.35), Color(red: 1.0, green: 0.45, blue: 0.15)]
        case .muda:
            return [Color(red: 1.0, green: 0.35, blue: 0.5), Color(red: 0.6, green: 0.1, blue: 0.5)]
        case .menacing:
            return [Color(red: 0.78, green: 0.62, blue: 1.0), Color(red: 0.45, green: 0.25, blue: 0.95)]
        case .clash:
            return [Color.white, Color(red: 1.0, green: 0.85, blue: 0.3)]
        case .timeStop:
            return [Color(red: 0.7, green: 0.95, blue: 1.0), Color(red: 0.3, green: 0.45, blue: 1.0)]
        case .ultimate:
            return [Color(red: 1.0, green: 0.95, blue: 0.6), Color(red: 1.0, green: 0.3, blue: 0.5), Color(red: 1.0, green: 0.9, blue: 0.4)]
        case .status:
            return [Color(red: 0.7, green: 1.0, blue: 0.5), Color(red: 0.3, green: 0.85, blue: 0.55)]
        case .hit:
            return [Color(red: 1.0, green: 0.5, blue: 0.5), Color(red: 0.9, green: 0.1, blue: 0.2)]
        }
    }
}
