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
                    .frame(maxWidth: 760)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 24)
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }
}

// MARK: - Shared menu buttons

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
            .frame(height: subtitle == nil ? 44 : 56)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(LinearGradient(
                        colors: [Color(red: 1.0, green: 0.9, blue: 0.42), Color(red: 1.0, green: 0.52, blue: 0.16)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ))
            )
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.45), lineWidth: 1))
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
            .frame(height: 60)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.1)))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.22), lineWidth: 1))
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
                            .font(.system(size: 62, weight: .black, design: .rounded))
                            .italic()
                            .foregroundStyle(LinearGradient(
                                colors: [Color(red: 1.0, green: 0.95, blue: 0.45), Color(red: 1.0, green: 0.55, blue: 0.15)],
                                startPoint: .top,
                                endPoint: .bottom
                            ))
                            .shadow(color: .black, radius: 0, x: 4, y: 4)
                        Text("BIZARRE DESTINY")
                            .font(.system(size: 27, weight: .black, design: .rounded))
                            .italic()
                            .tracking(1.5)
                            .foregroundStyle(LinearGradient(
                                colors: [Color(red: 0.85, green: 0.5, blue: 1.0), Color(red: 0.45, green: 0.25, blue: 0.95)],
                                startPoint: .top,
                                endPoint: .bottom
                            ))
                            .shadow(color: .black, radius: 0, x: 3, y: 3)
                    }
                    .padding(.top, 18)

                    Text("ARCADE FIGHTER · ALL-STAR BATTLE STYLE · LANDSCAPE")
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
                        .frame(width: 42, height: 42)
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
                            FightingBar(
                                fraction: controller.profile.xpFraction,
                                colors: [Color(red: 0.4, green: 0.9, blue: 1.0), Color(red: 0.6, green: 0.45, blue: 1.0)],
                                height: 6
                            )
                            Text("XP \(controller.profile.xp) / \(CombatRules.xpPerLevel)")
                                .font(.system(size: 8, weight: .bold, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.65))
                        }
                    }
                    .padding(11)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color.black.opacity(0.5)))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.14), lineWidth: 1))

                    // Active fighter strip
                    HStack(spacing: 6) {
                        Text("FIGHTER")
                            .font(.system(size: 9, weight: .black, design: .rounded))
                            .tracking(1.2)
                            .foregroundStyle(.white.opacity(0.6))
                        let idx = min(max(controller.profile.team.first ?? 0, 0), FighterCatalog.playable.count - 1)
                        let active = FighterCatalog.playable[idx]
                        Text(active.displayName)
                            .font(.system(size: 9, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(Color(uiColor: active.auraColor).opacity(0.35)))
                            .overlay(Capsule().stroke(Color(uiColor: active.auraColor), lineWidth: 1))
                        Text("· \(active.standName)")
                            .font(.system(size: 9, weight: .heavy, design: .rounded))
                            .foregroundStyle(Color(uiColor: active.auraColor))
                            .lineLimit(1)
                        Spacer(minLength: 0)
                    }

                    VStack(spacing: 9) {
                        MenuPrimaryButton(
                            title: "STORY CAMPAIGN",
                            subtitle: "PARTS 1-6 · ARCADE LADDER · BEST OF 3",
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
                        MenuPrimaryButton(
                            title: "TRAINING MODE",
                            subtitle: "PICK FIGHTER + DUMMY · FRAME DATA · INPUT HISTORY",
                            systemImage: "figure.martial.arts"
                        ) {
                            controller.goTo(.training)
                        }
                        HStack(spacing: 10) {
                            MenuSecondaryButton(title: "FIGHTER", systemImage: "person.fill") {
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
                    .padding(.top, 2)

                    VStack(spacing: 2) {
                        Text("NATIVE SCENEKIT + METAL · REAL GLB MODELS · HAPTICS · GAMEPAD")
                            .font(.system(size: 8, weight: .black, design: .rounded))
                            .tracking(1.2)
                            .foregroundStyle(.white.opacity(0.5))
                        Text("Fan-made tribute. All characters belong to their original creators.")
                            .font(.system(size: 7, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.4))
                    }
                    .padding(.top, 6)
                    .padding(.bottom, 14)
                }
                .padding(.horizontal, 18)
            }
        }
    }
}

// MARK: - Training setup

struct TrainingSetupView: View {
    @ObservedObject var controller: GameController

    private var dummyIDs: [String] {
        ["dio", "dio_over_heaven", "mirror"]
    }

    private var dummyTitle: (String) -> String {
        { id in
            if id == "mirror" { return "MIRROR MATCH" }
            return FighterCatalog.fighter(id: id)?.displayName ?? id
        }
    }

    var body: some View {
        MenuScaffold(title: "TRAINING MODE", subtitle: "PICK YOUR FIGHTER AND THE DUMMY", controller: controller) {
            Text("YOUR FIGHTER")
                .font(.system(size: 10, weight: .black, design: .rounded))
                .tracking(1.4)
                .foregroundStyle(Color(red: 1.0, green: 0.85, blue: 0.4))
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 8) {
                ForEach(FighterCatalog.playable) { def in
                    fighterCard(def: def, selected: controller.selectedPlayerID == def.id) {
                        controller.selectTrainingPlayer(def.id)
                    }
                }
            }

            Text("DUMMY / OPPONENT")
                .font(.system(size: 10, weight: .black, design: .rounded))
                .tracking(1.4)
                .foregroundStyle(Color(red: 1.0, green: 0.85, blue: 0.4))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 2)
            HStack(spacing: 8) {
                ForEach(dummyIDs, id: \.self) { id in
                    let selectedDef: FighterDef? = id == "mirror" ? FighterCatalog.fighter(id: controller.selectedPlayerID) : FighterCatalog.fighter(id: id)
                    dummyCard(id: id, def: selectedDef, selected: controller.selectedDummyID == id) {
                        controller.selectTrainingDummy(id)
                    }
                }
            }

            let pDef = FighterCatalog.fighter(id: controller.selectedPlayerID) ?? FighterCatalog.jotaro
            let dDef: FighterDef? = controller.selectedDummyID == "mirror" ? pDef : FighterCatalog.fighter(id: controller.selectedDummyID)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text("\(pDef.displayName)  vs  \(dDef?.displayName ?? "DUMMY")")
                        .font(.system(size: 12, weight: .black, design: .rounded))
                        .italic()
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Spacer(minLength: 0)
                }
                Text("Models: \(pDef.rigKey) + \(pDef.standKey ?? "procedural Stand")  vs  \(dDef?.rigKey ?? "boss") + \(dDef?.standKey ?? "procedural Stand")")
                    .font(.system(size: 8, weight: .black, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.65))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Text("In training: combo counter, hit damage, frame advantage, input history, dummy toggles and infinite resources.")
                    .font(.system(size: 9, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.75))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.black.opacity(0.5)))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.14), lineWidth: 1))

            Button {
                controller.startTrainingFromSelection()
            } label: {
                Text("START TRAINING")
                    .font(.system(size: 16, weight: .black, design: .rounded))
                    .italic()
                    .tracking(2)
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(
                        RoundedRectangle(cornerRadius: 12).fill(LinearGradient(
                            colors: [Color(red: 1.0, green: 0.9, blue: 0.4), Color(red: 1.0, green: 0.5, blue: 0.15)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ))
                    )
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.45), lineWidth: 1))
                    .shadow(color: Color.orange.opacity(0.4), radius: 10, y: 4)
            }
            .buttonStyle(.plain)
        }
    }

    private func fighterCard(def: FighterDef, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(LinearGradient(
                            colors: [Color(uiColor: def.bodyColor), Color(uiColor: def.coatColor)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ))
                    Circle()
                        .fill(Color(uiColor: def.auraColor).opacity(0.8))
                        .frame(width: 30, height: 30)
                        .blur(radius: 6)
                    Image(systemName: "figure.stand")
                        .font(.system(size: 22, weight: .black))
                        .foregroundStyle(.white.opacity(0.92))
                }
                .frame(height: 58)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(selected ? Color(red: 1.0, green: 0.9, blue: 0.45) : Color.white.opacity(0.15), lineWidth: selected ? 2.2 : 1))

                Text(def.displayName)
                    .font(.system(size: 9, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Text(def.standName)
                    .font(.system(size: 7.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(Color(uiColor: def.auraColor))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
            .padding(8)
            .frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.black.opacity(selected ? 0.68 : 0.45)))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(selected ? Color(red: 1.0, green: 0.9, blue: 0.45) : Color.white.opacity(0.12), lineWidth: selected ? 2 : 1))
        }
        .buttonStyle(.plain)
    }

    private func dummyCard(id: String, def: FighterDef?, selected: Bool, action: @escaping () -> Void) -> some View {
        let tint = def.map { Color(uiColor: $0.auraColor) } ?? Color(red: 0.8, green: 0.8, blue: 0.9)
        return Button(action: action) {
            VStack(spacing: 4) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(LinearGradient(
                            colors: [Color.black.opacity(0.6), tint.opacity(0.35)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ))
                    Image(systemName: id == "mirror" ? "arrow.triangle.2.circlepath" : "figure.stand")
                        .font(.system(size: 20, weight: .black))
                        .foregroundStyle(tint)
                }
                .frame(height: 58)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(selected ? Color(red: 1.0, green: 0.9, blue: 0.45) : Color.white.opacity(0.15), lineWidth: selected ? 2.2 : 1))

                Text(dummyTitle(id))
                    .font(.system(size: 9, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Text(id == "mirror" ? "SAME AS YOU" : (def?.standName ?? ""))
                    .font(.system(size: 7.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(tint)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
            .padding(8)
            .frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.black.opacity(selected ? 0.68 : 0.45)))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(selected ? Color(red: 1.0, green: 0.9, blue: 0.45) : Color.white.opacity(0.12), lineWidth: selected ? 2 : 1))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Story select

struct StorySelectView: View {
    @ObservedObject var controller: GameController

    var body: some View {
        MenuScaffold(title: "STORY CAMPAIGN", subtitle: "PARTS 1-6 · ARCADE LADDER · BEST OF 3", controller: controller) {
            ForEach(StageCatalog.storyStages) { stage in
                let cleared = controller.profile.clearedSet.contains(stage.id)
                VStack(alignment: .leading, spacing: 7) {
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
                        Text("BEST OF 3")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.7))
                    }
                    Text("QUEST: \(stage.quest)")
                        .font(.system(size: 9, weight: .heavy, design: .rounded))
                        .tracking(0.6)
                        .foregroundStyle(Color(red: 1.0, green: 0.85, blue: 0.4))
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
        MenuScaffold(title: "GAME MODES", subtitle: "BEYOND THE STORY · ALL BEST OF 3", controller: controller) {
            ForEach(modes) { mode in
                VStack(alignment: .leading, spacing: 6) {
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

            MenuPrimaryButton(
                title: "TRAINING MODE",
                subtitle: "PRACTICE COMBOS WITH FRAME DATA AND DUMMY TOGGLES",
                systemImage: "figure.martial.arts"
            ) {
                controller.goTo(.training)
            }

            Text("Duels of Fate is an offline arena duel against an AI rival master. Ping is a display estimate.")
                .font(.system(size: 9, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.55))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 2)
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

// MARK: - Fighter select

struct TeamSelectView: View {
    @ObservedObject var controller: GameController

    private var activeIndex: Int {
        min(max(controller.profile.team.first ?? 0, 0), FighterCatalog.playable.count - 1)
    }

    var body: some View {
        MenuScaffold(title: "FIGHTER SELECT", subtitle: "PICK YOUR ACTIVE FIGHTER FOR STORY AND MODES", controller: controller) {
            ForEach(Array(FighterCatalog.playable.enumerated()), id: \.offset) { index, unit in
                let selected = index == activeIndex
                HStack(alignment: .top, spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10)
                            .fill(LinearGradient(
                                colors: [Color(uiColor: unit.bodyColor), Color(uiColor: unit.coatColor)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ))
                        RoundedRectangle(cornerRadius: 10).stroke(Color(uiColor: unit.auraColor), lineWidth: selected ? 2.5 : 1)
                        Circle()
                            .fill(Color(uiColor: unit.auraColor).opacity(0.85))
                            .frame(width: 30, height: 30)
                            .blur(radius: 6)
                        Image(systemName: "figure.stand")
                            .font(.system(size: 22, weight: .black))
                            .foregroundStyle(.white.opacity(0.92))
                    }
                    .frame(width: 62, height: 74)

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 5) {
                            Text(unit.displayName)
                                .font(.system(size: 14, weight: .black, design: .rounded))
                                .foregroundStyle(.white)
                            if selected {
                                Text("ACTIVE")
                                    .font(.system(size: 8, weight: .black, design: .rounded))
                                    .foregroundStyle(.black)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(Color(red: 1.0, green: 0.88, blue: 0.4)))
                            }
                        }
                        Text(unit.standName)
                            .font(.system(size: 10, weight: .heavy, design: .rounded))
                            .foregroundStyle(Color(uiColor: unit.auraColor))
                        Text("HHA: \(unit.hhaName) · GHA: \(unit.ghaName)")
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .foregroundStyle(Color(red: 1.0, green: 0.85, blue: 0.4))
                            .fixedSize(horizontal: false, vertical: true)
                        Text("Cry: \(unit.oraCry) · Walk speed \(String(format: "%.1f", unit.walkSpeed)) · Power \(String(format: "%.2f", unit.power))")
                            .font(.system(size: 8, weight: .black, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.7))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                    Button {
                        controller.setActiveFighter(index)
                        controller.goTo(.menu)
                    } label: {
                        Text(selected ? "USE" : "SELECT")
                            .font(.system(size: 11, weight: .black, design: .rounded))
                            .tracking(1.2)
                            .foregroundStyle(.black)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(
                                Capsule().fill(LinearGradient(
                                    colors: [Color(red: 1.0, green: 0.88, blue: 0.38), Color(red: 1.0, green: 0.5, blue: 0.15)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ))
                            )
                    }
                    .buttonStyle(.plain)
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 14).fill(Color.black.opacity(selected ? 0.66 : 0.45)))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(selected ? Color(red: 1.0, green: 0.85, blue: 0.4) : Color.white.opacity(0.12), lineWidth: selected ? 2 : 1))
            }
        }
    }
}

// MARK: - Stand Disk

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
                Text("WIN MATCHES TO EARN MORE")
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
                Text("Left stick: move / sidestep · A: Light (hold = barrage) · B: Medium · X: Heavy · Y: Stand · LB: Dodge · RB: HHA · RT: GHA · LT: Flash Cancel · Menu: pause")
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
                settingLine("JOYSTICK", "Left/right walks. Up/down sidesteps in 3D depth. Hold back to guard.")
                settingLine("L / M / H", "Light, Medium, Heavy. Chain L-L-L then H for EASY BEAT, then HHA. Hold L for Stand Barrage.")
                settingLine("STAND", "Switches Stand ON (longer reach, stronger barrage) and USER mode (faster walk).")
                settingLine("DODGE", "Brief invulnerability. Perfect timing gives STYLISH EVADE and slows the attacker.")
                settingLine("HHA / GHA", "HHA costs 1 Heart Heat bar. GHA costs 2 bars. Both show a title card.")
                settingLine("FLASH", "Spend 1 bar during recovery to cancel recovery frames.")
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
                .frame(width: 82, alignment: .leading)
            Text(text)
                .font(.system(size: 9, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.82))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
