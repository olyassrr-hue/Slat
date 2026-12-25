import SwiftUI
import UIKit

// MARK: - Battle HUD (landscape, arcade fighting-game style)

struct HUDView: View {
    @ObservedObject var controller: GameController

    private let playerTint = Color(red: 0.62, green: 0.42, blue: 1.0)
    private let opponentTint = Color(red: 1.0, green: 0.35, blue: 0.3)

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
            let topInset = max(raw.top, win.top)
            let bottomInset = max(raw.bottom, win.bottom)
            let leadInset = max(raw.leading, win.left)
            let trailInset = max(raw.trailing, win.right)

            ZStack {
                // Hurt vignette
                if controller.hurtFlash > 0.01 {
                    RadialGradient(
                        colors: [Color.clear, Color.red.opacity(0.6 * controller.hurtFlash)],
                        center: .center,
                        startRadius: proxy.size.width * 0.25,
                        endRadius: proxy.size.height * 0.78
                    )
                    .allowsHitTesting(false)
                }

                // White impact flash
                if controller.impactFlash > 0.01 {
                    Color.white.opacity(min(0.5, controller.impactFlash * 0.42))
                        .allowsHitTesting(false)
                }

                HatchOverlay(opacity: 0.06)
                    .allowsHitTesting(false)

                // Arcade callouts (COUNTER!, HITS!, etc.)
                CalloutLayer(callouts: controller.callouts)
                    .allowsHitTesting(false)

                // Top bar: angled dual health bars, timer and round pips
                VStack(spacing: 0) {
                    topBar
                        .padding(.leading, leadInset + 10)
                        .padding(.trailing, trailInset + 10)
                        .padding(.top, topInset + 4)
                    Spacer(minLength: 0)
                }

                // Manga title card for HHA / GHA
                if let card = controller.titleCard, controller.phase == .fighting {
                    VStack {
                        TitleCardView(card: card)
                            .padding(.top, topInset + 78)
                        Spacer()
                    }
                    .frame(maxWidth: .infinity)
                    .allowsHitTesting(false)
                }

                // Round / FIGHT / RETIRED banners
                if let title = controller.bannerTitle, controller.phase != .victory, controller.phase != .defeat {
                    ArcadeBanner(title: title, subtitle: controller.bannerSubtitle, big: controller.bannerBig)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                        .offset(y: -proxy.size.height * 0.10)
                        .allowsHitTesting(false)
                        .transition(.asymmetric(insertion: .scale(scale: 1.35).combined(with: .opacity), removal: .opacity))
                }

                // Training mode panels (corner data + toggles)
                if controller.isTraining && (controller.phase == .fighting) && !controller.paused {
                    VStack {
                        HStack(alignment: .top, spacing: 8) {
                            trainingStatsPanel
                            Spacer(minLength: 0)
                            trainingTogglesPanel
                        }
                        .padding(.leading, leadInset + 10)
                        .padding(.trailing, trailInset + 10)
                        .padding(.top, topInset + 72)
                        Spacer(minLength: 0)
                    }
                }

                // Bottom controls
                if controller.phase == .fighting {
                    VStack {
                        Spacer(minLength: 0)
                        bottomControls
                            .padding(.leading, leadInset + 10)
                            .padding(.trailing, trailInset + 10)
                            .padding(.bottom, bottomInset + 4)
                    }
                }

                // Pause overlay
                if controller.paused && controller.phase == .fighting {
                    PauseOverlay(controller: controller)
                }

                // Match result overlay
                if controller.phase == .victory || controller.phase == .defeat {
                    ResultOverlay(controller: controller)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .animation(.easeOut(duration: 0.15), value: controller.bannerTitle)
            .animation(.easeOut(duration: 0.14), value: controller.titleCard)
            .animation(.easeOut(duration: 0.14), value: controller.phase)
        }
        .ignoresSafeArea()
    }

    // MARK: - Top bar

    private var topBar: some View {
        HStack(alignment: .top, spacing: 8) {
            playerBlock
            centerClock
                .frame(width: 90)
            opponentBlock
        }
    }

    private var playerBlock: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .center, spacing: 6) {
                portraitBadge(initial: "P1", tint: playerTint)
                VStack(alignment: .leading, spacing: 0) {
                    Text(controller.playerName)
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .italic()
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text(controller.playerStandName + (controller.playerStandOn ? "" : " · USER MODE"))
                        .font(.system(size: 7.5, weight: .heavy, design: .rounded))
                        .tracking(0.8)
                        .foregroundStyle(controller.playerStandOn ? playerTint : Color.white.opacity(0.7))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                Spacer(minLength: 2)
                Text("\(Int(controller.playerHP.rounded()))")
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.85))
            }
            FightingBar(
                fraction: controller.playerHPFraction,
                colors: [Color(red: 0.95, green: 0.2, blue: 0.25), Color(red: 1.0, green: 0.55, blue: 0.2), Color(red: 1.0, green: 0.85, blue: 0.3)],
                height: 20,
                mirrored: false
            )
            HStack(spacing: 4) {
                Text("GUARD")
                    .font(.system(size: 6.5, weight: .black, design: .rounded))
                    .tracking(0.8)
                    .foregroundStyle(InkUI.cyan)
                GuardMeter(fraction: controller.playerGuardFraction, mirrored: false)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(6)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(LinearGradient(colors: [Color.black.opacity(0.72), Color(red: 0.1, green: 0.06, blue: 0.2).opacity(0.6)], startPoint: .leading, endPoint: .trailing))
        )
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.white.opacity(0.15), lineWidth: 1))
    }

    private var opponentBlock: some View {
        VStack(alignment: .trailing, spacing: 3) {
            HStack(alignment: .center, spacing: 6) {
                Text("\(Int(controller.opponentHP.rounded()))")
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.85))
                Spacer(minLength: 2)
                VStack(alignment: .trailing, spacing: 0) {
                    Text(controller.opponentName)
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .italic()
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text(controller.opponentStandName + (controller.opponentStandOn ? "" : " · USER MODE"))
                        .font(.system(size: 7.5, weight: .heavy, design: .rounded))
                        .tracking(0.8)
                        .foregroundStyle(controller.opponentStandOn ? opponentTint : Color.white.opacity(0.7))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                portraitBadge(initial: "CPU", tint: opponentTint)
            }
            FightingBar(
                fraction: controller.opponentHPFraction,
                colors: [Color(red: 1.0, green: 0.85, blue: 0.3), Color(red: 1.0, green: 0.55, blue: 0.2), Color(red: 0.95, green: 0.2, blue: 0.25)],
                height: 20,
                mirrored: true
            )
            HStack(spacing: 4) {
                GuardMeter(fraction: controller.opponentGuardFraction, mirrored: true)
                Text("GUARD")
                    .font(.system(size: 6.5, weight: .black, design: .rounded))
                    .tracking(0.8)
                    .foregroundStyle(InkUI.cyan)
            }
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
        .padding(6)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(LinearGradient(colors: [Color(red: 0.2, green: 0.05, blue: 0.08).opacity(0.6), Color.black.opacity(0.72)], startPoint: .leading, endPoint: .trailing))
        )
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.white.opacity(0.15), lineWidth: 1))
    }

    private var centerClock: some View {
        VStack(spacing: 2) {
            HStack(spacing: 4) {
                roundPips(count: controller.playerRoundWins, tint: Color(red: 1.0, green: 0.85, blue: 0.35))
                roundPips(count: controller.opponentRoundWins, tint: Color(red: 1.0, green: 0.35, blue: 0.3))
            }
            ZStack {
                ParallelogramShape(mirrored: false, skew: 8).fill(Color.black.opacity(0.88))
                ParallelogramShape(mirrored: false, skew: 8).stroke(Color(red: 1.0, green: 0.85, blue: 0.4), lineWidth: 1.4)
                Text(controller.isTraining ? "∞" : "\(Int(ceil(controller.roundTimer)))")
                    .font(.system(size: 24, weight: .black, design: .rounded))
                    .italic()
                    .foregroundStyle(controller.roundTimer <= 10 && !controller.isTraining ? Color(red: 1.0, green: 0.4, blue: 0.35) : Color.white)
            }
            .frame(width: 66, height: 32)
            Text(controller.isTraining ? "TRAINING" : "ROUND \(controller.roundNumber)")
                .font(.system(size: 7, weight: .black, design: .rounded))
                .tracking(1.1)
                .foregroundStyle(.white.opacity(0.82))
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.black.opacity(0.55)))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.white.opacity(0.14), lineWidth: 1))
    }

    private func roundPips(count: Int, tint: Color) -> some View {
        HStack(spacing: 2) {
            ForEach(0..<CombatRules.roundsToWin, id: \.self) { i in
                Circle()
                    .fill(i < count ? tint : Color.white.opacity(0.18))
                    .frame(width: 9, height: 9)
                    .overlay(Circle().stroke(Color.black.opacity(0.7), lineWidth: 0.8))
                    .shadow(color: i < count ? tint.opacity(0.9) : Color.clear, radius: 3)
            }
        }
    }

    private func portraitBadge(initial: String, tint: Color) -> some View {
        ZStack {
            Circle().fill(Color.black.opacity(0.85))
            Circle().fill(LinearGradient(colors: [tint.opacity(0.85), Color.black.opacity(0.5)], startPoint: .topLeading, endPoint: .bottomTrailing))
            Circle().stroke(tint, lineWidth: 1.4)
            StarShape().fill(Color.white.opacity(0.9)).frame(width: 14, height: 14).offset(y: -1)
            Text(initial)
                .font(.system(size: 6, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .offset(y: 9)
        }
        .frame(width: 30, height: 30)
    }

    // MARK: - Training panels

    private var trainingStatsPanel: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("TRAINING DATA")
                .font(.system(size: 8, weight: .black, design: .rounded))
                .tracking(1.2)
                .foregroundStyle(InkUI.goldBright)
            trainingRow("COMBO", "\(controller.comboCount) HITS", valueColor: controller.comboCount >= 2 ? InkUI.goldBright : .white)
            trainingRow("LAST HIT", String(format: "%.0f", controller.currentHitDamage), valueColor: .white)
            trainingRow("COMBO DMG", String(format: "%.0f", controller.comboDamage), valueColor: Color(red: 1.0, green: 0.65, blue: 0.35))
            trainingRow("STATE", controller.hitstunLabel, valueColor: stateColor)
            HStack(spacing: 4) {
                Text("FRAME ADV")
                    .font(.system(size: 7.5, weight: .black, design: .rounded))
                    .foregroundStyle(.white.opacity(0.7))
                Spacer(minLength: 0)
                if let adv = controller.frameAdvantage {
                    Text(adv > 0 ? "+\(adv)" : "\(adv)")
                        .font(.system(size: 11, weight: .black, design: .monospaced))
                        .foregroundStyle(adv >= 0 ? Color(red: 0.45, green: 1.0, blue: 0.55) : Color(red: 1.0, green: 0.4, blue: 0.4))
                } else {
                    Text("--")
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.45))
                }
            }
            Rectangle().fill(Color.white.opacity(0.15)).frame(height: 1)
            Text("INPUT HISTORY")
                .font(.system(size: 7, weight: .black, design: .rounded))
                .tracking(1.0)
                .foregroundStyle(InkUI.goldBright)
            HStack(spacing: 2) {
                let recent = Array(controller.inputHistory.suffix(4))
                if recent.isEmpty {
                    Text("NO INPUT")
                        .font(.system(size: 7, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.4))
                } else {
                    ForEach(recent) { entry in
                        Text(entry.text)
                            .font(.system(size: 7, weight: .heavy, design: .monospaced))
                            .foregroundStyle(entry.isButton ? Color.black : Color.white)
                            .padding(.horizontal, 3)
                            .padding(.vertical, 2)
                            .background(RoundedRectangle(cornerRadius: 3).fill(entry.isButton ? InkUI.goldBright : Color.white.opacity(0.18)))
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(7)
        .frame(width: 156, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.black.opacity(0.68)))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.white.opacity(0.18), lineWidth: 1))
    }

    private var stateColor: Color {
        if controller.hitstunLabel.hasPrefix("HITSTUN") { return Color(red: 1.0, green: 0.6, blue: 0.35) }
        if controller.hitstunLabel.hasPrefix("BLOCKSTUN") { return InkUI.cyan }
        if controller.hitstunLabel.hasPrefix("STAGGER") { return Color(red: 1.0, green: 0.4, blue: 0.4) }
        return Color.white.opacity(0.75)
    }

    private func trainingRow(_ label: String, _ value: String, valueColor: Color) -> some View {
        HStack(spacing: 4) {
            Text(label)
                .font(.system(size: 7.5, weight: .black, design: .rounded))
                .foregroundStyle(.white.opacity(0.7))
            Spacer(minLength: 0)
            Text(value)
                .font(.system(size: 7.5, weight: .black, design: .monospaced))
                .foregroundStyle(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
    }

    private var trainingTogglesPanel: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("DUMMY / RESOURCES")
                .font(.system(size: 8, weight: .black, design: .rounded))
                .tracking(1.0)
                .foregroundStyle(InkUI.goldBright)
            HStack(spacing: 3) {
                toggleChip("STAND", controller.training.dummyStandOn, key: "stand")
                toggleChip("GUARD ALL", controller.training.guardAll, key: "guardAll")
            }
            HStack(spacing: 3) {
                toggleChip("GUARD 1ST", controller.training.guardAfterFirst, key: "guardAfterFirst")
                toggleChip("JUMP", controller.training.jump, key: "jump")
            }
            HStack(spacing: 3) {
                toggleChip("ATTACK", controller.training.attackBack, key: "attackBack")
                toggleChip("CPU AI", controller.training.cpuAI, key: "cpu")
            }
            HStack(spacing: 3) {
                toggleChip("INF HP", controller.training.infiniteHP, key: "infiniteHP")
                toggleChip("INF HH", controller.training.infiniteHeat, key: "infiniteHeat")
            }
            HStack(spacing: 3) {
                Button {
                    controller.resetPositions()
                } label: {
                    Text("RESET POSITIONS")
                        .font(.system(size: 7, weight: .black, design: .rounded))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .frame(height: 20)
                        .background(RoundedRectangle(cornerRadius: 4).fill(InkUI.goldBright))
                }
                .buttonStyle(.plain)
                Button {
                    controller.quitToMenu()
                } label: {
                    Text("END")
                        .font(.system(size: 7, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 20)
                        .background(RoundedRectangle(cornerRadius: 4).fill(Color.white.opacity(0.16)))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(7)
        .frame(width: 176, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.black.opacity(0.68)))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.white.opacity(0.18), lineWidth: 1))
    }

    private func toggleChip(_ label: String, _ on: Bool, key: String) -> some View {
        Button {
            controller.trainingToggle(key)
        } label: {
            HStack(spacing: 3) {
                Circle()
                    .fill(on ? Color(red: 0.45, green: 1.0, blue: 0.6) : Color.white.opacity(0.25))
                    .frame(width: 5, height: 5)
                Text(label)
                    .font(.system(size: 6.8, weight: .black, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
            }
            .foregroundStyle(on ? Color.white : Color.white.opacity(0.65))
            .frame(maxWidth: .infinity)
            .frame(height: 21)
            .background(RoundedRectangle(cornerRadius: 4).fill(on ? Color(red: 0.3, green: 0.2, blue: 0.6).opacity(0.92) : Color.black.opacity(0.55)))
            .overlay(RoundedRectangle(cornerRadius: 4).stroke(on ? InkUI.goldBright : Color.white.opacity(0.18), lineWidth: on ? 1.2 : 0.8))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Bottom controls

    private var bottomControls: some View {
        HStack(alignment: .bottom, spacing: 6) {
            // Bottom-left: joystick above the player Heart Heat meter
            VStack(alignment: .leading, spacing: 4) {
                JoystickView(sensitivity: controller.profile.settings.sensitivity) { vector in
                    controller.setMove(vector)
                }
                HeartHeatMeter(value: controller.playerHeat, tint: playerTint, mirrored: false)
            }

            Spacer(minLength: 0)

            // Bottom-right: action buttons above the opponent Heart Heat meter
            VStack(alignment: .trailing, spacing: 4) {
                HStack(alignment: .bottom, spacing: 6) {
                    VStack(alignment: .trailing, spacing: 5) {
                        HStack(spacing: 5) {
                            ArcadeButton(
                                title: "STAND",
                                caption: controller.playerStandOn ? "ON" : "OFF",
                                size: 42,
                                enabled: controller.canStandButton,
                                highlighted: controller.playerStandOn,
                                colors: [Color(red: 0.55, green: 0.35, blue: 0.95), Color(red: 0.28, green: 0.16, blue: 0.65)]
                            ) { controller.tapStand() }
                            ArcadeButton(
                                title: "DODGE",
                                caption: "EVADE",
                                size: 42,
                                enabled: controller.canDodgeButton,
                                colors: [Color(red: 0.2, green: 0.7, blue: 0.75), Color(red: 0.08, green: 0.35, blue: 0.5)]
                            ) { controller.dodge() }
                            ArcadeButton(
                                title: "FLASH",
                                caption: "1 BAR",
                                size: 42,
                                enabled: controller.canFlashCancel,
                                colors: [Color(red: 0.75, green: 0.8, blue: 0.95), Color(red: 0.35, green: 0.4, blue: 0.65)]
                            ) { controller.flashCancel() }
                        }
                        HStack(spacing: 5) {
                            ArcadeButton(
                                title: "HHA",
                                caption: "1 BAR",
                                size: 50,
                                enabled: controller.canUseHHA,
                                highlighted: controller.canUseHHA,
                                colors: [Color(red: 1.0, green: 0.6, blue: 0.15), Color(red: 0.85, green: 0.25, blue: 0.1)]
                            ) { controller.hhaDown() }
                            ArcadeButton(
                                title: "GHA",
                                caption: "2 BARS",
                                size: 50,
                                enabled: controller.canUseGHA,
                                highlighted: controller.canUseGHA,
                                colors: [Color(red: 1.0, green: 0.85, blue: 0.3), Color(red: 0.95, green: 0.35, blue: 0.55)]
                            ) { controller.ghaDown() }
                        }
                    }
                    HStack(alignment: .bottom, spacing: 5) {
                        FightHoldButton(
                            title: "L",
                            caption: "HOLD",
                            size: 52,
                            enabled: controller.canPress,
                            colors: [Color(red: 0.3, green: 0.75, blue: 1.0), Color(red: 0.15, green: 0.4, blue: 0.8)],
                            onDown: { controller.lightDown() },
                            onUp: { controller.lightUp() }
                        )
                        ArcadeButton(
                            title: "M",
                            caption: "",
                            size: 56,
                            enabled: controller.canPress,
                            colors: [Color(red: 1.0, green: 0.8, blue: 0.25), Color(red: 0.9, green: 0.45, blue: 0.1)]
                        ) { controller.mediumDown() }
                        ArcadeButton(
                            title: "H",
                            caption: "",
                            size: 64,
                            enabled: controller.canPress,
                            colors: [Color(red: 1.0, green: 0.35, blue: 0.3), Color(red: 0.75, green: 0.1, blue: 0.2)]
                        ) { controller.heavyDown() }
                    }
                }
                HeartHeatMeter(value: controller.opponentHeat, tint: opponentTint, mirrored: true)
            }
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
                colors: [
                    Color.black.opacity(0.88),
                    (isVictory ? Color(red: 0.18, green: 0.1, blue: 0.05) : Color(red: 0.15, green: 0.03, blue: 0.1)).opacity(0.94),
                    Color.black.opacity(0.92)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            HStack(spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(isVictory ? "YOU WIN" : "YOU LOSE")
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
                    Text("\(controller.playerName)  \(controller.playerRoundWins) — \(controller.opponentRoundWins)  \(controller.opponentName)")
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .tracking(0.8)
                        .foregroundStyle(.white.opacity(0.9))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text("\(controller.stage.partLabel) · \(controller.stage.chapter)")
                        .font(.system(size: 10, weight: .heavy, design: .rounded))
                        .tracking(1.2)
                        .foregroundStyle(InkUI.goldBright)

                    if !controller.rewardLines.isEmpty {
                        VStack(alignment: .leading, spacing: 3) {
                            ForEach(controller.rewardLines, id: \.self) { line in
                                HStack(spacing: 5) {
                                    Image(systemName: "star.fill")
                                        .font(.system(size: 8, weight: .black))
                                        .foregroundStyle(InkUI.goldBright)
                                    Text(line)
                                        .font(.system(size: 10, weight: .heavy, design: .rounded))
                                        .foregroundStyle(.white)
                                }
                            }
                        }
                        .padding(8)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.black.opacity(0.55)))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.white.opacity(0.12), lineWidth: 1))
                    }

                    HStack(spacing: 10) {
                        Button {
                            controller.retryBattle()
                        } label: {
                            Text("REMATCH")
                                .font(.system(size: 14, weight: .black, design: .rounded))
                                .tracking(1.6)
                                .foregroundStyle(.white)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 10)
                                .background(Capsule().fill(Color.white.opacity(0.14)))
                                .overlay(Capsule().stroke(Color.white.opacity(0.3), lineWidth: 1))
                        }
                        .buttonStyle(.plain)

                        Button {
                            controller.quitToMenu()
                        } label: {
                            Text("MAIN MENU")
                                .font(.system(size: 14, weight: .black, design: .rounded))
                                .tracking(1.6)
                                .foregroundStyle(.black)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 10)
                                .background(
                                    Capsule().fill(LinearGradient(
                                        colors: [Color(red: 1.0, green: 0.88, blue: 0.35), Color(red: 1.0, green: 0.5, blue: 0.15)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    ))
                                )
                                .shadow(color: Color.orange.opacity(0.5), radius: 12)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.top, 4)
                }
                .padding(18)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.black.opacity(0.55)))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.16), lineWidth: 1))
            }
            .padding(.horizontal, 20)
        }
    }
}

// MARK: - Pause overlay

struct PauseOverlay: View {
    @ObservedObject var controller: GameController

    var body: some View {
        ZStack {
            Color.black.opacity(0.8).ignoresSafeArea()
            HStack(spacing: 18) {
                VStack(spacing: 10) {
                    Text("PAUSED")
                        .font(.system(size: 34, weight: .black, design: .rounded))
                        .italic()
                        .foregroundStyle(LinearGradient(colors: [Color(red: 1.0, green: 0.92, blue: 0.4), Color(red: 1.0, green: 0.45, blue: 0.2)], startPoint: .top, endPoint: .bottom))
                    Text("\(controller.stage.partLabel) · \(controller.playerName) vs \(controller.opponentName)")
                        .font(.system(size: 9, weight: .black, design: .rounded))
                        .tracking(1.2)
                        .foregroundStyle(.white.opacity(0.75))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    pauseButton("RESUME", "play.fill", primary: true) { controller.setPaused(false) }
                    pauseButton("SETTINGS", "gearshape.fill", primary: false) { controller.openSettings() }
                    if controller.isTraining {
                        pauseButton("RESET POSITIONS", "arrow.counterclockwise", primary: false) {
                            controller.setPaused(false)
                            controller.resetPositions()
                        }
                    }
                    pauseButton(controller.isTraining ? "END TRAINING" : "QUIT TO MENU", "house.fill", primary: false) { controller.quitToMenu() }
                }
                .padding(16)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.black.opacity(0.55)))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.16), lineWidth: 1))

                VStack(alignment: .leading, spacing: 5) {
                    Text("HOW TO FIGHT")
                        .font(.system(size: 10, weight: .black, design: .rounded))
                        .tracking(1.4)
                        .foregroundStyle(InkUI.goldBright)
                    hint("MOVE", "Joystick left/right walks. Up/down sidesteps in 3D depth. Hold back = guard.")
                    hint("L / M / H", "Jab / hook / smash. Chain L-L-L then H for EASY BEAT, then HHA. Hold L for Stand Barrage.")
                    hint("STAND", "Switches Stand ON (longer reach, stronger barrage) and USER mode (faster walk).")
                    hint("DODGE", "Brief invulnerability. Perfect timing gives STYLISH EVADE and slows the attacker.")
                    hint("HHA / GHA", "HHA costs 1 Heart Heat bar. GHA costs 2 bars. Both play a cinematic title card.")
                    hint("FLASH", "Spend 1 bar during recovery to cancel the recovery frames (FLASH CANCEL).")
                    hint("ROUNDS", "Best of 3. Empty the opponent's HP or lead on time to win the round.")
                }
                .padding(12)
                .frame(maxWidth: 340, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.black.opacity(0.5)))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.12), lineWidth: 1))
            }
            .padding(.horizontal, 20)
        }
    }

    private func pauseButton(_ title: String, _ icon: String, primary: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon).font(.system(size: 12, weight: .black))
                Text(title).font(.system(size: 13, weight: .black, design: .rounded)).tracking(1.4)
            }
            .foregroundStyle(primary ? Color.black : Color.white)
            .frame(width: 220, height: 38)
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
                .font(.system(size: 8, weight: .black, design: .rounded))
                .foregroundStyle(Color(red: 1.0, green: 0.85, blue: 0.4))
                .frame(width: 58, alignment: .leading)
            Text(text)
                .font(.system(size: 9, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
