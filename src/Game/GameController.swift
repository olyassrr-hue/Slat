import Foundation
import SwiftUI
import SceneKit
import QuartzCore
import simd

final class GameController: NSObject, ObservableObject {
    // MARK: - Catalogs & scene

    let roster: [SquadUnit] = SquadCatalog.units
    let scene: SCNScene
    private let field: Battlefield

    // MARK: - Navigation & profile

    @Published var screen: Screen = .menu
    @Published var phase: GamePhase = .title
    @Published var paused: Bool = false
    @Published var profile: PlayerProfile
    @Published var gamepadConnected: Bool = false
    @Published var settingsReturnScreen: Screen = .menu

    // MARK: - Battle state (HUD)

    @Published var stage: StageSpec
    @Published var mode: GameMode = .story
    @Published var teamIndices: [Int]
    @Published var activeSlot: Int = 0
    @Published var unitHP: [Double]
    @Published var unitMaxHP: [Double]
    @Published var sp: Double = 0
    @Published var standOn: Bool = true
    @Published var combo: Int = 0
    @Published var comboProgress: Double = 0
    @Published var bossName: String
    @Published var bossHP: Double
    @Published var bossMaxHP: Double
    @Published var bossPhase: Int = 1
    @Published var bossTelegraphRemaining: Double = 0
    @Published var bossTelegraphTotal: Double = 0
    @Published var bossTelegraphLabel: String = ""
    @Published var parryWindowOpen: Bool = false
    @Published var bossStatuses: [StatusEffect] = []
    @Published var timeStopLeft: Double = 0
    @Published var timeStopCooldownLeft: Double = 0
    @Published var queuedDamage: Double = 0
    @Published var ultimateLeft: Double = 0
    @Published var ultimateTotal: Double = 1
    @Published var ultimateTitle: String = ""
    @Published var synergyName: String = ""
    @Published var skillCooldownLeft: Double = 0
    @Published var dodgeCooldownLeft: Double = 0
    @Published var swapCooldownLeft: Double = 0
    @Published var armorOffLeft: Double = 0
    @Published var barrierLeft: Double = 0
    @Published var clash: ClashState = ClashState()
    @Published var oraHeld: Bool = false
    @Published var callouts: [SFXCallout] = []
    @Published var dialogue: DialogueLine? = nil
    @Published var hurtFlash: Double = 0
    @Published var impactFlash: Double = 0
    @Published var bannerTitle: String? = nil
    @Published var bannerSubtitle: String? = nil
    @Published var rewardLines: [String] = []

    // MARK: - Private battle state

    private var standState = StandRuntimeState()
    private var timeStopState = TimeStopState()
    private var ultimateFreezesTime = false
    private var ultimateTickAccum: Double = 0
    private var synergyApplied = false
    private var synergyUnit: SquadUnit? = nil

    private var playerPos = CombatRules.startPlayer
    private var bossPos = CombatRules.startBoss
    private var moveVector = SIMD2<Float>(0, 0)
    private var playerMoving: Float = 0
    private var dodgeTime: Double = 0
    private var dodgeDir = SIMD2<Float>(0, 1)
    private var rippleCooldownLeft: Double = 0
    private var barrierPos = SIMD3<Float>(0, 0, 0)
    private var regenAccum: Double = 0
    private var shootingStarPending = false

    private var clock: Double = 0
    private var bannerUntil: Double = 0
    private var dialogueUntil: Double = 0
    private var comboTimer: Double = 0
    private var parryCooldownLeft: Double = 0
    private var oraAccum: Double = 0
    private var punchCount: Int = 0
    private var skillCooldownTotal: Double = 6.0
    private var hitStopLeft: Double = 0

    private enum BossState: Equatable {
        case intro
        case approach
        case telegraph
        case strike
        case recover
        case staggered
        case clash
        case dead
    }

    private enum BossAttack: Equatable {
        case strike
        case clash
        case rush
        case knives
        case ultimate
    }

    private var bossState: BossState = .intro
    private var bossStateTime: Double = 0
    private var bossAttack: BossAttack = .strike
    private var bossTelegraphDuration: Double = 0
    private var menacingTimer: Double = 0

    private var frameTimer: Timer?
    private var lastFrameTime: CFTimeInterval = 0
    private var previousGamepad = GamepadSnapshot()
    private var gamepadMoveActive = false

    // MARK: - Derived values for the HUD and menus

    var teamUnits: [SquadUnit] {
        teamIndices.compactMap { roster.indices.contains($0) ? roster[$0] : nil }
    }

    var activeUnit: SquadUnit {
        let team = teamUnits
        guard !team.isEmpty else { return roster[0] }
        return team[min(max(activeSlot, 0), team.count - 1)]
    }

    var activeHP: Double {
        unitHP.indices.contains(activeSlot) ? unitHP[activeSlot] : 0
    }

    var activeMaxHP: Double {
        unitMaxHP.indices.contains(activeSlot) ? max(1, unitMaxHP[activeSlot]) : 1
    }

    var hpFraction: Double { max(0, min(1, activeHP / activeMaxHP)) }
    var spFraction: Double { max(0, min(1, sp / CombatRules.maxSP)) }
    var bossFraction: Double { bossMaxHP > 0 ? max(0, min(1, bossHP / bossMaxHP)) : 0 }

    /// Remaining layered armor bars (3 = full, 0 = defeated).
    var bossLayersRemaining: Int {
        let layerSize = bossMaxHP / Double(CombatRules.bossArmorLayers)
        guard layerSize > 0, bossHP > 0 else { return 0 }
        return min(CombatRules.bossArmorLayers, max(1, Int(ceil(bossHP / layerSize))))
    }

    var skillFraction: Double {
        skillCooldownTotal > 0 ? max(0, min(1, 1 - skillCooldownLeft / skillCooldownTotal)) : 1
    }

    var canSkill: Bool {
        phase == .fighting && !paused && ultimateLeft <= 0 && !clash.active && skillCooldownLeft <= 0 && standOn
    }

    var canTimeStop: Bool {
        phase == .fighting && !paused && ultimateLeft <= 0 && !clash.active
            && timeStopState.cooldownLeft <= 0 && timeStopState.activeLeft <= 0 && sp >= CombatRules.timeStopCost
    }

    var canUltimate: Bool {
        phase == .fighting && !paused && ultimateLeft <= 0 && !clash.active && sp >= CombatRules.ultimateCost
    }

    var canDodge: Bool {
        phase == .fighting && !paused && ultimateLeft <= 0 && !clash.active && dodgeCooldownLeft <= 0
    }

    var canParry: Bool {
        phase == .fighting && !paused && ultimateLeft <= 0 && !clash.active && parryCooldownLeft <= 0
    }

    var timeStopActive: Bool {
        timeStopLeft > 0 || (ultimateLeft > 0 && ultimateFreezesTime)
    }

    var timeStopDisplayRemaining: Double {
        if timeStopLeft > 0 { return timeStopLeft }
        if ultimateLeft > 0 && ultimateFreezesTime { return ultimateLeft }
        return 0
    }

    var timeStopDurationTotal: Double {
        timeStopLeft > 0 ? CombatRules.timeStopDuration : max(0.01, ultimateTotal)
    }

    var questText: String { stage.quest }
    var skillButtonTitle: String { activeUnit.kit.skillButtonTitle }
    var skillButtonCaption: String {
        if clash.active { return "-" }
        if skillCooldownLeft > 0 { return "\(Int(ceil(skillCooldownLeft)))" }
        switch activeUnit.kit {
        case .fencing: return armorOffLeft > 0 ? "ON" : (standOn ? "READY" : "STAND")
        default: return standOn ? "READY" : "STAND"
        }
    }
    var isBossOverHeaven: Bool {
        mode == .raid || mode == .duel || mode == .tower || mode == .dungeon
    }
    var barrierActive: Bool { barrierLeft > 0 }
    var pingMs: Int { 24 }
    var clashActive: Bool { clash.active }
    var isFighting: Bool { phase == .fighting && screen == .battle }

    // Stand Disk effects
    func diskRank(_ id: String) -> Int { profile.diskRanks[id] ?? 0 }
    private var damageMult: Double { 1 + 0.06 * Double(diskRank("ora_power")) }
    private var spGainMult: Double { 1 + 0.08 * Double(diskRank("spirit_flow")) }
    private var hpMult: Double { 1 + 0.06 * Double(diskRank("vitality")) }
    private var cooldownMult: Double { max(0.4, 1 - 0.05 * Double(diskRank("time_mastery"))) }
    private var clashPowerMult: Double { 1 + 0.12 * Double(diskRank("clash_sense")) }
    private var clashDamageMult: Double { 1 + 0.15 * Double(diskRank("clash_sense")) }
    private var rippleRank: Int { diskRank("ripple") }

    // MARK: - Lifecycle

    override init() {
        let loaded = PlayerProfile.load()
        let units = SquadCatalog.units
        let firstIndex = loaded.team.first ?? 0
        let field = Battlefield(unit: units[min(max(firstIndex, 0), units.count - 1)])
        let team = GameController.sanitizeTeam(loaded.team, roster: units)
        let teamUnits = team.map { units[$0] }
        let initialStage = StageCatalog.storyStages[2]

        self.field = field
        self.scene = field.scene
        self.profile = loaded
        self.teamIndices = team
        self.unitHP = teamUnits.map { $0.maxHP }
        self.unitMaxHP = teamUnits.map { $0.maxHP }
        self.stage = initialStage
        self.bossName = initialStage.bossName
        self.bossHP = initialStage.bossHP
        self.bossMaxHP = initialStage.bossHP

        super.init()

        field.applyStage(initialStage)
        field.resetActors(playerPos: CombatRules.startPlayer, bossPos: CombatRules.startBoss)
        field.setActorTargets(playerPos: CombatRules.startPlayer, bossPos: CombatRules.startBoss)

        Haptics.enabled = loaded.settings.haptics
        GamepadManager.shared.onConnectionChange = { [weak self] connected in
            self?.gamepadConnected = connected
        }
        GamepadManager.shared.start()
    }

    deinit {
        frameTimer?.invalidate()
    }

    static func sanitizeTeam(_ indices: [Int], roster: [SquadUnit]) -> [Int] {
        var result: [Int] = []
        for index in indices where roster.indices.contains(index) && !result.contains(index) {
            result.append(index)
            if result.count == CombatRules.maxTeamSize { break }
        }
        for fallback in SquadCatalog.defaultTeam where result.count < CombatRules.maxTeamSize {
            if !result.contains(fallback) {
                result.append(fallback)
            }
        }
        for index in roster.indices where result.count < CombatRules.maxTeamSize {
            if !result.contains(index) {
                result.append(index)
            }
        }
        return result
    }

    func startEngine() {
        guard frameTimer == nil else { return }
        lastFrameTime = CACurrentMediaTime()
        let timer = Timer(timeInterval: 1.0 / 60.0, target: self, selector: #selector(engineStep(_:)), userInfo: nil, repeats: true)
        RunLoop.main.add(timer, forMode: .common)
        frameTimer = timer
    }

    @objc private func engineStep(_ timer: Timer) {
        frameTick()
    }

    private func frameTick() {
        let now = CACurrentMediaTime()
        let dt = min(max(now - lastFrameTime, 0), 0.05)
        lastFrameTime = now
        tick(dt: dt)
    }

    // MARK: - Navigation & profile actions

    func goTo(_ target: Screen) {
        paused = false
        screen = target
    }

    func setPaused(_ value: Bool) {
        guard screen == .battle, phase == .fighting else { return }
        paused = value
        if value {
            oraHeld = false
            moveVector = .zero
            gamepadMoveActive = false
        }
    }

    func openSettings() {
        if screen == .battle {
            settingsReturnScreen = .battle
            paused = true
        } else {
            settingsReturnScreen = screen
        }
        screen = .settings
    }

    func closeSettings() {
        if settingsReturnScreen == .battle {
            screen = .battle
        } else {
            screen = settingsReturnScreen == .settings ? .menu : settingsReturnScreen
        }
    }

    func quitToMenu() {
        paused = false
        oraHeld = false
        moveVector = .zero
        gamepadMoveActive = false
        phase = .title
        screen = .menu
        clash.finish()
        cancelOngoingActions()
        bossStatuses = []
        queuedDamage = 0
        dialogue = nil
        bannerTitle = nil
        bannerSubtitle = nil
        rewardLines = []
        timeStopLeft = 0
        timeStopCooldownLeft = 0
        skillCooldownLeft = 0
        dodgeCooldownLeft = 0
        dodgeTime = 0
        rippleCooldownLeft = 0
        hitStopLeft = 0
        parryWindowOpen = false
        armorOffLeft = 0
        barrierLeft = 0
        regenAccum = 0
        shootingStarPending = false
        field.clearBarrierZones()
        field.setCameraMode(.normal)
        Haptics.stopRumble()

        let idleStage = StageCatalog.storyStages[2]
        stage = idleStage
        mode = .story
        bossName = idleStage.bossName
        bossHP = idleStage.bossHP
        bossMaxHP = idleStage.bossHP
        bossPhase = 1
        bossTelegraphTotal = 0
        bossTelegraphRemaining = 0
        bossTelegraphLabel = ""

        teamIndices = GameController.sanitizeTeam(teamIndices, roster: roster)
        let team = teamUnits
        unitMaxHP = team.map { $0.maxHP * hpMult }
        unitHP = unitMaxHP
        activeSlot = 0

        field.applyStage(idleStage)
        field.applyUnit(team[0])
        field.setPlayerStandGlow(1)
        field.setDrama(0)
        field.setTimeStop(false)
        field.resetActors(playerPos: CombatRules.startPlayer, bossPos: CombatRules.startBoss)
        field.setActorTargets(playerPos: CombatRules.startPlayer, bossPos: CombatRules.startBoss)
    }

    func setTeam(_ indices: [Int]) {
        let sanitized = GameController.sanitizeTeam(indices, roster: roster)
        teamIndices = sanitized
        profile.team = sanitized
        saveProfile()
        if phase != .fighting {
            let team = teamUnits
            unitMaxHP = team.map { $0.maxHP * hpMult }
            unitHP = unitMaxHP
            activeSlot = 0
            field.applyUnit(team[0])
        }
    }

    func buyDiskNode(_ node: DiskNode) {
        let current = diskRank(node.id)
        guard current < node.maxRank else { return }
        let cost = StandDiskCatalog.cost(currentRank: current)
        guard profile.diskPoints >= cost else { return }
        profile.diskPoints -= cost
        profile.diskRanks[node.id] = current + 1
        saveProfile()
        Haptics.success()
    }

    func setSensitivity(_ value: Double) {
        profile.settings.sensitivity = min(2.0, max(0.4, value))
        saveProfile()
    }

    func setHaptics(_ on: Bool) {
        profile.settings.haptics = on
        Haptics.enabled = on
        saveProfile()
    }

    func setShowFPS(_ on: Bool) {
        profile.settings.showFPS = on
        saveProfile()
    }

    private func saveProfile() {
        profile.save()
    }

    // MARK: - Battle start / retry

    func startMode(_ mode: GameMode) {
        startBattle(mode: mode, storyID: nil)
    }

    func startBattle(mode: GameMode, storyID: String? = nil) {
        self.mode = mode
        let spec = StageCatalog.stage(for: mode, storyID: storyID, profile: profile)
        stage = spec
        bossName = spec.bossName
        bossMaxHP = spec.bossHP
        bossHP = spec.bossHP
        bossPhase = 1
        bossStatuses = []
        queuedDamage = 0
        rewardLines = []
        clash.finish()

        teamIndices = GameController.sanitizeTeam(teamIndices, roster: roster)
        let team = teamUnits
        unitMaxHP = team.map { $0.maxHP * hpMult }
        unitHP = unitMaxHP
        activeSlot = 0
        sp = 0
        standOn = true
        standState = StandRuntimeState()
        combo = 0
        comboTimer = 0
        comboProgress = 0
        timeStopState = TimeStopState()
        timeStopLeft = 0
        timeStopCooldownLeft = 0
        ultimateLeft = 0
        ultimateTotal = 1
        ultimateTitle = ""
        ultimateFreezesTime = false
        ultimateTickAccum = 0
        synergyName = ""
        synergyUnit = nil
        synergyApplied = false
        skillCooldownLeft = 0
        skillCooldownTotal = team[0].skillCooldown * cooldownMult
        dodgeCooldownLeft = 0
        swapCooldownLeft = 0
        rippleCooldownLeft = 0
        armorOffLeft = 0
        barrierLeft = 0
        barrierPos = .zero
        regenAccum = 0
        shootingStarPending = false
        field.clearBarrierZones()
        field.setCameraMode(.normal)
        Haptics.stopRumble()
        dodgeTime = 0
        oraHeld = false
        oraAccum = 0
        punchCount = 0
        parryCooldownLeft = 0
        hitStopLeft = 0
        hurtFlash = 0
        impactFlash = 0.6
        playerPos = CombatRules.startPlayer
        bossPos = CombatRules.startBoss
        moveVector = .zero
        playerMoving = 0
        gamepadMoveActive = false
        parryWindowOpen = false
        bossTelegraphRemaining = 0
        bossTelegraphTotal = 0
        bossTelegraphLabel = ""
        bossAttack = .strike
        menacingTimer = 0
        dialogue = nil
        callouts.removeAll()
        paused = false
        screen = .battle
        setBossState(.intro)

        field.applyStage(spec)
        field.applyUnit(team[0])
        field.setPlayerStandGlow(1)
        field.setTimeStop(false)
        field.setDrama(0)
        field.resetActors(playerPos: playerPos, bossPos: bossPos)

        phase = .fighting
        showBanner("READY?", subtitle: spec.partLabel + " · " + spec.location.uppercased(), duration: 1.6)
        say(spec.introSpeaker, spec.introLine, duration: 3.4)
        pushCallout(text: "ゴゴゴゴ", style: .menacing, large: false)
        Haptics.prepare()
    }

    func retryBattle() {
        let storyID = stage.mode == .story ? stage.id : nil
        startBattle(mode: mode, storyID: storyID)
    }

    // MARK: - Player commands

    func setMove(_ vector: SIMD2<Float>) {
        moveVector = vector
    }

    /// Main ORA button: hold to barrage in Stand Mode, tap for a Ripple palm strike in User Mode.
    /// During a clash QTE every press counts as a mash.
    func oraPressed() {
        guard phase == .fighting, !paused, ultimateLeft <= 0 else { return }
        if clash.active {
            clashMash()
            return
        }
        if !standOn {
            rippleStrike()
            return
        }
        if !oraHeld {
            oraHeld = true
            oraAccum = 0
        }
    }

    func oraReleased() {
        oraHeld = false
        oraAccum = 0
    }

    /// STAND toggle. During a boss wind-up it becomes the parry input.
    func tapStand() {
        guard phase == .fighting, !paused, ultimateLeft <= 0 else { return }
        if clash.active {
            clashMash()
            return
        }
        if bossState == .telegraph {
            attemptParry()
            return
        }
        standOn.toggle()
        standState.isOn = standOn
        pushCallout(text: standOn ? activeUnit.standName : "USER MODE", style: .menacing, large: false)
        field.spawnSpark(at: field.playerHeadPosition(), color: standOn ? activeUnit.auraColor : UIColor.lightGray, bossHit: false)
        Haptics.tap()
    }

    /// HEAVY CLASH skill button: parry when the boss winds up, mash when a clash QTE is running.
    func attemptClashInput() {
        guard phase == .fighting, !paused, ultimateLeft <= 0 else { return }
        if clash.active {
            clashMash()
            return
        }
        if bossState == .telegraph {
            attemptParry()
            return
        }
        pushCallout(text: "NO WIND-UP", style: .hit, large: false)
    }

    func clashMash() {
        guard clash.active, phase == .fighting else { return }
        clash.mash(power: CombatRules.clashMashPower * clashPowerMult)
        Haptics.tap()
        if clash.advantage >= 1.0 {
            winClash()
        }
    }

    func dodge() {
        guard phase == .fighting, !paused, ultimateLeft <= 0, !clash.active, dodgeCooldownLeft <= 0 else { return }
        let input = moveVector
        var dir: SIMD2<Float>
        if simd_length(input) > 0.2 {
            let m = input / simd_length(input)
            dir = m
        } else {
            let away = playerPos - bossPos
            let d = simd_length(away)
            if d > 0.001 {
                let n = simd_normalize(away)
                dir = SIMD2<Float>(n.x, n.z)
            } else {
                dir = SIMD2<Float>(0, 1)
            }
        }
        dodgeDir = dir
        dodgeCooldownLeft = CombatRules.dodgeCooldown * cooldownMult
        oraHeld = false
        oraAccum = 0
        if activeUnit.kit == .fencing {
            // Polnareff: Shooting Star dash covers more ground and cuts through the target.
            dodgeTime = CombatRules.dodgeDuration * 1.75
            shootingStarPending = true
            pushCallout(text: "SHOOTING STAR!", style: .ora, large: false)
            field.spawnSlash(at: field.playerHeadPosition() + SCNVector3(0, -0.35, 0), color: activeUnit.auraColor)
        } else {
            dodgeTime = CombatRules.dodgeDuration
            shootingStarPending = false
            pushCallout(text: "DODGE", style: .menacing, large: false)
        }
        field.spawnSpark(at: field.playerHeadPosition(), color: activeUnit.auraColor, bossHit: false)
        Haptics.tap()
    }

    func useStandRush() {
        guard phase == .fighting, !paused, ultimateLeft <= 0, !clash.active, skillCooldownLeft <= 0 else { return }
        guard standOn else {
            pushCallout(text: "STAND ON TO RUSH", style: .hit, large: false)
            return
        }
        let unit = activeUnit
        skillCooldownTotal = unit.skillCooldown * cooldownMult
        skillCooldownLeft = skillCooldownTotal

        switch unit.kit {
        case .ora:
            starFingerRush(unit: unit)
        case .fencing:
            armorOffToggle(unit: unit)
        case .emerald:
            emeraldSplash(unit: unit)
        case .knives:
            knifeVolley(unit: unit)
        case .overwrite:
            realityOverwrite(unit: unit)
        case .ripple:
            standardRush(unit: unit)
        }
    }

    private func skillDamage(unit: SquadUnit) -> Double {
        var dmg = unit.skillDamage * damageMult
        if timeStopState.bossFrozen { dmg *= CombatRules.timeStopDamageMultiplier }
        if bossState == .staggered { dmg *= CombatRules.staggerDamageMultiplier }
        return dmg
    }

    private func applyRushExtras(unit: SquadUnit) {
        if let status = unit.trait.status {
            applyStatus(status, duration: status.duration + 1.0)
        }
        if unit.trait == .restore {
            healActive(0.12)
        }
    }

    private func standardRush(unit: SquadUnit) {
        let toBoss = bossPos - playerPos
        let dist = simd_length(toBoss)
        if dist > CombatRules.oraEngageRange {
            let dir = simd_normalize(toBoss)
            playerPos = clampArena(playerPos + dir * min(dist - CombatRules.oraEngageRange, 1.4))
        }
        let dmg = skillDamage(unit: unit)
        for i in 0..<3 {
            let left = i % 2 == 0
            field.player.triggerPunch(left: left)
            field.spawnSpark(at: field.fistImpactPoint(left: left), color: unit.auraColor, bossHit: true)
        }
        field.spawnSlash(at: field.bossHeadPosition() + SCNVector3(0, -0.35, 0), color: unit.auraColor)
        field.boss.flinch()
        impactFlash = max(impactFlash, 0.35)
        field.shake(0.3)
        hitStopLeft = max(hitStopLeft, 0.05)
        field.spawnDecal(text: unit.skillCry, at: field.bossHeadPosition() + SCNVector3(0, 0.45, 0.25), color: unit.auraColor, width: 1.9)
        pushCallout(text: unit.skillName, style: .menacing, large: false)
        Haptics.finisher()
        applyRushExtras(unit: unit)
        damageBoss(dmg)
        if phase == .fighting {
            registerComboHit()
            addSP(8 * spGainMult)
        }
    }

    private func starFingerRush(unit: SquadUnit) {
        let toBoss = bossPos - playerPos
        let dist = simd_length(toBoss)
        let dir = dist > 0.001 ? simd_normalize(toBoss) : SIMD3<Float>(0, 0, -1)
        if dist > CombatRules.starFingerRange {
            playerPos = clampArena(playerPos + dir * min(dist - CombatRules.starFingerRange, 1.6))
        }
        let dmg = skillDamage(unit: unit) * CombatRules.starFingerDamageMultiplier
        field.player.triggerPunch(left: true)
        let hand = field.playerHeadPosition() + SCNVector3(0, -0.55, 0)
        field.spawnSlash(at: field.bossHeadPosition() + SCNVector3(0, -0.35, 0), color: unit.auraColor, angle: 1.1)
        field.spawnBurst(at: hand, color: unit.auraColor, bossHit: false)
        field.spawnSpark(at: field.bossHeadPosition() + SCNVector3(0, -0.4, 0), color: unit.auraColor, bossHit: true)
        field.spawnDecal(text: "STAR FINGER", at: field.bossHeadPosition() + SCNVector3(0, 0.5, 0.3), color: unit.auraColor, width: 2.1, hold: 0.35)
        pushCallout(text: "STAR FINGER!", style: .ora, large: false)
        if bossState != .staggered { field.boss.flinch() }
        impactFlash = max(impactFlash, 0.4)
        field.shake(0.35)
        hitStopLeft = max(hitStopLeft, 0.06)
        Haptics.finisher()
        if timeStopState.activeLeft > 0 {
            queuedDamage += dmg
        } else {
            damageBoss(dmg)
        }
        if phase == .fighting {
            registerComboHit()
            addSP(8 * spGainMult)
        }
    }

    private func armorOffToggle(unit: SquadUnit) {
        if armorOffLeft > 0 {
            armorOffLeft = 0
            pushCallout(text: "ARMOR ON", style: .menacing, large: false)
            skillCooldownLeft = 1.0
        } else {
            armorOffLeft = CombatRules.armorOffDuration
            pushCallout(text: "ARMOR OFF!", style: .ora, large: false)
            field.spawnDecal(text: "ARMOR OFF", at: field.playerHeadPosition() + SCNVector3(0, 0.5, 0.2), color: unit.auraColor, width: 1.9, hold: 0.25)
            field.spawnBurst(at: field.playerHeadPosition(), color: unit.auraColor, bossHit: false)
            impactFlash = max(impactFlash, 0.25)
            skillCooldownLeft = CombatRules.armorOffDuration
            skillCooldownTotal = max(1.0, CombatRules.armorOffDuration)
            Haptics.tap()
        }
    }

    private func emeraldSplash(unit: SquadUnit) {
        let dmg = skillDamage(unit: unit)
        let target = bossPos
        let green = UIColor(red: 0.25, green: 0.95, blue: 0.6, alpha: 1)
        let total = 5
        for i in 0..<total {
            let spread = SIMD3<Float>(Float.random(in: -0.18...0.18), 0, Float.random(in: -0.12...0.12))
            let delay = Double(i) * 0.045
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let self = self, self.phase == .fighting else { return }
                self.field.spawnProjectile(from: self.playerPos, to: target + spread, color: green, duration: 0.18) {
                    self.field.spawnSpark(at: SCNVector3(target.x + spread.x, 1.3, target.z + spread.z), color: green, bossHit: true)
                }
            }
        }
        let mid = (playerPos + bossPos) * 0.5
        barrierPos = mid
        barrierLeft = CombatRules.emeraldBarrierDuration
        field.clearBarrierZones()
        field.spawnBarrierZone(at: mid, color: green)
        field.player.triggerPunch(left: true)
        field.boss.flinch()
        impactFlash = max(impactFlash, 0.3)
        field.shake(0.25)
        field.spawnDecal(text: "エメラルドスプラッシュ", at: field.bossHeadPosition() + SCNVector3(0, 0.45, 0.3), color: green, width: 2.4, hold: 0.35)
        pushCallout(text: "EMERALD SPLASH!", style: .status, large: false)
        Haptics.hit()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) { [weak self] in
            guard let self = self, self.phase == .fighting else { return }
            if self.timeStopState.activeLeft > 0 {
                self.queuedDamage += dmg
            } else {
                self.damageBoss(dmg)
                if self.phase == .fighting {
                    self.applyStatus(.emerald, duration: CombatRules.tagStatusDuration + 2.0)
                }
            }
            if self.phase == .fighting {
                self.registerComboHit()
                self.addSP(8 * self.spGainMult)
            }
        }
    }

    private func knifeVolley(unit: SquadUnit) {
        let dmg = skillDamage(unit: unit)
        let gold = UIColor(red: 1.0, green: 0.85, blue: 0.4, alpha: 1)
        let total = CombatRules.knifeVolleyHits
        for i in 0..<total {
            let spread = SIMD3<Float>(Float.random(in: -0.16...0.16), 0, Float.random(in: -0.1...0.1))
            let delay = Double(i) * 0.05
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let self = self, self.phase == .fighting else { return }
                let target = self.bossPos + spread
                self.field.spawnProjectile(from: self.playerPos, to: target, color: UIColor(red: 1.0, green: 0.92, blue: 0.6, alpha: 1), duration: 0.16) {
                    self.field.spawnSpark(at: SCNVector3(target.x, 1.3, target.z), color: gold, bossHit: false)
                }
            }
        }
        field.player.triggerPunch(left: false)
        if bossState != .staggered { field.boss.flinch() }
        field.spawnDecal(text: "無駄無駄無駄!", at: field.bossHeadPosition() + SCNVector3(0, 0.5, 0.3), color: gold, width: 2.4, hold: 0.35)
        pushCallout(text: "KNIFE VOLLEY!", style: .muda, large: false)
        impactFlash = max(impactFlash, 0.25)
        field.shake(0.22)
        Haptics.hit()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            guard let self = self, self.phase == .fighting else { return }
            if self.timeStopState.activeLeft > 0 {
                self.queuedDamage += dmg
            } else {
                self.damageBoss(dmg)
            }
            if self.phase == .fighting {
                self.registerComboHit()
                self.addSP(8 * self.spGainMult)
            }
        }
    }

    private func realityOverwrite(unit: SquadUnit) {
        let toBoss = bossPos - playerPos
        let dist = simd_length(toBoss)
        if dist > CombatRules.oraEngageRange + 0.3 {
            let dir = simd_normalize(toBoss)
            playerPos = clampArena(playerPos + dir * min(dist - CombatRules.oraEngageRange, 1.2))
        }
        let dmg = skillDamage(unit: unit) * CombatRules.overwriteDamageMultiplier
        let gold = UIColor(red: 1.0, green: 0.82, blue: 0.25, alpha: 1)
        for i in 0..<3 {
            field.player.triggerPunch(left: i % 2 == 0)
        }
        field.spawnLightning(at: field.bossHeadPosition() + SCNVector3(0, 0.2, 0), color: gold)
        field.spawnBurst(at: field.bossHeadPosition(), color: gold, bossHit: true)
        field.spawnDecal(text: "無駄無駄無駄!", at: field.bossHeadPosition() + SCNVector3(0, 0.6, 0.3), color: gold, width: 2.6, hold: 0.4)
        pushCallout(text: "REALITY OVERWRITE!", style: .ultimate, large: false)
        field.boss.flinch()
        impactFlash = max(impactFlash, 0.55)
        field.shake(0.5)
        hitStopLeft = max(hitStopLeft, 0.07)
        Haptics.finisher()
        if timeStopState.activeLeft > 0 {
            queuedDamage += dmg
        } else {
            damageBoss(dmg)
        }
        if phase == .fighting {
            applyStatus(.weight, duration: 3.0)
            registerComboHit()
            addSP(10 * spGainMult)
        }
    }

    func triggerTimeStop() {
        guard phase == .fighting, !paused, ultimateLeft <= 0, !clash.active,
              timeStopState.cooldownLeft <= 0,
              timeStopState.activeLeft <= 0,
              sp >= CombatRules.timeStopCost else { return }
        sp -= CombatRules.timeStopCost
        timeStopState.activeLeft = CombatRules.timeStopDuration
        timeStopState.cooldownLeft = CombatRules.timeStopDuration + CombatRules.timeStopCooldown
        timeStopLeft = timeStopState.activeLeft
        timeStopCooldownLeft = timeStopState.cooldownLeft
        impactFlash = 0.85
        field.shake(0.4)
        field.setDrama(0.7)
        field.setTimeStop(true)
        field.setCameraMode(.timeStop)
        Haptics.startRumble(intensity: 0.6, duration: CombatRules.timeStopDuration)
        let head = field.bossHeadPosition()
        let ice = UIColor(red: 0.55, green: 0.8, blue: 1.0, alpha: 1)
        field.spawnDecal(text: "TIME STOP", at: head + SCNVector3(0, 0.55, 0), color: ice, width: 2.6)
        field.spawnDecal(text: "THE WORLD", at: head + SCNVector3(0, -0.1, 0.3), color: UIColor(red: 0.8, green: 0.9, blue: 1.0, alpha: 1), width: 2.2, hold: 0.5)
        pushCallout(text: "TIME STOP!", style: .timeStop, large: true)
        Haptics.clash()
    }

    func triggerUltimate() {
        guard phase == .fighting, !paused, ultimateLeft <= 0, !clash.active, sp >= CombatRules.ultimateCost else { return }
        let unit = activeUnit
        sp = 0
        ultimateLeft = unit.ultimateDuration
        ultimateTotal = unit.ultimateDuration
        ultimateTitle = unit.ultimateName
        ultimateFreezesTime = unit.freezesTime
        ultimateTickAccum = 0
        oraHeld = false
        oraAccum = 0
        timeStopState.ultimateFreezeLeft = unit.freezesTime ? unit.ultimateDuration : 0

        // Stand Synergy: the next living teammate adds an assist.
        let synergy = nextAliveUnit(excluding: activeSlot)
        synergyUnit = synergy
        synergyName = synergy?.name ?? ""
        synergyApplied = synergy != nil
        if let ally = synergy, let status = ally.trait.status {
            applyStatus(status, duration: status.duration + 1.0)
        }
        if unit.trait == .restore {
            for i in unitHP.indices where unitHP[i] > 0 {
                unitHP[i] = min(unitMaxHP[i], unitHP[i] + unitMaxHP[i] * 0.25)
            }
            pushCallout(text: "RESTORE!", style: .status, large: false)
        }

        // A cinematic finisher cancels the current boss wind-up.
        bossTelegraphRemaining = 0
        bossTelegraphTotal = 0
        bossTelegraphLabel = ""
        parryWindowOpen = false
        setBossState(.recover)

        impactFlash = 1.0
        field.shake(0.55)
        field.setDrama(1)
        field.setCameraMode(.ultimate)
        Haptics.startRumble(intensity: 0.8, duration: unit.ultimateDuration)
        field.shatterBreakable()
        refreshTimeStopVisual()

        pushCallout(text: unit.ultimateCry, style: .ultimate, large: true)
        let head = field.bossHeadPosition()
        field.spawnDecal(text: unit.ultimateName, at: head + SCNVector3(0, 0.8, 0.2), color: unit.auraColor, width: 3.1, hold: 0.6)
        if unit.freezesTime {
            let ice = UIColor(red: 0.55, green: 0.8, blue: 1.0, alpha: 1)
            field.spawnDecal(text: "TIME STOP", at: SCNVector3(0, 2.6, 0.2), color: ice, width: 2.4, hold: 0.4)
            pushCallout(text: "TIME STOP!", style: .timeStop, large: false)
        }
        if let ally = synergy {
            pushCallout(text: "SYNERGY: \(ally.name)", style: .menacing, large: false)
        }
        Haptics.clash()
    }

    func swapSlot(_ slot: Int) {
        guard phase == .fighting, !paused else { return }
        performSwap(to: slot, forced: false, withAssist: ultimateLeft <= 0 && !clash.active)
    }

    func swapNext() {
        guard phase == .fighting, !paused, ultimateLeft <= 0, !clash.active else { return }
        let count = teamUnits.count
        guard count > 1 else { return }
        for offset in 1..<count {
            let candidate = (activeSlot + offset) % count
            if unitHP.indices.contains(candidate), unitHP[candidate] > 0 {
                performSwap(to: candidate, forced: false, withAssist: true)
                return
            }
        }
    }

    // MARK: - Frame update

    private func tick(dt: Double) {
        clock += dt
        hurtFlash = max(0, hurtFlash - dt * 2.4)
        impactFlash = max(0, impactFlash - dt * 4.2)
        if bannerTitle != nil && clock >= bannerUntil {
            bannerTitle = nil
            bannerSubtitle = nil
        }
        if dialogue != nil && clock >= dialogueUntil {
            dialogue = nil
        }

        let manifestation = standState.tick(dt: dt, isOn: standOn)
        field.setPlayerStandGlow(Float(manifestation))

        pollGamepad()

        if hitStopLeft > 0 {
            // Impact hit-stop: freeze the fight for a few frames.
            hitStopLeft = max(0, hitStopLeft - dt)
            return
        }

        switch phase {
        case .title:
            field.setTimeStop(false)
            field.tick(dt: dt, playerMoving: 0, playerBarraging: false, bossFrozen: false)
        case .victory, .defeat:
            field.setTimeStop(false)
            field.setDrama(0)
            field.setCameraMode(phase == .victory ? .victory : .normal)
            field.tick(dt: dt, playerMoving: 0, playerBarraging: false, bossFrozen: phase == .victory)
        case .fighting:
            if screen == .battle && paused {
                field.tick(dt: 0, playerMoving: 0, playerBarraging: false, bossFrozen: true)
            } else {
                updateBattle(dt: dt)
            }
        }
    }

    private func pollGamepad() {
        guard let pad = GamepadManager.shared.read() else {
            if gamepadMoveActive {
                gamepadMoveActive = false
                if screen == .battle && phase == .fighting {
                    moveVector = .zero
                }
            }
            previousGamepad = GamepadSnapshot()
            return
        }
        let previous = previousGamepad
        previousGamepad = pad
        guard screen == .battle else { return }

        if pad.pausePressed && !previous.pausePressed && phase == .fighting {
            setPaused(!paused)
            return
        }
        guard paused == false, phase == .fighting else { return }

        let magnitude = sqrt(pad.moveX * pad.moveX + pad.moveY * pad.moveY)
        if magnitude > 0.2 {
            gamepadMoveActive = true
            moveVector = SIMD2<Float>(pad.moveX, -pad.moveY)
        } else if gamepadMoveActive {
            gamepadMoveActive = false
            moveVector = .zero
        }
        if pad.attackHeld && !previous.attackHeld { oraPressed() }
        if !pad.attackHeld && previous.attackHeld { oraReleased() }
        if pad.dodgePressed && !previous.dodgePressed { dodge() }
        if pad.standPressed && !previous.standPressed { tapStand() }
        if pad.skillPressed && !previous.skillPressed { useStandRush() }
        if pad.timeStopPressed && !previous.timeStopPressed { triggerTimeStop() }
        if pad.ultimatePressed && !previous.ultimatePressed { triggerUltimate() }
    }

    private func updateBattle(dt: Double) {
        parryCooldownLeft = max(0, parryCooldownLeft - dt)
        swapCooldownLeft = max(0, swapCooldownLeft - dt)
        dodgeCooldownLeft = max(0, dodgeCooldownLeft - dt)
        skillCooldownLeft = max(0, skillCooldownLeft - dt)
        rippleCooldownLeft = max(0, rippleCooldownLeft - dt)
        armorOffLeft = max(0, armorOffLeft - dt)
        if barrierLeft > 0 {
            barrierLeft = max(0, barrierLeft - dt)
            if barrierLeft == 0 { field.clearBarrierZones() }
        }
        // DIO regeneration: heals slowly while he stands.
        if activeUnit.kit == .knives, phase == .fighting, unitHP.indices.contains(activeSlot),
           unitHP[activeSlot] > 0, unitHP[activeSlot] < unitMaxHP[activeSlot] {
            regenAccum += dt * CombatRules.dioRegenPerSecond
            if regenAccum >= 1.0 {
                regenAccum = 0
                healActive(1.0 / max(1, unitMaxHP[activeSlot]))
            }
        }

        // Time stop timers
        timeStopState.cooldownLeft = max(0, timeStopState.cooldownLeft - dt)
        if timeStopState.activeLeft > 0 {
            timeStopState.activeLeft = max(0, timeStopState.activeLeft - dt)
            if timeStopState.activeLeft == 0 {
                finishTimeStopFreeze()
            }
        }
        if ultimateLeft > 0 {
            timeStopState.ultimateFreezeLeft = max(0, timeStopState.ultimateFreezeLeft - dt)
        }
        timeStopLeft = timeStopState.activeLeft
        timeStopCooldownLeft = timeStopState.cooldownLeft
        let timeStopped = timeStopState.bossFrozen

        // Clash QTE: the tug-of-war runs on its own clock and freezes everything else.
        if clash.active {
            clash.tick(dt: dt, bossPull: CombatRules.clashBossPull + 0.015 * Double(max(0, bossPhase - 1)))
            syncParryHint()
            field.setCameraMode(.clash)
            field.setActorTargets(playerPos: playerPos, bossPos: bossPos)
            field.tick(dt: dt, playerMoving: 0, playerBarraging: false, bossFrozen: false)
            if clash.active {
                if clash.advantage <= 0.0 {
                    loseClash()
                } else if clash.timeLeft <= 0 {
                    if clash.advantage >= CombatRules.clashTimeoutWinAdvantage {
                        winClash()
                    } else {
                        loseClash()
                    }
                }
            }
            return
        }

        updateStatuses(dt: dt)

        // Combo window. Paused while the world is frozen.
        if comboTimer > 0 && !timeStopped && ultimateLeft <= 0 {
            comboTimer = max(0, comboTimer - dt)
            if comboTimer == 0 { combo = 0 }
        }
        comboProgress = comboTimer / CombatRules.comboWindow

        playerMoving = 0
        if ultimateLeft > 0 {
            updateUltimate(dt: dt)
        } else if phase == .fighting {
            updatePlayer(dt: dt)
            if phase == .fighting {
                updateBoss(dt: dt, timeStopped: timeStopped)
            }
        }

        if phase == .fighting {
            // Never let the two fighters overlap.
            let offset = playerPos - bossPos
            let dist = simd_length(offset)
            if dist < 1.05 && dist > 0.0001 {
                let push = simd_normalize(offset) * ((1.05 - dist) * 0.5)
                playerPos += push
                bossPos -= push
            }
            playerPos = clampArena(playerPos)
            bossPos = clampArena(bossPos)
            syncParryHint()
        } else {
            parryWindowOpen = false
            oraHeld = false
            clash.finish()
        }

        let bossFrozenForVisuals = timeStopped || (ultimateLeft > 0 && ultimateFreezesTime)
        field.setActorTargets(playerPos: playerPos, bossPos: bossPos)
        refreshTimeStopVisual()
        field.setDrama(ultimateLeft > 0 ? 1 : 0)
        updateCameraMode(timeStopped: bossFrozenForVisuals)
        field.tick(dt: dt, playerMoving: playerMoving, playerBarraging: oraHeld && ultimateLeft <= 0, bossFrozen: bossFrozenForVisuals)
    }

    private func updateCameraMode(timeStopped: Bool) {
        if ultimateLeft > 0 {
            field.setCameraMode(.ultimate)
        } else if clash.active {
            field.setCameraMode(.clash)
        } else if timeStopped {
            field.setCameraMode(.timeStop)
        } else {
            field.setCameraMode(.normal)
        }
    }

    private func refreshTimeStopVisual() {
        field.setTimeStop(timeStopState.isVisualActive)
    }

    private func syncParryHint() {
        let remaining = max(0, bossTelegraphDuration - bossStateTime)
        let windowOpen = phase == .fighting
            && bossState == .telegraph
            && standOn
            && parryCooldownLeft <= 0
            && remaining <= CombatRules.parryWindow
            && simd_distance(playerPos, bossPos) <= CombatRules.parryRange
        if windowOpen != parryWindowOpen {
            parryWindowOpen = windowOpen
        }
    }

    // MARK: - Player update

    private func updatePlayer(dt: Double) {
        var kitSpeed = 1.0
        if armorOffLeft > 0 && activeUnit.kit == .fencing {
            kitSpeed = CombatRules.armorOffSpeedMultiplier
        }
        let speed = Float(activeUnit.moveSpeed * standState.speedMultiplier * kitSpeed * (1 + 0.05 * Double(rippleRank)))

        // Dodge dash (brief invulnerability). Polnareff's dash becomes the Shooting Star strike.
        if dodgeTime > 0 {
            dodgeTime = max(0, dodgeTime - dt)
            let dashSpeed = activeUnit.kit == .fencing ? CombatRules.dodgeSpeed * 1.35 : CombatRules.dodgeSpeed
            playerPos.x += dodgeDir.x * dashSpeed * Float(dt)
            playerPos.z += dodgeDir.y * dashSpeed * Float(dt)
            playerPos = clampArena(playerPos)
            playerMoving = 1
            if dodgeTime == 0 && shootingStarPending {
                shootingStarPending = false
                if simd_distance(playerPos, bossPos) <= 2.2 && phase == .fighting {
                    let unit = activeUnit
                    let dmg = unit.skillDamage * 0.65 * damageMult
                    field.spawnSlash(at: field.bossHeadPosition() + SCNVector3(0, -0.3, 0), color: unit.auraColor, angle: 0.6)
                    field.spawnDecal(text: "ズキュゥゥゥン", at: field.bossHeadPosition() + SCNVector3(0, 0.4, 0.25), color: unit.auraColor, width: 1.8, hold: 0.2)
                    if bossState != .staggered { field.boss.flinch() }
                    hitStopLeft = max(hitStopLeft, 0.035)
                    Haptics.finisher()
                    damageBoss(dmg)
                }
            }
            return
        }

        if !oraHeld {
            let input = moveVector
            let inputLength = simd_length(input)
            let magnitude = min(inputLength, 1)
            if magnitude > 0.1 {
                let dir = input / max(inputLength, 0.0001)
                playerPos.x += dir.x * speed * Float(dt) * magnitude
                playerPos.z += dir.y * speed * Float(dt) * magnitude
                playerMoving = magnitude
            }
            playerPos = clampArena(playerPos)
            oraAccum = 0
            return
        }

        // ORA barrage: dash toward the boss, then punch while the button is held.
        let toBoss = bossPos - playerPos
        let dist = simd_length(toBoss)
        if dist > CombatRules.oraEngageRange {
            let dir = simd_normalize(toBoss)
            let step = min(dist - CombatRules.oraEngageRange, CombatRules.oraDashSpeed * Float(dt))
            playerPos += dir * step
            playerPos = clampArena(playerPos)
            playerMoving = 1
            oraAccum = 0
            return
        }

        oraAccum = min(oraAccum + dt, CombatRules.oraTick * 3)
        while oraAccum >= CombatRules.oraTick {
            oraAccum -= CombatRules.oraTick
            performOraPunch()
            if phase != .fighting { break }
        }
    }

    private func rippleStrike() {
        guard phase == .fighting, rippleCooldownLeft <= 0 else { return }
        rippleCooldownLeft = CombatRules.rippleStrikeCooldown * cooldownMult
        let toBoss = bossPos - playerPos
        let dist = simd_length(toBoss)
        if dist > CombatRules.oraEngageRange {
            let dir = simd_normalize(toBoss)
            playerPos = clampArena(playerPos + dir * min(dist - CombatRules.oraEngageRange, 0.8))
        }
        addSP(6 * spGainMult)
        let unit = activeUnit
        let dmg = unit.oraDamage * CombatRules.rippleStrikeMultiplier * (1 + 0.1 * Double(rippleRank)) * damageMult
        let leftHand = punchCount % 2 == 0
        punchCount += 1
        field.player.triggerPunch(left: leftHand)
        field.spawnSpark(at: field.fistImpactPoint(left: leftHand), color: UIColor(red: 1.0, green: 0.92, blue: 0.5, alpha: 1), bossHit: true)
        field.spawnDecal(text: "ドンッ", at: field.bossHeadPosition() + SCNVector3(0, 0.3, 0.25), color: UIColor(red: 1.0, green: 0.85, blue: 0.4, alpha: 1), width: 1.4, hold: 0.15)
        if bossState != .staggered { field.boss.flinch() }
        registerComboHit()
        damageBoss(dmg)
        if combo % 5 == 0 && phase == .fighting {
            pushCallout(text: "RIPPLE OVERDRIVE!", style: .ora, large: false)
        }
        Haptics.hit()
    }

    private func performOraPunch() {
        guard phase == .fighting, ultimateLeft <= 0, bossHP > 0 else { return }
        let unit = activeUnit
        let leftHand = punchCount % 2 == 0
        punchCount += 1

        var dmg = unit.oraDamage * standState.damageMultiplier * damageMult
        if timeStopState.bossFrozen { dmg *= CombatRules.timeStopDamageMultiplier }
        if bossState == .staggered { dmg *= CombatRules.staggerDamageMultiplier }

        field.player.triggerPunch(left: leftHand)
        field.spawnSpark(at: field.fistImpactPoint(left: leftHand), color: unit.auraColor, bossHit: true)
        if bossState != .staggered { field.boss.flinch() }
        if punchCount % 4 == 0 {
            field.spawnSlash(at: field.bossHeadPosition() + SCNVector3(0, -0.3, 0), color: unit.auraColor, angle: Float(punchCount % 3) * 0.7 - 0.7)
        }
        if punchCount % 8 == 0 {
            hitStopLeft = max(hitStopLeft, 0.03)
        }

        registerComboHit()
        if timeStopState.activeLeft > 0 {
            // SP-bought Time Stop: hits are queued and land when time resumes.
            queuedDamage += dmg
            if punchCount % 8 == 0 {
                pushCallout(text: "QUEUED +\(Int(dmg.rounded()))", style: .timeStop, large: false)
            }
        } else {
            if standState.isOn {
                addSP(CombatRules.spPerPunch * spGainMult)
            }
            damageBoss(dmg)
        }
        if punchCount % 6 == 0 && phase == .fighting {
            pushCallout(text: unit.oraCry, style: .ora, large: false)
            Haptics.tap()
        }
        if punchCount % 11 == 0 {
            field.spawnDecal(text: unit.oraCry, at: field.bossHeadPosition() + SCNVector3(0, 0.35, 0.2), color: unit.auraColor, width: 1.9)
        }
    }

    private func updateUltimate(dt: Double) {
        guard phase == .fighting else { return }
        let unit = activeUnit
        ultimateLeft = max(0, ultimateLeft - dt)
        ultimateTickAccum += dt

        var safety = 0
        while ultimateTickAccum >= CombatRules.ultimateTick && phase == .fighting && safety < 4 {
            ultimateTickAccum -= CombatRules.ultimateTick
            safety += 1
            var dmg = unit.ultimateDamage * (CombatRules.ultimateTick / max(0.01, unit.ultimateDuration)) * damageMult
            if synergyApplied { dmg *= 1.0 + CombatRules.synergyBonus }
            let leftHand = punchCount % 2 == 0
            punchCount += 1
            field.player.triggerPunch(left: leftHand)
            field.spawnSpark(at: field.fistImpactPoint(left: leftHand), color: unit.auraColor, bossHit: true)
            if bossState != .staggered { field.boss.flinch() }
            damageBoss(dmg, silent: true)
            if phase == .fighting { registerComboHit() }
            if punchCount % 7 == 0 && phase == .fighting {
                pushCallout(text: unit.oraCry, style: .ora, large: false)
            }
        }

        if phase == .fighting && ultimateLeft <= 0 {
            endUltimate()
        }
    }

    private func endUltimate() {
        ultimateLeft = 0
        ultimateTickAccum = 0
        ultimateFreezesTime = false
        timeStopState.ultimateFreezeLeft = 0
        ultimateTitle = ""
        synergyApplied = false
        refreshTimeStopVisual()
        Haptics.stopRumble()
        field.shake(0.35)
        impactFlash = max(impactFlash, 0.6)
        if phase == .fighting {
            setBossState(.recover)
            pushCallout(text: activeUnit.oraCry, style: .ora, large: true)
        }
    }

    // MARK: - Parry / clash

    private func attemptParry() {
        let remaining = max(0, bossTelegraphDuration - bossStateTime)
        let dist = simd_distance(playerPos, bossPos)
        switch ParryGate.evaluate(standOn: standOn, cooldownLeft: parryCooldownLeft, telegraphRemaining: remaining, distance: dist) {
        case .perfect:
            parryCooldownLeft = CombatRules.parryCooldown
            resolveClash()
        case .tooEarly:
            parryCooldownLeft = CombatRules.parryCooldown
            pushCallout(text: "TOO SOON!", style: .hit, large: false)
            Haptics.tap()
        case .standOff:
            pushCallout(text: "STAND IS OFF", style: .hit, large: false)
        case .cooldown:
            break
        case .outOfRange:
            pushCallout(text: "TOO FAR", style: .hit, large: false)
        }
    }

    private func resolveClash() {
        let mid = (playerPos + bossPos) * 0.5
        field.boss.stagger()
        field.player.triggerPunch(left: punchCount % 2 == 0)
        punchCount += 1

        setBossState(.staggered)
        registerComboHit()
        addSP(CombatRules.spPerParry * spGainMult)
        impactFlash = 1.0
        hurtFlash = 0
        field.shake(0.45)
        field.shatterBreakable()
        hitStopLeft = 0.05
        Haptics.parry()
        Haptics.finisher()

        let gold = UIColor(red: 1.0, green: 0.85, blue: 0.3, alpha: 1)
        field.spawnSpark(at: SCNVector3(mid.x, 1.45, mid.z), color: gold, bossHit: true)
        field.spawnDecal(text: "CLASH!!", at: SCNVector3(mid.x, 2.2, mid.z + 0.35), color: gold, width: 2.4)
        pushCallout(text: "CLASH!!", style: .clash, large: true)

        // The clash pushes both fighters apart.
        let away = playerPos - bossPos
        let d = simd_length(away)
        if d > 0.001 {
            let dir = simd_normalize(away)
            playerPos = clampArena(playerPos + dir * 0.3)
            bossPos = clampArena(bossPos - dir * 0.15)
        }
    }

    private func startClash() {
        clash.start()
        setBossState(.clash)
        oraHeld = false
        oraAccum = 0

        // Pull both fighters to the middle for the rush collision.
        let mid = (playerPos + bossPos) * 0.5
        playerPos = clampArena(SIMD3<Float>(mid.x - 0.55, 0, mid.z))
        bossPos = clampArena(SIMD3<Float>(mid.x + 0.55, 0, mid.z))

        impactFlash = 0.9
        field.shake(0.5)
        field.setDrama(1)
        field.setCameraMode(.clash)
        hitStopLeft = max(hitStopLeft, 0.04)
        Haptics.startRumble(intensity: 0.85, duration: CombatRules.clashDuration)
        field.spawnDecal(text: "オラオラオラ!", at: SCNVector3(mid.x, 2.3, mid.z + 0.4), color: activeUnit.auraColor, width: 2.4, hold: 0.5)
        field.spawnDecal(text: "MUDA MUDA!", at: SCNVector3(mid.x, 1.35, mid.z + 0.5), color: UIColor(red: 1.0, green: 0.3, blue: 0.45, alpha: 1), width: 2.0, hold: 0.5)
        pushCallout(text: "CLASH!!", style: .clash, large: true)
        Haptics.clash()
    }

    private func winClash() {
        guard clash.active else { return }
        clash.finish()
        let unit = activeUnit
        let dmg = CombatRules.clashWinDamage * clashDamageMult * damageMult
        let mid = (playerPos + bossPos) * 0.5

        field.setDrama(0)
        field.setCameraMode(.normal)
        Haptics.stopRumble()
        field.player.triggerPunch(left: true)
        field.player.triggerPunch(left: false)
        field.spawnSpark(at: SCNVector3(mid.x, 1.4, mid.z), color: UIColor(red: 1.0, green: 0.9, blue: 0.4, alpha: 1), bossHit: true)
        field.spawnDecal(text: "オラオラオラ!", at: SCNVector3(mid.x, 2.3, mid.z + 0.4), color: unit.auraColor, width: 2.6, hold: 0.45)
        field.shatterBreakable()
        impactFlash = 1.0
        field.shake(0.55)
        hitStopLeft = 0.09
        addSP(CombatRules.clashWinSP * spGainMult)
        registerComboHit()
        registerComboHit()
        pushCallout(text: "CLASH WIN!!", style: .clash, large: true)
        Haptics.success()
        Haptics.finisher()

        setBossState(.approach)
        damageBoss(dmg)
        if phase == .fighting {
            setBossState(.staggered)
            field.boss.stagger()
            bossPos = clampArena(bossPos + SIMD3<Float>(0.35, 0, -0.1))
        }
    }

    private func loseClash() {
        guard clash.active else { return }
        clash.finish()
        field.setDrama(0)
        field.setCameraMode(.normal)
        Haptics.stopRumble()
        field.boss.triggerPunch(left: true)
        field.boss.triggerPunch(left: false)
        let mid = (playerPos + bossPos) * 0.5
        field.spawnDecal(text: "MUDA MUDA MUDA!", at: SCNVector3(mid.x, 2.2, mid.z + 0.4), color: UIColor(red: 1.0, green: 0.3, blue: 0.45, alpha: 1), width: 2.6, hold: 0.45)
        pushCallout(text: "MUDA MUDA!", style: .muda, large: true)
        impactFlash = 0.5
        field.shake(0.5)
        hitStopLeft = 0.07
        bossState = .recover
        bossStateTime = 0
        damagePlayer(CombatRules.clashWinDamage * 0.5, source: "CLASH")
        if phase == .fighting {
            let away = playerPos - bossPos
            let d = simd_length(away)
            if d > 0.001 {
                let dir = simd_normalize(away)
                playerPos = clampArena(playerPos + dir * 0.6)
            }
        }
        Haptics.failure()
    }

    // MARK: - Boss AI

    private func setBossState(_ state: BossState) {
        bossState = state
        bossStateTime = 0
        if state != .telegraph {
            bossTelegraphTotal = 0
            bossTelegraphRemaining = 0
            bossTelegraphLabel = ""
            parryWindowOpen = false
        }
        if state != .staggered {
            field.boss.windup = 0
        }
    }

    private func beginTelegraph(dist: Float, phase: Int) {
        setBossState(.telegraph)
        let overHeaven = isBossOverHeaven
        let roll = Int.random(in: 0..<100)
        let attack: BossAttack
        if phase >= 3 && overHeaven && roll < 40 {
            attack = .ultimate
        } else if phase >= 3 && roll < 26 {
            attack = .ultimate
        } else if dist < CombatRules.bossClashRange && roll < (phase >= 3 ? 64 : (phase == 2 ? 58 : 52)) {
            attack = .clash
        } else if phase >= 3 && roll < 78 {
            attack = .rush
        } else if phase >= 2 && roll < 90 {
            attack = .knives
        } else {
            attack = .strike
        }
        bossAttack = attack
        switch attack {
        case .clash:
            bossTelegraphDuration = phase >= 3 ? 0.9 : (phase == 2 ? 1.0 : 1.1)
            bossTelegraphLabel = "RUSH CLASH!"
        case .rush:
            bossTelegraphDuration = CombatRules.bossRushTelegraph
            bossTelegraphLabel = overHeaven ? "OVERWRITE DASH!" : "RUSH DASH!"
        case .knives:
            bossTelegraphDuration = CombatRules.bossKnifeTelegraph
            bossTelegraphLabel = "KNIFE VOLLEY!"
        case .ultimate:
            bossTelegraphDuration = CombatRules.bossUltimateTelegraph
            bossTelegraphLabel = overHeaven ? "REALITY OVERWRITE!" : "TIME STOP PUNISH!"
        case .strike:
            bossTelegraphDuration = phase == 3 ? 0.72 : (phase == 2 ? 0.82 : CombatRules.bossStrikeTelegraph)
            bossTelegraphLabel = "HEAVY STRIKE"
        }
        bossTelegraphTotal = bossTelegraphDuration
        bossTelegraphRemaining = bossTelegraphDuration
        menacingTimer = 0
        if attack == .ultimate {
            let gold = UIColor(red: 1.0, green: 0.82, blue: 0.25, alpha: 1)
            field.spawnLightning(at: field.bossHeadPosition(), color: gold)
            Haptics.startRumble(intensity: 0.55, duration: bossTelegraphDuration)
        }
    }

    private func resolveTelegraphEnd() {
        bossTelegraphRemaining = 0
        bossTelegraphTotal = 0
        bossTelegraphLabel = ""
        parryWindowOpen = false
        field.boss.windup = 0
        let red = UIColor(red: 1.0, green: 0.3, blue: 0.3, alpha: 1)
        let gold = UIColor(red: 1.0, green: 0.82, blue: 0.25, alpha: 1)
        let green = UIColor(red: 0.25, green: 0.95, blue: 0.6, alpha: 1)

        switch bossAttack {
        case .strike:
            setBossState(.strike)
            let leftHand = Bool.random()
            field.boss.triggerPunch(left: leftHand)
            field.spawnSpark(at: field.fistImpactPoint(left: leftHand), color: red, bossHit: false)
            if simd_distance(playerPos, bossPos) <= CombatRules.bossStrikeRange {
                let bonus = bossPhase >= 3 ? 1.25 : 1.0
                damagePlayer(CombatRules.bossStrikeDamage * bonus, source: "HIT")
                Haptics.finisher()
            } else {
                pushCallout(text: "DODGED", style: .hit, large: false)
            }

        case .clash:
            if simd_distance(playerPos, bossPos) <= CombatRules.bossClashRange + 0.3 && dodgeTime <= 0 {
                startClash()
            } else {
                setBossState(.recover)
                pushCallout(text: "EVADED", style: .hit, large: false)
            }

        case .rush:
            // Kakyoin's Emerald Barrier interrupts a boss dash that crosses the zone.
            if barrierLeft > 0 {
                let toBarrier = simd_distance(bossPos, barrierPos)
                let toPlayer = simd_length(playerPos - bossPos)
                if toBarrier < CombatRules.emeraldBarrierRadius + 1.0 && toPlayer > 1.4 {
                    barrierLeft = 0
                    field.clearBarrierZones()
                    field.spawnBurst(at: SCNVector3(barrierPos.x, 1.0, barrierPos.z), color: green, bossHit: true)
                    field.spawnDecal(text: "メメタァ", at: SCNVector3(barrierPos.x, 1.8, barrierPos.z), color: green, width: 1.8, hold: 0.3)
                    pushCallout(text: "TRIPWIRE! BARRIER BREAK", style: .status, large: false)
                    setBossState(.staggered)
                    field.boss.stagger()
                    hitStopLeft = max(hitStopLeft, 0.05)
                    Haptics.parry()
                    return
                }
            }
            setBossState(.strike)
            let toPlayer = playerPos - bossPos
            let d = simd_length(toPlayer)
            let dir = d > 0.001 ? simd_normalize(toPlayer) : SIMD3<Float>(0, 0, -1)
            bossPos = clampArena(bossPos + dir * min(max(0, d - 1.05), 3.2))
            field.boss.triggerPunch(left: true)
            field.boss.triggerPunch(left: false)
            field.spawnSpark(at: field.bossHeadPosition() + SCNVector3(0, -0.5, 0), color: red, bossHit: false)
            field.spawnDecal(text: "ドドド", at: field.bossHeadPosition() + SCNVector3(0, 0.5, 0.3), color: red, width: 1.4, hold: 0.2)
            hitStopLeft = max(hitStopLeft, 0.03)
            if simd_distance(playerPos, bossPos) <= CombatRules.bossStrikeRange && dodgeTime <= 0 {
                damagePlayer(CombatRules.bossRushDamage, source: "RUSH")
            } else {
                pushCallout(text: "SIDESTEP", style: .hit, large: false)
            }

        case .knives:
            setBossState(.strike)
            field.boss.triggerPunch(left: false)
            let total = bossPhase >= 3 ? 7 : 5
            for i in 0..<total {
                let delay = Double(i) * 0.06
                let spread = SIMD3<Float>(Float.random(in: -0.16...0.16), 0, Float.random(in: -0.12...0.12))
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                    guard let self = self, self.phase == .fighting else { return }
                    let target = self.playerPos + spread
                    self.field.spawnProjectile(from: self.bossPos, to: target, color: gold, duration: 0.16) {
                        self.field.spawnSpark(at: SCNVector3(target.x, 1.2, target.z), color: gold, bossHit: false)
                        if self.phase == .fighting && self.dodgeTime <= 0 && self.ultimateLeft <= 0 {
                            self.damagePlayer(CombatRules.bossKnifeDamage, source: "KNIFE")
                        }
                    }
                }
            }
            Haptics.hit()

        case .ultimate:
            setBossState(.strike)
            field.spawnLightning(at: SCNVector3(playerPos.x, 0.4, playerPos.z), color: gold)
            field.spawnDecal(
                text: isBossOverHeaven ? "無駄無駄無駄!" : "ロードローラー",
                at: SCNVector3(playerPos.x, 2.2, playerPos.z + 0.3),
                color: gold,
                width: 2.8,
                hold: 0.5
            )
            impactFlash = max(impactFlash, 0.55)
            field.shake(0.6)
            hitStopLeft = max(hitStopLeft, 0.06)
            Haptics.finisher()
            if dodgeTime <= 0 {
                damagePlayer(CombatRules.bossUltimateDamage, source: isBossOverHeaven ? "OVERWRITE" : "TIME STOP")
            } else {
                pushCallout(text: "EVADED", style: .hit, large: false)
            }
        }
    }

    private func updateBoss(dt: Double, timeStopped: Bool) {
        if timeStopped { return }
        bossStateTime += dt
        let phase = max(1, bossPhase)
        let slow = StatusEffect.slowMultiplier(bossStatuses)

        switch bossState {
        case .intro:
            if bossStateTime >= 1.15 {
                setBossState(.approach)
            }

        case .approach:
            let baseSpeed: Float = phase >= 3 ? 1.55 : (phase == 2 ? 1.3 : 0.95)
            let speed = baseSpeed * Float(slow)
            let toPlayer = playerPos - bossPos
            let dist = simd_length(toPlayer)
            if dist > 1.45 {
                let dir = simd_normalize(toPlayer)
                bossPos.x += dir.x * speed * Float(dt)
                bossPos.z += dir.z * speed * Float(dt)
                bossPos = clampArena(bossPos)
            }
            if bossStateTime > 0.4 && (dist < 1.9 || bossStateTime > 2.4 / slow) {
                beginTelegraph(dist: dist, phase: phase)
            }

        case .telegraph:
            let remaining = max(0, bossTelegraphDuration - bossStateTime)
            bossTelegraphRemaining = remaining
            field.boss.windup = Float(min(1.0, bossStateTime / max(0.01, bossTelegraphDuration - 0.12)))

            menacingTimer -= dt
            if menacingTimer <= 0 {
                menacingTimer = phase >= 2 ? 0.2 : 0.32
                let color = phase >= 2
                    ? UIColor(red: 1.0, green: 0.3, blue: 0.35, alpha: 1)
                    : UIColor(red: 0.7, green: 0.5, blue: 1.0, alpha: 1)
                let glyphs = bossAttack == .clash ? ["ゴゴゴ", "メメタァ"] : ["ゴゴゴ", "ドドド", "メメタァ"]
                let glyph = glyphs[Int.random(in: 0..<glyphs.count)]
                let pos = field.bossHeadPosition() + SCNVector3(Float.random(in: -0.9...0.9), Float.random(in: 0.0...0.7), 0.3)
                field.spawnDecal(text: glyph, at: pos, color: color, width: 1.0, hold: 0.2)
            }

            if remaining <= 0 {
                resolveTelegraphEnd()
            }

        case .strike:
            if bossStateTime >= 0.24 {
                setBossState(.recover)
            }

        case .recover:
            let baseRecover: Double = phase >= 3 ? 0.34 : (phase == 2 ? 0.42 : 0.68)
            if bossStateTime >= baseRecover / slow {
                setBossState(.approach)
            }

        case .staggered:
            if bossStateTime >= CombatRules.clashStagger {
                field.boss.staggerTimer = 0
                setBossState(.approach)
            }

        case .clash:
            break

        case .dead:
            break
        }
    }

    // MARK: - Status effects, damage, combo, SP

    private func applyStatus(_ kind: StatusKind, duration: Double) {
        guard phase == .fighting else { return }
        if let index = bossStatuses.firstIndex(where: { $0.kind == kind }) {
            bossStatuses[index].remaining = max(bossStatuses[index].remaining, duration)
        } else {
            bossStatuses.append(StatusEffect(kind: kind, remaining: duration))
        }
        Haptics.tap()
    }

    private func updateStatuses(dt: Double) {
        guard !bossStatuses.isEmpty else { return }
        var index = 0
        while index < bossStatuses.count {
            bossStatuses[index].remaining -= dt
            let kind = bossStatuses[index].kind
            if kind.damagePerSecond > 0 && phase == .fighting {
                bossStatuses[index].tickAccum += dt
                while bossStatuses[index].tickAccum >= 0.5 && phase == .fighting {
                    bossStatuses[index].tickAccum -= 0.5
                    damageBoss(kind.damagePerSecond * 0.5 * damageMult, silent: true)
                }
            }
            index += 1
        }
        bossStatuses.removeAll { $0.remaining <= 0 }
    }

    private func damageBoss(_ amount: Double, silent: Bool = false) {
        guard phase == .fighting else { return }
        let layerSize = bossMaxHP / Double(CombatRules.bossArmorLayers)
        let oldLayer = Int(ceil(bossHP / max(1, layerSize)))
        let newHP = max(0, bossHP - amount)
        let newLayer = newHP > 0 ? Int(ceil(newHP / max(1, layerSize))) : 0
        bossHP = newHP
        if newHP <= 0 {
            triggerVictory()
            return
        }

        // Phase escalation at 2/3 and 1/3 health
        let newPhase: Int
        if newHP <= bossMaxHP / 3 {
            newPhase = 3
        } else if newHP <= bossMaxHP * 2 / 3 {
            newPhase = 2
        } else {
            newPhase = 1
        }
        if newPhase > bossPhase {
            bossPhase = newPhase
            impactFlash = max(impactFlash, 0.85)
            field.shake(0.4)
            field.shatterBreakable()
            pushCallout(text: "PHASE \(newPhase)!", style: .muda, large: true)
            say(stage.midSpeaker, stage.midLine, duration: 3.0)
            showBanner("PHASE \(newPhase)", subtitle: newPhase == 2 ? "STAND AWAKENS" : "FINAL FURY", duration: 1.4)
        }

        // Armor layer break: extra stagger and shockwave.
        if newLayer < oldLayer && !silent {
            impactFlash = max(impactFlash, 0.9)
            field.shake(0.45)
            field.shatterBreakable()
            hitStopLeft = max(hitStopLeft, 0.05)
            field.spawnDecal(text: "バキッ", at: field.bossHeadPosition() + SCNVector3(0, 0.5, 0.2), color: UIColor(red: 1.0, green: 0.85, blue: 0.4, alpha: 1), width: 1.5)
            pushCallout(text: "ARMOR BREAK!", style: .clash, large: false)
            Haptics.hit()
            if bossState == .approach || bossState == .recover || bossState == .intro {
                setBossState(.staggered)
                field.boss.stagger()
            }
        }
    }

    private func damagePlayer(_ amount: Double, source: String = "HIT") {
        guard phase == .fighting, ultimateLeft <= 0, bossState != .staggered, dodgeTime <= 0 else { return }
        let dmg = amount * standState.damageTakenMultiplier
        unitHP[activeSlot] = max(0, unitHP[activeSlot] - dmg)
        hurtFlash = min(1, hurtFlash + 0.7)
        impactFlash = max(impactFlash, 0.25)
        field.shake(0.3)
        resetCombo()
        field.player.flinch()
        pushCallout(text: "\(source) -\(Int(dmg.rounded()))", style: .hit, large: false)
        Haptics.hit()

        if unitHP[activeSlot] <= 0 {
            handleUnitDown()
        }
    }

    private func healActive(_ fraction: Double) {
        guard unitHP.indices.contains(activeSlot) else { return }
        let amount = unitMaxHP[activeSlot] * fraction
        unitHP[activeSlot] = min(unitMaxHP[activeSlot], unitHP[activeSlot] + amount)
    }

    private func registerComboHit() {
        combo += 1
        comboTimer = CombatRules.comboWindow
        comboProgress = 1
    }

    private func resetCombo() {
        combo = 0
        comboTimer = 0
        comboProgress = 0
    }

    private func addSP(_ amount: Double) {
        sp = min(CombatRules.maxSP, max(0, sp + amount))
    }

    private func handleUnitDown() {
        pushCallout(text: "\(activeUnit.name) DOWN!", style: .hit, large: true)
        let count = teamUnits.count
        for offset in 1..<max(2, count) {
            let candidate = (activeSlot + offset) % count
            if unitHP.indices.contains(candidate), unitHP[candidate] > 0 {
                performSwap(to: candidate, forced: true, withAssist: false)
                return
            }
        }
        triggerDefeat()
    }

    private func nextAliveUnit(excluding slot: Int) -> SquadUnit? {
        let team = teamUnits
        guard team.count > 1 else { return nil }
        for offset in 1..<team.count {
            let candidate = (slot + offset) % team.count
            if candidate != slot && unitHP.indices.contains(candidate) && unitHP[candidate] > 0 {
                return team[candidate]
            }
        }
        return nil
    }

    private func performSwap(to slot: Int, forced: Bool, withAssist: Bool = false) {
        guard slot != activeSlot, unitHP.indices.contains(slot), unitHP[slot] > 0 else { return }
        if !forced && swapCooldownLeft > 0 { return }
        if !forced && ultimateLeft > 0 { return }

        activeSlot = slot
        swapCooldownLeft = CombatRules.swapCooldown
        oraAccum = 0
        oraHeld = false
        skillCooldownTotal = activeUnit.skillCooldown * cooldownMult
        field.applyUnit(activeUnit)
        impactFlash = max(impactFlash, 0.4)
        field.shake(0.18)
        field.spawnDecal(text: activeUnit.standName, at: field.playerHeadPosition() + SCNVector3(0, 0.4, 0.3), color: activeUnit.auraColor, width: 2.2)
        pushCallout(text: "TAG: \(activeUnit.name)", style: .menacing, large: true)
        Haptics.tap()

        guard withAssist, phase == .fighting, bossHP > 0 else { return }
        // Tag Assist: the incoming unit strikes immediately and applies its trait status.
        let unit = activeUnit
        var dmg = CombatRules.tagAssistDamage * damageMult
        if timeStopState.bossFrozen { dmg *= CombatRules.timeStopDamageMultiplier }
        let leftHand = punchCount % 2 == 0
        punchCount += 1
        field.player.triggerPunch(left: leftHand)
        field.spawnSpark(at: field.fistImpactPoint(left: leftHand), color: unit.auraColor, bossHit: true)
        field.spawnDecal(text: unit.skillCry, at: field.bossHeadPosition() + SCNVector3(0, 0.35, 0.25), color: unit.auraColor, width: 1.7)
        if bossState != .staggered { field.boss.flinch() }
        registerComboHit()
        addSP(6 * spGainMult)
        if let status = unit.trait.status {
            applyStatus(status, duration: CombatRules.tagStatusDuration)
        }
        if unit.trait == .restore {
            healActive(0.08)
        }
        damageBoss(dmg, silent: true)
    }

    // MARK: - End states

    private func finishTimeStopFreeze() {
        let burst = queuedDamage
        queuedDamage = 0
        pushCallout(text: "TIME RESUMES!", style: .timeStop, large: false)
        Haptics.stopRumble()
        guard burst > 0, phase == .fighting else { return }
        impactFlash = 1.0
        field.shake(0.5)
        hitStopLeft = 0.08
        field.shatterBreakable()
        let mid = (playerPos + bossPos) * 0.5
        field.spawnDecal(text: "オラオラオラ!", at: SCNVector3(mid.x, 2.3, mid.z + 0.4), color: activeUnit.auraColor, width: 2.8, hold: 0.5)
        pushCallout(text: "QUEUED ×\(Int(burst.rounded()))", style: .ora, large: true)
        Haptics.clash()
        Haptics.finisher()
        damageBoss(burst)
    }

    private func triggerVictory() {
        guard phase == .fighting else { return }
        phase = .victory
        clash.finish()
        cancelOngoingActions()
        bossHP = 0
        bossStatuses = []
        queuedDamage = 0
        oraHeld = false
        bossState = .dead
        bossStateTime = 0
        bossTelegraphRemaining = 0
        bossTelegraphTotal = 0
        bossTelegraphLabel = ""
        field.boss.collapse()
        field.setDrama(0)
        field.setCameraMode(.victory)
        field.setTimeStop(false)
        Haptics.stopRumble()
        impactFlash = 1.0
        field.shake(0.5)
        hitStopLeft = 0.1
        field.shatterBreakable()
        let gold = UIColor(red: 1.0, green: 0.85, blue: 0.3, alpha: 1)
        field.spawnDecal(text: "FINISH", at: SCNVector3(0, 2.5, 0.2), color: gold, width: 2.6, hold: 0.8)
        pushCallout(text: activeUnit.oraCry, style: .ora, large: true)
        say(stage.outroSpeaker, stage.outroLine, duration: 3.0)
        applyVictoryRewards()
        Haptics.success()
    }

    private func applyVictoryRewards() {
        var lines: [String] = []
        let points = stage.rewardPoints
        let xpGain = stage.rewardXP
        profile.diskPoints += points
        profile.xp += xpGain
        var levelsGained = 0
        while profile.xp >= CombatRules.xpPerLevel {
            profile.xp -= CombatRules.xpPerLevel
            profile.level += 1
            levelsGained += 1
        }
        lines.append("+\(xpGain) XP")
        if levelsGained > 0 {
            lines.append("LEVEL UP! LV.\(profile.level)")
        }
        lines.append("+\(points) STAND DISK POINTS")
        if !profile.clearedStages.contains(stage.id) {
            profile.clearedStages.append(stage.id)
            lines.append("STAGE CLEARED: \(stage.partLabel) · \(stage.location.uppercased())")
        }
        if mode == .tower {
            profile.towerFloor += 1
            lines.append("TOWER FLOOR \(profile.towerFloor) UNLOCKED")
        }
        if mode == .dungeon {
            profile.dungeonFloor += 1
            lines.append("DUNGEON FLOOR \(profile.dungeonFloor) UNLOCKED")
        }
        rewardLines = lines
        saveProfile()
    }

    private func triggerDefeat() {
        guard phase == .fighting else { return }
        phase = .defeat
        clash.finish()
        cancelOngoingActions()
        oraHeld = false
        queuedDamage = 0
        setBossState(.recover)
        field.setDrama(0)
        field.setCameraMode(.normal)
        field.setTimeStop(false)
        Haptics.stopRumble()
        field.shake(0.4)
        rewardLines = ["The squad fell. Upgrade your Stand Disk and try again."]
        Haptics.failure()
    }

    private func cancelOngoingActions() {
        Haptics.stopRumble()
        oraHeld = false
        oraAccum = 0
        parryWindowOpen = false
        clash.finish()
        ultimateLeft = 0
        ultimateTickAccum = 0
        ultimateTitle = ""
        ultimateFreezesTime = false
        synergyApplied = false
        timeStopState = TimeStopState()
        timeStopLeft = 0
        timeStopCooldownLeft = 0
        bannerTitle = nil
        bannerSubtitle = nil
    }

    // MARK: - Helpers

    private func showBanner(_ title: String, subtitle: String?, duration: Double) {
        bannerTitle = title
        bannerSubtitle = subtitle
        bannerUntil = clock + duration
    }

    private func say(_ speaker: String, _ text: String, duration: Double = 3.2) {
        dialogue = DialogueLine(speaker: speaker, text: text)
        dialogueUntil = clock + duration
    }

    private func clampArena(_ p: SIMD3<Float>) -> SIMD3<Float> {
        SIMD3<Float>(
            min(max(p.x, CombatRules.arenaMinX), CombatRules.arenaMaxX),
            0,
            min(max(p.z, CombatRules.arenaMinZ), CombatRules.arenaMaxZ)
        )
    }

    func pushCallout(text: String, style: CalloutStyle, large: Bool) {
        let callout = SFXCallout(text: text, style: style, isLarge: large, seed: Int.random(in: 0..<9973))
        callouts.append(callout)
        if callouts.count > 7 {
            callouts.removeFirst(callouts.count - 7)
        }
        let id = callout.id
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.05) { [weak self] in
            self?.callouts.removeAll { $0.id == id }
        }
    }
}
