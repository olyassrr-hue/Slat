import SwiftUI

// MARK: - Shared menu scaffold

struct MenuScaffold<Content: View>: View {
    let title: String
    let subtitle: String
    @ObservedObject var controller: GameController
    var backAction: (() -> Void)? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color.black.opacity(0.84),
                    Color(red: 0.08, green: 0.03, blue: 0.16).opacity(0.9),
                    Color.black.opacity(0.94)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            HatchOverlay(opacity: 0.08)
                .ignoresSafeArea()
                .allowsHitTesting(false)

            VStack(spacing: 0) {
                HStack(alignment: .center, spacing: 8) {
                    Button {
                        if let back = backAction {
                            back()
                        } else {
                            controller.goTo(.menu)
                        }
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 14, weight: .black))
                            .foregroundStyle(.white)
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(Color.white.opacity(0.12)))
                            .overlay(Circle().stroke(Color.white.opacity(0.25), lineWidth: 1))
                    }
                    .buttonStyle(.plain)

                    VStack(alignment: .leading, spacing: 1) {
                        Text(title)
                            .font(.system(size: 20, weight: .black, design: .rounded))
                            .italic()
                            .foregroundStyle(.white)
                        Text(subtitle)
                            .font(.system(size: 9, weight: .heavy, design: .rounded))
                            .tracking(1.4)
                            .foregroundStyle(Color(red: 1.0, green: 0.85, blue: 0.4))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 8)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 12) {
                        content()
                    }
                    .frame(maxWidth: 720)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 28)
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }
}

// MARK: - Shared menu button

struct MenuPrimaryButton: View {
    let title: String
    let subtitle: String?
    let systemImage: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: systemImage)
                    .font(.system(size: 18, weight: .black))
                    .foregroundStyle(.black)
                    .frame(width: 32)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 17, weight: .black, design: .rounded))
                        .italic()
                        .foregroundStyle(.black)
                    if let subtitle = subtitle {
                        Text(subtitle)
                            .font(.system(size: 9, weight: .heavy, design: .rounded))
                            .foregroundStyle(.black.opacity(0.7))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .black))
                    .foregroundStyle(.black.opacity(0.75))
            }
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity)
            .frame(height: subtitle == nil ? 46 : 58)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(LinearGradient(
                        colors: [Color(red: 1.0, green: 0.9, blue: 0.42), Color(red: 1.0, green: 0.52, blue: 0.16)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ))
            )
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.45), lineWidth: 1))
            .shadow(color: Color.orange.opacity(0.35), radius: 10, y: 4)
        }
        .buttonStyle(.plain)
    }
}

struct MenuSecondaryButton: View {
    let title: String
    let systemImage: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.system(size: 17, weight: .black))
                    .foregroundStyle(Color(red: 1.0, green: 0.88, blue: 0.45))
                Text(title)
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .tracking(0.8)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 62)
            .background(RoundedRectangle(cornerRadius: 14).fill(Color.white.opacity(0.1)))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.22), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Main menu

struct MainMenuView: View {
    @ObservedObject var controller: GameController

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color.black.opacity(0.5),
                    Color(red: 0.1, green: 0.04, blue: 0.22).opacity(0.72),
                    Color.black.opacity(0.9)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            HatchOverlay(opacity: 0.07)
                .ignoresSafeArea()
                .allowsHitTesting(false)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 12) {
                    VStack(spacing: -8) {
                        Text("JOJO")
                            .font(.system(size: 66, weight: .black, design: .rounded))
                            .italic()
                            .foregroundStyle(LinearGradient(
                                colors: [Color(red: 1.0, green: 0.95, blue: 0.45), Color(red: 1.0, green: 0.55, blue: 0.15)],
                                startPoint: .top,
                                endPoint: .bottom
                            ))
                            .shadow(color: .black, radius: 0, x: 4, y: 4)
                        Text("BIZARRE DESTINY")
                            .font(.system(size: 29, weight: .black, design: .rounded))
                            .italic()
                            .tracking(1.5)
                            .foregroundStyle(LinearGradient(
                                colors: [Color(red: 0.85, green: 0.5, blue: 1.0), Color(red: 0.45, green: 0.25, blue: 0.95)],
                                startPoint: .top,
                                endPoint: .bottom
                            ))
                            .shadow(color: .black, radius: 0, x: 3, y: 3)
                    }
                    .padding(.top, 26)

                    Text("3D STAND ACTION RPG · LANDSCAPE · PARTS 1-6")
                        .font(.system(size: 9, weight: .black, design: .rounded))
                        .tracking(1.8)
                        .foregroundStyle(.white.opacity(0.75))

                    // Profile strip
                    HStack(spacing: 10) {
                        ZStack {
                            Circle().fill(Color.black.opacity(0.6))
                            Circle().stroke(Color(red: 1.0, green: 0.85, blue: 0.4), lineWidth: 2)
                            Text("LV")
                                .font(.system(size: 11, weight: .black, design: .rounded))
                                .foregroundStyle(Color(red: 1.0, green: 0.88, blue: 0.45))
                        }
                        .frame(width: 44, height: 44)
                        .overlay(alignment: .bottom) {
                            Text("\(controller.profile.level)")
                                .font(.system(size: 9, weight: .black, design: .monospaced))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(Capsule().fill(Color.black.opacity(0.9)))
                                .offset(y: 5)
                        }

                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(controller.profile.playerName)
                                    .font(.system(size: 13, weight: .black, design: .rounded))
                                    .foregroundStyle(.white)
                                Spacer(minLength: 0)
                                Text("DISK PTS \(controller.profile.diskPoints)")
                                    .font(.system(size: 9, weight: .black, design: .monospaced))
                                    .foregroundStyle(Color(red: 0.75, green: 0.65, blue: 1.0))
                            }
                            StatBar(
                                fraction: controller.profile.xpFraction,
                                colors: [Color(red: 0.4, green: 0.9, blue: 1.0), Color(red: 0.6, green: 0.45, blue: 1.0)],
                                height: 6
                            )
                            Text("XP \(controller.profile.xp) / \(CombatRules.xpPerLevel)")
                                .font(.system(size: 8, weight: .bold, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.65))
                        }
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Color.black.opacity(0.5)))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.14), lineWidth: 1))

                    // Active team mini strip
                    HStack(spacing: 6) {
                        Text("TEAM")
                            .font(.system(size: 9, weight: .black, design: .rounded))
                            .tracking(1.2)
                            .foregroundStyle(.white.opacity(0.6))
                        ForEach(Array(controller.teamUnits.enumerated()), id: \.offset) { _, unit in
                            Text(unit.name)
                                .font(.system(size: 9, weight: .black, design: .rounded))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(Color(uiColor: unit.auraColor).opacity(0.35)))
                                .overlay(Capsule().stroke(Color(uiColor: unit.auraColor), lineWidth: 1))
                        }
                        Spacer(minLength: 0)
                    }

                    VStack(spacing: 10) {
                        MenuPrimaryButton(
                            title: "STORY CAMPAIGN",
                            subtitle: "PARTS 1-6 · 6 STAGES · BOSS RUSH",
                            systemImage: "book.closed.fill"
                        ) {
                            controller.goTo(.story)
                        }
                        MenuPrimaryButton(
                            title: "GAME MODES",
                            subtitle: "RAIDS · DUELS OF FATE · TOWER · DUNGEON",
                            systemImage: "crown.fill"
                        ) {
                            controller.goTo(.modes)
                        }
                        HStack(spacing: 10) {
                            MenuSecondaryButton(title: "TEAM", systemImage: "person.3.fill") {
                                controller.goTo(.team)
                            }
                            MenuSecondaryButton(title: "STAND DISK", systemImage: "opticaldisc.fill") {
                                controller.goTo(.disk)
                            }
                            MenuSecondaryButton(title: "SETTINGS", systemImage: "gearshape.fill") {
                                controller.goTo(.settings)
                            }
                        }
                    }
                    .padding(.top, 4)

                    VStack(spacing: 2) {
                        Text("NATIVE SCENEKIT + METAL · 60/120 FPS · HAPTICS · GAMEPAD")
                            .font(.system(size: 8, weight: .black, design: .rounded))
                            .tracking(1.2)
                            .foregroundStyle(.white.opacity(0.5))
                        Text("Fan-made tribute. All characters belong to their original creators.")
                            .font(.system(size: 7, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.4))
                    }
                    .padding(.top, 8)
                    .padding(.bottom, 18)
                }
                .padding(.horizontal, 18)
            }
        }
    }
}

// MARK: - Story select

struct StorySelectView: View {
    @ObservedObject var controller: GameController

    var body: some View {
        MenuScaffold(title: "STORY CAMPAIGN", subtitle: "PARTS 1-6 · EPISODIC BOSS BATTLES", controller: controller) {
            ForEach(StageCatalog.storyStages) { stage in
                let cleared = controller.profile.clearedSet.contains(stage.id)
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Text(stage.partLabel)
                            .font(.system(size: 10, weight: .black, design: .rounded))
                            .tracking(1.0)
                            .foregroundStyle(.black)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(Color(uiColor: stage.theme.accentColor)))
                        Text(stage.chapter)
                            .font(.system(size: 11, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        Spacer(minLength: 0)
                        if cleared {
                            Label("CLEARED", systemImage: "checkmark.seal.fill")
                                .font(.system(size: 8, weight: .black, design: .rounded))
                                .foregroundStyle(Color(red: 0.4, green: 1.0, blue: 0.6))
                        }
                    }
                    Text(stage.location)
                        .font(.system(size: 12, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white.opacity(0.9))
                    HStack(spacing: 6) {
                        Image(systemName: "flame.fill").font(.system(size: 9, weight: .black)).foregroundStyle(Color(red: 1.0, green: 0.45, blue: 0.35))
                        Text(stage.bossName)
                            .font(.system(size: 10, weight: .black, design: .rounded))
                            .foregroundStyle(Color(red: 1.0, green: 0.6, blue: 0.5))
                        Spacer(minLength: 0)
                        Text("HP \(Int(stage.bossHP))")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.7))
                    }
                    Text("QUEST: \(stage.quest)")
                        .font(.system(size: 9, weight: .heavy, design: .rounded))
                        .tracking(0.6)
                        .foregroundStyle(Color(red: 1.0, green: 0.85, blue: 0.4))
                    Text("\u{201C}\(stage.introLine)\u{201D} — \(stage.introSpeaker)")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .italic()
                        .foregroundStyle(.white.opacity(0.75))
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 10) {
                        Label("+\(stage.rewardXP) XP", systemImage: "sparkles")
                            .font(.system(size: 9, weight: .black, design: .monospaced))
                            .foregroundStyle(Color(red: 0.5, green: 0.85, blue: 1.0))
                        Label("+\(stage.rewardPoints) DISK PTS", systemImage: "opticaldisc.fill")
                            .font(.system(size: 9, weight: .black, design: .monospaced))
                            .foregroundStyle(Color(red: 0.75, green: 0.65, blue: 1.0))
                        Spacer(minLength: 0)
                        Button {
                            controller.startBattle(mode: .story, storyID: stage.id)
                        } label: {
                            Text(cleared ? "REPLAY" : "FIGHT")
                                .font(.system(size: 12, weight: .black, design: .rounded))
                                .tracking(1.4)
                                .foregroundStyle(.black)
                                .padding(.horizontal, 18)
                                .padding(.vertical, 8)
                                .background(
                                    Capsule().fill(LinearGradient(
                                        colors: [Color(red: 1.0, green: 0.88, blue: 0.38), Color(red: 1.0, green: 0.5, blue: 0.15)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    ))
                                )
                                .shadow(color: Color.orange.opacity(0.5), radius: 8)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 14).fill(Color.black.opacity(0.55)))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color(uiColor: stage.theme.accentColor).opacity(cleared ? 0.75 : 0.35), lineWidth: cleared ? 2 : 1))
            }
        }
    }
}

// MARK: - Game modes

struct ModesView: View {
    @ObservedObject var controller: GameController

    private var modes: [GameMode] {
        [GameMode.raid, .duel, .tower, .dungeon]
    }

    var body: some View {
        MenuScaffold(title: "GAME MODES", subtitle: "BEYOND THE STORY", controller: controller) {
            ForEach(modes) { mode in
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        ZStack {
                            Circle().fill(Color.black.opacity(0.6))
                            Circle().stroke(Color(red: 1.0, green: 0.85, blue: 0.4).opacity(0.7), lineWidth: 1.5)
                            Image(systemName: mode.systemImage)
                                .font(.system(size: 15, weight: .black))
                                .foregroundStyle(Color(red: 1.0, green: 0.88, blue: 0.45))
                        }
                        .frame(width: 38, height: 38)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(mode.title)
                                .font(.system(size: 15, weight: .black, design: .rounded))
                                .italic()
                                .foregroundStyle(.white)
                            Text(mode.subtitle)
                                .font(.system(size: 9, weight: .heavy, design: .rounded))
                                .foregroundStyle(.white.opacity(0.65))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                        Button {
                            controller.startMode(mode)
                        } label: {
                            Text("START")
                                .font(.system(size: 12, weight: .black, design: .rounded))
                                .tracking(1.4)
                                .foregroundStyle(.black)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 8)
                                .background(
                                    Capsule().fill(LinearGradient(
                                        colors: [Color(red: 1.0, green: 0.88, blue: 0.38), Color(red: 1.0, green: 0.5, blue: 0.15)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    ))
                                )
                                .shadow(color: Color.orange.opacity(0.5), radius: 8)
                        }
                        .buttonStyle(.plain)
                    }
                    if mode == .tower || mode == .dungeon || mode == .duel {
                        Text(modeDetail(mode))
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundStyle(Color(red: 1.0, green: 0.85, blue: 0.4))
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 14).fill(Color.black.opacity(0.55)))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.15), lineWidth: 1))
            }

            Text("Duels of Fate is an offline arena duel against an AI rival master. Ping is a display estimate.")
                .font(.system(size: 9, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.55))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 4)
        }
    }

    private func modeDetail(_ mode: GameMode) -> String {
        switch mode {
        case .tower: return "CURRENT FLOOR: \(controller.profile.towerFloor)"
        case .dungeon: return "CURRENT DEPTH: \(controller.profile.dungeonFloor)"
        case .duel: return "RANK: S · REWARD: 5 DISK PTS"
        default: return ""
        }
    }
}

// MARK: - Team select

struct TeamSelectView: View {
    @ObservedObject var controller: GameController
    @State private var selection: [Int] = []

    var body: some View {
        MenuScaffold(title: "TEAM SELECT", subtitle: "PICK 3 STAND MASTERS · ORDER = SWAP ORDER", controller: controller) {
            ForEach(controller.roster) { unit in
                let order = selection.firstIndex(of: unit.id)
                let isSelected = order != nil
                HStack(alignment: .top, spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10)
                            .fill(LinearGradient(
                                colors: [Color(uiColor: unit.bodyColor), Color(uiColor: unit.coatColor)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ))
                        RoundedRectangle(cornerRadius: 10).stroke(Color(uiColor: unit.auraColor), lineWidth: isSelected ? 2.5 : 1)
                        Circle()
                            .fill(Color(uiColor: unit.auraColor).opacity(0.85))
                            .frame(width: 30, height: 30)
                            .blur(radius: 6)
                        Image(systemName: "figure.stand")
                            .font(.system(size: 22, weight: .black))
                            .foregroundStyle(.white.opacity(0.92))
                        if let order = order {
                            Text("\(order + 1)")
                                .font(.system(size: 12, weight: .black, design: .rounded))
                                .foregroundStyle(.black)
                                .frame(width: 22, height: 22)
                                .background(Circle().fill(Color(red: 1.0, green: 0.88, blue: 0.4)))
                                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                                .padding(4)
                        }
                    }
                    .frame(width: 62, height: 74)

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 5) {
                            Text(unit.name)
                                .font(.system(size: 14, weight: .black, design: .rounded))
                                .foregroundStyle(.white)
                            Text("LV.\(controller.profile.level)")
                                .font(.system(size: 8, weight: .black, design: .rounded))
                                .foregroundStyle(Color(red: 1.0, green: 0.85, blue: 0.4))
                        }
                        Text(unit.standName)
                            .font(.system(size: 10, weight: .heavy, design: .rounded))
                            .foregroundStyle(Color(uiColor: unit.auraColor))
                        Text("\(unit.trait.title) — \(unit.trait.summary)")
                            .font(.system(size: 9, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.75))
                            .fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 8) {
                            statPill("HP", Int(unit.maxHP))
                            statPill("ORA", Int(unit.oraDamage * 10))
                            statPill("SPD", Int(unit.moveSpeed * 10))
                            statPill("RUSH", Int(unit.skillDamage))
                        }
                        .padding(.top, 2)
                        Text("SKILL: \(unit.skillName) · ULT: \(unit.ultimateName)\(unit.freezesTime ? " · FREEZES TIME" : "")")
                            .font(.system(size: 8, weight: .black, design: .rounded))
                            .foregroundStyle(Color(red: 1.0, green: 0.85, blue: 0.4))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 14).fill(Color.black.opacity(isSelected ? 0.66 : 0.45)))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(isSelected ? Color(red: 1.0, green: 0.85, blue: 0.4) : Color.white.opacity(0.12), lineWidth: isSelected ? 2 : 1))
                .contentShape(Rectangle())
                .onTapGesture {
                    toggle(unit.id)
                }
            }

            Button {
                controller.setTeam(selection)
                controller.goTo(.menu)
            } label: {
                Text("SAVE TEAM")
                    .font(.system(size: 15, weight: .black, design: .rounded))
                    .tracking(2)
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
                    .background(
                        RoundedRectangle(cornerRadius: 14).fill(LinearGradient(
                            colors: [Color(red: 1.0, green: 0.88, blue: 0.38), Color(red: 1.0, green: 0.5, blue: 0.15)],
                            startPoint: .top,
                            endPoint: .bottom
                        ))
                    )
            }
            .buttonStyle(.plain)
            .disabled(selection.count != CombatRules.maxTeamSize)
            .opacity(selection.count == CombatRules.maxTeamSize ? 1 : 0.45)
        }
        .onAppear {
            selection = controller.teamIndices
        }
    }

    private func statPill(_ label: String, _ value: Int) -> some View {
        Text("\(label) \(value)")
            .font(.system(size: 8, weight: .black, design: .monospaced))
            .foregroundStyle(.white.opacity(0.9))
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(Capsule().fill(Color.white.opacity(0.1)))
    }

    private func toggle(_ id: Int) {
        if let existing = selection.firstIndex(of: id) {
            if selection.count > 1 {
                selection.remove(at: existing)
            }
        } else if selection.count < CombatRules.maxTeamSize {
            selection.append(id)
        }
    }
}

// MARK: - Stand Disk (skill tree)

struct DiskView: View {
    @ObservedObject var controller: GameController

    var body: some View {
        MenuScaffold(title: "STAND DISK", subtitle: "SPEND DISK POINTS ON MEMORY NODES", controller: controller) {
            HStack(spacing: 8) {
                Image(systemName: "opticaldisc.fill")
                    .font(.system(size: 16, weight: .black))
                    .foregroundStyle(Color(red: 0.75, green: 0.65, blue: 1.0))
                Text("DISK POINTS: \(controller.profile.diskPoints)")
                    .font(.system(size: 13, weight: .black, design: .monospaced))
                    .foregroundStyle(.white)
                Spacer(minLength: 0)
                Text("WIN STAGES TO EARN MORE")
                    .font(.system(size: 8, weight: .black, design: .rounded))
                    .tracking(1.0)
                    .foregroundStyle(.white.opacity(0.55))
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.black.opacity(0.55)))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.15), lineWidth: 1))

            ForEach(StandDiskCatalog.nodes) { node in
                let rank = controller.diskRank(node.id)
                let maxed = rank >= node.maxRank
                let cost = maxed ? 0 : StandDiskCatalog.cost(currentRank: rank)
                let affordable = !maxed && controller.profile.diskPoints >= cost
                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 8) {
                        ZStack {
                            Circle().fill(Color.black.opacity(0.6))
                            Circle().stroke(affordable ? Color(red: 1.0, green: 0.85, blue: 0.4) : Color.white.opacity(0.2), lineWidth: 1.5)
                            Image(systemName: node.systemImage)
                                .font(.system(size: 13, weight: .black))
                                .foregroundStyle(affordable ? Color(red: 1.0, green: 0.88, blue: 0.45) : Color.white.opacity(0.5))
                        }
                        .frame(width: 34, height: 34)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(node.title)
                                .font(.system(size: 13, weight: .black, design: .rounded))
                                .foregroundStyle(.white)
                            Text(node.summary)
                                .font(.system(size: 9, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white.opacity(0.7))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                        Button {
                            controller.buyDiskNode(node)
                        } label: {
                            Text(maxed ? "MAX" : "UP \(cost) PT")
                                .font(.system(size: 10, weight: .black, design: .rounded))
                                .tracking(0.8)
                                .foregroundStyle(affordable ? .black : .white.opacity(0.5))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(
                                    Capsule().fill(affordable
                                                   ? LinearGradient(colors: [Color(red: 1.0, green: 0.88, blue: 0.38), Color(red: 1.0, green: 0.5, blue: 0.15)], startPoint: .top, endPoint: .bottom)
                                                   : LinearGradient(colors: [Color.white.opacity(0.12), Color.white.opacity(0.08)], startPoint: .top, endPoint: .bottom))
                                )
                                .overlay(Capsule().stroke(Color.white.opacity(0.25), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .disabled(!affordable)
                    }
                    HStack(spacing: 4) {
                        ForEach(0..<node.maxRank, id: \.self) { i in
                            RoundedRectangle(cornerRadius: 2)
                                .fill(i < rank ? Color(red: 1.0, green: 0.8, blue: 0.35) : Color.white.opacity(0.14))
                                .frame(height: 6)
                        }
                    }
                }
                .padding(11)
                .background(RoundedRectangle(cornerRadius: 14).fill(Color.black.opacity(0.52)))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(maxed ? Color(red: 1.0, green: 0.85, blue: 0.4).opacity(0.65) : Color.white.opacity(0.13), lineWidth: 1))
            }
        }
    }
}

// MARK: - Settings

struct SettingsView: View {
    @ObservedObject var controller: GameController

    var body: some View {
        MenuScaffold(
            title: "SETTINGS",
            subtitle: "CONTROLS · HAPTICS · PERFORMANCE",
            controller: controller,
            backAction: { controller.closeSettings() }
        ) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("TOUCH SENSITIVITY", systemImage: "hand.draw.fill")
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                    Spacer(minLength: 0)
                    Text(String(format: "%.2fx", controller.profile.settings.sensitivity))
                        .font(.system(size: 12, weight: .black, design: .monospaced))
                        .foregroundStyle(Color(red: 1.0, green: 0.85, blue: 0.4))
                }
                Slider(
                    value: Binding(
                        get: { controller.profile.settings.sensitivity },
                        set: { controller.setSensitivity($0) }
                    ),
                    in: 0.4...2.0
                )
                .tint(Color(red: 1.0, green: 0.65, blue: 0.2))
                Text("Scales the joystick travel distance. 1.00x = default.")
                    .font(.system(size: 9, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.55))
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 14).fill(Color.black.opacity(0.52)))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.13), lineWidth: 1))

            VStack(spacing: 10) {
                Toggle(isOn: Binding(
                    get: { controller.profile.settings.haptics },
                    set: { controller.setHaptics($0) }
                )) {
                    Label("HAPTIC FEEDBACK", systemImage: "iphone.radiowaves.left.and.right")
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                }
                .tint(Color(red: 1.0, green: 0.6, blue: 0.2))

                Divider().background(Color.white.opacity(0.18))

                Toggle(isOn: Binding(
                    get: { controller.profile.settings.showFPS },
                    set: { controller.setShowFPS($0) }
                )) {
                    Label("SHOW FPS COUNTER", systemImage: "speedometer")
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                }
                .tint(Color(red: 1.0, green: 0.6, blue: 0.2))
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 14).fill(Color.black.opacity(0.52)))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.13), lineWidth: 1))

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: "gamecontroller.fill")
                        .font(.system(size: 13, weight: .black))
                        .foregroundStyle(controller.gamepadConnected ? Color(red: 0.45, green: 1.0, blue: 0.6) : Color.white.opacity(0.5))
                    Text(controller.gamepadConnected ? "GAMEPAD CONNECTED" : "GAMEPAD: SEARCHING")
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .foregroundStyle(controller.gamepadConnected ? Color(red: 0.45, green: 1.0, blue: 0.6) : .white.opacity(0.75))
                    Spacer(minLength: 0)
                    Text("MFi / XBOX / PS")
                        .font(.system(size: 8, weight: .black, design: .rounded))
                        .foregroundStyle(.white.opacity(0.5))
                }
                Text("Left stick: move · A: ORA (hold = barrage) · B: dodge · X: Stand toggle · Y: Stand Rush · LB: Time Stop · RT: Ultimate · Menu: pause")
                    .font(.system(size: 9, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.7))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 14).fill(Color.black.opacity(0.52)))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.13), lineWidth: 1))

            VStack(alignment: .leading, spacing: 5) {
                Text("TOUCH CONTROLS")
                    .font(.system(size: 11, weight: .black, design: .rounded))
                    .tracking(1.2)
                    .foregroundStyle(Color(red: 1.0, green: 0.85, blue: 0.4))
                settingLine("STAR JOYSTICK", "Move. Auto lock-on faces the boss.")
                settingLine("ORA", "Hold in Stand Mode = barrage. Tap in User Mode = Ripple strike.")
                settingLine("STAND SWITCH", "Top-left switch or STAND button. During a boss wind-up it becomes PARRY.")
                settingLine("CLASH", "PARRY in the last 0.42 s of a wind-up. Mash during a rush QTE.")
                settingLine("RUSH / TIME / ULT", "Stand Rush (Stand on), Time Stop (60 SP), Ultimate (100 SP, fires Stand Synergy).")
                settingLine("DODGE / SWAP", "Dodge has brief i-frames. Swap triggers a Tag Assist strike.")
                settingLine("PERFORMANCE", "Targets 60 FPS, 120 FPS on ProMotion displays.")
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14).fill(Color.black.opacity(0.52)))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.13), lineWidth: 1))
        }
    }

    private func settingLine(_ title: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(title)
                .font(.system(size: 8, weight: .black, design: .rounded))
                .foregroundStyle(Color(red: 1.0, green: 0.85, blue: 0.4))
                .frame(width: 94, alignment: .leading)
            Text(text)
                .font(.system(size: 9, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.82))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
