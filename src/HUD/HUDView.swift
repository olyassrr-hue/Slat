import SwiftUI

// MARK: - Battle HUD (landscape)

struct HUDView: View {
    @ObservedObject var controller: GameController

    /// Safe-area insets of the key window. Used because the HUD ignores safe area for full-screen overlays.
    private var windowInsets: UIEdgeInsets {
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            if let window = windowScene.windows.first(where: { $0.isKeyWindow }) ?? windowScene.windows.first {
                return window.safeAreaInsets
            }
        }
        return .zero
    }

    var body: some View {
        GeometryReader { proxy in
            let raw = proxy.safeAreaInsets
            let win = windowInsets
            let insets = EdgeInsets(
                top: max(raw.top, win.top),
                leading: max(raw.leading, win.left),
                bottom: max(raw.bottom, win.bottom),
                trailing: max(raw.trailing, win.right)
            )
            ZStack {
                // Hurt vignette
                if controller.hurtFlash > 0.01 {
                    RadialGradient(
                        colors: [Color.clear, Color.red.opacity(0.65 * controller.hurtFlash)],
                        center: .center,
                        startRadius: proxy.size.width * 0.25,
                        endRadius: proxy.size.height * 0.72
                    )
                    .allowsHitTesting(false)
                }

                // White impact flash
                if controller.impactFlash > 0.01 {
                    Color.white.opacity(min(0.55, controller.impactFlash * 0.45))
                        .allowsHitTesting(false)
                }

                // Ink hatching texture
                HatchOverlay(opacity: 0.07)
                    .allowsHitTesting(false)

                // Time Stop negative screen tint (hidden during the clash split screen)
                if controller.timeStopActive && !controller.clashActive {
                    TimeStopTint(
                        remaining: controller.timeStopDisplayRemaining,
                        total: controller.timeStopDurationTotal
                    )
                    .allowsHitTesting(false)
                    .transition(.opacity)
                }

                // Manga SFX callouts
                CalloutLayer(callouts: controller.callouts)
                    .allowsHitTesting(false)

                // Top: player panel, combo, quest, boss bar (centred column for landscape)
                VStack(spacing: 6) {
                    topRow
                        .frame(maxWidth: 720)
                    bossBar
                        .frame(maxWidth: 720)
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity)
                .padding(.leading, max(insets.leading, 10) + 4)
                .padding(.trailing, max(insets.trailing, 10) + 4)
                .padding(.top, max(insets.top, 8) + 2)

                // Center banner (READY?, PHASE 2, ...)
                if controller.phase == .fighting, let title = controller.bannerTitle, !controller.clashActive {
                    BannerView(title: title, subtitle: controller.bannerSubtitle)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                        .offset(y: -proxy.size.height * 0.18)
                        .allowsHitTesting(false)
                        .transition(.asymmetric(insertion: .scale(scale: 1.3).combined(with: .opacity), removal: .opacity))
                }

                // Ultimate finisher card
                if controller.ultimateLeft > 0 && !controller.clashActive {
                    ultimateCard
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                        .offset(y: -proxy.size.height * 0.045)
                        .allowsHitTesting(false)
                }

                // Dialogue subtitle box: sits cleanly ABOVE the joystick, DODGE and ULTIMATE controls.
                if let line = controller.dialogue, controller.phase == .fighting, !controller.clashActive {
                    VStack {
                        Spacer()
                        DialogueBox(line: line)
                            .frame(maxWidth: 560)
                            .padding(.leading, max(insets.leading, 10) + 14)
                            .padding(.trailing, max(insets.trailing, 10) + 14)
                            .padding(.bottom, max(insets.bottom, 8) + 142)
                    }
                    .frame(maxWidth: .infinity)
                    .transition(.opacity)
                    .allowsHitTesting(false)
                }

                // Bottom controls
                if controller.phase == .fighting && !controller.clashActive {
                    VStack {
                        Spacer()
                        bottomControls
                            .padding(.leading, max(insets.leading, 10) + 4)
                            .padding(.trailing, max(insets.trailing, 10) + 4)
                            .padding(.bottom, max(insets.bottom, 8) + 2)
                    }
                }

                // Clash QTE split screen
                if controller.clashActive {
                    ClashOverlay(controller: controller)
                        .transition(.opacity)
                }

                // Pause and result overlays
                if controller.paused && controller.phase == .fighting && !controller.clashActive {
                    PauseOverlay(controller: controller)
                }
                if controller.phase == .victory || controller.phase == .defeat {
                    ResultOverlay(controller: controller)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .animation(.easeOut(duration: 0.18), value: controller.timeStopActive)
            .animation(.easeOut(duration: 0.16), value: controller.phase)
            .animation(.easeOut(duration: 0.14), value: controller.clashActive)
            .animation(.easeOut(duration: 0.16), value: controller.bannerTitle)
            .animation(.easeOut(duration: 0.16), value: controller.dialogue)
        }
        .ignoresSafeArea()
    }

    // MARK: Top row

    private var topRow: some View {
        HStack(alignment: .top, spacing: 6) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    Text(controller.profile.playerName)
                        .font(.system(size: 13, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                    Text("LV.\(controller.profile.level)")
                        .font(.system(size: 10, weight: .black, design: .rounded))
                        .foregroundStyle(Color(red: 1.0, green: 0.85, blue: 0.4))
                    Spacer(minLength: 0)
                }
                HStack(spacing: 4) {
                    Text("HP")
                        .font(.system(size: 8, weight: .black, design: .rounded))
                        .foregroundStyle(Color(red: 0.45, green: 1.0, blue: 0.55))
                    StatBar(
                        fraction: controller.hpFraction,
                        colors: [Color(red: 0.25, green: 0.95, blue: 0.4), Color(red: 0.95, green: 0.9, blue: 0.3)],
                        height: 11,
                        segments: 5
                    )
                    Text("\(Int(controller.activeHP))")
                        .font(.system(size: 8, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.9))
                        .frame(width: 24, alignment: .trailing)
                }
                HStack(spacing: 4) {
                    Text("SP")
                        .font(.system(size: 8, weight: .black, design: .rounded))
                        .foregroundStyle(Color.cyan)
                    StatBar(
                        fraction: controller.spFraction,
                        colors: [Color.cyan, Color(red: 0.45, green: 0.5, blue: 1.0), Color(red: 1.0, green: 0.4, blue: 0.9)],
                        height: 7,
                        segments: 0
                    )
                    Text("\(Int(controller.sp))")
                        .font(.system(size: 8, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.9))
                        .frame(width: 24, alignment: .trailing)
                }
                HStack(spacing: 6) {
                    StandToggleButton(controller: controller)
                    Text(controller.activeUnit.standName)
                        .font(.system(size: 8, weight: .heavy, design: .rounded))
                        .foregroundStyle(Color(uiColor: controller.activeUnit.auraColor))
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                    Spacer(minLength: 0)
                }
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.black.opacity(0.56)))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.12), lineWidth: 1))

            VStack(alignment: .trailing, spacing: 5) {
                if controller.combo >= 2 {
                    ComboCounter(combo: controller.combo, progress: controller.comboProgress, oraCry: controller.activeUnit.oraCry)
                        .frame(maxWidth: 122, alignment: .trailing)
                }
                HStack(spacing: 3) {
                    Image(systemName: "scope").font(.system(size: 8, weight: .black))
                    Text(controller.questText)
                        .font(.system(size: 8, weight: .black, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.55)
                }
                .foregroundStyle(.white.opacity(0.92))
                .padding(.horizontal, 7)
                .padding(.vertical, 4)
                .background(Capsule().fill(Color.black.opacity(0.62)))
                .overlay(Capsule().stroke(Color.white.opacity(0.18), lineWidth: 1))
                .frame(maxWidth: 122, alignment: .trailing)

                HStack(spacing: 5) {
                    Button {
                        controller.setPaused(true)
                    } label: {
                        Image(systemName: "pause.fill")
                            .font(.system(size: 10, weight: .black))
                            .foregroundStyle(.white)
                            .frame(width: 26, height: 26)
                            .background(Circle().fill(Color.black.opacity(0.65)))
                            .overlay(Circle().stroke(Color.white.opacity(0.25), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    VStack(alignment: .trailing, spacing: 0) {
                        HStack(spacing: 2) {
                            Image(systemName: "wifi").font(.system(size: 7, weight: .bold))
                            Text("\(controller.pingMs)ms").font(.system(size: 8, weight: .heavy, design: .monospaced))
                            if controller.profile.settings.showFPS {
                                Text("· 60 FPS").font(.system(size: 8, weight: .heavy, design: .monospaced))
                            }
                        }
                        .foregroundStyle(.white.opacity(0.7))
                        if controller.gamepadConnected {
                            Text("GAMEPAD")
                                .font(.system(size: 7, weight: .black, design: .rounded))
                                .foregroundStyle(Color(red: 0.45, green: 1.0, blue: 0.55))
                        }
                    }
                }
            }
            .frame(width: 122, alignment: .trailing)
        }
    }

    // MARK: Boss bar

    private var bossBar: some View {
        VStack(spacing: 3) {
            HStack(spacing: 5) {
                Text("BOSS")
                    .font(.system(size: 9, weight: .black, design: .rounded))
                    .foregroundStyle(Color(red: 1.0, green: 0.35, blue: 0.35))
                Text(controller.bossName)
                    .font(.system(size: 11, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Spacer(minLength: 2)
                HStack(spacing: 2) {
                    ForEach(0..<CombatRules.bossArmorLayers, id: \.self) { layer in
                        RoundedRectangle(cornerRadius: 2)
                            .fill(layer < controller.bossLayersRemaining ? Color(red: 1.0, green: 0.78, blue: 0.3) : Color.white.opacity(0.15))
                            .frame(width: 9, height: 7)
                    }
                }
                Text("PHASE \(controller.bossPhase)/3")
                    .font(.system(size: 8, weight: .black, design: .monospaced))
                    .foregroundStyle(Color(red: 1.0, green: 0.6, blue: 0.4))
            }
            StatBar(
                fraction: controller.bossFraction,
                colors: [Color(red: 0.7, green: 0.08, blue: 0.3), Color(red: 1.0, green: 0.3, blue: 0.25), Color(red: 1.0, green: 0.75, blue: 0.2)],
                height: 13,
                segments: 12
            )
            .overlay(alignment: .trailing) {
                Text("\(Int(controller.bossHP))")
                    .font(.system(size: 7, weight: .black, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.85))
                    .padding(.trailing, 6)
            }
            if !controller.bossStatuses.isEmpty {
                HStack(spacing: 4) {
                    ForEach(controller.bossStatuses, id: \.kind) { status in
                        StatusChip(status: status)
                    }
                    Spacer(minLength: 0)
                }
            }
            if controller.bossTelegraphTotal > 0 {
                HStack(spacing: 5) {
                    Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 9, weight: .black))
                    Text(controller.parryWindowOpen
                         ? "PARRY NOW! TAP CLASH"
                         : "\(controller.bossTelegraphLabel) — GET READY")
                        .font(.system(size: 9, weight: .black, design: .rounded))
                        .tracking(0.6)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                    Spacer(minLength: 0)
                }
                .foregroundStyle(controller.parryWindowOpen ? Color.white : Color(red: 1.0, green: 0.85, blue: 0.35))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(
                    Capsule().fill(controller.parryWindowOpen
                                   ? Color(red: 0.95, green: 0.5, blue: 0.1).opacity(0.92)
                                   : Color.black.opacity(0.55))
                )
                StatBar(
                    fraction: 1 - controller.bossTelegraphRemaining / max(0.01, controller.bossTelegraphTotal),
                    colors: controller.parryWindowOpen
                        ? [Color.white, Color(red: 1.0, green: 0.9, blue: 0.4)]
                        : [Color(red: 1.0, green: 0.4, blue: 0.3), Color(red: 1.0, green: 0.85, blue: 0.35)],
                    height: 4,
                    segments: 0
                )
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.black.opacity(0.56)))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.12), lineWidth: 1))
    }

    // MARK: Ultimate card

    private var ultimateCard: some View {
        VStack(spacing: 4) {
            Text(controller.ultimateTitle)
                .font(.system(size: 21, weight: .black, design: .rounded))
                .italic()
                .foregroundStyle(LinearGradient(
                    colors: [.white, Color(red: 1.0, green: 0.85, blue: 0.4)],
                    startPoint: .top,
                    endPoint: .bottom
                ))
                .shadow(color: .black, radius: 0, x: 2, y: 2)
                .lineLimit(1)
                .minimumScaleFactor(0.55)
            if !controller.synergyName.isEmpty {
                Text("SYNERGY ASSIST: \(controller.synergyName)")
                    .font(.system(size: 9, weight: .black, design: .rounded))
                    .tracking(1.2)
                    .foregroundStyle(Color(red: 0.75, green: 0.65, blue: 1.0))
            }
            StatBar(
                fraction: 1 - controller.ultimateLeft / max(0.01, controller.ultimateTotal),
                colors: [.yellow, .orange, .pink],
                height: 6
            )
            .frame(width: 230)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 9)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.black.opacity(0.62)))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.yellow.opacity(0.5), lineWidth: 1))
    }

    // MARK: Bottom controls

    private var bottomControls: some View {
        HStack(alignment: .bottom, spacing: 8) {
            // Bottom-left: 3 squad portraits stacked above the star joystick.
            VStack(alignment: .leading, spacing: 10) {
                SquadSwapBar(controller: controller)
                JoystickView(sensitivity: controller.profile.settings.sensitivity) { vector in
                    controller.setMove(vector)
                }
            }
            .frame(width: 100, alignment: .leading)

            // Bottom-center: DODGE, STAND, SWAP.
            VStack(spacing: 7) {
                MiniButton(
                    title: "DODGE",
                    caption: controller.dodgeCooldownLeft > 0 ? String(format: "%.1f", controller.dodgeCooldownLeft) : "READY",
                    systemImage: "figure.run",
                    size: 38,
                    enabled: controller.canDodge,
                    active: false,
                    progress: controller.dodgeCooldownLeft > 0 ? 1 - min(1, controller.dodgeCooldownLeft / (CombatRules.dodgeCooldown * 0.6)) : 1,
                    colors: [Color(red: 0.22, green: 0.72, blue: 0.72), Color(red: 0.1, green: 0.38, blue: 0.5)],
                    action: { controller.dodge() }
                )
                MiniButton(
                    title: "STAND",
                    caption: controller.standOn ? "ON" : "OFF",
                    systemImage: "sparkles",
                    size: 38,
                    enabled: controller.phase == .fighting,
                    active: controller.standOn,
                    progress: 1,
                    colors: [Color(red: 0.62, green: 0.42, blue: 0.92), Color(red: 0.32, green: 0.2, blue: 0.72)],
                    action: { controller.tapStand() }
                )
                MiniButton(
                    title: "SWAP",
                    caption: controller.swapCooldownLeft > 0 ? "WAIT" : "NEXT",
                    systemImage: "arrow.left.arrow.right",
                    size: 38,
                    enabled: controller.swapCooldownLeft <= 0 && controller.ultimateLeft <= 0,
                    active: false,
                    progress: controller.swapCooldownLeft > 0 ? 1 - min(1, controller.swapCooldownLeft / CombatRules.swapCooldown) : 1,
                    colors: [Color(red: 0.9, green: 0.72, blue: 0.3), Color(red: 0.72, green: 0.4, blue: 0.15)],
                    action: { controller.swapNext() }
                )
            }

            Spacer(minLength: 0)

            // Bottom-right: Ultimate pill, PARRY / kit skill / TIME, and the ORA button.
            VStack(alignment: .trailing, spacing: 7) {
                UltimateButton(controller: controller)
                HStack(alignment: .bottom, spacing: 6) {
                    VStack(spacing: 6) {
                        HeavyClashButton(controller: controller)
                        HStack(spacing: 6) {
                            StandRushButton(controller: controller)
                            TimeStopButton(controller: controller)
                        }
                    }
                    OraButton(controller: controller)
                }
            }
        }
    }
}

// MARK: - Clash QTE overlay (ORA ORA vs MUDA MUDA)

struct ClashOverlay: View {
    @ObservedObject var controller: GameController

    var body: some View {
        ZStack {
            // Split screen: top = player rush, bottom = boss rush
            VStack(spacing: 0) {
                ZStack {
                    LinearGradient(
                        colors: [Color(red: 0.95, green: 0.45, blue: 0.1).opacity(0.85), Color(red: 0.35, green: 0.1, blue: 0.55).opacity(0.55)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    VStack(spacing: 2) {
                        Text("オラオラオラ!")
                            .font(.system(size: 46, weight: .black, design: .rounded))
                            .italic()
                            .foregroundStyle(LinearGradient(colors: [Color(red: 1.0, green: 0.95, blue: 0.5), Color(red: 1.0, green: 0.55, blue: 0.15)], startPoint: .top, endPoint: .bottom))
                            .shadow(color: .black, radius: 0, x: 3, y: 3)
                        Text("\(controller.activeUnit.name) · ORA ORA ORA!")
                            .font(.system(size: 12, weight: .black, design: .rounded))
                            .tracking(2)
                            .foregroundStyle(.white.opacity(0.9))
                    }
                }
                .frame(maxHeight: .infinity)

                ZStack {
                    LinearGradient(
                        colors: [Color(red: 0.25, green: 0.05, blue: 0.4).opacity(0.6), Color(red: 0.85, green: 0.12, blue: 0.3).opacity(0.88)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    VStack(spacing: 2) {
                        Text("MUDA MUDA MUDA!")
                            .font(.system(size: 38, weight: .black, design: .rounded))
                            .italic()
                            .foregroundStyle(LinearGradient(colors: [Color(red: 1.0, green: 0.55, blue: 0.7), Color(red: 1.0, green: 0.2, blue: 0.35)], startPoint: .top, endPoint: .bottom))
                            .shadow(color: .black, radius: 0, x: 3, y: 3)
                            .minimumScaleFactor(0.6)
                            .lineLimit(1)
                        Text(controller.bossName)
                            .font(.system(size: 11, weight: .black, design: .rounded))
                            .tracking(2)
                            .foregroundStyle(.white.opacity(0.9))
                    }
                }
                .frame(maxHeight: .infinity)
            }
            .ignoresSafeArea()

            // Center HUD: VS, tug bar, timer, TAP
            VStack(spacing: 8) {
                Spacer()

                ZStack {
                    Circle().fill(Color.black.opacity(0.85)).frame(width: 64, height: 64)
                    Circle().stroke(Color.white, lineWidth: 3).frame(width: 64, height: 64)
                    Text("VS").font(.system(size: 24, weight: .black, design: .rounded)).italic().foregroundStyle(.white)
                }
                .shadow(color: .black.opacity(0.7), radius: 10)

                VStack(spacing: 4) {
                    HStack {
                        Text("YOU")
                            .font(.system(size: 10, weight: .black, design: .rounded))
                            .foregroundStyle(Color(red: 1.0, green: 0.9, blue: 0.4))
                        Spacer()
                        Text(String(format: "%.1fs", controller.clash.timeLeft))
                            .font(.system(size: 13, weight: .black, design: .monospaced))
                            .foregroundStyle(.white)
                        Spacer()
                        Text("BOSS")
                            .font(.system(size: 10, weight: .black, design: .rounded))
                            .foregroundStyle(Color(red: 1.0, green: 0.45, blue: 0.55))
                    }
                    ZStack(alignment: .center) {
                        StatBar(
                            fraction: controller.clash.advantage,
                            colors: [Color(red: 0.45, green: 0.9, blue: 1.0), Color(red: 1.0, green: 0.85, blue: 0.3), Color(red: 1.0, green: 0.35, blue: 0.3)],
                            height: 18,
                            segments: 0
                        )
                        Rectangle()
                            .fill(Color.white.opacity(0.7))
                            .frame(width: 2, height: 22)
                    }
                    HStack {
                        Text("TAPS \(controller.clash.taps)")
                            .font(.system(size: 10, weight: .black, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.85))
                        Spacer()
                        Text("FILL THE BAR TO WIN THE RUSH")
                            .font(.system(size: 9, weight: .black, design: .rounded))
                            .tracking(0.8)
                            .foregroundStyle(.white.opacity(0.75))
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.black.opacity(0.66)))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.2), lineWidth: 1))
                .padding(.horizontal, 18)

                ZStack {
                    Circle()
                        .fill(RadialGradient(
                            colors: [Color(red: 1.0, green: 0.85, blue: 0.4), Color(red: 0.95, green: 0.35, blue: 0.2)],
                            center: .topLeading,
                            startRadius: 4,
                            endRadius: 70
                        ))
                    Circle().stroke(Color.white, lineWidth: 3)
                    VStack(spacing: 0) {
                        Text("TAP!").font(.system(size: 26, weight: .black, design: .rounded)).italic()
                        Text("ORA ORA ORA!").font(.system(size: 8, weight: .black, design: .rounded)).tracking(1.0)
                    }
                    .foregroundStyle(.black)
                }
                .frame(width: 88, height: 88)
                .shadow(color: .orange.opacity(0.8), radius: 16)
                .padding(.bottom, 12)
            }
            .padding(.vertical, 10)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            controller.clashMash()
        }
    }
}

// MARK: - Result overlay

struct ResultOverlay: View {
    @ObservedObject var controller: GameController

    private var isVictory: Bool { controller.phase == .victory }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color.black.opacity(0.9), (isVictory ? Color(red: 0.18, green: 0.1, blue: 0.05) : Color(red: 0.15, green: 0.03, blue: 0.1)).opacity(0.94), Color.black.opacity(0.92)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
            VStack(spacing: 10) {
                Text(isVictory ? "VICTORY" : "DEFEAT")
                    .font(.system(size: 46, weight: .black, design: .rounded))
                    .italic()
                    .foregroundStyle(LinearGradient(
                        colors: isVictory
                            ? [Color(red: 1.0, green: 0.92, blue: 0.4), Color(red: 1.0, green: 0.45, blue: 0.2)]
                            : [Color(red: 0.9, green: 0.35, blue: 0.45), Color(red: 0.5, green: 0.1, blue: 0.4)],
                        startPoint: .top,
                        endPoint: .bottom
                    ))
                    .shadow(color: .black, radius: 0, x: 3, y: 3)

                Text("\(controller.stage.partLabel) · \(controller.stage.chapter)")
                    .font(.system(size: 12, weight: .black, design: .rounded))
                    .tracking(1.8)
                    .foregroundStyle(Color(red: 1.0, green: 0.85, blue: 0.4))
                Text("\(controller.stage.location) — \(controller.stage.bossName)")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.8))
                    .multilineTextAlignment(.center)

                if !controller.rewardLines.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(controller.rewardLines, id: \.self) { line in
                            HStack(spacing: 6) {
                                Image(systemName: "star.fill").font(.system(size: 8, weight: .black)).foregroundStyle(Color(red: 1.0, green: 0.85, blue: 0.4))
                                Text(line)
                                    .font(.system(size: 11, weight: .heavy, design: .rounded))
                                    .foregroundStyle(.white)
                            }
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: 320, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color.black.opacity(0.55)))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.14), lineWidth: 1))
                }

                VStack(spacing: 6) {
                    ForEach(Array(controller.teamUnits.enumerated()), id: \.offset) { slot, unit in
                        let hp = controller.unitHP.indices.contains(slot) ? controller.unitHP[slot] : 0
                        let maxHP = controller.unitMaxHP.indices.contains(slot) ? max(1, controller.unitMaxHP[slot]) : 1
                        HStack(spacing: 8) {
                            Text(unit.name)
                                .font(.system(size: 10, weight: .black, design: .rounded))
                                .foregroundStyle(.white)
                                .frame(width: 74, alignment: .leading)
                            StatBar(
                                fraction: hp / maxHP,
                                colors: [Color(uiColor: unit.auraColor), Color.white.opacity(0.7)],
                                height: 7,
                                segments: 0
                            )
                            Text("\(Int(hp))")
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.8))
                                .frame(width: 28, alignment: .trailing)
                        }
                    }
                }
                .padding(12)
                .frame(maxWidth: 320)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.black.opacity(0.5)))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.1), lineWidth: 1))

                HStack(spacing: 12) {
                    Button {
                        controller.retryBattle()
                    } label: {
                        Text("RETRY")
                            .font(.system(size: 16, weight: .black, design: .rounded))
                            .tracking(2)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 24)
                            .padding(.vertical, 12)
                            .background(Capsule().fill(Color.white.opacity(0.14)))
                            .overlay(Capsule().stroke(Color.white.opacity(0.3), lineWidth: 1))
                    }
                    .buttonStyle(.plain)

                    Button {
                        controller.quitToMenu()
                    } label: {
                        Text(isVictory ? "CONTINUE" : "MENU")
                            .font(.system(size: 16, weight: .black, design: .rounded))
                            .tracking(2)
                            .foregroundStyle(.black)
                            .padding(.horizontal, 24)
                            .padding(.vertical, 12)
                            .background(
                                Capsule().fill(LinearGradient(
                                    colors: [Color(red: 1.0, green: 0.88, blue: 0.35), Color(red: 1.0, green: 0.5, blue: 0.15)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ))
                            )
                            .shadow(color: Color.orange.opacity(0.55), radius: 14)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 4)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            }
        }
    }
}

// MARK: - Pause overlay

struct PauseOverlay: View {
    @ObservedObject var controller: GameController

    var body: some View {
        ZStack {
            Color.black.opacity(0.78).ignoresSafeArea()
            ScrollView(showsIndicators: false) {
            VStack(spacing: 12) {
                Text("PAUSED")
                    .font(.system(size: 38, weight: .black, design: .rounded))
                    .italic()
                    .foregroundStyle(LinearGradient(colors: [Color(red: 1.0, green: 0.92, blue: 0.4), Color(red: 1.0, green: 0.45, blue: 0.2)], startPoint: .top, endPoint: .bottom))
                Text("\(controller.stage.partLabel) · \(controller.stage.location)")
                    .font(.system(size: 11, weight: .black, design: .rounded))
                    .tracking(1.4)
                    .foregroundStyle(.white.opacity(0.75))

                VStack(spacing: 10) {
                    pauseButton("RESUME", "play.fill", primary: true) { controller.setPaused(false) }
                    pauseButton("SETTINGS", "gearshape.fill", primary: false) { controller.openSettings() }
                    pauseButton("QUIT TO MENU", "house.fill", primary: false) { controller.quitToMenu() }
                }
                .padding(.top, 6)

                VStack(alignment: .leading, spacing: 4) {
                    hint("ORA", "Hold in Stand Mode = barrage. Tap in User Mode = Ripple strike.")
                    hint("CLASH", "Tap in the last 0.42 s of a boss wind-up to parry. During a rush QTE, mash it.")
                    hint("TIME STOP", "60 SP. Hits are queued while time is frozen and land when it resumes.")
                    hint("DODGE", "Brief invulnerability. Use it to slip a wind-up or dodge a rush.")
                    hint("SWAP", "Tag Assist: the incoming unit strikes and applies its status.")
                }
                .padding(12)
                .frame(maxWidth: 330, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.black.opacity(0.5)))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.1), lineWidth: 1))
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            }
        }
    }

    private func pauseButton(_ title: String, _ icon: String, primary: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon).font(.system(size: 13, weight: .black))
                Text(title).font(.system(size: 15, weight: .black, design: .rounded)).tracking(1.6)
            }
            .foregroundStyle(primary ? Color.black : Color.white)
            .frame(width: 240, height: 44)
            .background(
                Capsule().fill(primary
                               ? LinearGradient(colors: [Color(red: 1.0, green: 0.88, blue: 0.35), Color(red: 1.0, green: 0.5, blue: 0.15)], startPoint: .top, endPoint: .bottom)
                               : LinearGradient(colors: [Color.white.opacity(0.14), Color.white.opacity(0.08)], startPoint: .top, endPoint: .bottom))
            )
            .overlay(Capsule().stroke(Color.white.opacity(0.25), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func hint(_ title: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(title)
                .font(.system(size: 9, weight: .black, design: .rounded))
                .foregroundStyle(Color(red: 1.0, green: 0.85, blue: 0.4))
                .frame(width: 62, alignment: .leading)
            Text(text)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
