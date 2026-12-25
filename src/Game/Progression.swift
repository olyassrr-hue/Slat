import Foundation
import UIKit

// MARK: - Screens

enum Screen: Equatable {
    case menu
    case modes
    case story
    case training
    case team
    case disk
    case settings
    case battle
}

// MARK: - Game modes

enum GameMode: String, CaseIterable, Codable, Identifiable {
    case story
    case raid
    case duel
    case tower
    case dungeon
    case training

    var id: String { rawValue }

    var title: String {
        switch self {
        case .story: return "STORY CAMPAIGN"
        case .raid: return "BOSS RAIDS"
        case .duel: return "DUELS OF FATE"
        case .tower: return "TOWER OF TRIALS"
        case .dungeon: return "ANOMALY DUNGEON"
        case .training: return "TRAINING MODE"
        }
    }

    var subtitle: String {
        switch self {
        case .story: return "Parts 1-6. Relive the saga."
        case .raid: return "Bizarre boss raid. Big rewards."
        case .duel: return "PvP-style arena duel vs an AI rival."
        case .tower: return "Endless floors. Every win climbs higher."
        case .dungeon: return "Roguelite anomaly floors with random bosses."
        case .training: return "Practice combos against a controllable dummy."
        }
    }

    var systemImage: String {
        switch self {
        case .story: return "book.closed.fill"
        case .raid: return "crown.fill"
        case .duel: return "figure.fencing"
        case .tower: return "building.columns.fill"
        case .dungeon: return "cube.transparent.fill"
        case .training: return "figure.martial.arts"
        }
    }
}

// MARK: - Stage theme

enum StageTheme: String {
    case england
    case rome
    case cairo
    case morioh
    case naples
    case florida
    case void

    var ringColor: UIColor {
        switch self {
        case .england: return UIColor(red: 0.55, green: 0.25, blue: 0.9, alpha: 1)
        case .rome: return UIColor(red: 0.95, green: 0.68, blue: 0.25, alpha: 1)
        case .cairo: return UIColor(red: 0.98, green: 0.78, blue: 0.28, alpha: 1)
        case .morioh: return UIColor(red: 0.25, green: 0.85, blue: 0.7, alpha: 1)
        case .naples: return UIColor(red: 0.98, green: 0.4, blue: 0.45, alpha: 1)
        case .florida: return UIColor(red: 0.35, green: 0.75, blue: 1.0, alpha: 1)
        case .void: return UIColor(red: 0.7, green: 0.35, blue: 1.0, alpha: 1)
        }
    }

    var accentColor: UIColor {
        switch self {
        case .england: return UIColor(red: 0.8, green: 0.35, blue: 1.0, alpha: 1)
        case .rome: return UIColor(red: 1.0, green: 0.55, blue: 0.2, alpha: 1)
        case .cairo: return UIColor(red: 1.0, green: 0.9, blue: 0.45, alpha: 1)
        case .morioh: return UIColor(red: 0.4, green: 1.0, blue: 0.85, alpha: 1)
        case .naples: return UIColor(red: 1.0, green: 0.55, blue: 0.6, alpha: 1)
        case .florida: return UIColor(red: 0.6, green: 0.85, blue: 1.0, alpha: 1)
        case .void: return UIColor(red: 0.85, green: 0.45, blue: 1.0, alpha: 1)
        }
    }

    var floorColor: UIColor {
        switch self {
        case .england: return UIColor(red: 0.09, green: 0.07, blue: 0.16, alpha: 1)
        case .rome: return UIColor(red: 0.16, green: 0.10, blue: 0.08, alpha: 1)
        case .cairo: return UIColor(red: 0.14, green: 0.11, blue: 0.08, alpha: 1)
        case .morioh: return UIColor(red: 0.06, green: 0.12, blue: 0.14, alpha: 1)
        case .naples: return UIColor(red: 0.14, green: 0.07, blue: 0.10, alpha: 1)
        case .florida: return UIColor(red: 0.06, green: 0.10, blue: 0.18, alpha: 1)
        case .void: return UIColor(red: 0.08, green: 0.06, blue: 0.16, alpha: 1)
        }
    }

    var fogColor: UIColor {
        switch self {
        case .england: return UIColor(red: 0.06, green: 0.03, blue: 0.12, alpha: 1)
        case .rome: return UIColor(red: 0.12, green: 0.06, blue: 0.04, alpha: 1)
        case .cairo: return UIColor(red: 0.10, green: 0.07, blue: 0.05, alpha: 1)
        case .morioh: return UIColor(red: 0.03, green: 0.08, blue: 0.09, alpha: 1)
        case .naples: return UIColor(red: 0.10, green: 0.04, blue: 0.07, alpha: 1)
        case .florida: return UIColor(red: 0.03, green: 0.06, blue: 0.12, alpha: 1)
        case .void: return UIColor(red: 0.05, green: 0.03, blue: 0.12, alpha: 1)
        }
    }

    var bossAura: UIColor {
        switch self {
        case .england: return UIColor(red: 0.95, green: 0.25, blue: 0.45, alpha: 1)
        case .rome: return UIColor(red: 1.0, green: 0.55, blue: 0.2, alpha: 1)
        case .cairo: return UIColor(red: 1.0, green: 0.22, blue: 0.28, alpha: 1)
        case .morioh: return UIColor(red: 0.85, green: 0.3, blue: 1.0, alpha: 1)
        case .naples: return UIColor(red: 1.0, green: 0.28, blue: 0.42, alpha: 1)
        case .florida: return UIColor(red: 0.55, green: 0.75, blue: 1.0, alpha: 1)
        case .void: return UIColor(red: 0.7, green: 0.35, blue: 1.0, alpha: 1)
        }
    }
}

// MARK: - Stage definition

struct StageSpec: Identifiable, Equatable {
    let id: String
    let mode: GameMode
    let partLabel: String
    let chapter: String
    let location: String
    let quest: String
    let bossName: String
    let bossHP: Double
    let theme: StageTheme
    let introSpeaker: String
    let introLine: String
    let midSpeaker: String
    let midLine: String
    let outroSpeaker: String
    let outroLine: String
    let rewardPoints: Int
    let rewardXP: Int
}

enum StageCatalog {
    /// Story campaign: Part 1 through Part 6, one showcase stage per part.
    static let storyStages: [StageSpec] = [
        StageSpec(
            id: "part1", mode: .story, partLabel: "PART 1", chapter: "PHANTOM BLOOD",
            location: "Dio's Mansion, England", quest: "DEFEAT VAMPIRE DIO",
            bossName: "DIO BRANDO — VAMPIRE", bossHP: 900, theme: .england,
            introSpeaker: "SPEEDWAGON", introLine: "The stone mask turned Dio into a monster!",
            midSpeaker: "DIO", midLine: "WRYYY! You cannot stop me, JoJo!",
            outroSpeaker: "JONATHAN", outroLine: "Your evil ends here, Dio.",
            rewardPoints: 2, rewardXP: 150
        ),
        StageSpec(
            id: "part2", mode: .story, partLabel: "PART 2", chapter: "BATTLE TENDENCY",
            location: "Rome Colosseum", quest: "DEFEAT THE PILLAR MEN",
            bossName: "KARS — ULTIMATE BEING", bossHP: 1150, theme: .rome,
            introSpeaker: "CAESAR", introLine: "JoJo, your Ripple is our only hope!",
            midSpeaker: "KARS", midLine: "I have conquered the sun itself!",
            outroSpeaker: "JOSEPH", outroLine: "Your next line is: 'I cannot lose!'",
            rewardPoints: 3, rewardXP: 200
        ),
        StageSpec(
            id: "part3", mode: .story, partLabel: "PART 3", chapter: "STARDUST CRUSADERS",
            location: "Cairo, Egypt", quest: "DEFEAT DIO IN CAIRO",
            bossName: "DIO — THE WORLD", bossHP: 1600, theme: .cairo,
            introSpeaker: "JOTARO", introLine: "You made one mistake, DIO...",
            midSpeaker: "DIO", midLine: "MUDA MUDA MUDA!",
            outroSpeaker: "JOTARO", outroLine: "You're out of time. Yare yare daze.",
            rewardPoints: 4, rewardXP: 260
        ),
        StageSpec(
            id: "part4", mode: .story, partLabel: "PART 4", chapter: "DIAMOND IS UNBREAKABLE",
            location: "Morioh, Japan", quest: "DEFEAT YOSHIKAGE KIRA",
            bossName: "KIRA — KILLER QUEEN", bossHP: 1750, theme: .morioh,
            introSpeaker: "JOSUKE", introLine: "This town is under my protection.",
            midSpeaker: "KIRA", midLine: "Killer Queen has already touched that door.",
            outroSpeaker: "OKUYASU", outroLine: "Nice work, Josuke!",
            rewardPoints: 5, rewardXP: 320
        ),
        StageSpec(
            id: "part5", mode: .story, partLabel: "PART 5", chapter: "GOLDEN WIND",
            location: "Naples, Italy", quest: "DEFEAT DIAVOLO",
            bossName: "DIAVOLO — KING CRIMSON", bossHP: 1950, theme: .naples,
            introSpeaker: "GIORNO", introLine: "I have a dream. I will end the boss.",
            midSpeaker: "DIAVOLO", midLine: "Time erases your every action!",
            outroSpeaker: "GIORNO", outroLine: "Gold Experience Requiem. You will never reach the truth.",
            rewardPoints: 6, rewardXP: 380
        ),
        StageSpec(
            id: "part6", mode: .story, partLabel: "PART 6", chapter: "STONE OCEAN",
            location: "Cape Canaveral, Florida", quest: "DEFEAT ENRICO PUCCI",
            bossName: "PUCCI — MADE IN HEAVEN", bossHP: 2250, theme: .florida,
            introSpeaker: "JOLYNE", introLine: "I will stop Made in Heaven!",
            midSpeaker: "PUCCI", midLine: "The universe will reach its final form.",
            outroSpeaker: "JOLYNE", outroLine: "We decide our own destiny!",
            rewardPoints: 8, rewardXP: 460
        )
    ]

    static func stage(for mode: GameMode, storyID: String?, profile: PlayerProfile) -> StageSpec {
        switch mode {
        case .story:
            return storyStages.first { $0.id == storyID } ?? storyStages[2]

        case .raid:
            return StageSpec(
                id: "raid", mode: .raid, partLabel: "RAID", chapter: "HEAVEN ASCENDED",
                location: "The Singularity", quest: "RAID: BREAK THE HEAVEN PLAN",
                bossName: "DIO — HEAVEN ASCENDED", bossHP: 3200, theme: .void,
                introSpeaker: "JOTARO", introLine: "This DIO is stronger than anything we have faced.",
                midSpeaker: "DIO", midLine: "I have reached the heavens, JoJo!",
                outroSpeaker: "JOTARO", outroLine: "Your heaven ends here.",
                rewardPoints: 8, rewardXP: 500
            )

        case .duel:
            return StageSpec(
                id: "duel", mode: .duel, partLabel: "DUEL", chapter: "DUELS OF FATE",
                location: "Arena of Fate", quest: "DUEL: DEFEAT THE RIVAL MASTER",
                bossName: "RIVAL — STARDUST ACE", bossHP: 1550, theme: .void,
                introSpeaker: "RIVAL", introLine: "Your Stand is strong. Mine is stronger.",
                midSpeaker: "RIVAL", midLine: "No mercy in this duel!",
                outroSpeaker: "RIVAL", outroLine: "A worthy match. I yield.",
                rewardPoints: 5, rewardXP: 280
            )

        case .tower:
            let floor = max(1, profile.towerFloor)
            let names = ["DIO'S MANSION", "CAPE CANAVERAL", "TOWER OF GRAVITY", "TOWER OF FATE"]
            let title = names[(floor - 1) % names.count]
            return StageSpec(
                id: "tower-\(floor)", mode: .tower, partLabel: "TOWER FLOOR \(floor)", chapter: title,
                location: title, quest: "TOWER FLOOR \(floor): CLIMB HIGHER",
                bossName: "TOWER GUARDIAN F\(floor)", bossHP: 1000 + 380 * Double(floor - 1), theme: .void,
                introSpeaker: "GUARDIAN", introLine: "Floor \(floor). Only the strong climb higher.",
                midSpeaker: "GUARDIAN", midLine: "You will not pass this floor!",
                outroSpeaker: "GUARDIAN", outroLine: "Floor \(floor) cleared. The tower awaits.",
                rewardPoints: 3 + floor, rewardXP: 180 + 40 * floor
            )

        case .dungeon:
            let floor = max(1, profile.dungeonFloor)
            let names = ["ANOMALY — ROGUE STAND", "ANOMALY — MIRROR STAND", "ANOMALY — FEVER STAND"]
            let name = names[(floor - 1) % names.count]
            return StageSpec(
                id: "dungeon-\(floor)", mode: .dungeon, partLabel: "DUNGEON FLOOR \(floor)", chapter: "STAND ANOMALY",
                location: "Anomaly Rift", quest: "DUNGEON F\(floor): CLEAR THE ANOMALY",
                bossName: name, bossHP: 1200 + 300 * Double(floor - 1), theme: .void,
                introSpeaker: "NAVIGATOR", introLine: "A rogue Stand spawned in the rift. Finish it.",
                midSpeaker: name, midLine: "SKREEEE!",
                outroSpeaker: "NAVIGATOR", outroLine: "Anomaly cleared. Take the shards and go deeper.",
                rewardPoints: 6, rewardXP: 260
            )

        case .training:
            return StageSpec(
                id: "training", mode: .training, partLabel: "TRAINING", chapter: "ASBR LAB",
                location: "Training Stage", quest: "PRACTICE COMBOS",
                bossName: "TRAINING DUMMY", bossHP: CombatRules.maxHP, theme: .void,
                introSpeaker: "LAB", introLine: "Practice your combos. Toggle the dummy on the right.",
                midSpeaker: "LAB", midLine: "Keep the combo going!",
                outroSpeaker: "LAB", outroLine: "Training complete.",
                rewardPoints: 0, rewardXP: 0
            )
        }
    }
}

// MARK: - Stand Disk (skill tree)

struct DiskNode: Identifiable, Equatable {
    let id: String
    let title: String
    let summary: String
    let systemImage: String
    let maxRank: Int
}

enum StandDiskCatalog {
    static let nodes: [DiskNode] = [
        DiskNode(id: "ora_power", title: "ORA POWER", summary: "+6% all damage per rank.", systemImage: "bolt.fill", maxRank: 5),
        DiskNode(id: "spirit_flow", title: "SPIRIT FLOW", summary: "+8% SP gain per rank.", systemImage: "wind", maxRank: 5),
        DiskNode(id: "vitality", title: "VITALITY", summary: "+6% squad HP per rank.", systemImage: "heart.fill", maxRank: 5),
        DiskNode(id: "time_mastery", title: "TIME MASTERY", summary: "-5% skill and dodge cooldowns per rank.", systemImage: "hourglass", maxRank: 4),
        DiskNode(id: "clash_sense", title: "CLASH SENSE", summary: "+12% clash mash power and +15% clash damage per rank.", systemImage: "hands.sparkles.fill", maxRank: 3),
        DiskNode(id: "ripple", title: "RIPPLE TRAINING", summary: "+10% User Mode strike damage and +5% move speed per rank.", systemImage: "sun.max.fill", maxRank: 4)
    ]

    static func node(id: String) -> DiskNode? {
        nodes.first { $0.id == id }
    }

    /// Cost in Disk Points for the next rank (0-based current rank).
    static func cost(currentRank: Int) -> Int {
        currentRank + 1
    }
}

// MARK: - Settings and profile (saved to UserDefaults)

struct GameSettings: Codable, Equatable {
    var sensitivity: Double = 1.0
    var haptics: Bool = true
    var showFPS: Bool = true
}

struct PlayerProfile: Codable {
    var playerName: String = "JOTARO"
    var level: Int = 78
    var xp: Int = 240
    var diskPoints: Int = 5
    var diskRanks: [String: Int] = [:]
    var clearedStages: [String] = []
    var team: [Int] = [0, 1, 2]
    var towerFloor: Int = 1
    var dungeonFloor: Int = 1
    var settings: GameSettings = GameSettings()

    var xpFraction: Double {
        min(1.0, Double(xp) / Double(CombatRules.xpPerLevel))
    }

    var clearedSet: Set<String> {
        Set(clearedStages)
    }

    static let storageKey = "jojo_bizarre_destiny_profile_v1"

    static func load() -> PlayerProfile {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let profile = try? JSONDecoder().decode(PlayerProfile.self, from: data) else {
            return PlayerProfile()
        }
        return profile
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: PlayerProfile.storageKey)
        }
    }
}

// MARK: - Dialogue

struct DialogueLine: Equatable {
    let speaker: String
    let text: String
}
