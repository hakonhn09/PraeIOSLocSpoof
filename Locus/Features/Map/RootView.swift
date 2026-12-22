import SwiftUI
import UIKit

struct RootView: View {
    @EnvironmentObject private var session: SpoofSession
    @EnvironmentObject private var pairing: PairingStore
    @State private var showSettings = false
    @State private var showPlaces = false

    var body: some View {
        // Bottom chrome is a sibling overlay aligned to the bottom — no full-screen
        // Spacer layer that can steal / pass map taps through the tray.
        ZStack(alignment: .bottom) {
            MapHomeView()

            BottomControlsView(
                showSettings: $showSettings,
                showPlaces: $showPlaces
            )
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
        }
        .sheet(isPresented: $showPlaces) {
            PlacesView()
        }
        .alert("Prae Spoof", isPresented: Binding(
            get: { session.lastError != nil },
            set: { if !$0 { session.lastError = nil } }
        )) {
            Button("OK", role: .cancel) { session.lastError = nil }
        } message: {
            Text(session.lastError ?? "")
        }
    }
}

struct StatusBarView: View {
    @EnvironmentObject private var session: SpoofSession

    private var title: String {
        switch session.status {
        case .idle: return "Not Spoofing"
        case .connecting: return "Starting…"
        case .active: return "Spoofing"
        case .reconnecting: return "Reconnecting…"
        case .dropped(let reason): return reason.isEmpty ? "Disconnected" : "Disconnected — \(reason)"
        }
    }

    private var color: Color {
        switch session.status {
        case .idle: return Color.primary.opacity(0.55)
        case .connecting: return LocusTheme.statusWarn
        case .active: return LocusTheme.statusGood
        case .reconnecting: return LocusTheme.statusWarn
        case .dropped: return LocusTheme.statusBad
        }
    }

    private var isLive: Bool {
        if case .active = session.status { return true }
        return false
    }

    private var isBusy: Bool {
        switch session.status {
        case .connecting, .reconnecting: return true
        default: return false
        }
    }

    private var coordinateText: String? {
        guard isLive, let sim = session.simulated else { return nil }
        return String(format: "%.4f, %.4f", sim.latitude, sim.longitude)
    }

    var body: some View {
        HStack(spacing: 10) {
            if isLive || isBusy {
                LocusPulseRing(color: color, diameter: 8, isActive: true)
            } else {
                Circle()
                    .fill(color)
                    .frame(width: 8, height: 8)
                    .shadow(color: color.opacity(0.6), radius: 4)
            }

            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .contentTransition(.opacity)

            Spacer(minLength: 8)

            if let coordinateText {
                Text(coordinateText)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .contentTransition(.numericText())
                    .animation(.snappy(duration: 0.25), value: coordinateText)
            } else if isBusy {
                ProgressView()
                    .controlSize(.mini)
                    .tint(color)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .locusGlass(
            .regular,
            tint: isLive ? LocusTheme.accent.opacity(0.65) : nil,
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
        .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: session.status)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title)\(coordinateText.map { ", \($0)" } ?? "")")
    }
}

struct BottomControlsView: View {
    @EnvironmentObject private var session: SpoofSession
    @EnvironmentObject private var pairing: PairingStore
    @Binding var showSettings: Bool
    @Binding var showPlaces: Bool
    @Namespace private var modeNamespace

    private let trayShape = RoundedRectangle(cornerRadius: 28, style: .continuous)

    var body: some View {
        VStack(spacing: 12) {
            if session.joystickActive {
                JoystickPad { vector in
                    session.updateJoystick(vector: vector)
                }
                .frame(width: 148, height: 148)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .transition(.scale(scale: 0.75, anchor: .bottomTrailing).combined(with: .opacity))
            }

            HStack(spacing: 6) {
                ForEach(TravelMode.allCases) { mode in
                    let selected = session.travelMode == mode
                    Button {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.78)) {
                            session.travelMode = mode
                        }
                    } label: {
                        ZStack {
                            if selected {
                                Capsule()
                                    .fill(LocusTheme.accentGradient)
                                    .matchedGeometryEffect(id: "travel-mode-pill", in: modeNamespace)
                                    .shadow(color: LocusTheme.accent.opacity(0.34), radius: 12, y: 5)
                            }
                            Image(systemName: mode.icon)
                                .font(.body.weight(.semibold))
                                .foregroundStyle(selected ? Color.black : Color.primary)
                                .symbolEffect(.bounce, value: selected)
                        }
                        .frame(width: 44, height: 40)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(LocusPressStyle(pressedScale: 0.92))
                    .accessibilityLabel(mode.title)
                }
                Spacer(minLength: 0)
            }

            HStack(spacing: 10) {
                trayIcon("gearshape.fill") { showSettings = true }
                trayIcon("star.fill") { showPlaces = true }

                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    if session.joystickActive {
                        session.stopJoystick()
                    } else {
                        session.startJoystick(pairing: pairing)
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "dot.circle.and.hand.point.up.left.fill")
                        Text(session.joystickActive ? "On" : "Joy")
                            .lineLimit(1)
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(session.joystickActive ? Color.black : Color.primary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(
                        Capsule().fill(
                            session.joystickActive
                                ? AnyShapeStyle(LocusTheme.warmGradient)
                                : AnyShapeStyle(Color.primary.opacity(0.08))
                        )
                    )
                    .contentShape(Capsule())
                }
                .buttonStyle(LocusPressStyle(pressedScale: 0.96))

                Group {
                    if session.isSpoofing {
                        Button {
                            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                            session.stop(pairing: pairing)
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "stop.fill")
                                Text("Stop")
                            }
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.white)
                            .frame(minWidth: 80)
                            .padding(.vertical, 12)
                            .padding(.horizontal, 8)
                            .background(
                                Capsule().fill(
                                    LinearGradient(
                                        colors: [LocusTheme.danger, Color(red: 0.76, green: 0.12, blue: 0.24)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                            )
                            .overlay(Capsule().stroke(Color.white.opacity(0.18), lineWidth: 0.7))
                            .shadow(color: LocusTheme.danger.opacity(0.35), radius: 12, y: 5)
                            .contentShape(Capsule())
                        }
                        .buttonStyle(LocusPressStyle(pressedScale: 0.95))
                        .transition(.scale(scale: 0.8).combined(with: .opacity))
                    } else {
                        Button {
                            guard let pin = session.pin else {
                                session.lastError = "Tap the map to drop a pin first."
                                return
                            }
                            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                            session.teleport(to: pin, pairing: pairing)
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "location.fill")
                                Text("Teleport")
                            }
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.black)
                            .frame(minWidth: 102)
                            .padding(.vertical, 12)
                            .padding(.horizontal, 10)
                            .background(Capsule().fill(LocusTheme.accentGradient))
                            .overlay(Capsule().stroke(Color.white.opacity(0.30), lineWidth: 0.8))
                            .shadow(color: LocusTheme.accent.opacity(0.4), radius: 14, y: 6)
                            .contentShape(Capsule())
                        }
                        .buttonStyle(LocusPressStyle(pressedScale: 0.95))
                        .disabled(session.isBusy)
                        .opacity(session.isBusy ? 0.58 : 1)
                        .transition(.scale(scale: 0.8).combined(with: .opacity))
                    }
                }
                .animation(.spring(response: 0.36, dampingFraction: 0.78), value: session.isSpoofing)
            }
        }
        .padding(14)
        .locusGlass(
            .regular,
            tint: session.isSpoofing ? LocusTheme.accent.opacity(0.5) : nil,
            in: trayShape
        )
        .animation(.spring(response: 0.38, dampingFraction: 0.78), value: session.joystickActive)
        // Whole tray absorbs taps so near-misses don't fall through to the map.
        .contentShape(trayShape)
    }

    private func trayIcon(_ systemName: String, action: @escaping () -> Void) -> some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            action()
        } label: {
            Image(systemName: systemName)
                .font(.body.weight(.semibold))
                .foregroundStyle(.primary)
                .frame(width: 44, height: 44)
                .background(Circle().fill(Color.primary.opacity(0.08)))
                .contentShape(Circle())
        }
        .buttonStyle(LocusPressStyle(pressedScale: 0.9))
    }
}

struct IconButton: View {
    let systemName: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.body.weight(.semibold))
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(LocusPressStyle())
        .locusGlass(.interactive, in: Circle())
        .foregroundStyle(.primary)
    }
}
