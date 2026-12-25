import SwiftUI

// MARK: - Design tokens (ink + antique gold, translucent so the fighters stay the centerpiece)

enum InkUI {
    static let gold = Color(red: 0.86, green: 0.70, blue: 0.40)
    static let goldBright = Color(red: 1.0, green: 0.89, blue: 0.58)
    static let ink = Color(red: 0.035, green: 0.032, blue: 0.055)
    static let inkSoft = Color(red: 0.085, green: 0.075, blue: 0.115)
    static let cream = Color(red: 0.965, green: 0.935, blue: 0.865)
    static let ember = Color(red: 1.0, green: 0.52, blue: 0.22)
}

/// Small Araki-style corner brackets for ink-framed panels and buttons.
struct ArakiCorners: View {
    var length: CGFloat = 7
    var color: Color = InkUI.gold.opacity(0.75)

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            Path { p in
                p.move(to: CGPoint(x: 0, y: length))
                p.addLine(to: CGPoint(x: 0, y: 0))
                p.addLine(to: CGPoint(x: length, y: 0))
                p.move(to: CGPoint(x: w - length, y: 0))
                p.addLine(to: CGPoint(x: w, y: 0))
                p.addLine(to: CGPoint(x: w, y: length))
                p.move(to: CGPoint(x: 0, y: h - length))
                p.addLine(to: CGPoint(x: 0, y: h))
                p.addLine(to: CGPoint(x: length, y: h))
                p.move(to: CGPoint(x: w - length, y: h))
                p.addLine(to: CGPoint(x: w, y: h))
                p.addLine(to: CGPoint(x: w, y: h - length))
            }
            .stroke(color, style: StrokeStyle(lineWidth: 1.2, lineCap: .square))
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Stat bar

struct StatBar: View {
    let fraction: Double
    let colors: [Color]
    var height: CGFloat = 10
    var segments: Int = 0

    var body: some View {
        GeometryReader { proxy in
            let clamped = CGFloat(max(0.0, min(1.0, fraction)))
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: height / 2)
                    .fill(Color.white.opacity(0.08))
                RoundedRectangle(cornerRadius: height / 2)
                    .fill(LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(clamped > 0 ? height : 0, proxy.size.width * clamped))
                if segments > 1 {
                    HStack(spacing: 0) {
                        ForEach(0..<(segments - 1), id: \.self) { _ in
                            Spacer()
                            Rectangle()
                                .fill(Color.black.opacity(0.55))
                                .frame(width: 1.5, height: height)
                        }
                        Spacer()
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: height / 2))
            .overlay(RoundedRectangle(cornerRadius: height / 2).stroke(InkUI.gold.opacity(0.45), lineWidth: 0.8))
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
                .font(.system(size: 8, weight: .bold, design: .rounded))
                .monospacedDigit()
        }
        .foregroundStyle(status.kind.tint)
        .padding(.horizontal, 6)
        .padding(.vertical, 2.5)
        .background(Capsule().fill(InkUI.ink.opacity(0.72)))
        .overlay(Capsule().stroke(status.kind.tint.opacity(0.65), lineWidth: 0.8))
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
                        .font(.system(size: 7.5, weight: .bold, design: .rounded))
                        .tracking(1.2)
                    Text(controller.standOn ? "ON" : "OFF")
                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                        .italic()
                }
                ZStack {
                    Capsule()
                        .fill(controller.standOn ? InkUI.gold.opacity(0.9) : Color.white.opacity(0.12))
                    Circle()
                        .fill(controller.standOn ? InkUI.ink : InkUI.cream.opacity(0.85))
                        .frame(width: 12, height: 12)
                        .offset(x: controller.standOn ? 6 : -6)
                }
                .frame(width: 30, height: 16)
            }
            .foregroundStyle(controller.standOn ? InkUI.goldBright : InkUI.cream.opacity(0.85))
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 7).fill(InkUI.ink.opacity(0.62)))
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(controller.parryWindowOpen ? InkUI.goldBright : InkUI.gold.opacity(0.4), lineWidth: controller.parryWindowOpen ? 1.8 : 0.8))
            .shadow(color: controller.parryWindowOpen ? InkUI.goldBright.opacity(0.7) : Color.clear, radius: 10)
            .scaleEffect(controller.parryWindowOpen ? 1.05 : 1.0)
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
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text("\(combo)")
                    .font(.system(size: 28, weight: .black, design: .rounded))
                    .italic()
                    .foregroundStyle(LinearGradient(colors: [InkUI.goldBright, InkUI.ember], startPoint: .top, endPoint: .bottom))
                    .shadow(color: .black, radius: 0, x: 2, y: 2)
                VStack(alignment: .leading, spacing: 0) {
                    Text("HITS")
                        .font(.system(size: 10, weight: .heavy, design: .rounded))
                        .italic()
                        .foregroundStyle(InkUI.cream)
                    Text(oraCry)
                        .font(.system(size: 8, weight: .bold, design: .rounded))
                        .italic()
                        .foregroundStyle(InkUI.gold)
                        .lineLimit(1)
                }
                .shadow(color: .black, radius: 1, x: 1, y: 1)
            }
            StatBar(fraction: progress, colors: [InkUI.goldBright, InkUI.ember], height: 2.5)
                .frame(width: 100)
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

    private let size: CGFloat = 96
    private let knobSize: CGFloat = 40

    var body: some View {
        let maxRadius: CGFloat = (size - knobSize) / 2
        ZStack {
            Circle()
                .fill(RadialGradient(
                    colors: [InkUI.inkSoft.opacity(0.62), InkUI.ink.opacity(0.7)],
                    center: .center,
                    startRadius: 4,
                    endRadius: size / 2
                ))
            Circle()
                .stroke(InkUI.gold.opacity(isDragging ? 0.85 : 0.42), lineWidth: 1.2)
            Circle()
                .stroke(InkUI.gold.opacity(0.22), style: StrokeStyle(lineWidth: 0.8, dash: [2, 4]))
                .padding(13)
            Circle()
                .fill(LinearGradient(
                    colors: [InkUI.inkSoft, InkUI.ink],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))
                .frame(width: knobSize, height: knobSize)
                .overlay(Circle().stroke(InkUI.gold.opacity(0.85), lineWidth: 1.2))
                .overlay(StarShape().fill(InkUI.goldBright.opacity(0.95)).frame(width: 18, height: 18))
                .shadow(color: Color.black.opacity(0.55), radius: 6, y: 2)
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

// MARK: - Squad swap portraits (kept clear of the action buttons)

struct SquadSwapBar: View {
    @ObservedObject var controller: GameController

    var body: some View {
        let team = controller.teamUnits
        HStack(spacing: 5) {
            ForEach(Array(team.enumerated()), id: \.offset) { slot, unit in
                let hp = controller.unitHP.indices.contains(slot) ? controller.unitHP[slot] : 0
                let maxHP = controller.unitMaxHP.indices.contains(slot) ? max(1, controller.unitMaxHP[slot]) : 1
                let fraction = max(0, min(1, hp / maxHP))
                let isActive = slot == controller.activeSlot
                let isAlive = hp > 0
                Button {
                    controller.swapSlot(slot)
                } label: {
                    VStack(spacing: 2) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 5)
                                .fill(InkUI.ink.opacity(0.7))
                            RoundedRectangle(cornerRadius: 5)
                                .fill(Color(uiColor: unit.auraColor).opacity(isActive ? 0.28 : 0.08))
                            RoundedRectangle(cornerRadius: 5)
                                .stroke(isActive ? InkUI.goldBright : InkUI.gold.opacity(0.35), lineWidth: isActive ? 1.4 : 0.7)
                            Text(String(unit.name.prefix(1)))
                                .font(.system(size: 12, weight: .heavy, design: .rounded))
                                .foregroundStyle(isAlive ? InkUI.cream : InkUI.cream.opacity(0.3))
                            ArakiCorners(length: 4, color: InkUI.gold.opacity(isActive ? 0.9 : 0.35))
                                .padding(1.5)
                        }
                        .frame(width: 30, height: 30)
                        StatBar(
                            fraction: fraction,
                            colors: isActive ? [InkUI.goldBright, InkUI.gold] : [Color(red: 0.4, green: 0.9, blue: 0.55), Color(red: 0.3, green: 0.7, blue: 0.45)],
                            height: 2.5
                        )
                        .frame(width: 30)
                    }
                    .opacity(isAlive ? 1 : 0.45)
                    .scaleEffect(isActive ? 1.06 : 1.0)
                }
                .buttonStyle(.plain)
                .disabled(!isAlive || isActive)
            }
        }
    }
}

// MARK: - ORA barrage (hold) / Ripple strike (tap) / Clash mash

struct OraButton: View {
    @ObservedObject var controller: GameController

    var body: some View {
        let enabled = controller.phase == .fighting && controller.ultimateLeft <= 0
        let pressed = controller.oraHeld && enabled
        let caption: String = {
            if controller.clashActive { return "MASH" }
            return controller.standOn ? "HOLD" : "RIPPLE"
        }()
        ZStack {
            Circle()
                .fill(InkUI.ink.opacity(0.72))
            Circle()
                .fill(RadialGradient(
                    colors: [InkUI.ember.opacity(pressed ? 0.85 : 0.35), Color.clear],
                    center: .center,
                    startRadius: 2,
                    endRadius: 44
                ))
            Circle()
                .stroke(pressed ? InkUI.goldBright : InkUI.gold.opacity(0.75), lineWidth: pressed ? 2 : 1.2)
            Circle()
                .stroke(InkUI.gold.opacity(0.3), style: StrokeStyle(lineWidth: 0.8, dash: [2, 3]))
                .padding(4)
            VStack(spacing: 0) {
                Text("ORA")
                    .font(.system(size: 19, weight: .black, design: .rounded))
                    .italic()
                Text(caption)
                    .font(.system(size: 6.5, weight: .bold, design: .rounded))
                    .tracking(1.2)
                    .opacity(0.85)
            }
            .foregroundStyle(InkUI.cream)
            .shadow(color: .black.opacity(0.7), radius: 1, x: 1, y: 1)
        }
        .frame(width: 68, height: 68)
        .shadow(color: InkUI.ember.opacity(pressed ? 0.85 : 0.2), radius: pressed ? 14 : 6)
        .scaleEffect(pressed ? 0.94 : 1.0)
        .opacity(enabled ? 1 : 0.4)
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

// MARK: - Compact skill button with cooldown ring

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
                Circle().fill(InkUI.ink.opacity(0.7))
                Circle()
                    .fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .opacity(ready ? 0.85 : 0.22)
                Circle().stroke(highlighted ? InkUI.goldBright : InkUI.gold.opacity(ready ? 0.7 : 0.28), lineWidth: highlighted ? 1.8 : 0.9)
                Circle()
                    .trim(from: 0, to: CGFloat(max(0.03, min(1, progress))))
                    .stroke(InkUI.cream.opacity(ready ? 0.9 : 0.4), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .padding(1.5)
                VStack(spacing: 0) {
                    Image(systemName: systemImage)
                        .font(.system(size: 9.5, weight: .bold))
                    Text(title)
                        .font(.system(size: 6, weight: .heavy, design: .rounded))
                        .tracking(0.3)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                    Text(caption)
                        .font(.system(size: 5.8, weight: .bold, design: .monospaced))
                        .opacity(0.9)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                }
                .foregroundStyle(InkUI.cream)
                .padding(.horizontal, 2)
            }
            .frame(width: size, height: size)
            .shadow(color: highlighted ? InkUI.goldBright.opacity(0.7) : Color.black.opacity(0.35), radius: highlighted ? 10 : 4)
            .scaleEffect(highlighted ? 1.07 : 1.0)
        }
        .buttonStyle(.plain)
        .animation(.easeOut(duration: 0.12), value: highlighted)
    }
}

struct StandRushButton: View {
    @ObservedObject var controller: GameController

    var body: some View {
        SkillButtonView(
            title: controller.skillButtonTitle,
            caption: controller.skillButtonCaption,
            systemImage: controller.activeUnit.kit == .fencing ? "shield.lefthalf.filled" : "bolt.fill",
            size: 39,
            ready: controller.canSkill,
            highlighted: controller.canSkill && controller.sp >= CombatRules.ultimateCost,
            progress: controller.skillFraction,
            colors: [Color(red: 0.56, green: 0.34, blue: 0.9), Color(red: 0.3, green: 0.18, blue: 0.7)],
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
            size: 39,
            ready: controller.canTimeStop || active,
            highlighted: active,
            progress: progress,
            colors: [Color(red: 0.3, green: 0.62, blue: 0.95), Color(red: 0.24, green: 0.2, blue: 0.78)],
            action: { controller.triggerTimeStop() }
        )
    }
}

struct HeavyClashButton: View {
    @ObservedObject var controller: GameController

    var body: some View {
        let parry = controller.parryWindowOpen
        SkillButtonView(
            title: "PARRY",
            caption: controller.clashActive ? "MASH" : (parry ? "NOW" : "CLASH"),
            systemImage: "hands.sparkles.fill",
            size: 39,
            ready: controller.canParry,
            highlighted: parry || controller.clashActive,
            progress: parry ? 1 : 0.4,
            colors: [Color(red: 0.95, green: 0.75, blue: 0.3), Color(red: 0.85, green: 0.38, blue: 0.18)],
            action: { controller.attemptClashInput() }
        )
    }
}

// MARK: - Compact round action buttons (DODGE / STAND / SWAP)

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
                Circle().fill(InkUI.ink.opacity(0.68))
                Circle()
                    .fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .opacity(enabled ? 0.8 : 0.2)
                Circle().stroke(active ? InkUI.goldBright : InkUI.gold.opacity(0.5), lineWidth: active ? 1.5 : 0.8)
                if progress < 0.999 {
                    Circle()
                        .trim(from: 0, to: CGFloat(max(0.03, progress)))
                        .stroke(InkUI.cream.opacity(0.7), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .padding(1.5)
                }
                VStack(spacing: 0) {
                    Image(systemName: systemImage).font(.system(size: 9, weight: .bold))
                    Text(title).font(.system(size: 5.8, weight: .heavy, design: .rounded)).tracking(0.2)
                    Text(caption).font(.system(size: 5.4, weight: .bold, design: .monospaced)).opacity(0.85).lineLimit(1).minimumScaleFactor(0.5)
                }
                .foregroundStyle(InkUI.cream)
                .padding(.horizontal, 1)
            }
            .frame(width: size, height: size)
            .opacity(enabled ? 1 : 0.5)
            .shadow(color: Color.black.opacity(0.35), radius: 4)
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
                        .fill(InkUI.goldBright.opacity(0.35))
                        .frame(width: 142, height: 30)
                        .blur(radius: 8)
                        .scaleEffect(pulse ? 1.08 : 0.94)
                }
                HStack(spacing: 4) {
                    Image(systemName: "flame.fill").font(.system(size: 8, weight: .bold))
                    Text("ULTIMATE")
                        .font(.system(size: 8.5, weight: .heavy, design: .rounded))
                        .tracking(1.2)
                    Text(controller.activeUnit.ultimateName)
                        .font(.system(size: 6.5, weight: .bold, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .opacity(0.85)
                }
                .foregroundStyle(ready ? InkUI.ink : InkUI.cream.opacity(0.85))
                .padding(.horizontal, 10)
                .frame(height: 28)
                .background(
                    Capsule().fill(
                        ready
                            ? LinearGradient(colors: [InkUI.goldBright, InkUI.gold], startPoint: .top, endPoint: .bottom)
                            : LinearGradient(colors: [InkUI.ink.opacity(0.72), InkUI.inkSoft.opacity(0.72)], startPoint: .top, endPoint: .bottom)
                    )
                )
                .overlay(Capsule().stroke(ready ? InkUI.cream.opacity(0.8) : InkUI.gold.opacity(0.4), lineWidth: ready ? 1.4 : 0.8))
            }
            .frame(width: 150, height: 30)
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
        let size: CGFloat = callout.isLarge ? 42 : 24
        let rotation: Double = callout.isLarge ? -6 : Double(callout.seed % 17) - 8
        Text(callout.text)
            .font(.system(size: size, weight: .black, design: .rounded))
            .italic()
            .foregroundStyle(LinearGradient(colors: callout.style.gradientColors, startPoint: .top, endPoint: .bottom))
            .shadow(color: .black, radius: 0, x: 2.5, y: 2.5)
            .shadow(color: .black, radius: 0, x: -2, y: -2)
            .shadow(color: .black, radius: 3, x: 0, y: 2)
            .lineLimit(1)
            .minimumScaleFactor(0.45)
            .frame(maxWidth: 320)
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
    var opacity: Double = 0.08

    var body: some View {
        Canvas { context, size in
            var x: CGFloat = -size.height
            while x < size.width {
                var path = Path()
                path.move(to: CGPoint(x: x, y: size.height))
                path.addLine(to: CGPoint(x: x + size.height, y: 0))
                context.stroke(path, with: .color(Color.black.opacity(opacity)), lineWidth: 1.0)
                x += 10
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
            Color(red: 0.25, green: 0.35, blue: 1.0).opacity(0.12).blendMode(.plusLighter)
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
            VStack(spacing: 5) {
                Spacer()
                HStack(spacing: 7) {
                    Image(systemName: "hourglass")
                    Text("TIME STOP")
                        .font(.system(size: 14, weight: .heavy, design: .rounded))
                        .tracking(3)
                    Text(String(format: "%.1fs", remaining))
                        .font(.system(size: 14, weight: .bold, design: .monospaced))
                }
                .foregroundStyle(InkUI.cream)
                .padding(.horizontal, 16)
                .padding(.vertical, 6)
                .background(Capsule().fill(InkUI.ink.opacity(0.72)))
                .overlay(Capsule().stroke(Color(red: 0.55, green: 0.8, blue: 1.0).opacity(0.8), lineWidth: 1))
                StatBar(
                    fraction: total > 0 ? remaining / total : 0,
                    colors: [Color.cyan, Color(red: 0.5, green: 0.55, blue: 1.0)],
                    height: 3
                )
                .frame(width: 170)
                .padding(.bottom, 200)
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
                .font(.system(size: 34, weight: .black, design: .rounded))
                .italic()
                .foregroundStyle(InkUI.cream)
                .shadow(color: .black, radius: 0, x: 3, y: 3)
                .shadow(color: InkUI.gold.opacity(0.65), radius: 9)
            if let subtitle = subtitle {
                Text(subtitle)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .tracking(1.8)
                    .foregroundStyle(InkUI.goldBright)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(InkUI.ink.opacity(0.72))
        )
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(InkUI.gold.opacity(0.6), lineWidth: 1))
        .overlay(ArakiCorners(length: 9, color: InkUI.goldBright.opacity(0.85)).padding(4))
        .rotationEffect(.degrees(-2))
    }
}

// MARK: - Dialogue subtitle box (sits above the controls)

struct DialogueBox: View {
    let line: DialogueLine

    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            Rectangle()
                .fill(InkUI.gold)
                .frame(width: 2.5)
            VStack(alignment: .leading, spacing: 2) {
                Text(line.speaker.uppercased())
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .tracking(1.6)
                    .foregroundStyle(InkUI.goldBright)
                Text("\u{201C}\(line.text)\u{201D}")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(InkUI.cream)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: 336, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8).fill(InkUI.ink.opacity(0.8)))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(InkUI.gold.opacity(0.45), lineWidth: 0.8))
        .overlay(ArakiCorners(length: 7, color: InkUI.gold.opacity(0.6)).padding(3))
    }
}
