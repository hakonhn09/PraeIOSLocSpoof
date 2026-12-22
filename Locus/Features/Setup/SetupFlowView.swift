import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// First-run walkthrough: welcome → pairing → built-in tunnel → map.
/// Skipped when `SetupGate.isComplete` (see `LocusApp`).
struct SetupFlowView: View {
    @EnvironmentObject private var pairing: PairingStore
    @EnvironmentObject private var session: SpoofSession

    var onFinished: () -> Void

    @State private var step: Step
    @State private var appear = false
    @State private var showImporter = false
    @State private var isEnablingTunnel = false

    enum Step: Int, CaseIterable {
        case welcome
        case pairing
        case tunnel
    }

    init(initialStep: Step = .welcome, onFinished: @escaping () -> Void) {
        _step = State(initialValue: initialStep)
        self.onFinished = onFinished
    }

    private var supportsOnDevicePairing: Bool {
        if #available(iOS 27.0, *) { return true }
        return false
    }

    var body: some View {
        ZStack {
            background

            VStack(spacing: 0) {
                progressBar
                    .padding(.horizontal, 24)
                    .padding(.top, 12)

                Group {
                    switch step {
                    case .welcome:
                        welcomePage
                    case .pairing:
                        pairingPage
                    case .tunnel:
                        tunnelPage
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .id(step)
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            }
            .padding(.bottom, 8)
        }
        .preferredColorScheme(.dark)
        .animation(.spring(response: 0.45, dampingFraction: 0.86), value: step)
        .onAppear {
            withAnimation(.easeOut(duration: 0.7)) { appear = true }
        }
        .onChange(of: pairing.hasPairingFile) { _, hasFile in
            if hasFile, step == .welcome || step == .pairing {
                SetupGate.markInProgress()
                withAnimation { step = .tunnel }
            }
        }
        .sheet(isPresented: $showImporter) {
            PairingDocumentPicker(
                onPick: { url in
                    showImporter = false
                    do {
                        try pairing.importPairing(from: url)
                        withAnimation { step = .tunnel }
                    } catch {
                        session.lastError = error.localizedDescription
                    }
                },
                onCancel: { showImporter = false }
            )
            .ignoresSafeArea()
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

    // MARK: - Chrome

    private var background: some View {
        ZStack {
            LocusScreenBackground()
                .ignoresSafeArea()

            // Subtle grid suggestion of a map without competing with copy.
            GeometryReader { geo in
                Path { path in
                    let spacing: CGFloat = 44
                    for x in stride(from: 0, through: geo.size.width, by: spacing) {
                        path.move(to: CGPoint(x: x, y: 0))
                        path.addLine(to: CGPoint(x: x, y: geo.size.height))
                    }
                    for y in stride(from: 0, through: geo.size.height, by: spacing) {
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addLine(to: CGPoint(x: geo.size.width, y: y))
                    }
                }
                .stroke(
                    LinearGradient(
                        colors: [Color.white.opacity(0.075), Color.white.opacity(0.015)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 0.75
                )
            }
            .ignoresSafeArea()
            .mask(
                LinearGradient(
                    colors: [.white, .white.opacity(0.2), .clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
        }
    }

    private var progressBar: some View {
        HStack(spacing: 8) {
            ForEach(Step.allCases, id: \.rawValue) { s in
                Capsule()
                    .fill(s.rawValue <= step.rawValue ? LocusTheme.accent : Color.white.opacity(0.12))
                    .frame(height: 3)
                    .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(step.rawValue + 1) of \(Step.allCases.count)")
    }

    // MARK: - Welcome

    private var welcomePage: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 24)

            VStack(spacing: 20) {
                ZStack {
                    Circle()
                        .fill(LocusTheme.accent.opacity(0.20))
                        .frame(width: 146, height: 146)
                        .blur(radius: 46)
                    Image(systemName: "location.north.circle.fill")
                        .font(.system(size: 64, weight: .light))
                        .foregroundStyle(LocusTheme.accentGradient)
                        .symbolEffect(.pulse, options: .repeating.speed(0.4), isActive: appear)
                }
                .opacity(appear ? 1 : 0)
                .scaleEffect(appear ? 1 : 0.85)

                VStack(spacing: 10) {
                    Text("Prae Spoof")
                        .font(.system(size: 48, weight: .heavy, design: .rounded))
                        .tracking(-0.8)
                        .foregroundStyle(
                            LinearGradient(
                                colors: [.white, LocusTheme.accent],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )

                    Text("Teleport your location.\nOne app. 5G ready.")
                        .font(.title3.weight(.medium))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .opacity(appear ? 1 : 0)
                .offset(y: appear ? 0 : 12)

                HStack(spacing: 8) {
                    featurePill("shippingbox.fill", "One app")
                    featurePill("antenna.radiowaves.left.and.right", "5G ready")
                    featurePill("sparkles", "Liquid Glass")
                }
                .opacity(appear ? 1 : 0)
                .offset(y: appear ? 0 : 16)
                .padding(.top, 4)
            }
            .padding(.horizontal, 24)

            Spacer()

            VStack(spacing: 14) {
                Text("A short setup — about two minutes.")
                    .font(.subheadline)
                    .foregroundStyle(.tertiary)

                primaryButton("Get started") {
                    SetupGate.markInProgress()
                    withAnimation { step = .pairing }
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 28)
            .opacity(appear ? 1 : 0)
        }
    }

    // MARK: - Pairing

    private var pairingPage: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Connect this iPhone")
                    .font(.title.weight(.bold))
                Text(supportsOnDevicePairing
                     ? "Prae Spoof needs a one-time pairing so it can set your location. You’ll confirm a short code in Settings."
                     : "Import a pairing file from your computer — Prae Spoof uses it to set your location securely on this device.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 24)
            .padding(.top, 28)
            .padding(.bottom, 16)

            if supportsOnDevicePairing {
                pairingFileFallback
                PairOnDeviceView(mode: .embedded) {
                    withAnimation { step = .tunnel }
                }
                .environmentObject(pairing)
            } else {
                importPairingCard
                    .padding(.horizontal, 24)
                Spacer()
                VStack(spacing: 12) {
                    primaryButton("Import pairing file") {
                        showImporter = true
                    }
                    Button {
                        pastePairing()
                    } label: {
                        Text("Paste from clipboard")
                            .font(.headline)
                            .foregroundStyle(.primary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .locusGlass(.interactive, in: Capsule())
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 28)
            }
        }
    }

    private var pairingFileFallback: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Or use an RPPairing file")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            HStack(spacing: 8) {
                Button {
                    showImporter = true
                } label: {
                    Label("Import .plist/.txt", systemImage: "doc.badge.plus")
                        .font(.footnote.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .locusGlass(.clear, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(LocusPressStyle(pressedScale: 0.96))

                Button {
                    pastePairing()
                } label: {
                    Label("Paste text", systemImage: "doc.on.clipboard")
                        .font(.footnote.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .locusGlass(.clear, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(LocusPressStyle(pressedScale: 0.96))
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 10)
    }

    private func pastePairing() {
        do {
            try pairing.importPairingFromClipboard()
            withAnimation { step = .tunnel }
        } catch {
            session.lastError = error.localizedDescription
        }
    }

    private var importPairingCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            stepRow(1, "Get an RPPairing file from idevice_pair or an on-device pairing tool.")
            stepRow(2, "AirDrop / Share the .plist or .txt into Prae Spoof, or copy its text.")
            stepRow(3, "Tap Import, or Paste from clipboard if the picker doesn’t work (LiveContainer).")
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .locusGlass(.regular, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func stepRow(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(n)")
                .font(.caption.weight(.bold))
                .foregroundStyle(.black)
                .frame(width: 22, height: 22)
                .background(LocusTheme.accent, in: Circle())
            Text(text)
                .font(.subheadline)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Built-in tunnel

    private var tunnelPage: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 16)

            VStack(spacing: 20) {
                ZStack {
                    Circle()
                        .fill(LocusTheme.accent.opacity(0.18))
                        .frame(width: 128, height: 128)
                        .blur(radius: 42)
                    Image(systemName: "network.badge.shield.half.filled")
                        .font(.system(size: 56, weight: .light))
                        .foregroundStyle(LocusTheme.accentGradient)
                        .symbolEffect(.pulse, options: .repeating.speed(0.35))
                }

                VStack(spacing: 10) {
                    Text("One last switch")
                        .font(.title.weight(.bold))
                    Text("The tunnel is built into Prae Spoof now — no extra VPN app. iOS will ask you to allow one VPN configuration. It carries only this iPhone’s local pairing traffic, so it can start on Wi‑Fi or 5G.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }

                VStack(alignment: .leading, spacing: 13) {
                    tipRow(systemImage: "shippingbox.fill", title: "One app", detail: "Nothing else to install. No LocalDevVPN.")
                    tipRow(systemImage: "hand.raised.fill", title: "Allow once", detail: "Tap Allow on iOS’s VPN prompt. The permission is for Prae Spoof only.")
                    tipRow(systemImage: "antenna.radiowaves.left.and.right", title: "5G ready", detail: "Starts on cellular too — no Wi‑Fi-first workaround.")
                    tipRow(systemImage: "lock.shield.fill", title: "Scoped tunnel", detail: "Routes only 10.7.0.1 to this iPhone. It is not an internet VPN.")
                }
                .padding(18)
                .locusGlass(.regular, tint: LocusTheme.accent.opacity(0.4), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            }
            .padding(.horizontal, 24)

            Spacer()

            VStack(spacing: 10) {
                Button(action: enableBuiltInTunnel) {
                    HStack(spacing: 8) {
                        if isEnablingTunnel {
                            ProgressView()
                                .controlSize(.small)
                                .tint(.black)
                        } else {
                            Image(systemName: "lock.shield.fill")
                        }
                        Text(isEnablingTunnel ? "Waiting for iOS…" : "Allow built-in tunnel")
                            .fontWeight(.bold)
                    }
                    .font(.headline)
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Capsule().fill(LocusTheme.accentGradient))
                    .overlay(Capsule().stroke(Color.white.opacity(0.30), lineWidth: 0.8))
                    .shadow(color: LocusTheme.accent.opacity(0.35), radius: 16, y: 7)
                    .contentShape(Capsule())
                }
                .buttonStyle(LocusPressStyle(pressedScale: 0.97))
                .disabled(isEnablingTunnel)

                Button("Not now — ask me on the first teleport") {
                    onFinished()
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .buttonStyle(.plain)
                .padding(.top, 2)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 26)
        }
    }

    private func enableBuiltInTunnel() {
        guard !isEnablingTunnel else { return }
        isEnablingTunnel = true
        Task { @MainActor in
            let ready = await BuiltInTunnelManager.shared.startForSession()
            isEnablingTunnel = false
            if ready {
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                onFinished()
            } else {
                session.lastError = BuiltInTunnelManager.shared.lastError
                    ?? "Could not start Prae Spoof’s built-in tunnel."
            }
        }
    }

    private func tipRow(systemImage: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .foregroundStyle(LocusTheme.accent)
                .frame(width: 28, height: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - Shared

    private func primaryButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(Capsule().fill(LocusTheme.accentGradient))
                .overlay(Capsule().stroke(Color.white.opacity(0.30), lineWidth: 0.8))
                .shadow(color: LocusTheme.accent.opacity(0.35), radius: 16, y: 7)
                .contentShape(Capsule())
        }
        .buttonStyle(LocusPressStyle(pressedScale: 0.97))
    }

    private func featurePill(_ symbol: String, _ title: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: symbol)
                .font(.caption2.weight(.bold))
                .foregroundStyle(LocusTheme.accent)
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.primary.opacity(0.86))
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .locusGlass(.clear, in: Capsule())
    }
}

// MARK: - Gate

enum SetupGate {
    static let defaultsKey = "locus.setupComplete"
    static let inProgressKey = "locus.setupInProgress"

    static var isComplete: Bool {
        UserDefaults.standard.bool(forKey: defaultsKey)
    }

    static var isInProgress: Bool {
        UserDefaults.standard.bool(forKey: inProgressKey)
    }

    static func markInProgress() {
        UserDefaults.standard.set(true, forKey: inProgressKey)
    }

    static func markComplete() {
        UserDefaults.standard.set(true, forKey: defaultsKey)
        UserDefaults.standard.set(false, forKey: inProgressKey)
    }

    /// Already paired *during* this walkthrough → built-in tunnel page.
    /// Fresh install → welcome. Already-paired upgrades are handled in `LocusApp`.
    static func initialStep(hasPairingFile: Bool) -> SetupFlowView.Step {
        if hasPairingFile, isInProgress { return .tunnel }
        return .welcome
    }
}
