import SwiftUI

// MARK: - Design tokens (arcade fighting-game HUD)

enum InkUI {
    static let gold = Color(red: 0.86, green: 0.70, blue: 0.40)
    static let goldBright = Color(red: 1.0, green: 0.89, blue: 0.58)
    static let ink = Color(red: 0.035, green: 0.032, blue: 0.055)
    static let inkSoft = Color(red: 0.085, green: 0.075, blue: 0.115)
    static let cream = Color(red: 0.965, green: 0.935, blue: 0.865)
    static let ember = Color(red: 1.0, green: 0.52, blue: 0.22)
    static let cyan = Color(red: 0.35, green: 0.85, blue: 1.0)
}

// MARK: - Shapes

/// Angled parallelogram used for health bars, super meters and banners.
struct ParallelogramShape: Shape {
    var mirrored: Bool = false
    var skew: CGFloat = 10

    func path(in rect: CGRect) -> Path {
        let s = min(skew, rect.width * 0.4)
        var p = Path()
        if mirrored {
            p.move(to: CGPoint(x: s, y: 0))
            p.addLine(to: CGPoint(x: rect.width, y: 0))
            p.addLine(to: CGPoint(x: rect.width - s, y: rect.height))
            p.addLine(to: CGPoint(x: 0, y: rect.height))
        } else {
            p.move(to: CGPoint(x: 0, y: 0))
            p.addLine(to: CGPoint(x: rect.width - s, y: 0))
            p.addLine(to: CGPoint(x: rect.width, y: rect.height))
            p.addLine(to: CGPoint(x: s, y: rect.height))
        }
        p.closeSubpath()
        return p
    }
}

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

// MARK: - Angled health bar

struct FightingBar: View {
    let fraction: Double
    let colors: [Color]
    var height: CGFloat = 18
    var mirrored: Bool = false

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let f = CGFloat(max(0.0, min(1.0, fraction)))
            ZStack(alignment: mirrored ? .trailing : .leading) {
                Rectangle().fill(Color.black.opacity(0.78))
                Rectangle()
                    .fill(LinearGradient(
                        colors: colors,
                        startPoint: mirrored ? .trailing : .leading,
                        endPoint: mirrored ? .leading : .trailing
                    ))
                    .frame(width: max(0, w * f))
                Rectangle()
                    .fill(Color.white.opacity(0.16))
                    .frame(height: height * 0.4)
                    .frame(maxHeight: .infinity, alignment: .top)
            }
            .clipShape(ParallelogramShape(mirrored: mirrored, skew: height * 0.6))
            .overlay(ParallelogramShape(mirrored: mirrored, skew: height * 0.6).stroke(Color.white.opacity(0.85), lineWidth: 1.2))
        }
        .frame(height: height)
    }
}

// MARK: - Guard gauge

struct GuardMeter: View {
    let fraction: Double
    var mirrored: Bool = false

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let f = CGFloat(max(0.0, min(1.0, fraction)))
            ZStack(alignment: mirrored ? .trailing : .leading) {
                Rectangle().fill(Color.black.opacity(0.72))
                Rectangle()
                    .fill(LinearGradient(
                        colors: f < 0.3
                            ? [Color(red: 1.0, green: 0.35, blue: 0.3), Color(red: 1.0, green: 0.72, blue: 0.3)]
                            : [Color(red: 0.35, green: 0.85, blue: 1.0), Color(red: 0.75, green: 0.96, blue: 1.0)],
                        startPoint: .leading,
                        endPoint: .trailing
                    ))
                    .frame(width: max(0, w * f))
            }
            .clipShape(ParallelogramShape(mirrored: mirrored, skew: 4))
            .overlay(ParallelogramShape(mirrored: mirrored, skew: 4).stroke(Color.white.opacity(0.55), lineWidth: 0.8))
        }
        .frame(height: 6)
    }
}

// MARK: - Heart Heat super meter (3 stocks)

struct HeartHeatMeter: View {
    let value: Double
    let tint: Color
    var mirrored: Bool = false

    private var stock: Int { min(CombatRules.maxBars, Int(value / CombatRules.heatPerBar)) }

    var body: some View {
        HStack(spacing: 5) {
            if mirrored { badge }
            VStack(alignment: mirrored ? .trailing : .leading, spacing: 2) {
                Text(stock >= 1 ? "HEART HEAT · STOCK \(stock)" : "HEART HEAT")
                    .font(.system(size: 7, weight: .black, design: .rounded))
                    .tracking(1.0)
                    .foregroundStyle(stock >= 1 ? Color(red: 1.0, green: 0.9, blue: 0.4) : Color.white.opacity(0.75))
                HStack(spacing: 2) {
                    ForEach(0..<CombatRules.maxBars, id: \.self) { i in
                        let segFraction = max(0.0, min(1.0, (value - Double(i) * CombatRules.heatPerBar) / CombatRules.heatPerBar))
                        GeometryReader { proxy in
                            ZStack(alignment: mirrored ? .trailing : .leading) {
                                Rectangle().fill(Color.black.opacity(0.8))
                                Rectangle()
                                    .fill(LinearGradient(
                                        colors: segmentColors(segFraction),
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    ))
                                    .frame(width: proxy.size.width * CGFloat(segFraction))
                            }
                            .clipShape(ParallelogramShape(mirrored: mirrored, skew: 5))
                            .overlay(ParallelogramShape(mirrored: mirrored, skew: 5).stroke(
                                segFraction >= 1 ? Color(red: 1.0, green: 0.9, blue: 0.45) : Color.white.opacity(0.35),
                                lineWidth: segFraction >= 1 ? 1.4 : 0.7
                            ))
                        }
                        .frame(width: 38, height: 13)
                    }
                }
            }
            if !mirrored { badge }
        }
    }

    private var badge: some View {
        ZStack {
            Circle().fill(Color.black.opacity(0.88))
            Circle().stroke(
                stock >= 2 ? Color(red: 1.0, green: 0.9, blue: 0.4) : (stock == 1 ? tint : Color.white.opacity(0.35)),
                lineWidth: stock >= 1 ? 2 : 1
            )
            Text("\(stock)")
                .font(.system(size: 15, weight: .black, design: .rounded))
                .italic()
                .foregroundStyle(stock >= 1 ? Color(red: 1.0, green: 0.92, blue: 0.5) : Color.white.opacity(0.5))
        }
        .frame(width: 30, height: 30)
        .shadow(color: stock >= 2 ? Color(red: 1.0, green: 0.85, blue: 0.3).opacity(0.9) : (stock == 1 ? tint.opacity(0.8) : Color.clear), radius: 8)
    }

    private func segmentColors(_ f: Double) -> [Color] {
        if f >= 1 {
            return [Color(red: 1.0, green: 0.95, blue: 0.55), Color(red: 1.0, green: 0.55, blue: 0.15), Color(red: 0.7, green: 0.85, blue: 1.0)]
        }
        return [Color(red: 0.4, green: 0.25, blue: 0.7), tint]
    }
}

// MARK: - Arcade buttons

struct ArcadeButton: View {
    let title: String
    var caption: String = ""
    let size: CGFloat
    var enabled: Bool = true
    var highlighted: Bool = false
    let colors: [Color]
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().fill(Color.black.opacity(0.78))
                Circle()
                    .fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .opacity(enabled ? 0.94 : 0.3)
                Circle().stroke(highlighted ? Color.white : Color.white.opacity(enabled ? 0.7 : 0.25), lineWidth: highlighted ? 2.2 : 1.1)
                Circle().stroke(Color.black.opacity(0.55), lineWidth: 2).padding(3)
                VStack(spacing: 0) {
                    Text(title)
                        .font(.system(size: size * 0.30, weight: .black, design: .rounded))
                        .italic()
                    if !caption.isEmpty {
                        Text(caption)
                            .font(.system(size: size * 0.15, weight: .heavy, design: .rounded))
                            .tracking(0.4)
                            .opacity(0.9)
                    }
                }
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.85), radius: 1, x: 1, y: 1)
            }
            .frame(width: size, height: size)
            .shadow(color: highlighted ? Color.white.opacity(0.55) : Color.black.opacity(0.4), radius: highlighted ? 10 : 4)
            .scaleEffect(highlighted ? 1.06 : 1.0)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.55)
    }
}

/// Hold button used for Light (tap = jab chain, hold = Stand Barrage).
struct FightHoldButton: View {
    let title: String
    var caption: String = ""
    let size: CGFloat
    var enabled: Bool = true
    var highlighted: Bool = false
    let colors: [Color]
    let onDown: () -> Void
    let onUp: () -> Void

    @State private var pressed = false

    var body: some View {
        ZStack {
            Circle().fill(Color.black.opacity(0.78))
            Circle()
                .fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                .opacity(enabled ? (pressed ? 1.0 : 0.9) : 0.3)
            Circle().stroke(highlighted || pressed ? Color.white : Color.white.opacity(enabled ? 0.7 : 0.25), lineWidth: highlighted || pressed ? 2.2 : 1.1)
            Circle().stroke(Color.black.opacity(0.55), lineWidth: 2).padding(3)
            VStack(spacing: 0) {
                Text(title)
                    .font(.system(size: size * 0.30, weight: .black, design: .rounded))
                    .italic()
                if !caption.isEmpty {
                    Text(caption)
                        .font(.system(size: size * 0.15, weight: .heavy, design: .rounded))
                        .opacity(0.9)
                }
            }
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.85), radius: 1, x: 1, y: 1)
        }
        .frame(width: size, height: size)
        .shadow(color: pressed ? Color.white.opacity(0.5) : Color.black.opacity(0.4), radius: pressed ? 10 : 4)
        .scaleEffect(pressed ? 0.94 : 1.0)
        .opacity(enabled ? 1 : 0.55)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if enabled && !pressed {
                        pressed = true
                        onDown()
                    }
                }
                .onEnded { _ in
                    if pressed {
                        pressed = false
                        onUp()
                    }
                }
        )
    }
}

// MARK: - Joystick

struct JoystickView: View {
    let sensitivity: Double
    var onChange: (SIMD2<Float>) -> Void

    @State private var knobOffset: CGSize = .zero
    @State private var isDragging = false

    private let size: CGFloat = 100
    private let knobSize: CGFloat = 42

    var body: some View {
        let maxRadius: CGFloat = (size - knobSize) / 2
        ZStack {
            Circle()
                .fill(RadialGradient(
                    colors: [InkUI.inkSoft.opacity(0.72), InkUI.ink.opacity(0.82)],
                    center: .center,
                    startRadius: 4,
                    endRadius: size / 2
                ))
            Circle().stroke(InkUI.gold.opacity(isDragging ? 0.9 : 0.5), lineWidth: 1.4)
            Circle()
                .stroke(InkUI.gold.opacity(0.25), style: StrokeStyle(lineWidth: 0.8, dash: [2, 4]))
                .padding(13)
            Circle()
                .fill(LinearGradient(colors: [InkUI.inkSoft, InkUI.ink], startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: knobSize, height: knobSize)
                .overlay(Circle().stroke(InkUI.goldBright.opacity(0.9), lineWidth: 1.4))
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

// MARK: - Callouts

struct MangaCalloutView: View {
    let callout: SFXCallout

    var body: some View {
        let size: CGFloat = callout.isLarge ? 46 : 22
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
            .frame(maxWidth: 360)
            .padding(.horizontal, 14)
            .padding(.vertical, callout.isLarge ? 4 : 0)
            .background(
                callout.isLarge
                    ? AnyView(ParallelogramShape(mirrored: false, skew: 12).fill(Color.black.opacity(0.62)))
                    : AnyView(Color.clear)
            )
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

// MARK: - Arcade banners

struct ArcadeBanner: View {
    let title: String
    let subtitle: String?
    let big: Bool

    var body: some View {
        VStack(spacing: 2) {
            Text(title)
                .font(.system(size: big ? 54 : 26, weight: .black, design: .rounded))
                .italic()
                .foregroundStyle(LinearGradient(
                    colors: [.white, Color(red: 1.0, green: 0.86, blue: 0.35)],
                    startPoint: .top,
                    endPoint: .bottom
                ))
                .shadow(color: .black, radius: 0, x: 4, y: 4)
                .shadow(color: Color(red: 1.0, green: 0.35, blue: 0.15).opacity(0.8), radius: 14)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            if let sub = subtitle {
                Text(sub)
                    .font(.system(size: big ? 12 : 9, weight: .black, design: .rounded))
                    .tracking(2.2)
                    .foregroundStyle(.white.opacity(0.92))
            }
        }
        .padding(.horizontal, big ? 34 : 18)
        .padding(.vertical, big ? 8 : 5)
        .background(
            LinearGradient(
                colors: [Color.black.opacity(0.86), Color(red: 0.16, green: 0.04, blue: 0.22).opacity(0.86)],
                startPoint: .leading,
                endPoint: .trailing
            )
            .clipShape(ParallelogramShape(mirrored: false, skew: 16))
        )
        .overlay(
            ParallelogramShape(mirrored: false, skew: 16)
                .stroke(Color(red: 1.0, green: 0.85, blue: 0.4).opacity(0.85), lineWidth: 1.5)
        )
    }
}

struct TitleCardView: View {
    let card: TitleCard

    var body: some View {
        HStack(spacing: 10) {
            Rectangle().fill(Color(uiColor: card.tint)).frame(width: 4)
            VStack(alignment: .leading, spacing: 1) {
                Text(card.subtitle)
                    .font(.system(size: 9, weight: .black, design: .rounded))
                    .tracking(2.4)
                    .foregroundStyle(Color(uiColor: card.tint))
                Text(card.moveName)
                    .font(.system(size: card.isGreat ? 28 : 23, weight: .black, design: .rounded))
                    .italic()
                    .foregroundStyle(LinearGradient(
                        colors: [.white, Color(red: 1.0, green: 0.88, blue: 0.4)],
                        startPoint: .top,
                        endPoint: .bottom
                    ))
                    .shadow(color: .black, radius: 0, x: 2, y: 2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                Text(card.fighterName)
                    .font(.system(size: 9, weight: .heavy, design: .rounded))
                    .tracking(1.6)
                    .foregroundStyle(.white.opacity(0.85))
            }
            .frame(maxWidth: 360, alignment: .leading)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(
            LinearGradient(
                colors: [Color.black.opacity(0.92), Color(red: 0.12, green: 0.04, blue: 0.2).opacity(0.88), Color.black.opacity(0.92)],
                startPoint: .leading,
                endPoint: .trailing
            )
            .clipShape(ParallelogramShape(mirrored: false, skew: 14))
        )
        .overlay(
            ParallelogramShape(mirrored: false, skew: 14)
                .stroke(Color(uiColor: card.tint).opacity(0.9), lineWidth: 1.5)
        )
        .rotationEffect(.degrees(-2))
    }
}

// MARK: - Film grain / hatch overlay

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
