import Foundation
import SwiftUI
import SceneKit
import QuartzCore
import simd

final class GameController: NSObject, ObservableObject {
    // MARK: - Roster & scene

    let roster: [SquadUnit] = SquadCatalog.units
    let scene: SCNScene
    private let field: Battlefield

    // MARK: - Published HUD state

    @Published var phase: GamePhase = .title
    @Published var activeIndex: Int = 0
    @Published var unitHP: [Double]
    @Published var sp: Double = 0
    @Published var standOn: Bool = true
    @Published var combo: Int = 0
    @Published var comboProgress: Double = 0
    @Published var bossHP: Double = CombatRules.bossMaxHP
    @Published var bossTelegraphRemaining: Double = 0
    @Published var bossTelegraphTotal: Double = 0
    @Published var bossTelegraphLabel: String = ""
    @Published var parryWindowOpen: Bool = false
    @Published var timeStopLeft: Double = 0
    @Published var timeStopCooldownLeft: Double = 0
    @Published var ultimateLeft: Double = 0
    @Published var ultimateTotal: Double = 1
    @Published var ultimateTitle: String = ""
    @Published var oraHeld: Bool = false
    @Published var callouts: [SFXCallout] = []
    @Published var hurtFlash: Double = 0
    @Published var impactFlash: Double = 0
    @Published var bannerTitle: String? = nil
    @Published var bannerSubtitle: String? = nil

    // MARK: - Private gameplay state

    private var standState = StandRuntimeState()
    private var timeStopState = TimeStopState()
    private var ultimateFreezesTime = false
    private var ultimateTickAccum: Double = 0

    private var playerPos = CombatRules.startPlayer
    private var bossPos = CombatRules.startBoss
    private var moveVector = SIMD2<Float>(0, 0)
    private var playerMoving: Float = 0

    private var clock: Double = 0
    private var bannerUntil: Double = 0
    private var comboTimer: Double = 0
    private var parryCooldownLeft: Double = 0
    private var swapCooldownLeft: Double = 0
    private var oraAccum: Double = 0
    private var punchCount: Int = 0

    private enum BossState: Equatable {
        case intro
        case approach
        case telegraph
        case strike
        case recover
        case staggered
        case dead
    }

    private enum BossAttack: Equatable {
        case strike
        case flurry
    }

    private var bossState: BossState = .intro
    private var bossStateTime: Double = 0
    private var bossAttack: BossAttack = .strike
    private var bossTelegraphDuration: Double = 0
    private var bossPhaseTwo: Bool = false
    private var flurryLeft: Int = 0
    private var flurryTimer: Double = 0
    private var menacingTimer: Double = 0

    private var frameTimer: Timer?
    private var lastFrameTime: CFTimeInterval = 0

    // MARK: - Derived values for the HUD

    var activeUnit: SquadUnit {
        let index = min(max(activeIndex, 0), roster.count - 1)
        return roster[index]
    }

    var activeHP: Double {
        unitHP.indices.contains(activeIndex) ? unitHP[activeIndex] : 0
    }

    var hpFraction: Double { max(0, min(1, activeHP / max(1, activeUnit.maxHP))) }
    var bossFraction: Double { max(0, min(1, bossHP / CombatRules.bossMaxHP)) }
    var spFraction: Double { max(0, min(1, sp / CombatRules.maxSP)) }

    var canTimeStop: Bool {
        phase == .fighting && ultimateLeft <= 0 && timeStopState.cooldownLeft <= 0
            && timeStopState.activeLeft <= 0 && sp >= CombatRules.timeStopCost
    }

    var canUltimate: Bool {
        phase == .fighting && ultimateLeft <= 0 && sp >= CombatRules.ultimateCost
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

    // MARK: - Lifecycle

    init() {
        let units = SquadCatalog.units
        let field = Battlefield(unit: units[0])
        self.field = field
        self.scene = field.scene
        self.unitHP = units.map { $0.maxHP }
        super.init()
        field.resetActors(playerPos: CombatRules.startPlayer, bossPos: CombatRules.startBoss)
        field.setActorTargets(playerPos: CombatRules.startPlayer, bossPos: CombatRules.startBoss)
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

    // MARK: - Player commands (called from the HUD)

    func startBattle() {
        unitHP = roster.map { $0.maxHP }
        activeIndex = 0
        sp = 0
        standOn = true
        standState = StandRuntimeState()
        combo = 0
        comboTimer = 0
        comboProgress = 0
        bossHP = CombatRules.bossMaxHP
        bossTelegraphRemaining = 0
        bossTelegraphTotal = 0
        bossTelegraphLabel = ""
        parryWindowOpen = false
        timeStopState = TimeStopState()
        timeStopLeft = 0
        timeStopCooldownLeft = 0
        ultimateLeft = 0
        ultimateTotal = 1
        ultimateTitle = ""
        ultimateFreezesTime = false
        ultimateTickAccum = 0
        oraHeld = false
        oraAccum = 0
        punchCount = 0
        hurtFlash = 0
        impactFlash = 0.6
        callouts.removeAll()
        playerPos = CombatRules.startPlayer
        bossPos = CombatRules.startBoss
        moveVector = .zero
        playerMoving = 0
        parryCooldownLeft = 0
        swapCooldownLeft = 0
        bossPhaseTwo = false
        flurryLeft = 0
        flurryTimer = 0
        menacingTimer = 0
        bossAttack = .strike
        setBossState(.intro)

        field.applyUnit(roster[0])
        field.setPlayerStandGlow(1)
        field.setTimeStop(false)
        field.resetActors(playerPos: playerPos, bossPos: bossPos)

        phase = .fighting
        showBanner("READY?", subtitle: "TAP STAND DURING A WIND-UP TO PARRY", duration: 1.4)
        pushCallout(text: "ゴゴゴゴ", style: .menacing, large: false)
    }

    func setMove(_ vector: SIMD2<Float>) {
        moveVector = vector
    }

    func oraPressed() {
        guard phase == .fighting, ultimateLeft <= 0 else { return }
        if !oraHeld {
            oraHeld = true
            oraAccum = 0
        }
    }

    func oraReleased() {
        oraHeld = false
        oraAccum = 0
    }

    /// Top-left STAND button.
    /// Outside a boss wind-up it toggles the Stand. During a wind-up it is the PARRY input.
    func tapStand() {
        guard phase == .fighting, ultimateLeft <= 0 else { return }
        if bossState == .telegraph {
            attemptParry()
            return
        }
        standOn.toggle()
        standState.isOn = standOn
        pushCallout(text: standOn ? activeUnit.standName : "STAND OFF", style: .menacing, large: false)
        field.spawnSpark(at: field.playerHeadPosition(), color: standOn ? activeUnit.auraColor : UIColor.lightGray, bossHit: false)
    }

    func triggerTimeStop() {
        guard phase == .fighting,
              ultimateLeft <= 0,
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
        refreshTimeStopVisual()
        let head = field.bossHeadPosition()
        let ice = UIColor(red: 0.55, green: 0.8, blue: 1.0, alpha: 1)
        field.spawnDecal(text: "TIME STOP", at: head + SCNVector3(0, 0.55, 0), color: ice, width: 2.6)
        field.spawnDecal(text: "THE WORLD", at: head + SCNVector3(0, -0.1, 0.3), color: UIColor(red: 0.8, green: 0.9, blue: 1.0, alpha: 1), width: 2.2, hold: 0.5)
        pushCallout(text: "TIME STOP!", style: .timeStop, large: true)
    }

    func triggerUltimate() {
        guard phase == .fighting, ultimateLeft <= 0, sp >= CombatRules.ultimateCost else { return }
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

        // A cinematic finisher cancels the current boss wind-up.
        bossTelegraphRemaining = 0
        bossTelegraphTotal = 0
        bossTelegraphLabel = ""
        parryWindowOpen = false
        setBossState(.recover)

        impactFlash = 1.0
        field.shake(0.5)
        refreshTimeStopVisual()

        pushCallout(text: unit.ultimateCry, style: .ultimate, large: true)
        let head = field.bossHeadPosition()
        field.spawnDecal(text: unit.ultimateName, at: head + SCNVector3(0, 0.8, 0.2), color: unit.auraColor, width: 3.1, hold: 0.6)
        if unit.freezesTime {
            let ice = UIColor(red: 0.55, green: 0.8, blue: 1.0, alpha: 1)
            field.spawnDecal(text: "TIME STOP", at: SCNVector3(0, 2.6, 0.2), color: ice, width: 2.4, hold: 0.4)
            pushCallout(text: "TIME STOP!", style: .timeStop, large: false)
        }
    }

    func swapUnit(to index: Int) {
        guard phase == .fighting, ultimateLeft <= 0, roster.indices.contains(index) else { return }
        performSwap(to: index, forced: false)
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

        let manifestation = standState.tick(dt: dt, isOn: standOn)
        field.setPlayerStandGlow(Float(manifestation))

        switch phase {
        case .title:
            field.setTimeStop(false)
            field.tick(dt: dt, playerMoving: 0, playerBarraging: false, bossFrozen: false)
        case .victory, .defeat:
            field.setTimeStop(false)
            field.tick(dt: dt, playerMoving: 0, playerBarraging: false, bossFrozen: phase == .victory)
        case .fighting:
            updateBattle(dt: dt)
        }
    }

    private func updateBattle(dt: Double) {
        parryCooldownLeft = max(0, parryCooldownLeft - dt)
        swapCooldownLeft = max(0, swapCooldownLeft - dt)

        // Time stop timers
        timeStopState.cooldownLeft = max(0, timeStopState.cooldownLeft - dt)
        if timeStopState.activeLeft > 0 {
            timeStopState.activeLeft = max(0, timeStopState.activeLeft - dt)
            if timeStopState.activeLeft == 0 && timeStopState.ultimateFreezeLeft <= 0 {
                pushCallout(text: "TIME RESUMES", style: .timeStop, large: false)
            }
        }
        if ultimateLeft > 0 {
            timeStopState.ultimateFreezeLeft = max(0, timeStopState.ultimateFreezeLeft - dt)
        }
        timeStopLeft = timeStopState.activeLeft
        timeStopCooldownLeft = timeStopState.cooldownLeft
        let timeStopped = timeStopState.bossFrozen

        // Combo window. It pauses while the world is frozen.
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

            // Parry hint for the STAND button.
            let remaining = max(0, bossTelegraphDuration - bossStateTime)
            let windowOpen = bossState == .telegraph
                && standOn
                && parryCooldownLeft <= 0
                && remaining <= CombatRules.parryWindow
                && simd_distance(playerPos, bossPos) <= CombatRules.parryRange
            if windowOpen != parryWindowOpen {
                parryWindowOpen = windowOpen
            }
        } else {
            parryWindowOpen = false
            oraHeld = false
        }

        let bossFrozenForVisuals = timeStopped || (ultimateLeft > 0 && ultimateFreezesTime)
        field.setActorTargets(playerPos: playerPos, bossPos: bossPos)
        refreshTimeStopVisual()
        field.tick(dt: dt, playerMoving: playerMoving, playerBarraging: oraHeld && ultimateLeft <= 0, bossFrozen: bossFrozenForVisuals)
    }

    private func refreshTimeStopVisual() {
        field.setTimeStop(timeStopState.isVisualActive)
    }

    // MARK: - Player

    private func updatePlayer(dt: Double) {
        let speed = Float(activeUnit.moveSpeed * standState.speedMultiplier)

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

    private func performOraPunch() {
        guard phase == .fighting, ultimateLeft <= 0, bossHP > 0 else { return }
        let unit = activeUnit
        let leftHand = punchCount % 2 == 0
        punchCount += 1

        var dmg = unit.oraDamage * standState.damageMultiplier
        if timeStopState.bossFrozen { dmg *= CombatRules.timeStopDamageMultiplier }
        if bossState == .staggered { dmg *= CombatRules.staggerDamageMultiplier }

        field.player.triggerPunch(left: leftHand)
        field.spawnSpark(at: field.fistImpactPoint(left: leftHand), color: unit.auraColor, bossHit: true)
        if bossState != .staggered { field.boss.flinch() }

        damageBoss(dmg)
        registerComboHit()
        if standState.isOn { addSP(CombatRules.spPerPunch) }

        if punchCount % 6 == 0 && phase == .fighting {
            pushCallout(text: unit.oraCry, style: .ora, large: false)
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
            let dmg = unit.ultimateDamage * (CombatRules.ultimateTick / max(0.01, unit.ultimateDuration))
            let leftHand = punchCount % 2 == 0
            punchCount += 1
            field.player.triggerPunch(left: leftHand)
            field.spawnSpark(at: field.fistImpactPoint(left: leftHand), color: unit.auraColor, bossHit: true)
            if bossState != .staggered { field.boss.flinch() }
            damageBoss(dmg)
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
        refreshTimeStopVisual()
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
        addSP(CombatRules.spPerParry)
        impactFlash = 1.0
        hurtFlash = 0
        field.shake(0.45)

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

    private func beginTelegraph(dist: Float) {
        let useFlurry = bossPhaseTwo && dist < CombatRules.bossFlurryRange + 0.3
        setBossState(.telegraph)
        if useFlurry {
            bossAttack = .flurry
            bossTelegraphDuration = bossPhaseTwo ? 1.0 : CombatRules.bossFlurryTelegraph
            bossTelegraphLabel = "MUDA MUDA!"
            flurryLeft = CombatRules.bossFlurryHits
            flurryTimer = 0
        } else {
            bossAttack = .strike
            bossTelegraphDuration = bossPhaseTwo ? 0.8 : CombatRules.bossStrikeTelegraph
            bossTelegraphLabel = "HEAVY STRIKE"
        }
        bossTelegraphTotal = bossTelegraphDuration
        bossTelegraphRemaining = bossTelegraphDuration
        menacingTimer = 0
    }

    private func resolveTelegraphEnd() {
        bossTelegraphRemaining = 0
        bossTelegraphTotal = 0
        bossTelegraphLabel = ""
        parryWindowOpen = false
        field.boss.windup = 0
        let red = UIColor(red: 1.0, green: 0.3, blue: 0.3, alpha: 1)

        switch bossAttack {
        case .strike:
            setBossState(.strike)
            let leftHand = Bool.random()
            field.boss.triggerPunch(left: leftHand)
            field.spawnSpark(at: field.fistImpactPoint(left: leftHand), color: red, bossHit: false)
            if simd_distance(playerPos, bossPos) <= CombatRules.bossStrikeRange {
                damagePlayer(CombatRules.bossStrikeDamage)
            } else {
                pushCallout(text: "DODGED", style: .hit, large: false)
            }
        case .flurry:
            setBossState(.strike)
            flurryLeft = CombatRules.bossFlurryHits
            flurryTimer = CombatRules.bossFlurryInterval
            // Step in before the rush starts.
            let d = simd_distance(playerPos, bossPos)
            if d > 1.4 {
                let dir = simd_normalize(playerPos - bossPos)
                bossPos = clampArena(bossPos + dir * min(d - 1.4, 0.5))
            }
        }
    }

    private func updateBoss(dt: Double, timeStopped: Bool) {
        if timeStopped { return }
        bossStateTime += dt

        switch bossState {
        case .intro:
            if bossStateTime >= 1.15 {
                setBossState(.approach)
            }

        case .approach:
            let speed: Float = bossPhaseTwo ? 1.35 : 0.95
            let toPlayer = playerPos - bossPos
            let dist = simd_length(toPlayer)
            if dist > 1.45 {
                let dir = simd_normalize(toPlayer)
                bossPos.x += dir.x * speed * Float(dt)
                bossPos.z += dir.z * speed * Float(dt)
                bossPos = clampArena(bossPos)
            }
            if bossStateTime > 0.4 && (dist < 1.9 || bossStateTime > 2.4) {
                beginTelegraph(dist: dist)
            }

        case .telegraph:
            let remaining = max(0, bossTelegraphDuration - bossStateTime)
            bossTelegraphRemaining = remaining
            boss.windup = Float(min(1.0, bossStateTime / max(0.01, bossTelegraphDuration - 0.12)))

            // Menacing manga decals around the boss during the wind-up.
            menacingTimer -= dt
            if menacingTimer <= 0 {
                menacingTimer = bossPhaseTwo ? 0.2 : 0.32
                let color = bossPhaseTwo
                    ? UIColor(red: 1.0, green: 0.3, blue: 0.35, alpha: 1)
                    : UIColor(red: 0.7, green: 0.5, blue: 1.0, alpha: 1)
                let pos = field.bossHeadPosition() + SCNVector3(Float.random(in: -0.9...0.9), Float.random(in: 0.0...0.7), 0.3)
                field.spawnDecal(text: "ゴゴゴ", at: pos, color: color, width: 1.0, hold: 0.2)
            }

            if remaining <= 0 {
                resolveTelegraphEnd()
            }

        case .strike:
            switch bossAttack {
            case .strike:
                if bossStateTime >= 0.24 {
                    setBossState(.recover)
                }
            case .flurry:
                flurryTimer += dt
                if flurryTimer >= CombatRules.bossFlurryInterval {
                    flurryTimer = 0
                    flurryLeft -= 1
                    let leftHand = flurryLeft % 2 == 0
                    field.boss.triggerPunch(left: leftHand)
                    let red = UIColor(red: 1.0, green: 0.3, blue: 0.35, alpha: 1)
                    field.spawnSpark(at: field.fistImpactPoint(left: leftHand), color: red, bossHit: false)
                    if simd_distance(playerPos, bossPos) <= CombatRules.bossFlurryRange {
                        damagePlayer(CombatRules.bossFlurryDamage)
                    }
                    if flurryLeft <= 0 || phase != .fighting {
                        if phase == .fighting {
                            setBossState(.recover)
                        }
                    }
                }
            }

        case .recover:
            if bossStateTime >= (bossPhaseTwo ? 0.42 : 0.68) {
                setBossState(.approach)
            }

        case .staggered:
            if bossStateTime >= CombatRules.clashStagger {
                field.boss.staggerTimer = 0
                setBossState(.approach)
            }

        case .dead:
            break
        }
    }

    // MARK: - Damage / combo / SP

    private func damageBoss(_ amount: Double) {
        guard phase == .fighting else { return }
        let newHP = max(0, bossHP - amount)
        bossHP = newHP

        if !bossPhaseTwo && newHP <= CombatRules.bossMaxHP * CombatRules.bossPhaseTwoThreshold && newHP > 0 {
            bossPhaseTwo = true
            showBanner("PHASE 2", subtitle: "SHADOW LORD UNLEASHED", duration: 1.5)
            impactFlash = 0.85
            field.shake(0.35)
            pushCallout(text: "MUDA MUDA MUDA!", style: .muda, large: true)
            field.spawnDecal(text: "MUDA MUDA!", at: field.bossHeadPosition() + SCNVector3(0, 0.7, 0.3), color: UIColor(red: 1.0, green: 0.3, blue: 0.45, alpha: 1), width: 2.6, hold: 0.5)
        }

        if newHP <= 0 {
            triggerVictory()
        }
    }

    private func damagePlayer(_ amount: Double) {
        guard phase == .fighting, ultimateLeft <= 0, bossState != .staggered else { return }
        let dmg = amount * standState.damageTakenMultiplier
        unitHP[activeIndex] = max(0, unitHP[activeIndex] - dmg)
        hurtFlash = min(1, hurtFlash + 0.7)
        impactFlash = max(impactFlash, 0.25)
        field.shake(0.3)
        resetCombo()
        field.player.flinch()
        pushCallout(text: "HIT -\(Int(dmg.rounded()))", style: .hit, large: false)

        if unitHP[activeIndex] <= 0 {
            handleUnitDown()
        }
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
        let current = activeIndex
        pushCallout(text: "\(activeUnit.name) DOWN!", style: .hit, large: true)
        if let next = nextAliveIndex(after: current) {
            performSwap(to: next, forced: true)
        } else {
            triggerDefeat()
        }
    }

    private func nextAliveIndex(after index: Int) -> Int? {
        guard roster.count > 1 else { return nil }
        for offset in 1..<roster.count {
            let candidate = (index + offset) % roster.count
            if unitHP[candidate] > 0 { return candidate }
        }
        return nil
    }

    private func performSwap(to index: Int, forced: Bool) {
        guard index != activeIndex, roster.indices.contains(index), unitHP[index] > 0 else { return }
        if !forced && swapCooldownLeft > 0 { return }
        activeIndex = index
        swapCooldownLeft = CombatRules.swapCooldown
        oraAccum = 0
        field.applyUnit(activeUnit)
        impactFlash = max(impactFlash, 0.45)
        field.shake(0.18)
        field.spawnDecal(text: activeUnit.standName, at: field.playerHeadPosition() + SCNVector3(0, 0.4, 0.3), color: activeUnit.auraColor, width: 2.2)
        pushCallout(text: activeUnit.standName, style: .menacing, large: true)
    }

    // MARK: - End states

    private func triggerVictory() {
        guard phase == .fighting else { return }
        phase = .victory
        cancelOngoingActions()
        bossHP = 0
        bossState = .dead
        bossStateTime = 0
        bossTelegraphRemaining = 0
        bossTelegraphTotal = 0
        bossTelegraphLabel = ""
        bossPhaseTwo = true
        field.boss.collapse()
        field.setTimeStop(false)
        impactFlash = 1.0
        field.shake(0.5)
        let gold = UIColor(red: 1.0, green: 0.85, blue: 0.3, alpha: 1)
        field.spawnDecal(text: "FINISH", at: SCNVector3(0, 2.5, 0.2), color: gold, width: 2.6, hold: 0.8)
        pushCallout(text: "ORA!!!", style: .ora, large: true)
    }

    private func triggerDefeat() {
        guard phase == .fighting else { return }
        phase = .defeat
        cancelOngoingActions()
        setBossState(.recover)
        field.setTimeStop(false)
        field.shake(0.4)
    }

    private func cancelOngoingActions() {
        oraHeld = false
        oraAccum = 0
        parryWindowOpen = false
        ultimateLeft = 0
        ultimateTickAccum = 0
        ultimateTitle = ""
        ultimateFreezesTime = false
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
