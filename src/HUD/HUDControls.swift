import SwiftUI

// MARK: - Stat bar

struct StatBar: View {
    let fraction: Double
    let colors: [Color]
    var height: CGFloat = 12
    var segments: Int = 0

    var body: some View {
        GeometryReader { proxy in
            let clamped = CGFloat(max(0.0, min(1.0, fraction)))
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: height / 2)
                    .fill(Color.white.opacity(0.10))
                RoundedRectangle(cornerRadius: height / 2)
                    .fill(LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(clamped > 0 ? height : 0, proxy.size.width * clamped))
                if segments > 1 {
                    HStack(spacing: 0) {
                        ForEach(0..<(segments - 1), id: \.self) { _ in
                            Spacer()
                            Rectangle()
                                .fill(Color.black.opacity(0.55))
                                .frame(width: 2, height: height)
                        }
                        Spacer()
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: height / 2))
            .overlay(RoundedRectangle(cornerRadius: height / 2).stroke(Color.white.opacity(0.25), lineWidth: 1))
        }
        .frame(height: height)
    }
}

// MARK: - JoJo star motif

struct StarShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let outer = min(rect.width, rect.height) / 2
        let inner = outer * 0.42
        for i in 0..<10 {
            let angle = -CGFloat.pi / 2 + CGFloat(i) * .pi / 5
            let radius = i % 2 == 0 ? outer : inner
            let point = CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
            if i == 0 {
                path.move(to: point)
            } else {
                path.addLine(to: point)
            }
        }
        path.closeSubpath()
        return path
    }
}

// MARK: - Status chip

extension StatusKind {
    var tint: Color {
        switch self {
        case .poison: return Color(red: 0.78, green: 0.42, blue: 1.0)
        case .burn: return Color(red: 1.0, green: 0.52, blue: 0.2)
        case .emerald: return Color(red: 0.3, green: 0.95, blue: 0.6)
        case .weight: return Color(red: 0.5, green: 0.78, blue: 1.0)
        }
    }
}

struct StatusChip: View {
    let status: StatusEffect

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: status.kind.systemImage)
                .font(.system(size: 8, weight: .black))
            Text("\(status.kind.title) \(String(format: "%.0fs", status.remaining))")
                .font(.system(size: 8, weight: .black, design: .rounded))
                .monospacedDigit()
        }
        .foregroundStyle(status.kind.tint)
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(Capsule().fill(Color.black.opacity(0.6)))
        .overlay(Capsule().stroke(status.kind.tint.opacity(0.7), lineWidth: 1))
    }
}

// MARK: - STAND toggle (top bar switch, also parry hint)

struct StandToggleButton: View {
    @ObservedObject var controller: GameController

    var body: some View {
        Button {
            controller.tapStand()
        } label: {
            HStack(spacing: 6) {
                VStack(alignment: .trailing, spacing: 0) {
                    Text(controller.parryWindowOpen ? "PARRY NOW" : "STAND")
                        .font(.system(size: 8, weight: .black, design: .rounded))
                        .tracking(1.0)
                    Text(controller.standOn ? "ON" : "OFF")
                        .font(.system(size: 16, weight: .black, design: .rounded))
                        .italic()
                }
                ZStack {
                    Capsule()
                        .fill(controller.standOn
                              ? LinearGradient(colors: [Color(red: 1.0, green: 0.9, blue: 0.45), Color(red: 1.0, green: 0.55, blue: 0.15)], startPoint: .top, endPoint: .bottom)
                              : LinearGradient(colors: [Color.white.opacity(0.2), Color.white.opacity(0.08)], startPoint: .top, endPoint: .bottom))
                    Circle()
                        .fill(controller.standOn ? Color.black.opacity(0.85) : Color.white.opacity(0.8))
                        .frame(width: 16, height: 16)
                        .offset(x: controller.standOn ? 7 : -7)
                }
                .frame(width: 38, height: 22)
            }
            .foregroundStyle(controller.standOn ? Color(red: 1.0, green: 0.88, blue: 0.4) : Color.white.opacity(0.85))
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.black.opacity(0.6)))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(controller.parryWindowOpen ? Color.white : Color.white.opacity(0.22), lineWidth: controller.parryWindowOpen ? 2.5 : 1)
            )
            .shadow(color: controller.parryWindowOpen ? Color(red: 1.0, green: 0.85, blue: 0.3).opacity(0.95) : Color.clear, radius: 12)
            .scaleEffect(controller.parryWindowOpen ? 1.06 : 1.0)
        }
        .buttonStyle(.plain)
        .animation(.easeOut(duration: 0.12), value: controller.parryWindowOpen)
        .animation(.easeOut(duration: 0.15), value: controller.standOn)
    }
}

// MARK: - Combo counter

struct ComboCounter: View {
    let combo: Int
    let progress: Double
    let oraCry: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text("\(combo)")
                    .font(.system(size: 34, weight: .black, design: .rounded))
                    .italic()
                    .foregroundStyle(LinearGradient(colors: [Color(red: 1.0, green: 0.95, blue: 0.4), Color(red: 1.0, green: 0.45, blue: 0.15), Color(red: 1.0, green: 0.2, blue: 0.4)], startPoint: .top, endPoint: .bottom))
                    .shadow(color: .black, radius: 0, x: 2, y: 2)
                VStack(alignment: .leading, spacing: 0) {
                    Text("COMBO!")
                        .font(.system(size: 13, weight: .black, design: .rounded))
                        .italic()
                        .foregroundStyle(.white)
                    Text(oraCry)
                        .font(.system(size: 9, weight: .black, design: .rounded))
                        .italic()
                        .foregroundStyle(Color(red: 1.0, green: 0.85, blue: 0.35))
                        .lineLimit(1)
                }
                .shadow(color: .black, radius: 0, x: 1.5, y: 1.5)
            }
            StatBar(fraction: progress, colors: [Color(red: 1.0, green: 0.9, blue: 0.4), Color(red: 1.0, green: 0.35, blue: 0.3)], height: 4)
                .frame(width: 118)
        }
        .padding(.leading, 2)
        .animation(.easeOut(duration: 0.1), value: combo)
    }
}

// MARK: - Joystick with star motif

struct JoystickView: View {
    let sensitivity: Double
    var onChange: (SIMD2<Float>) -> Void

    @State private var knobOffset: CGSize = .zero
    @State private var isDragging = false

    private let size: CGFloat = 106
    private let knobSize: CGFloat = 46

    var body: some View {
        let maxRadius: CGFloat = (size - knobSize) / 2
        ZStack {
            Circle()
                .fill(RadialGradient(
                    colors: [Color(red: 0.25, green: 0.18, blue: 0.5).opacity(0.55), Color.black.opacity(0.6)],
                    center: .center,
                    startRadius: 4,
                    endRadius: size / 2
                ))
            Circle()
                .stroke(Color.white.opacity(isDragging ? 0.6 : 0.28), lineWidth: 2)
            Circle()
                .stroke(Color(red: 1.0, green: 0.85, blue: 0.4).opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                .padding(15)
            Circle()
                .fill(LinearGradient(
                    colors: [Color(red: 0.85, green: 0.68, blue: 1.0), Color(red: 0.42, green: 0.28, blue: 0.95)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))
                .frame(width: knobSize, height: knobSize)
                .overlay(StarShape().fill(Color(red: 1.0, green: 0.88, blue: 0.4)).frame(width: 24, height: 24))
                .overlay(Circle().stroke(Color.white.opacity(0.7), lineWidth: 1.5))
                .shadow(color: Color.purple.opacity(0.7), radius: 10)
                .offset(knobOffset)
        }
        .frame(width: size, height: size)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    isDragging = true
                    let dx = value.translation.width
                    let dy = value.translation.height
                    let distance = sqrt(dx * dx + dy * dy)
                    let clamped = distance > maxRadius && distance > 0 ? maxRadius / distance : 1
                    let ox = dx * clamped
                    let oy = dy * clamped
                    knobOffset = CGSize(width: ox, height: oy)
                    let gain = Float(sensitivity)
                    onChange(SIMD2<Float>(Float(ox / maxRadius) * gain, Float(oy / maxRadius) * gain))
                }
                .onEnded { _ in
                    isDragging = false
                    knobOffset = .zero
                    onChange(.zero)
                }
        )
    }
}

// MARK: - Squad swap portraits

struct SquadSwapBar: View {
    @ObservedObject var controller: GameController

    var body: some View {
        let team = controller.teamUnits
        HStack(spacing: 7) {
            ForEach(Array(team.enumerated()), id: \.offset) { slot, unit in
                let hp = controller.unitHP.indices.contains(slot) ? controller.unitHP[slot] : 0
                let maxHP = controller.unitMaxHP.indices.contains(slot) ? max(1, controller.unitMaxHP[slot]) : 1
                let fraction = max(0, min(1, hp / maxHP))
                let isActive = slot == controller.activeSlot
                let isAlive = hp > 0
                Button {
                    controller.swapSlot(slot)
                } label: {
                    ZStack {
                        Circle().fill(Color.black.opacity(0.68))
                        Circle()
                            .stroke(Color(uiColor: unit.auraColor).opacity(isAlive ? (isActive ? 1.0 : 0.55) : 0.2), lineWidth: isActive ? 2.5 : 1.2)
                        VStack(spacing: 0) {
                            Text(String(unit.name.prefix(1)))
                                .font(.system(size: 15, weight: .black, design: .rounded))
                                .foregroundStyle(isAlive ? Color.white : Color.white.opacity(0.3))
                            if isActive {
                                Text(cellCaption)
                                    .font(.system(size: 6.5, weight: .black, design: .rounded))
                                    .foregroundStyle(Color(red: 1.0, green: 0.85, blue: 0.4))
                            }
                        }
                        Circle()
                            .trim(from: 0, to: CGFloat(fraction))
                            .stroke(isAlive ? Color(red: 0.4, green: 1.0, blue: 0.55) : Color.gray.opacity(0.4), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .padding(2.5)
                    }
                    .frame(width: 42, height: 42)
                    .background(
                        Circle()
                            .fill(Color(uiColor: unit.auraColor).opacity(isActive ? 0.26 : 0))
                            .frame(width: 50, height: 50)
                    )
                    .scaleEffect(isActive ? 1.06 : 1.0)
                }
                .buttonStyle(.plain)
                .disabled(!isAlive || isActive)
            }
        }
    }

    private var cellCaption: String {
        if controller.swapCooldownLeft > 0 { return "WAIT" }
        return "TAG"
    }
}

// MARK: - ORA barrage (hold) / Ripple strike (tap) / Clash mash

struct OraButton: View {
    @ObservedObject var controller: GameController

    var body: some View {
        let enabled = controller.phase == .fighting && controller.ultimateLeft <= 0
        let pressed = controller.oraHeld && enabled
        let caption: String = {
            if controller.clashActive { return "MASH!" }
            return controller.standOn ? "HOLD" : "RIPPLE"
        }()
        ZStack {
            Circle()
                .fill(RadialGradient(
                    colors: [Color(red: 1.0, green: 0.62, blue: 0.22), Color(red: 0.85, green: 0.15, blue: 0.38)],
                    center: .topLeading,
                    startRadius: 4,
                    endRadius: 96
                ))
            Circle()
                .stroke(Color.white.opacity(pressed ? 0.95 : 0.35), lineWidth: pressed ? 4 : 2)
            VStack(spacing: 0) {
                Text("ORA")
                    .font(.system(size: 27, weight: .black, design: .rounded))
                    .italic()
                Text(caption)
                    .font(.system(size: 8, weight: .heavy, design: .rounded))
                    .tracking(1.2)
            }
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.6), radius: 0, x: 1.5, y: 1.5)
        }
        .frame(width: 82, height: 82)
        .shadow(color: Color.orange.opacity(pressed ? 0.95 : 0.35), radius: pressed ? 18 : 8)
        .scaleEffect(pressed ? 0.93 : 1.0)
        .opacity(enabled ? 1 : 0.45)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if enabled { controller.oraPressed() }
                }
                .onEnded { _ in
                    controller.oraReleased()
                }
        )
        .animation(.easeOut(duration: 0.1), value: pressed)
        .animation(.easeOut(duration: 0.12), value: controller.clashActive)
        .animation(.easeOut(duration: 0.15), value: controller.standOn)
    }
}

// MARK: - Small skill button with cooldown ring

struct SkillButtonView: View {
    let title: String
    let caption: String
    let systemImage: String
    let size: CGFloat
    let ready: Bool
    let highlighted: Bool
    let progress: Double
    let colors: [Color]
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().fill(Color.black.opacity(0.72))
                Circle()
                    .fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .opacity(ready ? 1.0 : 0.32)
                Circle().stroke(Color.white.opacity(highlighted ? 1.0 : (ready ? 0.7 : 0.22)), lineWidth: highlighted ? 2.5 : 1.3)
                Circle()
                    .trim(from: 0, to: CGFloat(max(0.03, min(1, progress))))
                    .stroke(ready ? Color.white : Color.white.opacity(0.55), style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .padding(1)
                VStack(spacing: 0) {
                    Image(systemName: systemImage)
                        .font(.system(size: 12, weight: .black))
                    Text(title)
                        .font(.system(size: 7, weight: .black, design: .rounded))
                        .tracking(0.3)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                    Text(caption)
                        .font(.system(size: 6.8, weight: .heavy, design: .monospaced))
                        .opacity(0.92)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 3)
            }
            .frame(width: size, height: size)
            .shadow(color: highlighted ? Color.white.opacity(0.8) : (colors.first ?? Color.clear).opacity(ready ? 0.55 : 0.1), radius: highlighted ? 12 : (ready ? 7 : 2))
            .scaleEffect(highlighted ? 1.08 : 1.0)
        }
        .buttonStyle(.plain)
        .animation(.easeOut(duration: 0.12), value: highlighted)
    }
}

struct StandRushButton: View {
    @ObservedObject var controller: GameController

    var body: some View {
        let cooling = controller.skillCooldownLeft > 0
        SkillButtonView(
            title: "RUSH",
            caption: controller.clashActive ? "-" : (cooling ? "\(Int(ceil(controller.skillCooldownLeft)))" : (controller.standOn ? "READY" : "STAND")),
            systemImage: "bolt.fill",
            size: 44,
            ready: controller.canSkill,
            highlighted: controller.canSkill && controller.sp >= CombatRules.ultimateCost,
            progress: controller.skillFraction,
            colors: [Color(red: 0.62, green: 0.36, blue: 1.0), Color(red: 0.35, green: 0.2, blue: 0.85)],
            action: { controller.useStandRush() }
        )
    }
}

struct TimeStopButton: View {
    @ObservedObject var controller: GameController

    var body: some View {
        let active = controller.timeStopLeft > 0
        let cooldownLeft = controller.timeStopCooldownLeft
        let waiting = cooldownLeft > 0 && !active
        let total = CombatRules.timeStopDuration + CombatRules.timeStopCooldown
        let progress = waiting ? 1 - min(1, cooldownLeft / total) : 1
        let caption: String = {
            if active { return String(format: "%.1f", controller.timeStopLeft) }
            if waiting { return "\(Int(ceil(cooldownLeft)))" }
            return "60SP"
        }()
        SkillButtonView(
            title: "TIME",
            caption: caption,
            systemImage: "hourglass",
            size: 44,
            ready: controller.canTimeStop || active,
            highlighted: active,
            progress: progress,
            colors: [Color(red: 0.35, green: 0.75, blue: 1.0), Color(red: 0.3, green: 0.25, blue: 0.95)],
            action: { controller.triggerTimeStop() }
        )
    }
}

struct HeavyClashButton: View {
    @ObservedObject var controller: GameController

    var body: some View {
        let parry = controller.parryWindowOpen
        SkillButtonView(
            title: "CLASH",
            caption: controller.clashActive ? "MASH!" : (parry ? "NOW!" : "PARRY"),
            systemImage: "hands.sparkles.fill",
            size: 44,
            ready: controller.canParry,
            highlighted: parry || controller.clashActive,
            progress: parry ? 1 : 0.4,
            colors: [Color(red: 1.0, green: 0.82, blue: 0.32), Color(red: 0.95, green: 0.42, blue: 0.2)],
            action: { controller.attemptClashInput() }
        )
    }
}

// MARK: - Bottom-center mini buttons

struct MiniButton: View {
    let title: String
    let caption: String
    let systemImage: String
    let size: CGFloat
    let enabled: Bool
    let active: Bool
    let progress: Double
    let colors: [Color]
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().fill(Color.black.opacity(0.7))
                Circle()
                    .fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .opacity(enabled ? 1.0 : 0.28)
                Circle().stroke(Color.white.opacity(active ? 0.95 : 0.3), lineWidth: active ? 2.2 : 1.2)
                if progress < 0.999 {
                    Circle()
                        .trim(from: 0, to: CGFloat(max(0.03, progress)))
                        .stroke(Color.white.opacity(0.6), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .padding(1)
                }
                VStack(spacing: 0) {
                    Image(systemName: systemImage).font(.system(size: 12, weight: .black))
                    Text(title).font(.system(size: 7, weight: .black, design: .rounded)).tracking(0.2)
                    Text(caption).font(.system(size: 6.5, weight: .heavy, design: .monospaced)).opacity(0.9).lineLimit(1).minimumScaleFactor(0.5)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 2)
            }
            .frame(width: size, height: size)
            .opacity(enabled ? 1 : 0.55)
            .shadow(color: (colors.first ?? .clear).opacity(active ? 0.8 : 0.25), radius: active ? 10 : 4)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Ultimate

struct UltimateButton: View {
    @ObservedObject var controller: GameController
    @State private var pulse = false

    var body: some View {
        let ready = controller.canUltimate
        Button {
            controller.triggerUltimate()
        } label: {
            ZStack {
                if ready {
                    Capsule()
                        .fill(Color.orange.opacity(0.5))
                        .frame(width: 168, height: 50)
                        .blur(radius: 10)
                        .scaleEffect(pulse ? 1.08 : 0.94)
                }
                VStack(spacing: 0) {
                    HStack(spacing: 4) {
                        Image(systemName: "flame.fill").font(.system(size: 10, weight: .black))
                        Text("ULTIMATE").font(.system(size: 11, weight: .black, design: .rounded)).tracking(1.1)
                    }
                    Text(controller.activeUnit.ultimateName)
                        .font(.system(size: 7.5, weight: .heavy, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                }
                .foregroundStyle(ready ? Color.black : Color.white.opacity(0.85))
                .frame(width: 156, height: 40)
                .background(
                    Capsule().fill(LinearGradient(
                        colors: ready
                            ? [Color(red: 1.0, green: 0.93, blue: 0.48), Color(red: 1.0, green: 0.45, blue: 0.2)]
                            : [Color.black.opacity(0.68), Color(red: 0.2, green: 0.08, blue: 0.28).opacity(0.68)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ))
                )
                .overlay(Capsule().stroke(ready ? Color.white : Color.white.opacity(0.22), lineWidth: ready ? 2 : 1))
            }
            .frame(width: 162, height: 46)
        }
        .buttonStyle(.plain)
        .disabled(!ready)
        .opacity(controller.phase == .fighting ? 1 : 0.4)
        .onAppear {
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
        .animation(.easeOut(duration: 0.15), value: ready)
    }
}

// MARK: - Manga SFX callouts

struct MangaCalloutView: View {
    let callout: SFXCallout

    var body: some View {
        let size: CGFloat = callout.isLarge ? 46 : 28
        let rotation: Double = callout.isLarge ? -6 : Double(callout.seed % 17) - 8
        Text(callout.text)
            .font(.system(size: size, weight: .black, design: .rounded))
            .italic()
            .foregroundStyle(LinearGradient(colors: callout.style.gradientColors, startPoint: .top, endPoint: .bottom))
            .shadow(color: .black, radius: 0, x: 3, y: 3)
            .shadow(color: .black, radius: 0, x: -2, y: -2)
            .shadow(color: .black, radius: 3, x: 0, y: 2)
            .lineLimit(1)
            .minimumScaleFactor(0.45)
            .frame(maxWidth: 340)
            .rotationEffect(.degrees(rotation))
    }
}

struct CalloutLayer: View {
    let callouts: [SFXCallout]

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                ForEach(callouts) { callout in
                    MangaCalloutView(callout: callout)
                        .position(
                            x: proxy.size.width * callout.xFraction,
                            y: proxy.size.height * callout.yFraction
                        )
                        .transition(.asymmetric(
                            insertion: .scale(scale: 1.7).combined(with: .opacity),
                            removal: .opacity.combined(with: .scale(scale: 1.15))
                        ))
                }
            }
            .animation(.easeOut(duration: 0.14), value: callouts)
        }
    }
}

// MARK: - Ink hatching overlay

struct HatchOverlay: View {
    var opacity: Double = 0.10

    var body: some View {
        Canvas { context, size in
            var x: CGFloat = -size.height
            while x < size.width {
                var path = Path()
                path.move(to: CGPoint(x: x, y: size.height))
                path.addLine(to: CGPoint(x: x + size.height, y: 0))
                context.stroke(path, with: .color(Color.black.opacity(opacity)), lineWidth: 1.1)
                x += 9
            }
        }
    }
}

// MARK: - Time stop tint (negative screen + scanlines)

struct TimeStopTint: View {
    let remaining: Double
    let total: Double

    var body: some View {
        ZStack {
            Color(red: 0.25, green: 0.35, blue: 1.0).opacity(0.10).blendMode(.plusLighter)
            Canvas { context, size in
                var y: CGFloat = 0
                while y < size.height {
                    context.fill(
                        Path(CGRect(x: 0, y: y, width: size.width, height: 1)),
                        with: .color(Color.black.opacity(0.16))
                    )
                    y += 4
                }
            }
            RadialGradient(
                colors: [Color.clear, Color(red: 0.05, green: 0.1, blue: 0.45).opacity(0.55)],
                center: .center,
                startRadius: 90,
                endRadius: 440
            )
            VStack(spacing: 6) {
                Spacer()
                HStack(spacing: 8) {
                    Image(systemName: "hourglass")
                    Text("TIME STOP")
                        .font(.system(size: 18, weight: .black, design: .rounded))
                        .tracking(3)
                    Text(String(format: "%.1fs", remaining))
                        .font(.system(size: 18, weight: .black, design: .monospaced))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .padding(.vertical, 8)
                .background(Capsule().fill(Color(red: 0.1, green: 0.15, blue: 0.5).opacity(0.85)))
                .overlay(Capsule().stroke(Color.cyan.opacity(0.85), lineWidth: 1.5))
                StatBar(
                    fraction: total > 0 ? remaining / total : 0,
                    colors: [Color.cyan, Color(red: 0.5, green: 0.55, blue: 1.0)],
                    height: 4
                )
                .frame(width: 180)
                .padding(.bottom, 186)
            }
        }
    }
}

// MARK: - Banner

struct BannerView: View {
    let title: String
    let subtitle: String?

    var body: some View {
        VStack(spacing: 2) {
            Text(title)
                .font(.system(size: 38, weight: .black, design: .rounded))
                .italic()
                .foregroundStyle(.white)
                .shadow(color: .black, radius: 0, x: 3, y: 3)
                .shadow(color: Color.purple.opacity(0.85), radius: 10)
            if let subtitle = subtitle {
                Text(subtitle)
                    .font(.system(size: 11, weight: .heavy, design: .rounded))
                    .tracking(1.6)
                    .foregroundStyle(Color.yellow)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 11)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(LinearGradient(
                    colors: [Color.black.opacity(0.78), Color(red: 0.3, green: 0.05, blue: 0.4).opacity(0.78)],
                    startPoint: .leading,
                    endPoint: .trailing
                ))
        )
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.2), lineWidth: 1))
        .rotationEffect(.degrees(-3))
    }
}

// MARK: - Dialogue subtitle box

struct DialogueBox: View {
    let line: DialogueLine

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(line.speaker):")
                .font(.system(size: 12, weight: .black, design: .rounded))
                .tracking(1.0)
                .foregroundStyle(Color(red: 1.0, green: 0.85, blue: 0.35))
            Text("\u{201C}\(line.text)\u{201D}")
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.leading)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .frame(maxWidth: 340, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.74)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.white.opacity(0.18), lineWidth: 1))
    }
}
