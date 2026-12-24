import SwiftUI

// MARK: - Main HUD overlay

struct HUDView: View {
    @ObservedObject var controller: GameController

    var body: some View {
        GeometryReader { proxy in
            let insets = proxy.safeAreaInsets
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

                // Time stop screen tint
                if controller.timeStopActive {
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

                // Top: unit vitals, boss bar, combo
                VStack(spacing: 7) {
                    topBar
                    bossBar
                    HStack {
                        if controller.combo >= 2 {
                            ComboCounter(combo: controller.combo, progress: controller.comboProgress)
                        }
                        Spacer(minLength: 0)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 14)
                .padding(.top, max(insets.top, 12) + 6)

                // Center banner (READY?, PHASE 2, ...)
                if controller.phase == .fighting, let title = controller.bannerTitle {
                    BannerView(title: title, subtitle: controller.bannerSubtitle)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                        .offset(y: -proxy.size.height * 0.2)
                        .allowsHitTesting(false)
                        .transition(.asymmetric(insertion: .scale(scale: 1.3).combined(with: .opacity), removal: .opacity))
                }

                // Ultimate finisher card
                if controller.ultimateLeft > 0 {
                    VStack(spacing: 5) {
                        Text(controller.ultimateTitle)
                            .font(.system(size: 22, weight: .black, design: .rounded))
                            .italic()
                            .foregroundStyle(LinearGradient(
                                colors: [.white, Color(red: 1.0, green: 0.85, blue: 0.4)],
                                startPoint: .top,
                                endPoint: .bottom
                            ))
                            .shadow(color: .black, radius: 0, x: 2, y: 2)
                            .lineLimit(1)
                            .minimumScaleFactor(0.55)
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
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                    .offset(y: -proxy.size.height * 0.06)
                    .allowsHitTesting(false)
                }

                // Bottom controls
                if controller.phase == .fighting {
                    VStack {
                        Spacer()
                        bottomControls
                            .padding(.horizontal, 14)
                            .padding(.bottom, max(insets.bottom, 12) + 4)
                    }
                }

                // Title / result cards
                if controller.phase == .title {
                    TitleCard(controller: controller)
                }
                if controller.phase == .victory || controller.phase == .defeat {
                    ResultCard(controller: controller)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .animation(.easeOut(duration: 0.18), value: controller.timeStopActive)
            .animation(.easeOut(duration: 0.16), value: controller.phase)
            .animation(.easeOut(duration: 0.16), value: controller.bannerTitle)
        }
        .ignoresSafeArea()
    }

    // MARK: Top bar

    private var topBar: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(controller.activeUnit.name)
                        .font(.system(size: 17, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                    Text(controller.activeUnit.standName)
                        .font(.system(size: 10, weight: .heavy, design: .rounded))
                        .tracking(0.8)
                        .foregroundStyle(Color(uiColor: controller.activeUnit.auraColor))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                StatBar(
                    fraction: controller.hpFraction,
                    colors: [Color(red: 1.0, green: 0.35, blue: 0.3), Color(red: 1.0, green: 0.65, blue: 0.25), Color(red: 1.0, green: 0.9, blue: 0.4)],
                    height: 13,
                    segments: 5
                )
                HStack(spacing: 5) {
                    Text("SP")
                        .font(.system(size: 10, weight: .black, design: .rounded))
                        .foregroundStyle(Color.cyan)
                    StatBar(
                        fraction: controller.spFraction,
                        colors: [Color.cyan, Color(red: 0.45, green: 0.5, blue: 1.0), Color(red: 1.0, green: 0.4, blue: 0.9)],
                        height: 7,
                        segments: 0
                    )
                    Text("\(Int(controller.sp))")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.9))
                        .frame(width: 26, alignment: .trailing)
                }
                HStack(spacing: 4) {
                    Text("HP \(Int(controller.activeHP))")
                        .font(.system(size: 9, weight: .heavy, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.75))
                    Text("TIME STOP \(Int(CombatRules.timeStopCost)) SP")
                        .font(.system(size: 9, weight: .heavy, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.5))
                }
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.black.opacity(0.55)))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.12), lineWidth: 1))

            Spacer(minLength: 4)

            StandToggleButton(controller: controller)
        }
    }

    // MARK: Boss bar

    private var bossBar: some View {
        VStack(spacing: 3) {
            HStack(spacing: 6) {
                Text("BOSS")
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .foregroundStyle(Color(red: 1.0, green: 0.35, blue: 0.35))
                Text(CombatRules.bossName)
                    .font(.system(size: 12, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                Spacer()
                Text("\(Int(controller.bossHP)) / \(Int(CombatRules.bossMaxHP))")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.8))
            }
            StatBar(
                fraction: controller.bossFraction,
                colors: [Color(red: 0.7, green: 0.08, blue: 0.3), Color(red: 1.0, green: 0.3, blue: 0.25), Color(red: 1.0, green: 0.75, blue: 0.2)],
                height: 14,
                segments: 8
            )
            if controller.bossTelegraphTotal > 0 {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 10, weight: .black))
                    Text(controller.parryWindowOpen
                         ? "PARRY NOW! TAP STAND"
                         : "\(controller.bossTelegraphLabel) — GET READY")
                        .font(.system(size: 10, weight: .black, design: .rounded))
                        .tracking(0.8)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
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
                    height: 5,
                    segments: 0
                )
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.black.opacity(0.55)))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.12), lineWidth: 1))
    }

    // MARK: Bottom controls

    private var bottomControls: some View {
        HStack(alignment: .bottom, spacing: 8) {
            VStack(alignment: .leading, spacing: 8) {
                SquadSwapBar(controller: controller)
                JoystickView { vector in
                    controller.setMove(vector)
                }
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 10) {
                UltimateButton(controller: controller)
                HStack(alignment: .bottom, spacing: 10) {
                    TimeStopButton(controller: controller)
                    OraButton(controller: controller)
                }
            }
        }
    }
}

// MARK: - Title card

struct TitleCard: View {
    @ObservedObject var controller: GameController

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color.black.opacity(0.9),
                    Color(red: 0.1, green: 0.05, blue: 0.22).opacity(0.93),
                    Color.black.opacity(0.92)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 10) {
                Spacer(minLength: 0)

                VStack(spacing: -6) {
                    Text("STARDUST")
                        .font(.system(size: 52, weight: .black, design: .rounded))
                        .italic()
                        .foregroundStyle(LinearGradient(colors: [Color(red: 1.0, green: 0.92, blue: 0.4), Color(red: 1.0, green: 0.45, blue: 0.2)], startPoint: .top, endPoint: .bottom))
                        .shadow(color: .black, radius: 0, x: 3, y: 3)
                    Text("CLASH")
                        .font(.system(size: 74, weight: .black, design: .rounded))
                        .italic()
                        .foregroundStyle(LinearGradient(colors: [Color(red: 0.72, green: 0.5, blue: 1.0), Color(red: 0.3, green: 0.8, blue: 1.0)], startPoint: .top, endPoint: .bottom))
                        .shadow(color: .black, radius: 0, x: 3, y: 3)
                }

                Text("ゴゴゴゴゴ")
                    .font(.system(size: 20, weight: .black))
                    .tracking(8)
                    .foregroundStyle(.white.opacity(0.7))

                HStack(spacing: 8) {
                    ForEach(controller.roster) { unit in
                        VStack(spacing: 2) {
                            Text(unit.name)
                                .font(.system(size: 11, weight: .black, design: .rounded))
                                .foregroundStyle(.white)
                            Text(unit.standName)
                                .font(.system(size: 8, weight: .heavy, design: .rounded))
                                .foregroundStyle(Color(uiColor: unit.auraColor))
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .padding(.horizontal, 4)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.55)))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(uiColor: unit.auraColor).opacity(0.7), lineWidth: 1))
                    }
                }
                .padding(.top, 4)

                VStack(alignment: .leading, spacing: 5) {
                    hint("Joystick", "Move around the arena")
                    hint("ORA (hold)", "Dash in and rain punches")
                    hint("STAND", "On / off aura. Tap during a boss wind-up to PARRY")
                    hint("TIME STOP", "60 SP. Freeze the boss, hits deal bonus damage")
                    hint("ULTIMATE", "Full SP. Unit finisher")
                    hint("Squad icons", "Swap between 3 units")
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.black.opacity(0.5)))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.1), lineWidth: 1))

                Button {
                    controller.startBattle()
                } label: {
                    Text("TAP TO START")
                        .font(.system(size: 22, weight: .black, design: .rounded))
                        .tracking(2)
                        .foregroundStyle(.black)
                        .padding(.horizontal, 36)
                        .padding(.vertical, 14)
                        .background(
                            Capsule().fill(LinearGradient(
                                colors: [Color(red: 1.0, green: 0.88, blue: 0.35), Color(red: 1.0, green: 0.5, blue: 0.15)],
                                startPoint: .top,
                                endPoint: .bottom
                            ))
                        )
                        .shadow(color: Color.orange.opacity(0.6), radius: 16)
                }
                .buttonStyle(.plain)
                .padding(.top, 4)

                Text("PORTRAIT 9:16 · NATIVE SCENEKIT + METAL · 60 FPS")
                    .font(.system(size: 9, weight: .heavy, design: .rounded))
                    .tracking(1.4)
                    .foregroundStyle(.white.opacity(0.45))

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 16)
        }
    }

    private func hint(_ title: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title)
                .font(.system(size: 10, weight: .black, design: .rounded))
                .foregroundStyle(Color(red: 1.0, green: 0.85, blue: 0.4))
                .frame(width: 72, alignment: .leading)
            Text(text)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.85))
            Spacer(minLength: 0)
        }
    }
}

// MARK: - Result card

struct ResultCard: View {
    @ObservedObject var controller: GameController

    private var isVictory: Bool { controller.phase == .victory }

    var body: some View {
        ZStack {
            Color.black.opacity(0.82).ignoresSafeArea()

            VStack(spacing: 14) {
                Text(isVictory ? "VICTORY" : "DEFEAT")
                    .font(.system(size: 64, weight: .black, design: .rounded))
                    .italic()
                    .foregroundStyle(LinearGradient(
                        colors: isVictory
                            ? [Color(red: 1.0, green: 0.92, blue: 0.4), Color(red: 1.0, green: 0.45, blue: 0.2)]
                            : [Color(red: 0.9, green: 0.35, blue: 0.45), Color(red: 0.5, green: 0.1, blue: 0.4)],
                        startPoint: .top,
                        endPoint: .bottom
                    ))
                    .shadow(color: .black, radius: 0, x: 3, y: 3)

                Text(isVictory
                     ? "\(controller.activeUnit.name) defeated \(CombatRules.bossName)"
                     : "\(CombatRules.bossName) broke the squad")
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white.opacity(0.85))
                    .multilineTextAlignment(.center)

                VStack(spacing: 6) {
                    ForEach(Array(controller.roster.enumerated()), id: \.element.id) { index, unit in
                        let hp = controller.unitHP.indices.contains(index) ? controller.unitHP[index] : 0
                        HStack(spacing: 8) {
                            Text(unit.name)
                                .font(.system(size: 11, weight: .black, design: .rounded))
                                .foregroundStyle(.white)
                                .frame(width: 78, alignment: .leading)
                            StatBar(
                                fraction: hp / max(1, unit.maxHP),
                                colors: [Color(uiColor: unit.auraColor), Color.white.opacity(0.7)],
                                height: 7,
                                segments: 0
                            )
                            Text("\(Int(hp))")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.8))
                                .frame(width: 30, alignment: .trailing)
                        }
                    }
                }
                .padding(12)
                .frame(maxWidth: 300)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.black.opacity(0.5)))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.1), lineWidth: 1))

                Button {
                    controller.startBattle()
                } label: {
                    Text("PLAY AGAIN")
                        .font(.system(size: 20, weight: .black, design: .rounded))
                        .tracking(2)
                        .foregroundStyle(.black)
                        .padding(.horizontal, 34)
                        .padding(.vertical, 13)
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
            .padding(.horizontal, 24)
        }
    }
}
