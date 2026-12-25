import Foundation
import SwiftUI
import SceneKit
import QuartzCore
import simd

final class GameController: NSObject, ObservableObject {
    // MARK: - Scene

    let scene: SCNScene
    private let field: Battlefield

    // MARK: - Navigation & profile

    @Published var screen: Screen = .menu
    @Published var phase: GamePhase = .title
    @Published var paused: Bool = false
    @Published var profile: PlayerProfile
    @Published var gamepadConnected: Bool = false
    @Published var settingsReturnScreen: Screen = .menu

    // MARK: - Menu selections

    @Published var selectedPlayerID: String = "jotaro"
    @Published var selectedDummyID: String = "dio"
    @Published var mode: GameMode = .story
    @Published var stage: StageSpec

    // MARK: - Battle HUD state

    @Published var playerName: String = "JOTARO KUJO"
    @Published var opponentName: String = "VAMPIRE DIO"
    @Published var opponentDefName: String = ""
    @Published var playerStandName: String = "STAR PLATINUM"
    @Published var opponentStandName: String = "THE WORLD"
    @Published var playerHP: Double = CombatRules.maxHP
    @Published var opponentHP: Double = CombatRules.maxHP
    @Published var playerMaxHP: Double = CombatRules.maxHP
    @Published var opponentMaxHP: Double = CombatRules.maxHP
    @Published var playerGuard: Double = CombatRules.maxGuard
    @Published var opponentGuard: Double = CombatRules.maxGuard
    @Published var playerHeat: Double = 0
    @Published var opponentHeat: Double = 0
    @Published var playerStandOn: Bool = true
    @Published var opponentStandOn: Bool = true
    @Published var roundNumber: Int = 1
    @Published var playerRoundWins: Int = 0
    @Published var opponentRoundWins: Int = 0
    @Published var roundTimer: Double = CombatRules.roundTime

    // Combo / training readouts
    @Published var comboCount: Int = 0
    @Published var comboDamage: Double = 0
    @Published var comboTimer: Double = 0
    @Published var opponentCombo: Int = 0
    @Published var currentHitDamage: Double = 0
    @Published var frameAdvantage: Int? = nil
    @Published var hitstunLabel: String = "NEUTRAL"
    @Published var training: TrainingFlags = TrainingFlags()
    @Published var inputHistory: [InputLogEntry] = []

    // Presentation
    @Published var callouts: [SFXCallout] = []
    @Published var bannerTitle: String? = nil
    @Published var bannerSubtitle: String? = nil
    @Published var bannerBig: Bool = false
    @Published var titleCard: TitleCard? = nil
    @Published var hurtFlash: Double = 0
    @Published var impactFlash: Double = 0
    @Published var slowMoActive: Bool = false
    @Published var rewardLines: [String] = []
    @Published var matchWinner: String = ""

    // MARK: - Private battle state

    private final class ActiveMove {
        let kind: MoveKind
        let spec: MoveSpec
        let step: Int
        var elapsed: Double = 0
        var resolved: Bool = false
        var barrageAccum: Double = 0
        var blocked: Bool = false
        var hit: Bool = false
        var evaded: Bool = false

        init(kind: MoveKind, spec: MoveSpec, step: Int = 1) {
            self.kind = kind
            self.spec = spec
            self.step = step
        }

        var expired: Bool { elapsed >= spec.total }
    }

    private var playerDef: FighterDef = FighterCatalog.jotaro
    private var opponentDef: FighterDef = FighterCatalog.vampireDIO
    private var playerPos = CombatRules.startPlayer
    private var opponentPos = CombatRules.startOpponent
    private var playerMove: ActiveMove? = nil
    private var opponentMove: ActiveMove? = nil
    private var playerChainStep: Int = 0
    private var playerChainTimer: Double = 0
    private var playerLightHeld: Bool = false
    private var playerLightHoldTime: Double = 0
    private var playerDodgeTime: Double = 0
    private var playerDodgeInvuln: Double = 0
    private var playerDodgeCooldown: Double = 0
    private var playerDodgeDir = SIMD2<Float>(0, 0)
    private var playerHitstun: Double = 0
    private var playerBlockstun: Double = 0
    private var playerStagger: Double = 0
    private var playerGuarding: Bool = false
    private var opponentHitstun: Double = 0
    private var opponentBlockstun: Double = 0
    private var opponentStagger: Double = 0
    private var opponentDodgeTime: Double = 0
    private var opponentDodgeInvuln: Double = 0
    private var opponentDodgeCooldown: Double = 0
    private var opponentJumpTime: Double = 0
    private var opponentJumpY: Float = 0
    private var jumpCooldown: Double = 0
    private var opponentBlockedOnce: Bool = false
    private var aiBlocking: Bool = false
    private var aiBlockDecided: Bool = false
    private var aiAttackTimer: Double = 0.7
    private var aiTimer: Double = 0

    private var moveVector = SIMD2<Float>(0, 0)
    private var prevMoveVector = SIMD2<Float>(0, 0)
    private var lastDirectionLog: String = "N"
    private var gamepadMoveActive = false
    private var previousGamepad = GamepadSnapshot()

    private var standState = StandRuntimeState()
    private var opponentStandState = StandRuntimeState()

    private var attackerSlowMoLeft: Double = 0
    private var hitStopLeft: Double = 0
    private var roundIntroTime: Double = 0
    private var roundIntroStage: Int = 0
    private var koTimer: Double = 0
    private var koRoundResolved: Bool = false
    private var koLoserIsPlayer: Bool = false
    private var retiredShown: Bool = false
    private var timeUpFinish: Bool = false

    private var clock: Double = 0
    private var bannerUntil: Double = 0
    private var titleCardUntil: Double = 0
    private var frameTimer: Timer?
    private var lastFrameTime: CFTimeInterval = 0

    // MARK: - Derived values

    var isTraining: Bool { mode == .training }
    var canPress: Bool { screen == .battle && phase == .fighting && !paused }
    var canUseHHA: Bool { canPress && playerHeat >= CombatRules.hhaCost }
    var canUseGHA: Bool { canPress && playerHeat >= CombatRules.ghaCost }
    var canFlashCancel: Bool { canPress && playerHeat >= CombatRules.flashCancelCost }
    var canDodgeButton: Bool { canPress && playerDodgeCooldown <= 0 }
    var canStandButton: Bool { canPress }
    var playerHPFraction: Double { playerMaxHP > 0 ? max(0, min(1, playerHP / playerMaxHP)) : 0 }
    var opponentHPFraction: Double { opponentMaxHP > 0 ? max(0, min(1, opponentHP / opponentMaxHP)) : 0 }
    var playerGuardFraction: Double { max(0, min(1, playerGuard / CombatRules.maxGuard)) }
    var opponentGuardFraction: Double { max(0, min(1, opponentGuard / CombatRules.maxGuard)) }
    var playerHeatFraction: Double { max(0, min(1, playerHeat / CombatRules.maxHeat)) }
    var opponentHeatFraction: Double { max(0, min(1, opponentHeat / CombatRules.maxHeat)) }
    var playerHeatBars: Int { min(CombatRules.maxBars, Int(playerHeat / CombatRules.heatPerBar)) }
    var opponentHeatBars: Int { min(CombatRules.maxBars, Int(opponentHeat / CombatRules.heatPerBar)) }
    var opponentIsDummy: Bool { opponentDef.id == "procedural_boss" }

    // MARK: - Lifecycle

    override init() {
        let loaded = PlayerProfile.load()
        let idx = min(max(loaded.team.first ?? 0, 0), FighterCatalog.playable.count - 1)
        let startPlayerDef = FighterCatalog.playable[idx]
        let startOpponentDef = FighterCatalog.vampireDIO
        let field = Battlefield(playerDef: startPlayerDef)
        let initialStage = StageCatalog.storyStages[2]

        self.field = field
        self.scene = field.scene
        self.profile = loaded
        self.stage = initialStage
        self.playerDef = startPlayerDef
        self.opponentDef = startOpponentDef
        self.playerName = startPlayerDef.displayName
        self.opponentName = startOpponentDef.displayName
        self.playerStandName = startPlayerDef.standName
        self.opponentStandName = startOpponentDef.standName
        self.selectedPlayerID = startPlayerDef.id

        super.init()

        field.applyStage(initialStage)
        field.configureOpponent(startOpponentDef)
        field.setPlayerStandGlow(1)
        field.setBossStandGlow(1)
        field.resetActors(playerPos: CombatRules.startPlayer, bossPos: CombatRules.startOpponent)

        Haptics.enabled = loaded.settings.haptics
        GamepadManager.shared.onConnectionChange = { [weak self] connected in
            self?.gamepadConnected = connected
        }
        GamepadManager.shared.start()
    }

    deinit {
        frameTimer?.invalidate()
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
        if target != .battle {
            phase = .title
            field.setCameraMode(.normal)
            field.setDrama(0)
            field.setFocus(player: true)
        }
    }

    func setPaused(_ value: Bool) {
        guard screen == .battle, phase == .fighting else { return }
        paused = value
        if value {
            playerLightHeld = false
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
        phase = .title
        screen = .menu
        titleCard = nil
        bannerTitle = nil
        bannerSubtitle = nil
        playerMove = nil
        opponentMove = nil
        playerLightHeld = false
        playerHitstun = 0
        playerBlockstun = 0
        playerStagger = 0
        opponentHitstun = 0
        opponentBlockstun = 0
        opponentStagger = 0
        playerDodgeTime = 0
        playerDodgeInvuln = 0
        opponentDodgeTime = 0
        opponentDodgeInvuln = 0
        opponentJumpTime = 0
        opponentJumpY = 0
        attackTimerReset()
        moveVector = .zero
        callouts.removeAll()
        rewardLines = []
        slowMoActive = false
        attackerSlowMoLeft = 0
        hitStopLeft = 0
        frameAdvantage = nil
        currentHitDamage = 0
        comboCount = 0
        comboDamage = 0
        opponentCombo = 0
        Haptics.stopRumble()
        field.setCameraMode(.normal)
        field.setDrama(0)
        field.setFocus(player: true)
        field.setPlayerStandGlow(1)
        field.setBossStandGlow(1)
        field.resetActors(playerPos: CombatRules.startPlayer, bossPos: CombatRules.startOpponent)
    }

    private func attackTimerReset() {
        aiAttackTimer = 0.7
        aiTimer = 0
        aiBlocking = false
        aiBlockDecided = false
        opponentBlockedOnce = false
        jumpCooldown = 0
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

    func diskRank(_ id: String) -> Int { profile.diskRanks[id] ?? 0 }

    func setActiveFighter(_ index: Int) {
        let clamped = min(max(index, 0), FighterCatalog.playable.count - 1)
        profile.team = [clamped, (clamped + 1) % FighterCatalog.playable.count, (clamped + 2) % FighterCatalog.playable.count]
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
        let idx = min(max(profile.team.first ?? 0, 0), FighterCatalog.playable.count - 1)
        let pDef = FighterCatalog.playable[idx]
        let oDef = FighterCatalog.opponent(for: spec)
        selectedPlayerID = pDef.id
        prepareMatch(playerDef: pDef, opponentDef: oDef, spec: spec, isTraining: false)
    }

    func selectTrainingPlayer(_ id: String) {
        selectedPlayerID = id
    }

    func selectTrainingDummy(_ id: String) {
        selectedDummyID = id
    }

    func startTrainingFromSelection() {
        startTraining(playerID: selectedPlayerID, dummyID: selectedDummyID)
    }

    func startTraining(playerID: String, dummyID: String) {
        let pDef = FighterCatalog.fighter(id: playerID) ?? FighterCatalog.jotaro
        let oDef: FighterDef
        if dummyID == "mirror" {
            oDef = pDef
        } else {
            oDef = FighterCatalog.fighter(id: dummyID) ?? FighterCatalog.vampireDIO
        }
        selectedPlayerID = pDef.id
        selectedDummyID = dummyID
        let spec = StageSpec(
            id: "training", mode: .training, partLabel: "TRAINING", chapter: "ASBR LAB",
            location: "Training Stage", quest: "PRACTICE COMBOS",
            bossName: oDef.displayName, bossHP: CombatRules.maxHP, theme: .void,
            introSpeaker: "LAB", introLine: "Practice your combos.",
            midSpeaker: "LAB", midLine: "Keep the combo going!",
            outroSpeaker: "LAB", outroLine: "Training complete.",
            rewardPoints: 0, rewardXP: 0
        )
        mode = .training
        stage = spec
        prepareMatch(playerDef: pDef, opponentDef: oDef, spec: spec, isTraining: true)
    }

    private func prepareMatch(playerDef pDef: FighterDef, opponentDef oDef: FighterDef, spec: StageSpec, isTraining: Bool) {
        playerDef = pDef
        opponentDef = oDef
        playerName = pDef.displayName
        opponentName = oDef.displayName
        opponentDefName = oDef.displayName
        playerStandName = pDef.standName
        opponentStandName = oDef.standName
        playerMaxHP = CombatRules.maxHP
        opponentMaxHP = CombatRules.maxHP
        playerHP = playerMaxHP
        opponentHP = opponentMaxHP
        roundTimer = CombatRules.roundTime
        roundNumber = 1
        playerRoundWins = 0
        opponentRoundWins = 0
        training = TrainingFlags()
        rewardLines = []
        matchWinner = ""
        inputHistory.removeAll()
        callouts.removeAll()
        currentHitDamage = 0
        frameAdvantage = nil
        hitstunLabel = "NEUTRAL"
        playerHeat = 0
        opponentHeat = 0
        playerGuard = CombatRules.maxGuard
        opponentGuard = CombatRules.maxGuard
        playerStandOn = true
        opponentStandOn = true
        opponentCombo = 0
        standState = StandRuntimeState()
        opponentStandState = StandRuntimeState()
        lastDirectionLog = "N"
        paused = false
        screen = .battle
        field.applyStage(spec)
        field.configurePlayer(pDef)
        field.configureOpponent(oDef)
        field.setCameraMode(.normal)
        field.setDrama(0)
        field.setFocus(player: true)
        field.setTimeStop(false)
        startRound(isTraining: isTraining)
        Haptics.prepare()
    }

    private func startRound(isTraining: Bool) {
        playerPos = CombatRules.startPlayer
        opponentPos = CombatRules.startOpponent
        playerHP = playerMaxHP
        opponentHP = opponentMaxHP
        playerGuard = CombatRules.maxGuard
        opponentGuard = CombatRules.maxGuard
        roundTimer = CombatRules.roundTime
        playerMove = nil
        opponentMove = nil
        playerHitstun = 0
        playerBlockstun = 0
        playerStagger = 0
        opponentHitstun = 0
        opponentBlockstun = 0
        opponentStagger = 0
        playerDodgeTime = 0
        playerDodgeInvuln = 0
        playerDodgeCooldown = 0
        opponentDodgeTime = 0
        opponentDodgeInvuln = 0
        opponentDodgeCooldown = 0
        opponentJumpTime = 0
        opponentJumpY = 0
        playerGuarding = false
        playerChainStep = 0
        playerChainTimer = 0
        playerLightHeld = false
        playerLightHoldTime = 0
        comboCount = 0
        comboDamage = 0
        comboTimer = 0
        opponentCombo = 0
        currentHitDamage = 0
        frameAdvantage = nil
        hitstunLabel = "NEUTRAL"
        hitStopLeft = 0
        attackerSlowMoLeft = 0
        slowMoActive = false
        koTimer = 0
        koRoundResolved = false
        retiredShown = false
        timeUpFinish = false
        attackTimerReset()
        titleCard = nil
        bannerTitle = nil
        bannerSubtitle = nil
        field.setCameraMode(.normal)
        field.setDrama(0)
        field.setFocus(player: true)
        field.setPlayerStandGlow(1)
        field.setBossStandGlow(1)
        field.resetActors(playerPos: playerPos, bossPos: opponentPos)

        if isTraining {
            phase = .fighting
            roundIntroStage = 2
            roundIntroTime = 0
            showBanner("TRAINING", subtitle: "\(playerDef.displayName) vs \(opponentDef.displayName)", big: false, duration: 1.2)
            if training.infiniteHeat {
                playerHeat = CombatRules.maxHeat
                opponentHeat = CombatRules.maxHeat
            }
        } else {
            phase = .roundIntro
            roundIntroStage = 0
            roundIntroTime = 0
            showBanner("ROUND \(roundNumber)", subtitle: "BEST OF \(CombatRules.roundsToWin * 2 - 1)", big: true, duration: CombatRules.roundIntroTime)
            pushCallout(text: "ROUND \(roundNumber)", style: .roundStart, large: true)
        }
    }

    func retryBattle() {
        if mode == .training {
            startTraining(playerID: selectedPlayerID, dummyID: selectedDummyID)
            return
        }
        let storyID = stage.mode == .story ? stage.id : nil
        startBattle(mode: mode, storyID: storyID)
    }

    // MARK: - Player input

    func setMove(_ vector: SIMD2<Float>) {
        let clamped = SIMD2<Float>(max(-1, min(1, vector.x)), max(-1, min(1, vector.y)))
        moveVector = clamped
        logDirectionIfNeeded(clamped)
    }

    private var playerCanAct: Bool {
        playerHitstun <= 0 && playerStagger <= 0 && playerDodgeTime <= 0
    }

    func lightDown() {
        guard canPress else { return }
        logInput("L")
        playerLightHeld = true
        playerLightHoldTime = 0
        guard playerCanAct else { return }
        if let mv = playerMove {
            if mv.kind == .light && mv.hit && playerChainTimer > 0 && playerChainStep < 3 {
                startPlayerMove(kind: .light, step: playerChainStep + 1)
            }
            return
        }
        startPlayerMove(kind: .light, step: 1)
        Haptics.tap()
    }

    func lightUp() {
        playerLightHeld = false
        playerLightHoldTime = 0
    }

    func mediumDown() {
        guard canPress else { return }
        logInput("M")
        guard playerCanAct else { return }
        if let mv = playerMove {
            if mv.hit && playerChainTimer > 0 && (mv.kind == .light || mv.kind == .medium) {
                startPlayerMove(kind: .medium)
            }
            return
        }
        startPlayerMove(kind: .medium)
        Haptics.tap()
    }

    func heavyDown() {
        guard canPress else { return }
        logInput("H")
        guard playerCanAct else { return }
        if let mv = playerMove {
            guard mv.hit && playerChainTimer > 0 else { return }
            if mv.kind == .light && mv.step >= 3 {
                startPlayerMove(kind: .flourish)
                pushCallout(text: "EASY BEAT!", style: .ora, large: false)
                return
            }
            if mv.kind == .flourish {
                tryPlayerSuper(cost: CombatRules.hhaCost, kind: .hha)
                return
            }
            if mv.kind == .light || mv.kind == .medium {
                startPlayerMove(kind: .heavy)
                return
            }
            return
        }
        startPlayerMove(kind: .heavy)
        Haptics.tap()
    }

    func tapStand() {
        guard canPress else { return }
        logInput("STAND")
        playerStandOn.toggle()
        standState.isOn = playerStandOn
        pushCallout(text: playerStandOn ? playerDef.standName : "USER MODE", style: .system, large: false)
        field.spawnSpark(at: field.playerHeadPosition(), color: playerStandOn ? playerDef.auraColor : UIColor.lightGray, heavy: false)
        Haptics.tap()
    }

    func dodge() {
        guard canPress else { return }
        logInput("DODGE")
        guard playerCanAct, playerDodgeCooldown <= 0, playerDodgeTime <= 0 else { return }
        let sign: Float = opponentPos.x >= playerPos.x ? 1 : -1
        var dirX: Float = -sign
        if abs(moveVector.x) > 0.3 {
            dirX = moveVector.x > 0 ? 1 : -1
        }
        let dirZ: Float = abs(moveVector.y) > 0.3 ? moveVector.y : 0
        playerDodgeDir = SIMD2<Float>(dirX, dirZ)
        playerDodgeTime = CombatRules.dodgeDuration
        playerDodgeInvuln = CombatRules.dodgeInvuln
        playerDodgeCooldown = CombatRules.dodgeCooldown
        playerMove = nil
        playerLightHeld = false
        field.spawnDust(at: field.player.root.position)
        Haptics.tap()
    }

    func flashCancel() {
        guard canPress else { return }
        logInput("FLASH")
        guard let mv = playerMove, playerHeat >= CombatRules.flashCancelCost else { return }
        let inRecovery = mv.elapsed >= mv.spec.startup + mv.spec.active
        guard inRecovery else { return }
        playerHeat -= CombatRules.flashCancelCost
        playerMove = nil
        playerChainStep = 0
        playerChainTimer = 0
        field.player.play(.idle)
        impactFlash = max(impactFlash, 0.5)
        field.spawnShockwave(at: SCNVector3(playerPos.x, 0.12, playerPos.z), color: UIColor.white, scale: 1.3)
        field.spawnDecal(text: "FLASH CANCEL", at: field.playerHeadPosition() + SCNVector3(0, 0.4, 0.2), color: playerDef.auraColor, width: 1.9, hold: 0.2)
        pushCallout(text: "FLASH CANCEL!", style: .system, large: true)
        Haptics.parry()
    }

    func hhaDown() {
        guard canPress else { return }
        logInput("HHA")
        tryPlayerSuper(cost: CombatRules.hhaCost, kind: .hha)
    }

    func ghaDown() {
        guard canPress else { return }
        logInput("GHA")
        tryPlayerSuper(cost: CombatRules.ghaCost, kind: .gha)
    }

    private func tryPlayerSuper(cost: Double, kind: MoveKind) {
        guard playerHeat >= cost else {
            pushCallout(text: "NOT ENOUGH HEAT", style: .system, large: false)
            return
        }
        guard playerCanAct else { return }
        if let mv = playerMove {
            guard mv.hit && playerChainTimer > 0 else { return }
        }
        playerHeat = max(0, playerHeat - cost)
        startPlayerMove(kind: kind)
        let isGha = kind == .gha
        titleCard = TitleCard(
            fighterName: playerDef.displayName,
            moveName: isGha ? playerDef.ghaName : playerDef.hhaName,
            subtitle: isGha ? "GREAT HEART ATTACK" : "HEART HEAT ATTACK",
            isGreat: isGha,
            tint: playerDef.auraColor
        )
        titleCardUntil = clock + (isGha ? 1.5 : 1.15)
        field.setFocus(player: true)
        field.setCameraMode(isGha ? .gha : .hha)
        field.setDrama(isGha ? 1.0 : 0.8)
        impactFlash = max(impactFlash, isGha ? 0.85 : 0.6)
        field.shake(isGha ? 0.5 : 0.35)
        pushCallout(text: isGha ? "GHA!" : "HHA!", style: isGha ? .gha : .hha, large: true)
        field.spawnDecal(
            text: isGha ? playerDef.ghaName : playerDef.hhaName,
            at: field.playerHeadPosition() + SCNVector3(0, 0.7, 0.2),
            color: playerDef.auraColor,
            width: 2.8,
            hold: 0.5
        )
        Haptics.clash()
    }

    private func moveSpec(kind: MoveKind, def: FighterDef, standOn: Bool, step: Int = 1) -> MoveSpec {
        switch kind {
        case .light: return FighterMoves.light(step: step, def: def, standOn: standOn)
        case .medium: return FighterMoves.medium(def: def, standOn: standOn)
        case .heavy: return FighterMoves.heavy(def: def, standOn: standOn)
        case .flourish: return FighterMoves.flourish(def: def, standOn: standOn)
        case .barrage: return FighterMoves.barrage(def: def, standOn: standOn)
        case .hha: return FighterMoves.hha(def: def, standOn: standOn)
        case .gha: return FighterMoves.gha(def: def, standOn: standOn)
        }
    }

    private func animFor(_ kind: MoveKind) -> FighterAnim {
        switch kind {
        case .light: return .light
        case .medium: return .medium
        case .heavy: return .heavy
        case .flourish: return .flourish
        case .barrage: return .barrage
        case .hha: return .hha
        case .gha: return .gha
        }
    }

    private func startPlayerMove(kind: MoveKind, step: Int = 1) {
        let spec = moveSpec(kind: kind, def: playerDef, standOn: playerStandOn, step: step)
        playerMove = ActiveMove(kind: kind, spec: spec, step: step)
        playerChainTimer = 0
        if kind == .light {
            playerChainStep = step
        } else if kind != .barrage {
            playerChainStep = 0
        }
        field.player.play(animFor(kind), duration: kind == .barrage ? Float(0) : Float(spec.total))
        if kind == .barrage {
            pushCallout(text: playerDef.oraCry, style: playerDef.id == "dio" || playerDef.id == "dio_over_heaven" ? .muda : .ora, large: false)
        }
    }

    private func startOpponentMove(kind: MoveKind) {
        let spec = moveSpec(kind: kind, def: opponentDef, standOn: opponentStandOn, step: 1)
        opponentMove = ActiveMove(kind: kind, spec: spec, step: 1)
        field.boss.play(animFor(kind), duration: kind == .barrage ? Float(0) : Float(spec.total))
        if kind == .hha || kind == .gha {
            let isGha = kind == .gha
            titleCard = TitleCard(
                fighterName: opponentDef.displayName,
                moveName: isGha ? opponentDef.ghaName : opponentDef.hhaName,
                subtitle: isGha ? "GREAT HEART ATTACK" : "HEART HEAT ATTACK",
                isGreat: isGha,
                tint: opponentDef.auraColor
            )
            titleCardUntil = clock + (isGha ? 1.5 : 1.15)
            field.setFocus(player: false)
            field.setCameraMode(isGha ? .gha : .hha)
            field.setDrama(isGha ? 1.0 : 0.8)
            impactFlash = max(impactFlash, isGha ? 0.85 : 0.6)
            field.shake(isGha ? 0.5 : 0.35)
            pushCallout(text: isGha ? "GHA!" : "HHA!", style: isGha ? .gha : .hha, large: true)
            field.spawnDecal(
                text: isGha ? opponentDef.ghaName : opponentDef.hhaName,
                at: field.bossHeadPosition() + SCNVector3(0, 0.7, 0.2),
                color: opponentDef.auraColor,
                width: 2.8,
                hold: 0.5
            )
            Haptics.clash()
        }
    }

    // MARK: - Frame update

    private func tick(dt: Double) {
        clock += dt
        hurtFlash = max(0, hurtFlash - dt * 2.4)
        impactFlash = max(0, impactFlash - dt * 4.2)
        if titleCard != nil && clock >= titleCardUntil {
            titleCard = nil
        }
        if bannerTitle != nil && clock >= bannerUntil {
            bannerTitle = nil
            bannerSubtitle = nil
        }

        pollGamepad()

        if screen != .battle {
            if phase != .title { phase = .title }
            field.tick(dt: dt, time: Float(clock))
            return
        }

        let playerManifest = standState.tick(dt: dt, isOn: playerStandOn)
        field.setPlayerStandGlow(Float(playerManifest))
        let oppManifest = opponentStandState.tick(dt: dt, isOn: opponentStandOn)
        field.setBossStandGlow(Float(oppManifest))

        if paused {
            field.tick(dt: 0.0001, time: Float(clock))
            return
        }

        if hitStopLeft > 0 && phase == .fighting {
            hitStopLeft = max(0, hitStopLeft - dt)
            field.setActorTargets(playerPos: playerPos, bossPos: opponentPos + SIMD3<Float>(0, opponentJumpY, 0))
            field.tick(dt: dt * 0.04, time: Float(clock))
            return
        }

        switch phase {
        case .title, .victory, .defeat:
            field.tick(dt: dt, time: Float(clock))

        case .roundIntro:
            roundIntroTime += dt
            if roundIntroStage == 0 && roundIntroTime >= CombatRules.roundIntroTime {
                roundIntroStage = 1
                roundIntroTime = 0
                showBanner("FIGHT!", subtitle: nil, big: true, duration: CombatRules.fightBannerTime)
                pushCallout(text: "FIGHT!", style: .fight, large: true)
                Haptics.clash()
            } else if roundIntroStage == 1 && roundIntroTime >= CombatRules.fightBannerTime {
                roundIntroStage = 2
                phase = .fighting
            }
            field.tick(dt: dt, time: Float(clock))

        case .fighting:
            updateBattle(rawDt: dt)
            field.setActorTargets(playerPos: playerPos, bossPos: opponentPos + SIMD3<Float>(0, opponentJumpY, 0))
            field.tick(dt: dt, time: Float(clock))
            updateTrainingReadout()

        case .ko:
            koTimer += dt
            let eff = koTimer < CombatRules.koSlowMoTime ? dt * CombatRules.koSlowMoScale : dt
            field.tick(dt: eff, time: Float(clock))
            if !retiredShown && koTimer >= CombatRules.koSlowMoTime {
                retiredShown = true
                slowMoActive = false
                let winnerName = koLoserIsPlayer ? opponentDef.displayName : playerDef.displayName
                if timeUpFinish {
                    showBanner("TIME UP", subtitle: "\(winnerName) WINS", big: true, duration: CombatRules.retiredBannerTime)
                } else {
                    showBanner("RETIRED!", subtitle: "\(winnerName) WINS", big: true, duration: CombatRules.retiredBannerTime)
                    pushCallout(text: "RETIRED!", style: .retired, large: true)
                }
                Haptics.success()
            }
            if retiredShown && koTimer >= CombatRules.koSlowMoTime + CombatRules.retiredBannerTime && !koRoundResolved {
                koRoundResolved = true
                resolveRound(winnerIsPlayer: !koLoserIsPlayer)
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
        guard !paused, phase == .fighting else { return }

        let magnitude = sqrt(pad.moveX * pad.moveX + pad.moveY * pad.moveY)
        if magnitude > 0.2 {
            gamepadMoveActive = true
            setMove(SIMD2<Float>(pad.moveX, -pad.moveY))
        } else if gamepadMoveActive {
            gamepadMoveActive = false
            moveVector = .zero
        }
        if pad.lightPressed && !previous.lightPressed { lightDown() }
        if !pad.lightHeld && previous.lightHeld { lightUp() }
        if pad.mediumPressed && !previous.mediumPressed { mediumDown() }
        if pad.heavyPressed && !previous.heavyPressed { heavyDown() }
        if pad.standPressed && !previous.standPressed { tapStand() }
        if pad.dodgePressed && !previous.dodgePressed { dodge() }
        if pad.hhaPressed && !previous.hhaPressed { hhaDown() }
        if pad.ghaPressed && !previous.ghaPressed { ghaDown() }
        if pad.flashPressed && !previous.flashPressed { flashCancel() }
    }

    // MARK: - Battle simulation

    private func updateBattle(rawDt: Double) {
        if mode != .training {
            roundTimer = max(0, roundTimer - rawDt)
        }

        // Combo decay
        if comboTimer > 0 {
            comboTimer = max(0, comboTimer - rawDt)
            if comboTimer == 0 {
                comboCount = 0
                comboDamage = 0
                opponentBlockedOnce = false
            }
        }

        // Guard refill and heat rules
        playerGuard = min(CombatRules.maxGuard, playerGuard + CombatRules.guardRefillPerSecond * rawDt)
        opponentGuard = min(CombatRules.maxGuard, opponentGuard + CombatRules.guardRefillPerSecond * rawDt)
        if mode == .training && training.infiniteHeat {
            if playerHeat < CombatRules.maxHeat { playerHeat = CombatRules.maxHeat }
            if opponentHeat < CombatRules.maxHeat { opponentHeat = CombatRules.maxHeat }
        }

        if attackerSlowMoLeft > 0 {
            attackerSlowMoLeft = max(0, attackerSlowMoLeft - rawDt)
        }
        let oppScale = attackerSlowMoLeft > 0 ? CombatRules.attackerSlowMoScale : 1.0
        slowMoActive = attackerSlowMoLeft > 0

        // Light hold -> Stand Barrage
        if playerLightHeld, let mv = playerMove, mv.kind == .light {
            playerLightHoldTime += rawDt
            if playerLightHoldTime >= CombatRules.barrageHoldToStart && (mv.hit || mv.elapsed >= mv.spec.startup) {
                startPlayerMove(kind: .barrage)
                playerChainStep = 0
                playerLightHoldTime = 0
            }
        }

        updatePlayerTimers(dt: rawDt)
        updateOpponentTimers(dt: rawDt * oppScale)
        updatePlayerMove(dt: rawDt)
        updateOpponentMove(dt: rawDt * oppScale)
        if phase != .fighting { return }
        updatePlayerMovement(dt: rawDt)
        updateOpponent(dt: rawDt * oppScale)
        resolvePositions()

        if phase != .fighting { return }
        if opponentHP <= 0 {
            startKO(loserIsPlayer: false)
        } else if playerHP <= 0 {
            startKO(loserIsPlayer: true)
        } else if mode != .training && roundTimer <= 0 {
            startTimeout()
        }
    }

    private func updatePlayerTimers(dt: Double) {
        playerDodgeCooldown = max(0, playerDodgeCooldown - dt)
        if playerDodgeInvuln > 0 { playerDodgeInvuln = max(0, playerDodgeInvuln - dt) }
        if playerDodgeTime > 0 {
            playerDodgeTime = max(0, playerDodgeTime - dt)
            if playerDodgeTime == 0 && playerStagger <= 0 && playerHitstun <= 0 && playerBlockstun <= 0 {
                field.player.play(playerGuarding ? .block : .idle)
            }
        }
        if playerStagger > 0 {
            playerStagger = max(0, playerStagger - dt)
            if playerStagger == 0 && playerHitstun <= 0 && playerBlockstun <= 0 && playerMove == nil && playerDodgeTime <= 0 {
                field.player.play(playerGuarding ? .block : .idle)
            }
        }
        if playerHitstun > 0 {
            playerHitstun = max(0, playerHitstun - dt)
            if playerHitstun == 0 && playerStagger <= 0 && playerBlockstun <= 0 && playerMove == nil && playerDodgeTime <= 0 {
                field.player.play(playerGuarding ? .block : .idle)
            }
        }
        if playerBlockstun > 0 {
            playerBlockstun = max(0, playerBlockstun - dt)
            if playerBlockstun == 0 && playerStagger <= 0 && playerHitstun <= 0 && playerMove == nil && playerDodgeTime <= 0 {
                field.player.play(playerGuarding ? .block : .idle)
            }
        }
        if playerChainTimer > 0 {
            playerChainTimer = max(0, playerChainTimer - dt)
            if playerChainTimer == 0 && playerMove == nil {
                playerChainStep = 0
            }
        }
    }

    private func updateOpponentTimers(dt: Double) {
        opponentDodgeCooldown = max(0, opponentDodgeCooldown - dt)
        if opponentDodgeInvuln > 0 { opponentDodgeInvuln = max(0, opponentDodgeInvuln - dt) }
        if opponentDodgeTime > 0 { opponentDodgeTime = max(0, opponentDodgeTime - dt) }
        if opponentJumpTime > 0 { opponentJumpTime = max(0, opponentJumpTime - dt) }
        if opponentStagger > 0 {
            opponentStagger = max(0, opponentStagger - dt)
            if opponentStagger == 0 && opponentHitstun <= 0 && opponentBlockstun <= 0 && opponentMove == nil {
                field.boss.play(.idle)
            }
        }
        if opponentHitstun > 0 {
            opponentHitstun = max(0, opponentHitstun - dt)
            if opponentHitstun == 0 && opponentStagger <= 0 && opponentBlockstun <= 0 && opponentMove == nil {
                field.boss.play(.idle)
            }
        }
        if opponentBlockstun > 0 {
            opponentBlockstun = max(0, opponentBlockstun - dt)
            if opponentBlockstun == 0 && opponentStagger <= 0 && opponentHitstun <= 0 && opponentMove == nil {
                field.boss.play(.idle)
            }
        }
    }

    private func updatePlayerMove(dt: Double) {
        guard let mv = playerMove else { return }
        mv.elapsed += dt
        let activeStart = mv.spec.startup
        let activeEnd = mv.spec.startup + mv.spec.active
        let active = mv.elapsed >= activeStart && mv.elapsed < activeEnd

        if mv.kind == .barrage {
            if active {
                mv.barrageAccum += dt
                while mv.barrageAccum >= CombatRules.barrageTick && playerMove === mv {
                    mv.barrageAccum -= CombatRules.barrageTick
                    resolvePlayerAttack(move: mv)
                }
            }
            if mv.expired {
                playerMove = nil
                playerChainStep = 0
                if playerStagger <= 0 && playerHitstun <= 0 && playerBlockstun <= 0 && playerDodgeTime <= 0 {
                    field.player.play(playerGuarding ? .block : .idle)
                }
            }
            return
        }

        if active && !mv.resolved {
            mv.resolved = true
            resolvePlayerAttack(move: mv)
        }
        if mv.expired {
            playerMove = nil
            if mv.kind == .hha || mv.kind == .gha {
                field.setDrama(0)
                field.setCameraMode(.normal)
                field.setFocus(player: true)
                titleCard = nil
            }
            if playerStagger <= 0 && playerHitstun <= 0 && playerBlockstun <= 0 && playerDodgeTime <= 0 {
                field.player.play(playerGuarding ? .block : .idle)
            }
        }
    }

    private func updateOpponentMove(dt: Double) {
        guard let mv = opponentMove else { return }
        mv.elapsed += dt
        let activeStart = mv.spec.startup
        let activeEnd = mv.spec.startup + mv.spec.active
        let active = mv.elapsed >= activeStart && mv.elapsed < activeEnd

        if mv.kind == .barrage {
            if active {
                mv.barrageAccum += dt
                while mv.barrageAccum >= CombatRules.barrageTick && opponentMove === mv {
                    mv.barrageAccum -= CombatRules.barrageTick
                    resolveOpponentAttack(move: mv)
                }
            }
            if mv.expired {
                opponentMove = nil
                if opponentStagger <= 0 && opponentHitstun <= 0 && opponentBlockstun <= 0 {
                    field.boss.play(.idle)
                }
            }
            return
        }

        if active && !mv.resolved {
            mv.resolved = true
            resolveOpponentAttack(move: mv)
        }
        if mv.expired {
            opponentMove = nil
            if mv.kind == .hha || mv.kind == .gha {
                field.setDrama(0)
                field.setCameraMode(.normal)
                field.setFocus(player: true)
                titleCard = nil
            }
            if opponentStagger <= 0 && opponentHitstun <= 0 && opponentBlockstun <= 0 {
                field.boss.play(.idle)
            }
        }
    }

    // MARK: - Hit resolution (player -> opponent)

    private func resolvePlayerAttack(move: ActiveMove) {
        guard phase == .fighting, opponentHP > 0 else { return }
        let spec = move.spec
        let distX = abs(opponentPos.x - playerPos.x)
        let dz = abs(opponentPos.z - playerPos.z)
        guard distX <= spec.range + 0.22, dz <= 1.05 else { return }
        if opponentDodgeInvuln > 0 || opponentJumpY > 0.25 { return }

        let canBlock = opponentStagger <= 0 && opponentHitstun <= 0 && opponentDodgeTime <= 0
        let wantsBlock: Bool
        if mode == .training {
            wantsBlock = training.guardAll || (training.guardAfterFirst && opponentBlockedOnce)
        } else {
            wantsBlock = aiBlocking
        }

        if canBlock && wantsBlock {
            move.blocked = true
            if move.kind != .barrage {
                move.hit = true
                move.resolved = true
            }
            opponentGuard = max(0, opponentGuard - spec.guardDamage)
            opponentBlockstun = max(opponentBlockstun, spec.blockstun)
            if opponentMove == nil && opponentStagger <= 0 {
                field.boss.play(.block)
            }
            playerHeat = min(CombatRules.maxHeat, playerHeat + (move.kind == .barrage ? 1 : 3))
            opponentHeat = min(CombatRules.maxHeat, opponentHeat + 3)
            let guardPos = SCNVector3((playerPos.x + opponentPos.x) * 0.5, 1.15, (playerPos.z + opponentPos.z) * 0.5 + 0.1)
            field.spawnShockwave(at: guardPos, color: UIColor(red: 0.45, green: 0.8, blue: 1.0, alpha: 1), scale: 0.8)
            if move.kind != .barrage {
                field.spawnBurst(at: guardPos, color: UIColor(red: 0.55, green: 0.85, blue: 1.0, alpha: 1), heavy: false)
                let remaining = max(0, spec.total - move.elapsed)
                frameAdvantage = Int(((spec.blockstun - remaining) * 60.0).rounded())
                hitStopLeft = max(hitStopLeft, 0.025)
                Haptics.tap()
            }
            pushBack(attackerIsPlayer: true, amount: spec.pushback)

            if opponentGuard <= 0 {
                opponentGuard = CombatRules.guardCrushRecover
                opponentStagger = CombatRules.guardCrushStagger
                opponentHitstun = 0
                opponentBlockstun = 0
                opponentMove = nil
                field.boss.play(.guardCrush)
                pushCallout(text: "GUARD CRUSH!", style: .guardCrush, large: true)
                impactFlash = max(impactFlash, 0.6)
                field.shake(0.4)
                field.spawnDecal(text: "GUARD CRUSH", at: field.bossHeadPosition() + SCNVector3(0, 0.5, 0.2), color: UIColor(red: 0.6, green: 0.9, blue: 1.0, alpha: 1), width: 2.2, hold: 0.3)
                Haptics.clash()
            }
            return
        }

        // Hit
        move.hit = true
        if move.kind != .barrage {
            move.resolved = true
        }
        let counter = opponentMove != nil && opponentMove!.elapsed < opponentMove!.spec.startup
        var dmg = spec.damage
        if counter && move.kind != .barrage {
            dmg *= CombatRules.counterMultiplier
        }
        opponentHP = max(0, opponentHP - dmg)
        if mode == .training && training.infiniteHP {
            opponentHP = opponentMaxHP
        }
        currentHitDamage = dmg
        comboDamage += dmg
        comboCount += 1
        comboTimer = CombatRules.comboWindow
        opponentHitstun = max(opponentHitstun, spec.hitstun)
        opponentBlockstun = 0
        opponentMove = nil
        if spec.knockdown && move.kind != .barrage {
            opponentHitstun = max(opponentHitstun, 0.9)
        }
        if opponentStagger <= 0 {
            field.boss.play(.hitstun, duration: Float(opponentHitstun))
        }
        playerHeat = min(CombatRules.maxHeat, playerHeat + spec.meterGain)
        opponentHeat = min(CombatRules.maxHeat, opponentHeat + 4)
        if move.kind != .barrage {
            playerChainTimer = CombatRules.chainWindow
            let remaining = max(0, spec.total - move.elapsed)
            frameAdvantage = Int(((spec.hitstun - remaining) * 60.0).rounded())
        }
        opponentBlockedOnce = true

        let color = playerDef.auraColor
        if move.kind == .barrage {
            let left = Int(clock * 20) % 2 == 0
            let fistPos = playerStandOn ? field.standFistPoint(left: left) : field.fistImpactPoint(left: left)
            field.spawnPunchTrail(at: fistPos, color: color)
            field.spawnPunchTrail(
                at: SCNVector3(opponentPos.x + Float.random(in: -0.2...0.2), 1.2 + Float.random(in: -0.35...0.35), opponentPos.z + 0.12),
                color: color
            )
            hitStopLeft = max(hitStopLeft, 0.012)
            Haptics.tap()
            if comboCount % 6 == 0 {
                pushCallout(text: comboCount >= 12 ? playerDef.oraCry : "\(comboCount) HITS!", style: styleForOra(), large: comboCount >= 12)
            }
        } else {
            let hitPos = SCNVector3(opponentPos.x, 1.25, opponentPos.z + 0.18)
            let bigHit = move.kind == .heavy || move.kind == .flourish || move.kind == .hha || move.kind == .gha
            field.spawnSpark(at: hitPos, color: color, heavy: bigHit)
            if move.kind != .light {
                field.spawnSlash(at: hitPos + SCNVector3(0, 0.1, 0.12), color: color, angle: Float.random(in: -0.8...0.8))
            }
            let hs: Double
            switch move.kind {
            case .light: hs = CombatRules.hitStopLight
            case .medium: hs = CombatRules.hitStopMedium
            default: hs = CombatRules.hitStopHeavy
            }
            hitStopLeft = max(hitStopLeft, hs)
            impactFlash = max(impactFlash, move.kind == .light ? 0.2 : 0.4)
            field.shake(move.kind == .light ? 0.15 : (move.kind == .gha ? 0.6 : 0.32))
            Haptics.hit()
            if comboCount == 2 || comboCount == 5 || comboCount == 10 || comboCount == 15 || comboCount == 20 {
                pushCallout(text: "\(comboCount) HITS!", style: .combo, large: comboCount >= 10)
            }
        }

        if counter && move.kind != .barrage {
            pushCallout(text: "COUNTER!", style: .counter, large: true)
            field.spawnDecal(text: "COUNTER!", at: SCNVector3(opponentPos.x, 2.2, opponentPos.z + 0.2), color: UIColor(red: 1.0, green: 0.9, blue: 0.35, alpha: 1), width: 2.0, hold: 0.3)
            Haptics.parry()
        }

        if move.kind == .hha || move.kind == .gha {
            pushCallout(text: move.kind == .gha ? "GHA!" : "HHA!", style: move.kind == .gha ? .gha : .hha, large: true)
            field.spawnDecal(text: playerDef.oraCry, at: field.bossHeadPosition() + SCNVector3(0, 0.5, 0.2), color: playerDef.auraColor, width: 2.4, hold: 0.4)
            if move.kind == .gha {
                field.spawnLightning(at: SCNVector3(opponentPos.x, 0.6, opponentPos.z), color: playerDef.auraColor)
                Haptics.finisher()
            }
        }

        pushBack(attackerIsPlayer: true, amount: spec.pushback)
    }

    private func styleForOra() -> CalloutStyle {
        (playerDef.id == "dio" || playerDef.id == "dio_over_heaven") ? .muda : .ora
    }

    // MARK: - Hit resolution (opponent -> player)

    private func resolveOpponentAttack(move: ActiveMove) {
        guard phase == .fighting, playerHP > 0 else { return }
        let spec = move.spec
        let distX = abs(opponentPos.x - playerPos.x)
        let dz = abs(opponentPos.z - playerPos.z)
        guard distX <= spec.range + 0.22, dz <= 1.05 else { return }

        // Dodge i-frames and Stylish Evade
        if playerDodgeInvuln > 0 {
            if !move.evaded {
                move.evaded = true
                if move.kind != .barrage {
                    move.resolved = true
                }
                let early = playerDodgeTime > CombatRules.dodgeDuration - CombatRules.stylishEvadeWindow
                if early {
                    attackerSlowMoLeft = CombatRules.attackerSlowMoTime
                    playerHeat = min(CombatRules.maxHeat, playerHeat + 15)
                    pushCallout(text: "STYLISH EVADE!", style: .counter, large: true)
                    field.spawnShockwave(at: SCNVector3(playerPos.x, 0.5, playerPos.z), color: UIColor.white, scale: 1.2)
                    field.spawnDecal(text: "STYLISH", at: field.playerHeadPosition() + SCNVector3(0, 0.45, 0.2), color: UIColor.white, width: 1.9, hold: 0.25)
                    impactFlash = max(impactFlash, 0.45)
                    field.shake(0.25)
                    Haptics.parry()
                }
            }
            return
        }

        let canBlock = playerStagger <= 0 && playerHitstun <= 0 && playerDodgeTime <= 0
        if canBlock && playerGuarding {
            if move.kind != .barrage {
                move.hit = true
                move.resolved = true
            }
            playerGuard = max(0, playerGuard - spec.guardDamage)
            playerBlockstun = max(playerBlockstun, spec.blockstun)
            if playerMove == nil && playerStagger <= 0 {
                field.player.play(.block)
            }
            let guardPos = SCNVector3((playerPos.x + opponentPos.x) * 0.5, 1.15, (playerPos.z + opponentPos.z) * 0.5 + 0.1)
            field.spawnShockwave(at: guardPos, color: UIColor(red: 0.45, green: 0.8, blue: 1.0, alpha: 1), scale: 0.8)
            if move.kind != .barrage {
                field.spawnBurst(at: guardPos, color: UIColor(red: 0.55, green: 0.85, blue: 1.0, alpha: 1), heavy: false)
                hitStopLeft = max(hitStopLeft, 0.025)
                Haptics.tap()
            }
            playerHeat = min(CombatRules.maxHeat, playerHeat + (move.kind == .barrage ? 1 : 4))
            opponentHeat = min(CombatRules.maxHeat, opponentHeat + 3)
            pushBack(attackerIsPlayer: false, amount: spec.pushback)

            if playerGuard <= 0 {
                playerGuard = CombatRules.guardCrushRecover
                playerStagger = CombatRules.guardCrushStagger
                playerHitstun = 0
                playerBlockstun = 0
                playerMove = nil
                playerLightHeld = false
                field.player.play(.guardCrush)
                pushCallout(text: "GUARD CRUSH!", style: .guardCrush, large: true)
                impactFlash = max(impactFlash, 0.6)
                field.shake(0.4)
                field.spawnDecal(text: "GUARD CRUSH", at: field.playerHeadPosition() + SCNVector3(0, 0.5, 0.2), color: UIColor(red: 0.6, green: 0.9, blue: 1.0, alpha: 1), width: 2.2, hold: 0.3)
                Haptics.clash()
            }
            return
        }

        // Hit
        move.hit = true
        if move.kind != .barrage {
            move.resolved = true
        }
        let dmg = spec.damage
        playerHP = max(0, playerHP - dmg)
        if mode == .training && training.infiniteHP {
            playerHP = playerMaxHP
        }
        currentHitDamage = dmg
        opponentCombo += 1
        comboCount = 0
        comboDamage = 0
        comboTimer = 0
        opponentBlockedOnce = false
        playerHitstun = max(playerHitstun, spec.hitstun)
        playerBlockstun = 0
        playerMove = nil
        playerChainStep = 0
        playerChainTimer = 0
        playerLightHeld = false
        if playerStagger <= 0 {
            field.player.play(.hitstun, duration: Float(playerHitstun))
        }
        playerHeat = min(CombatRules.maxHeat, playerHeat + 4)
        opponentHeat = min(CombatRules.maxHeat, opponentHeat + spec.meterGain)

        let hitPos = SCNVector3(playerPos.x, 1.25, playerPos.z + 0.18)
        let color = opponentDef.auraColor
        if move.kind == .barrage {
            field.spawnPunchTrail(at: hitPos, color: color)
            hitStopLeft = max(hitStopLeft, 0.012)
            Haptics.tap()
        } else {
            field.spawnSpark(at: hitPos, color: color, heavy: spec.knockdown)
            field.spawnSlash(at: hitPos + SCNVector3(0, 0.1, 0.12), color: color, angle: Float.random(in: -0.8...0.8))
            let hs: Double
            switch move.kind {
            case .light: hs = CombatRules.hitStopLight
            case .medium: hs = CombatRules.hitStopMedium
            default: hs = CombatRules.hitStopHeavy
            }
            hitStopLeft = max(hitStopLeft, hs)
            impactFlash = max(impactFlash, 0.3)
            hurtFlash = min(1, hurtFlash + 0.7)
            field.shake(0.32)
            Haptics.hit()
            if move.kind == .hha || move.kind == .gha {
                field.spawnDecal(text: opponentDef.oraCry, at: field.playerHeadPosition() + SCNVector3(0, 0.5, 0.2), color: opponentDef.auraColor, width: 2.4, hold: 0.4)
                field.spawnLightning(at: SCNVector3(playerPos.x, 0.6, playerPos.z), color: opponentDef.auraColor)
                Haptics.finisher()
            }
        }
        pushBack(attackerIsPlayer: false, amount: spec.pushback)
    }

    // MARK: - Movement & AI

    private func clampArena(_ p: SIMD3<Float>) -> SIMD3<Float> {
        SIMD3<Float>(
            min(max(p.x, CombatRules.arenaMinX), CombatRules.arenaMaxX),
            0,
            min(max(p.z, CombatRules.arenaMinZ), CombatRules.arenaMaxZ)
        )
    }

    private func pushBack(attackerIsPlayer: Bool, amount: Float) {
        let sign: Float = opponentPos.x >= playerPos.x ? 1 : -1
        if attackerIsPlayer {
            opponentPos.x += sign * amount
            playerPos.x -= sign * amount * 0.2
        } else {
            playerPos.x -= sign * amount
            opponentPos.x += sign * amount * 0.2
        }
        playerPos = clampArena(playerPos)
        opponentPos = clampArena(opponentPos)
    }

    private func resolvePositions() {
        playerPos = clampArena(playerPos)
        opponentPos = clampArena(opponentPos)
        let dx = opponentPos.x - playerPos.x
        let dist = abs(dx)
        if dist < CombatRules.pushbox {
            let push = (CombatRules.pushbox - dist) * 0.5
            let dir: Float = dx >= 0 ? 1 : -1
            playerPos.x -= dir * push
            opponentPos.x += dir * push
            playerPos = clampArena(playerPos)
            opponentPos = clampArena(opponentPos)
        }
    }

    private func updatePlayerMovement(dt: Double) {
        let sign: Float = opponentPos.x >= playerPos.x ? 1 : -1

        if playerDodgeTime > 0 {
            playerPos.x += playerDodgeDir.x * CombatRules.dashSpeed * Float(dt)
            playerPos.z += playerDodgeDir.y * CombatRules.dashSpeed * 0.55 * Float(dt)
            playerPos = clampArena(playerPos)
            if abs(playerDodgeDir.x) > 0.1 {
                field.player.play(.dash, duration: Float(CombatRules.dodgeDuration))
                field.player.setMoving(playerDodgeDir.x >= 0 ? 1 : -1)
            } else {
                field.player.play(.sidestep, duration: Float(CombatRules.dodgeDuration))
                field.player.setMoving(0, lean: playerDodgeDir.y >= 0 ? 1 : -1)
            }
            return
        }

        playerGuarding = playerStagger <= 0 && playerDodgeTime <= 0 && playerMove == nil && moveVector.x * sign < -0.35
        let free = playerMove == nil && playerHitstun <= 0 && playerStagger <= 0 && playerBlockstun <= 0
        guard free else {
            field.player.setMoving(0)
            return
        }

        if playerGuarding {
            field.player.setMoving(0)
            if field.player.anim != .block {
                field.player.play(.block)
            }
            return
        }

        let ix = moveVector.x
        let iy = moveVector.y
        if abs(ix) > 0.12 || abs(iy) > 0.12 {
            let speed = playerDef.walkSpeed * (playerStandOn ? 1.0 : 1.22)
            playerPos.x += ix * speed * Float(dt)
            playerPos.z += iy * CombatRules.sidestepSpeed * Float(dt) * 0.9
            playerPos = clampArena(playerPos)
            if abs(ix) > 0.12 {
                let moveSign: Float = ix * sign >= 0 ? 1 : -1
                field.player.setMoving(moveSign, lean: 1)
                if field.player.anim != .walk, field.player.anim != .dash {
                    field.player.play(.walk)
                }
            } else {
                field.player.setMoving(0, lean: iy >= 0 ? 1 : -1)
                if field.player.anim != .sidestep, field.player.anim != .dash {
                    field.player.play(.sidestep, duration: 0.3)
                }
            }
        } else {
            field.player.setMoving(0)
            if field.player.anim == .walk || field.player.anim == .sidestep || field.player.anim == .block {
                field.player.play(.idle)
            }
        }
    }

    private var opponentCanAct: Bool {
        opponentStagger <= 0 && opponentHitstun <= 0 && opponentBlockstun <= 0 && opponentMove == nil && opponentJumpTime <= 0
    }

    private func updateOpponent(dt: Double) {
        let distX = abs(opponentPos.x - playerPos.x)
        let sign: Float = playerPos.x >= opponentPos.x ? 1 : -1

        if mode == .training {
            if opponentStandOn != training.dummyStandOn {
                opponentStandOn = training.dummyStandOn
            }
        }

        // Training jump
        if mode == .training && training.jump && !training.cpuAI {
            if opponentJumpTime <= 0 && opponentCanAct {
                jumpCooldown -= dt
                if jumpCooldown <= 0 {
                    opponentJumpTime = 0.72
                    jumpCooldown = 1.3
                    field.spawnDust(at: field.boss.root.position)
                }
            }
            opponentJumpY = opponentJumpTime > 0 ? sin((1 - Float(opponentJumpTime / 0.72)) * .pi) * 0.85 : 0
        } else {
            if opponentJumpTime <= 0 {
                opponentJumpY = 0
            } else {
                opponentJumpY = sin((1 - Float(opponentJumpTime / 0.72)) * .pi) * 0.85
            }
        }

        let useAI = mode == .training ? training.cpuAI : true
        guard useAI else {
            field.boss.setMoving(0)
            if mode == .training && training.attackBack {
                aiAttackTimer -= dt
                if aiAttackTimer <= 0 && opponentCanAct {
                    if distX > 1.9 {
                        opponentPos.x += sign * opponentDef.walkSpeed * 0.7 * Float(dt)
                        opponentPos = clampArena(opponentPos)
                        field.boss.setMoving(1)
                        if field.boss.anim != .walk { field.boss.play(.walk) }
                    } else {
                        let kind: MoveKind = Int.random(in: 0..<3) == 0 ? .medium : .light
                        startOpponentMove(kind: kind)
                        aiAttackTimer = Double.random(in: 0.9...1.4)
                    }
                } else if distX <= 1.9 && field.boss.anim == .walk {
                    field.boss.play(.idle)
                }
            }
            return
        }

        aiTimer -= dt
        aiAttackTimer -= dt

        if playerMove != nil {
            if !aiBlockDecided {
                aiBlockDecided = true
                aiBlocking = Double.random(in: 0..<1) < 0.35
            }
        } else {
            aiBlockDecided = false
            aiBlocking = false
        }

        if !opponentCanAct {
            field.boss.setMoving(0)
            return
        }

        if distX > 2.0 {
            let speed = opponentDef.walkSpeed * 0.82
            opponentPos.x += sign * speed * Float(dt)
            opponentPos.z += sin(Float(clock) * 1.7) * 0.35 * Float(dt)
            opponentPos = clampArena(opponentPos)
            field.boss.setMoving(1)
            if field.boss.anim != .walk {
                field.boss.play(.walk)
            }
        } else {
            field.boss.setMoving(0)
            if field.boss.anim == .walk {
                field.boss.play(.idle)
            }
        }

        if aiAttackTimer <= 0 && distX <= 2.4 {
            var choices: [MoveKind] = [.light, .light, .medium, .heavy, .barrage]
            if opponentHeat >= CombatRules.hhaCost, mode != .training || training.infiniteHeat {
                choices.append(.hha)
            }
            let kind = choices.randomElement() ?? .light
            if kind == .hha {
                opponentHeat = max(0, opponentHeat - CombatRules.hhaCost)
            }
            startOpponentMove(kind: kind)
            aiAttackTimer = Double.random(in: 0.6...1.1)
        }
    }

    // MARK: - KO, rounds, match end

    private func startKO(loserIsPlayer: Bool) {
        guard phase == .fighting else { return }
        phase = .ko
        koTimer = 0
        koRoundResolved = false
        retiredShown = false
        timeUpFinish = false
        koLoserIsPlayer = loserIsPlayer
        playerMove = nil
        opponentMove = nil
        playerLightHeld = false
        playerLightHoldTime = 0
        hitStopLeft = 0
        attackerSlowMoLeft = 0
        slowMoActive = true
        impactFlash = 1.0
        field.shake(0.6)
        field.setDrama(0)
        field.setFocus(player: !loserIsPlayer)
        field.setCameraMode(.ko)
        titleCard = nil
        pushCallout(text: "K.O.", style: .retired, large: true)
        let loserRig = loserIsPlayer ? field.player : field.boss
        let winnerRig = loserIsPlayer ? field.boss : field.player
        loserRig.play(.ko, duration: 0.9)
        winnerRig.play(.victory)
        field.spawnDecal(text: "K.O.", at: field.bossHeadPosition() + SCNVector3(0, 0.4, 0.2), color: UIColor(red: 1.0, green: 0.85, blue: 0.3, alpha: 1), width: 2.6, hold: 0.6)
        Haptics.finisher()
        Haptics.stopRumble()
    }

    private func startTimeout() {
        guard phase == .fighting else { return }
        let playerWins = playerHP >= opponentHP
        phase = .ko
        koTimer = 0
        koRoundResolved = false
        retiredShown = false
        timeUpFinish = true
        koLoserIsPlayer = !playerWins
        playerMove = nil
        opponentMove = nil
        playerLightHeld = false
        hitStopLeft = 0
        attackerSlowMoLeft = 0
        slowMoActive = true
        field.setDrama(0)
        field.setFocus(player: playerWins)
        field.setCameraMode(.ko)
        titleCard = nil
        pushCallout(text: "TIME UP", style: .roundStart, large: true)
        if playerWins {
            field.boss.play(.ko, duration: 0.9)
            field.player.play(.victory)
        } else {
            field.player.play(.ko, duration: 0.9)
            field.boss.play(.victory)
        }
    }

    private func resolveRound(winnerIsPlayer: Bool) {
        slowMoActive = false
        slowMoLeftReset()
        if mode == .training { return }
        if winnerIsPlayer {
            playerRoundWins += 1
        } else {
            opponentRoundWins += 1
        }
        if playerRoundWins >= CombatRules.roundsToWin || opponentRoundWins >= CombatRules.roundsToWin {
            endMatch(playerWon: playerRoundWins >= CombatRules.roundsToWin)
        } else {
            roundNumber += 1
            startRound(isTraining: false)
        }
    }

    private func slowMoLeftReset() {
        attackerSlowMoLeft = 0
    }

    private func endMatch(playerWon: Bool) {
        phase = playerWon ? .victory : .defeat
        matchWinner = playerWon ? playerDef.displayName : opponentDef.displayName
        playerMove = nil
        opponentMove = nil
        playerLightHeld = false
        titleCard = nil
        bannerTitle = nil
        bannerSubtitle = nil
        slowMoActive = false
        field.setDrama(0)
        field.setFocus(player: playerWon)
        field.setCameraMode(.victory)
        Haptics.stopRumble()

        if playerWon {
            var lines: [String] = []
            let points = stage.rewardPoints
            let xpGain = stage.rewardXP
            profile.diskPoints += points
            profile.xp += xpGain
            var levels = 0
            while profile.xp >= CombatRules.xpPerLevel {
                profile.xp -= CombatRules.xpPerLevel
                profile.level += 1
                levels += 1
            }
            if xpGain > 0 { lines.append("+\(xpGain) XP") }
            if levels > 0 { lines.append("LEVEL UP! LV.\(profile.level)") }
            if points > 0 { lines.append("+\(points) STAND DISK POINTS") }
            if mode != .training && !profile.clearedStages.contains(stage.id) {
                profile.clearedStages.append(stage.id)
                lines.append("STAGE CLEARED: \(stage.partLabel) · \(stage.chapter)")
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
            Haptics.success()
        } else {
            rewardLines = ["\(opponentDef.displayName) wins the match. Try again."]
            Haptics.failure()
        }
    }

    // MARK: - Training controls

    func trainingToggle(_ key: String) {
        switch key {
        case "stand":
            training.dummyStandOn.toggle()
        case "guardAll":
            training.guardAll.toggle()
        case "guardAfterFirst":
            training.guardAfterFirst.toggle()
            opponentBlockedOnce = false
        case "jump":
            training.jump.toggle()
            if !training.jump {
                opponentJumpTime = 0
                opponentJumpY = 0
            }
        case "attackBack":
            training.attackBack.toggle()
            aiAttackTimer = 0.6
        case "cpu":
            training.cpuAI.toggle()
            aiAttackTimer = 0.7
        case "infiniteHP":
            training.infiniteHP.toggle()
            if training.infiniteHP {
                playerHP = playerMaxHP
                opponentHP = opponentMaxHP
            }
        case "infiniteHeat":
            training.infiniteHeat.toggle()
            if training.infiniteHeat {
                playerHeat = CombatRules.maxHeat
                opponentHeat = CombatRules.maxHeat
            }
        default:
            break
        }
        Haptics.tap()
    }

    func resetPositions() {
        guard mode == .training else { return }
        playerPos = CombatRules.startPlayer
        opponentPos = CombatRules.startOpponent
        playerMove = nil
        opponentMove = nil
        playerHitstun = 0
        playerBlockstun = 0
        playerStagger = 0
        opponentHitstun = 0
        opponentBlockstun = 0
        opponentStagger = 0
        playerDodgeTime = 0
        playerDodgeInvuln = 0
        opponentJumpTime = 0
        opponentJumpY = 0
        playerHP = playerMaxHP
        opponentHP = opponentMaxHP
        playerGuard = CombatRules.maxGuard
        opponentGuard = CombatRules.maxGuard
        comboCount = 0
        comboDamage = 0
        comboTimer = 0
        opponentCombo = 0
        opponentBlockedOnce = false
        frameAdvantage = nil
        currentHitDamage = 0
        attackTimerReset()
        field.player.play(.idle)
        field.boss.play(.idle)
        field.setCameraMode(.normal)
        field.setDrama(0)
        field.setFocus(player: true)
        field.resetActors(playerPos: playerPos, bossPos: opponentPos)
        Haptics.tap()
    }

    private func updateTrainingReadout() {
        let label: String
        if opponentStagger > 0 {
            label = "STAGGER \(Int(ceil(opponentStagger * 60)))F"
        } else if opponentHitstun > 0 {
            label = "HITSTUN \(Int(ceil(opponentHitstun * 60)))F"
        } else if opponentBlockstun > 0 {
            label = "BLOCKSTUN \(Int(ceil(opponentBlockstun * 60)))F"
        } else {
            label = "NEUTRAL"
        }
        if hitstunLabel != label {
            hitstunLabel = label
        }
    }

    // MARK: - Input history

    private func logInput(_ button: String) {
        let text = "\(directionLabel()) + \(button)"
        inputHistory.append(InputLogEntry(text: text, isButton: true))
        if inputHistory.count > 8 {
            inputHistory.removeFirst(inputHistory.count - 8)
        }
    }

    private func directionLabel() -> String {
        var parts: [String] = []
        if moveVector.x < -0.35 { parts.append("←") } else if moveVector.x > 0.35 { parts.append("→") }
        if moveVector.y < -0.35 { parts.append("↑") } else if moveVector.y > 0.35 { parts.append("↓") }
        return parts.isEmpty ? "N" : parts.joined(separator: "")
    }

    private func logDirectionIfNeeded(_ v: SIMD2<Float>) {
        var parts: [String] = []
        if v.x < -0.35 { parts.append("←") } else if v.x > 0.35 { parts.append("→") }
        if v.y < -0.35 { parts.append("↑") } else if v.y > 0.35 { parts.append("↓") }
        let label = parts.isEmpty ? "N" : parts.joined(separator: "")
        guard label != lastDirectionLog else { return }
        lastDirectionLog = label
        guard screen == .battle, phase == .fighting else { return }
        inputHistory.append(InputLogEntry(text: label, isButton: false))
        if inputHistory.count > 8 {
            inputHistory.removeFirst(inputHistory.count - 8)
        }
    }

    // MARK: - Presentation helpers

    private func showBanner(_ title: String, subtitle: String?, big: Bool, duration: Double) {
        bannerTitle = title
        bannerSubtitle = subtitle
        bannerBig = big
        bannerUntil = clock + duration
    }

    func pushCallout(text: String, style: CalloutStyle, large: Bool) {
        let callout = SFXCallout(text: text, style: style, isLarge: large, seed: Int.random(in: 0..<9973))
        callouts.append(callout)
        if callouts.count > 6 {
            callouts.removeFirst(callouts.count - 6)
        }
        let id = callout.id
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            self?.callouts.removeAll { $0.id == id }
        }
    }
}
