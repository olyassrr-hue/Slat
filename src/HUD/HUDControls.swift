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

// MARK: - STAND toggle (also the parry button)

struct StandToggleButton: View {
    @ObservedObject var controller: GameController

    var body: some View {
        Button {
            controller.tapStand()
        } label: {
            VStack(spacing: 1) {
                Text(controller.parryWindowOpen ? "PARRY NOW" : "STAND")
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .tracking(1.4)
                Text(controller.standOn ? "ON" : "OFF")
                    .font(.system(size: 23, weight: .black, design: .rounded))
                    .italic()
            }
            .foregroundStyle(controller.standOn ? Color.black : Color.white.opacity(0.85))
            .frame(width: 92, height: 60)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(LinearGradient(
                        colors: controller.standOn
                            ? [Color(red: 1.0, green: 0.9, blue: 0.45), Color(red: 1.0, green: 0.55, blue: 0.15)]
                            : [Color.black.opacity(0.65), Color(red: 0.2, green: 0.12, blue: 0.3).opacity(0.65)],
                        startPoint: .top,
                        endPoint: .bottom
                    ))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(controller.parryWindowOpen ? Color.white : Color.white.opacity(0.25), lineWidth: controller.parryWindowOpen ? 3 : 1.5)
            )
            .shadow(color: controller.parryWindowOpen ? Color(red: 1.0, green: 0.85, blue: 0.3).opacity(0.95) : Color.clear, radius: 14)
            .scaleEffect(controller.parryWindowOpen ? 1.07 : 1.0)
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

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(combo)")
                    .font(.system(size: 42, weight: .black, design: .rounded))
                    .italic()
                    .foregroundStyle(LinearGradient(colors: [Color(red: 1.0, green: 0.95, blue: 0.4), Color(red: 1.0, green: 0.45, blue: 0.15), Color(red: 1.0, green: 0.2, blue: 0.4)], startPoint: .top, endPoint: .bottom))
                    .shadow(color: .black, radius: 0, x: 2, y: 2)
                Text("HITS")
                    .font(.system(size: 17, weight: .black, design: .rounded))
                    .italic()
                    .foregroundStyle(.white)
                    .shadow(color: .black, radius: 0, x: 2, y: 2)
            }
            StatBar(fraction: progress, colors: [Color(red: 1.0, green: 0.9, blue: 0.4), Color(red: 1.0, green: 0.35, blue: 0.3)], height: 4)
                .frame(width: 122)
        }
        .padding(.leading, 2)
        .animation(.easeOut(duration: 0.1), value: combo)
    }
}

// MARK: - Joystick

struct JoystickView: View {
    var onChange: (SIMD2<Float>) -> Void

    @State private var knobOffset: CGSize = .zero
    @State private var isDragging = false

    private let size: CGFloat = 124
    private let knobSize: CGFloat = 52

    var body: some View {
        let maxRadius: CGFloat = (size - knobSize) / 2
        ZStack {
            Circle()
                .fill(RadialGradient(
                    colors: [Color(red: 0.25, green: 0.18, blue: 0.5).opacity(0.55), Color.black.opacity(0.55)],
                    center: .center,
                    startRadius: 4,
                    endRadius: size / 2
                ))
            Circle()
                .stroke(Color.white.opacity(isDragging ? 0.6 : 0.28), lineWidth: 2)
            Circle()
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
                .padding(18)
            Circle()
                .fill(LinearGradient(
                    colors: [Color(red: 0.85, green: 0.68, blue: 1.0), Color(red: 0.45, green: 0.3, blue: 0.95)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))
                .frame(width: knobSize, height: knobSize)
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
                    onChange(SIMD2<Float>(Float(ox / maxRadius), Float(oy / maxRadius)))
                }
                .onEnded { _ in
                    isDragging = false
                    knobOffset = .zero
                    onChange(.zero)
                }
        )
    }
}

// MARK: - Squad swap (3 units)

struct SquadSwapBar: View {
    @ObservedObject var controller: GameController

    var body: some View {
        HStack(spacing: 7) {
            ForEach(Array(controller.roster.enumerated()), id: \.element.id) { index, unit in
                let hp = controller.unitHP.indices.contains(index) ? controller.unitHP[index] : 0
                let fraction = max(0, min(1, hp / max(1, unit.maxHP)))
                let isActive = index == controller.activeIndex
                let isAlive = hp > 0
                Button {
                    controller.swapUnit(to: index)
                } label: {
                    ZStack {
                        Circle().fill(Color.black.opacity(0.62))
                        Circle()
                            .stroke(Color(uiColor: unit.auraColor).opacity(isAlive ? (isActive ? 1.0 : 0.6) : 0.2), lineWidth: isActive ? 2.5 : 1.2)
                        Text(String(unit.name.prefix(1)))
                            .font(.system(size: 15, weight: .black, design: .rounded))
                            .foregroundStyle(isAlive ? Color.white : Color.white.opacity(0.3))
                        Circle()
                            .trim(from: 0, to: CGFloat(fraction))
                            .stroke(isAlive ? Color(red: 0.4, green: 1.0, blue: 0.55) : Color.gray.opacity(0.4), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .padding(2.5)
                    }
                    .frame(width: 40, height: 40)
                    .background(
                        Circle()
                            .fill(Color(uiColor: unit.auraColor).opacity(isActive ? 0.28 : 0))
                            .frame(width: 48, height: 48)
                    )
                    .scaleEffect(isActive ? 1.06 : 1.0)
                }
                .buttonStyle(.plain)
                .disabled(!isAlive || isActive)
            }
        }
    }
}

// MARK: - ORA barrage (hold)

struct OraButton: View {
    @ObservedObject var controller: GameController

    var body: some View {
        let enabled = controller.phase == .fighting && controller.ultimateLeft <= 0
        let pressed = controller.oraHeld && enabled
        ZStack {
            Circle()
                .fill(RadialGradient(
                    colors: [Color(red: 1.0, green: 0.62, blue: 0.22), Color(red: 0.85, green: 0.15, blue: 0.38)],
                    center: .topLeading,
                    startRadius: 4,
                    endRadius: 100
                ))
            Circle()
                .stroke(Color.white.opacity(pressed ? 0.95 : 0.35), lineWidth: pressed ? 4 : 2)
            VStack(spacing: 0) {
                Text("ORA")
                    .font(.system(size: 30, weight: .black, design: .rounded))
                    .italic()
                Text("BARRAGE")
                    .font(.system(size: 9, weight: .heavy, design: .rounded))
                    .tracking(1.4)
            }
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.6), radius: 0, x: 1.5, y: 1.5)
        }
        .frame(width: 94, height: 94)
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
    }
}

// MARK: - Round action button (TIME STOP)

struct RoundActionButton: View {
    let title: String
    let caption: String
    let systemImage: String
    let size: CGFloat
    let enabled: Bool
    let active: Bool
    let cooldown: Bool
    let cooldownText: String?
    let colors: [Color]
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                Circle()
                    .stroke(Color.white.opacity(active ? 0.9 : 0.35), lineWidth: active ? 3 : 1.5)
                if cooldown && !active {
                    Circle().fill(Color.black.opacity(0.65))
                    Text(cooldownText ?? "")
                        .font(.system(size: 20, weight: .black, design: .monospaced))
                        .foregroundStyle(.white)
                } else {
                    VStack(spacing: 1) {
                        Image(systemName: systemImage)
                            .font(.system(size: 18, weight: .black))
                        Text(title)
                            .font(.system(size: 9, weight: .black, design: .rounded))
                            .tracking(0.4)
                        Text(caption)
                            .font(.system(size: 8, weight: .heavy, design: .rounded))
                            .opacity(0.9)
                    }
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .padding(.horizontal, 4)
                }
            }
            .frame(width: size, height: size)
            .opacity(enabled || active ? 1.0 : 0.5)
            .shadow(color: (colors.first ?? Color.clear).opacity(active ? 0.95 : 0.4), radius: active ? 16 : 7)
        }
        .buttonStyle(.plain)
        .disabled(!enabled && !active)
    }
}

struct TimeStopButton: View {
    @ObservedObject var controller: GameController

    var body: some View {
        let active = controller.timeStopLeft > 0
        let cooldownLeft = controller.timeStopCooldownLeft
        let waiting = cooldownLeft > 0 && !active
        RoundActionButton(
            title: "TIME STOP",
            caption: active ? String(format: "%.1fs", controller.timeStopLeft) : "60 SP",
            systemImage: "hourglass",
            size: 66,
            enabled: controller.canTimeStop,
            active: active,
            cooldown: waiting,
            cooldownText: waiting ? "\(Int(ceil(cooldownLeft)))" : nil,
            colors: [Color(red: 0.35, green: 0.75, blue: 1.0), Color(red: 0.3, green: 0.25, blue: 0.95)],
            action: { controller.triggerTimeStop() }
        )
    }
}

// MARK: - Ultimate

struct UltimateButton: View {
    @ObservedObject var controller: GameController

    var body: some View {
        let ready = controller.canUltimate
        Button {
            controller.triggerUltimate()
        } label: {
            VStack(spacing: 1) {
                HStack(spacing: 4) {
                    Image(systemName: "flame.fill").font(.system(size: 12, weight: .black))
                    Text("ULTIMATE")
                        .font(.system(size: 13, weight: .black, design: .rounded))
                        .tracking(1.2)
                }
                Text(controller.activeUnit.ultimateName)
                    .font(.system(size: 9, weight: .heavy, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
            }
            .foregroundStyle(ready ? Color.black : Color.white.opacity(0.8))
            .frame(width: 178, height: 46)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(LinearGradient(
                        colors: ready
                            ? [Color(red: 1.0, green: 0.9, blue: 0.4), Color(red: 1.0, green: 0.45, blue: 0.2)]
                            : [Color.black.opacity(0.62), Color(red: 0.2, green: 0.08, blue: 0.28).opacity(0.62)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(ready ? Color.white : Color.white.opacity(0.22), lineWidth: ready ? 2 : 1)
            )
            .shadow(color: ready ? Color.orange.opacity(0.8) : Color.clear, radius: 14)
        }
        .buttonStyle(.plain)
        .disabled(!ready)
        .opacity(controller.phase == .fighting ? 1 : 0.4)
        .animation(.easeOut(duration: 0.15), value: ready)
    }
}

// MARK: - Manga SFX callouts

struct MangaCalloutView: View {
    let callout: SFXCallout

    var body: some View {
        let size: CGFloat = callout.isLarge ? 50 : 30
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

// MARK: - Time stop tint

struct TimeStopTint: View {
    let remaining: Double
    let total: Double

    var body: some View {
        ZStack {
            Color(red: 0.2, green: 0.35, blue: 0.95).opacity(0.16)
            LinearGradient(
                colors: [Color.clear, Color(red: 0.1, green: 0.2, blue: 0.6).opacity(0.4), Color.clear],
                startPoint: .top,
                endPoint: .bottom
            )
            VStack {
                Spacer()
                HStack(spacing: 8) {
                    Image(systemName: "hourglass")
                    Text("TIME STOP")
                        .font(.system(size: 19, weight: .black, design: .rounded))
                        .tracking(3)
                    Text(String(format: "%.1fs", remaining))
                        .font(.system(size: 19, weight: .black, design: .monospaced))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .padding(.vertical, 8)
                .background(Capsule().fill(Color(red: 0.1, green: 0.15, blue: 0.5).opacity(0.82)))
                .overlay(Capsule().stroke(Color.cyan.opacity(0.8), lineWidth: 1.5))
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
                .font(.system(size: 42, weight: .black, design: .rounded))
                .italic()
                .foregroundStyle(.white)
                .shadow(color: .black, radius: 0, x: 3, y: 3)
                .shadow(color: Color.purple.opacity(0.85), radius: 10)
            if let subtitle = subtitle {
                Text(subtitle)
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .tracking(1.6)
                    .foregroundStyle(Color.yellow)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
        }
        .padding(.horizontal, 26)
        .padding(.vertical, 12)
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
