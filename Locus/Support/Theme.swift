import SwiftUI

enum LocusTheme {
    static let accent = Color(red: 0.31, green: 0.92, blue: 0.84)
    static let accentDeep = Color(red: 0.05, green: 0.48, blue: 0.47)
    static let accentSecondary = Color(red: 0.98, green: 0.58, blue: 0.23)
    static let accentViolet = Color(red: 0.57, green: 0.42, blue: 1.0)
    static let danger = Color(red: 0.96, green: 0.30, blue: 0.38)
    static let panelStroke = Color.white.opacity(0.14)
    static let statusGood = Color(red: 0.30, green: 0.92, blue: 0.60)
    static let statusWarn = Color(red: 0.98, green: 0.78, blue: 0.28)
    static let statusBad = Color(red: 0.96, green: 0.30, blue: 0.38)
    static let canvasTop = Color(red: 0.018, green: 0.035, blue: 0.062)
    static let canvasBottom = Color(red: 0.025, green: 0.022, blue: 0.055)

    static let accentGradient = LinearGradient(
        colors: [
            Color(red: 0.42, green: 1.0, blue: 0.91),
            accent,
            accentDeep,
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let warmGradient = LinearGradient(
        colors: [
            Color(red: 1.0, green: 0.73, blue: 0.38),
            accentSecondary,
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

enum LocusGlassStyle {
    case regular
    case clear
    case interactive
}

/// Native iOS 26 Liquid Glass with a polished frosted fallback on iOS 18–25.
struct LocusGlassModifier<S: Shape>: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    var style: LocusGlassStyle
    var shape: S
    var tint: Color?

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *), !reduceTransparency {
            content
                .glassEffect(glass, in: shape)
                // Glass draws outside the layout bounds; expand hit-testing to match.
                .contentShape(shape)
        } else {
            content
                .background {
                    shape.fill(.ultraThinMaterial)
                    if let tint {
                        shape.fill(tint.opacity(colorScheme == .dark ? 0.30 : 0.18))
                    }
                    shape.fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(colorScheme == .dark ? 0.08 : 0.22),
                                Color.clear,
                                Color.black.opacity(colorScheme == .dark ? 0.18 : 0.04),
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                }
                .overlay {
                    shape.stroke(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(colorScheme == .dark ? 0.32 : 0.70),
                                Color.white.opacity(colorScheme == .dark ? 0.06 : 0.16),
                                Color.black.opacity(colorScheme == .dark ? 0.22 : 0.05),
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.9
                    )
                }
                .shadow(
                    color: .black.opacity(colorScheme == .dark ? 0.32 : 0.14),
                    radius: 16,
                    y: 8
                )
                .contentShape(shape)
        }
    }

    @available(iOS 26.0, *)
    private var glass: Glass {
        var g: Glass = style == .clear ? .clear : .regular
        if style == .interactive { g = g.interactive() }
        if let tint { g = g.tint(tint) }
        return g
    }
}

extension View {
    func locusGlass<S: Shape>(
        _ style: LocusGlassStyle = .regular,
        tint: Color? = nil,
        in shape: S
    ) -> some View {
        modifier(LocusGlassModifier(style: style, shape: shape, tint: tint))
    }

    func locusGlass(_ style: LocusGlassStyle = .regular, tint: Color? = nil) -> some View {
        locusGlass(style, tint: tint, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    func locusScreenBackground() -> some View {
        background(LocusScreenBackground().ignoresSafeArea())
    }
}

/// Transparent, slow-moving colour field. Use over dark surfaces only; it has
/// no opaque backdrop of its own, so the map can stay visible underneath.
struct LocusAurora: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drifting = false

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack {
                Circle()
                    .fill(LocusTheme.accent.opacity(0.22))
                    .frame(width: max(260, w * 0.85))
                    .blur(radius: 90)
                    .offset(x: drifting ? -w * 0.30 : -w * 0.42,
                            y: drifting ? -h * 0.18 : -h * 0.28)
                Circle()
                    .fill(LocusTheme.accentSecondary.opacity(0.15))
                    .frame(width: max(240, w * 0.72))
                    .blur(radius: 100)
                    .offset(x: drifting ? w * 0.38 : w * 0.22,
                            y: drifting ? -h * 0.08 : h * 0.05)
                Circle()
                    .fill(LocusTheme.accentViolet.opacity(0.16))
                    .frame(width: max(220, w * 0.65))
                    .blur(radius: 110)
                    .offset(x: drifting ? w * 0.12 : -w * 0.08,
                            y: drifting ? h * 0.48 : h * 0.36)
            }
            .animation(
                reduceMotion ? nil : .easeInOut(duration: 11).repeatForever(autoreverses: true),
                value: drifting
            )
        }
        .onAppear { drifting = true }
    }
}

struct LocusScreenBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [LocusTheme.canvasTop, LocusTheme.canvasBottom],
                startPoint: .top,
                endPoint: .bottom
            )
            LocusAurora()
                .opacity(0.9)
        }
    }
}

/// Small, reusable map-screen glow that sits behind the floating glass controls.
struct LocusTopGlow: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var breathing = false

    var body: some View {
        LinearGradient(
            colors: [
                LocusTheme.accent.opacity(0.26),
                LocusTheme.accentViolet.opacity(0.11),
                .clear,
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .frame(height: 260)
        .frame(maxWidth: .infinity, alignment: .top)
        .blur(radius: 24)
        .opacity(breathing ? 0.95 : 0.62)
        .animation(
            reduceMotion ? nil : .easeInOut(duration: 5.5).repeatForever(autoreverses: true),
            value: breathing
        )
        .onAppear { breathing = true }
        .allowsHitTesting(false)
    }
}

struct LocusPulseRing: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var color: Color = LocusTheme.accent
    var diameter: CGFloat = 12
    var isActive: Bool = true

    @State private var pulsing = false

    var body: some View {
        ZStack {
            Circle()
                .fill(color.opacity(0.18))
                .frame(width: diameter, height: diameter)
            Circle()
                .strokeBorder(color.opacity(0.55), lineWidth: 1)
                .frame(width: diameter * 1.55, height: diameter * 1.55)
                .scaleEffect(pulsing ? 1.85 : 0.75)
                .opacity(pulsing ? 0 : 0.9)
        }
        .frame(width: diameter * 2.2, height: diameter * 2.2)
        .onAppear { startIfNeeded() }
        .onChange(of: isActive) { _, active in
            if active, !reduceMotion {
                startIfNeeded()
            } else {
                pulsing = false
            }
        }
    }

    private func startIfNeeded() {
        guard isActive, !reduceMotion else { return }
        pulsing = false
        withAnimation(.easeOut(duration: 1.8).repeatForever(autoreverses: false)) {
            pulsing = true
        }
    }
}

struct LocusPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var pressedScale: CGFloat = 0.95

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? pressedScale : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(
                reduceMotion ? nil : .spring(response: 0.22, dampingFraction: 0.68),
                value: configuration.isPressed
            )
    }
}
