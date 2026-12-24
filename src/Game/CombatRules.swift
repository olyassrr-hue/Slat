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

struct SquadUnit: Identifiable, Equatable {
    let id: Int
    let name: String
    let standName: String
    let oraCry: String
    let ultimateName: String
    let ultimateCry: String
    let bodyColor: UIColor
    let coatColor: UIColor
    let accentColor: UIColor
    let auraColor: UIColor
    let hairColor: UIColor
    let maxHP: Double
    let oraDamage: Double
    let moveSpeed: Double
    let ultimateDuration: Double
    let ultimateDamage: Double
    let freezesTime: Bool
    let rigKey: String
}

enum SquadCatalog {
    /// Three-unit squad. Order = swap order on the bottom-left bar.
    static let units: [SquadUnit] = [
        SquadUnit(
            id: 0,
            name: "JOTARO",
            standName: "STAR PLATINUM",
            oraCry: "ORA ORA ORA!",
            ultimateName: "STAR PLATINUM: THE WORLD",
            ultimateCry: "THE WORLD!",
            bodyColor: UIColor(red: 0.12, green: 0.11, blue: 0.22, alpha: 1),
            coatColor: UIColor(red: 0.06, green: 0.06, blue: 0.14, alpha: 1),
            accentColor: UIColor(red: 0.95, green: 0.78, blue: 0.25, alpha: 1),
            auraColor: UIColor(red: 0.56, green: 0.38, blue: 1.0, alpha: 1),
            hairColor: UIColor(red: 0.05, green: 0.05, blue: 0.10, alpha: 1),
            maxHP: 110,
            oraDamage: 5.6,
            moveSpeed: 3.0,
            ultimateDuration: 2.4,
            ultimateDamage: 270,
            freezesTime: true,
            rigKey: "jotaro"
        ),
        SquadUnit(
            id: 1,
            name: "POLNAREFF",
            standName: "SILVER CHARIOT",
            oraCry: "HORA HORA!",
            ultimateName: "ARMOR PIERCING RUSH",
            ultimateCry: "PIERCE!!",
            bodyColor: UIColor(red: 0.80, green: 0.84, blue: 0.92, alpha: 1),
            coatColor: UIColor(red: 0.12, green: 0.13, blue: 0.22, alpha: 1),
            accentColor: UIColor(red: 0.35, green: 0.75, blue: 1.0, alpha: 1),
            auraColor: UIColor(red: 0.55, green: 0.86, blue: 1.0, alpha: 1),
            hairColor: UIColor(red: 0.93, green: 0.93, blue: 0.97, alpha: 1),
            maxHP: 95,
            oraDamage: 6.3,
            moveSpeed: 2.6,
            ultimateDuration: 2.2,
            ultimateDamage: 300,
            freezesTime: false,
            rigKey: "polnareff"
        ),
        SquadUnit(
            id: 2,
            name: "KAKYOIN",
            standName: "HIEROPHANT GREEN",
            oraCry: "EMERALD!",
            ultimateName: "20M EMERALD SPLASH",
            ultimateCry: "SPLASH!!",
            bodyColor: UIColor(red: 0.08, green: 0.24, blue: 0.17, alpha: 1),
            coatColor: UIColor(red: 0.05, green: 0.13, blue: 0.10, alpha: 1),
            accentColor: UIColor(red: 0.55, green: 1.0, blue: 0.45, alpha: 1),
            auraColor: UIColor(red: 0.20, green: 0.95, blue: 0.55, alpha: 1),
            hairColor: UIColor(red: 0.62, green: 0.10, blue: 0.12, alpha: 1),
            maxHP: 90,
            oraDamage: 5.1,
            moveSpeed: 2.85,
            ultimateDuration: 2.3,
            ultimateDamage: 285,
            freezesTime: false,
            rigKey: "kakyoin"
        )
    ]
}

// MARK: - Combat rules

enum CombatRules {
    // Boss
    static let bossName = "SHADOW LORD"
    static let bossMaxHP: Double = 1600
    static let bossPhaseTwoThreshold: Double = 0.55
    static let bossStrikeDamage: Double = 22
    static let bossFlurryDamage: Double = 7
    static let bossFlurryHits: Int = 5
    static let bossFlurryInterval: Double = 0.17
    static let bossStrikeRange: Float = 1.95
    static let bossFlurryRange: Float = 2.15
    static let bossStrikeTelegraph: Double = 0.95
    static let bossFlurryTelegraph: Double = 1.15

    // Spirit power (SP)
    static let maxSP: Double = 100

    // Stand on / off
    static let standOnDamageMultiplier: Double = 1.4
    static let standOffSpeedMultiplier: Double = 1.25
    static let standOffGuardMultiplier: Double = 0.8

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

    // Time stop
    static let timeStopCost: Double = 60
    static let timeStopDuration: Double = 4.2
    static let timeStopCooldown: Double = 7.0
    static let timeStopDamageMultiplier: Double = 1.6

    // Ultimate
    static let ultimateCost: Double = 100
    static let ultimateTick: Double = 0.085

    // Squad swap
    static let swapCooldown: Double = 0.8

    // Arena bounds (X = left/right, Z = depth)
    static let arenaMinX: Float = -1.6
    static let arenaMaxX: Float = 1.6
    static let arenaMinZ: Float = -1.55
    static let arenaMaxZ: Float = 0.9
    static let startPlayer = SIMD3<Float>(-0.65, 0, 0.8)
    static let startBoss = SIMD3<Float>(0.65, 0, -0.85)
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
        case .hit:
            return [Color(red: 1.0, green: 0.5, blue: 0.5), Color(red: 0.9, green: 0.1, blue: 0.2)]
        }
    }
}
