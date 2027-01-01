import AppKit
import SwiftUI

enum HUDTheme {
    static let accentMint = Color(red: 0.25, green: 0.87, blue: 0.74)
    static let accentSky = Color(red: 0.36, green: 0.72, blue: 0.98)
    static let accentAmber = Color(red: 0.96, green: 0.74, blue: 0.34)
    static let accentCoral = Color(red: 0.95, green: 0.43, blue: 0.38)
    static let accentIndigo = Color(red: 0.56, green: 0.54, blue: 0.98)

    static let surfacePrimary = Color(red: 0.07, green: 0.09, blue: 0.12)
    static let surfaceCard = Color.white.opacity(0.055)
    static let surfaceElevated = Color.white.opacity(0.085)
    static let borderHairline = Color.white.opacity(0.12)
    static let textPrimary = Color.white.opacity(0.95)
    static let textSecondary = Color.white.opacity(0.64)
    static let textMuted = Color.white.opacity(0.42)
}

struct VisualEffectGlass: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .hudWindow
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        view.wantsLayer = true
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.state = .active
    }
}

struct AudioLevelBars: View {
    let level: Float
    let color: Color
    let label: String

    private let thresholds: [Float] = [0.08, 0.22, 0.42, 0.68]

    var body: some View {
        HStack(spacing: 4) {
            Text(label)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(HUDTheme.textSecondary)
            HStack(alignment: .bottom, spacing: 2) {
                ForEach(Array(thresholds.enumerated()), id: \.offset) { idx, t in
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(level >= t ? color : Color.white.opacity(0.16))
                        .frame(width: 3, height: CGFloat(5 + idx * 3))
                        .animation(.easeOut(duration: 0.09), value: level)
                }
            }
            .frame(height: 14, alignment: .bottom)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3.5)
        .background(Color.white.opacity(0.05), in: Capsule())
    }
}

struct StatusChip: View {
    let title: String
    let status: PipelineStatus
    var latencyMs: Int? = nil

    private var tint: Color {
        switch status {
        case .idle: return HUDTheme.textMuted
        case .connecting, .thinking: return HUDTheme.accentAmber
        case .listening, .streaming: return HUDTheme.accentMint
        case .ready: return Color(red: 0.38, green: 0.88, blue: 0.58)
        case .error: return HUDTheme.accentCoral
        }
    }

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(tint)
                .frame(width: 6, height: 6)
            Text(title)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(HUDTheme.textSecondary)
            if let ms = latencyMs {
                Text("\(ms)ms")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(HUDTheme.accentMint)
            } else {
                Text(status.label)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(tint)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3.5)
        .background(tint.opacity(0.12), in: Capsule())
        .overlay(Capsule().stroke(tint.opacity(0.28), lineWidth: 0.6))
    }
}
