import AppKit
import SwiftUI

struct VisualEffectBackground: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .hudWindow
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow
    var state: NSVisualEffectView.State = .active

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = state
        view.isEmphasized = false
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.state = state
    }
}

struct OverlayView: View {
    @ObservedObject var state: TrackpadState
    @ObservedObject var settings: AppSettings

    // Exact concentric corner geometry: innerRadius = outerRadius - padding
    private let outerRadius: CGFloat = 26
    private let outerPadding: CGFloat = 14
    private var innerRadius: CGFloat { outerRadius - outerPadding } // 12pt

    var body: some View {
        ZStack {
            // Native macOS translucent HUD surface with subtle 1px specular hairline
            VisualEffectBackground(material: .hudWindow, blendingMode: .behindWindow)
                .clipShape(RoundedRectangle(cornerRadius: outerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: outerRadius, style: .continuous)
                        .fill(Color.primary.opacity(0.03))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: outerRadius, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.primary.opacity(0.24), Color.primary.opacity(0.08)],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 1
                        )
                )

            // Main control surface
            VStack(spacing: 10) {
                topButtonsRow
                HStack(spacing: 10) {
                    verticalSlider(
                        value: state.brightness,
                        icon: "sun.max.fill",
                        tint: Color.orange,
                        isActive: state.activeZone == .brightness
                    )
                    centerCanvasPreview
                    verticalSlider(
                        value: state.isMuted ? 0 : state.volume,
                        icon: state.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill",
                        tint: Color.accentColor,
                        isActive: state.activeZone == .volume
                    )
                }
            }
            .padding(outerPadding)

            // Subtle live touch indicator across the trackpad coordinate space
            GeometryReader { geo in
                if let pos = state.currentTouch {
                    let dotTint = state.activeZone == .drawCanvas ? settings.inkColor.color : Color.accentColor
                    ZStack {
                        Circle()
                            .fill(dotTint.opacity(0.22))
                            .frame(width: 26, height: 26)
                        Circle()
                            .fill(Color.white)
                            .frame(width: 10, height: 10)
                            .shadow(color: Color.black.opacity(0.3), radius: 3, y: 1)
                    }
                    .position(
                        x: pos.x * geo.size.width,
                        y: (1.0 - pos.y) * geo.size.height
                    )
                }
            }
            .allowsHitTesting(false)

            // Active action confirmation pill (>= 11pt HIG-legible, progressive disclosure)
            if let text = state.toastText, let symbol = state.toastSymbol {
                HStack(spacing: 7) {
                    Image(systemName: symbol)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                    Text(text)
                        .font(.system(size: 12.5, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(
                    VisualEffectBackground(material: .popover, blendingMode: .withinWindow)
                        .clipShape(Capsule())
                )
                .overlay(Capsule().strokeBorder(Color.primary.opacity(0.18), lineWidth: 1))
                .shadow(color: Color.black.opacity(0.18), radius: 10, y: 4)
                .transition(.scale(scale: 0.94).combined(with: .opacity))
            }
        }
        .frame(width: 520, height: 320)
        .opacity(settings.overlayOpacity)
        .shadow(color: Color.black.opacity(0.30), radius: 22, y: 10)
        .animation(.spring(response: 0.20, dampingFraction: 0.86), value: state.activeZone)
        .animation(.easeOut(duration: 0.14), value: state.toastText)
    }

    private var topButtonsRow: some View {
        HStack(spacing: 8) {
            ForEach(TopButton.allCases) { slot in
                topButtonTile(for: slot)
            }
        }
    }

    private func topButtonTile(for slot: TopButton) -> some View {
        let action = settings.action(for: slot)
        let isPressed = state.highlightedButton == slot
        let isMuteLit = action == .toggleMute && state.isMuted
        let isInkOffLit = action == .toggleOnScreenInk && !settings.drawOnScreen
        let displayTitle = action == .cycleInkMode ? settings.inkMode.shortName : action.title

        let fgColor: Color
        if isPressed {
            fgColor = Color.white
        } else if isMuteLit {
            fgColor = Color.red
        } else if action == .none {
            fgColor = Color.secondary.opacity(0.5)
        } else {
            fgColor = Color.primary
        }

        let bgFill: Color
        if isPressed {
            bgFill = Color.accentColor
        } else if isMuteLit {
            bgFill = Color.red.opacity(0.18)
        } else if isInkOffLit {
            bgFill = Color.orange.opacity(0.18)
        } else {
            bgFill = Color.primary.opacity(0.07)
        }

        let borderColor: Color
        if isPressed {
            borderColor = Color.white.opacity(0.35)
        } else if isMuteLit {
            borderColor = Color.red.opacity(0.45)
        } else {
            borderColor = Color.primary.opacity(0.11)
        }

        return HStack(spacing: 6) {
            if action == .cycleInkColor {
                Circle()
                    .fill(settings.inkColor.color)
                    .frame(width: 10, height: 10)
                    .overlay(Circle().strokeBorder(Color.primary.opacity(0.25), lineWidth: 0.75))
            } else {
                Image(systemName: action.symbolName)
                    .font(.system(size: 13, weight: .medium))
            }
            Text(displayTitle)
                .font(.system(size: 12, weight: .medium))
                .lineLimit(1)
        }
        .foregroundStyle(fgColor)
        .frame(maxWidth: .infinity)
        .frame(height: 54)
        .background(
            RoundedRectangle(cornerRadius: innerRadius, style: .continuous)
                .fill(bgFill)
                .overlay(
                    RoundedRectangle(cornerRadius: innerRadius, style: .continuous)
                        .strokeBorder(borderColor, lineWidth: 1)
                )
        )
        .scaleEffect(isPressed ? 0.96 : 1.0)
        .animation(.spring(response: 0.16, dampingFraction: 0.75), value: isPressed)
    }

    private func verticalSlider(value: Float, icon: String, tint: Color, isActive: Bool) -> some View {
        GeometryReader { geo in
            let clamped = CGFloat(max(0, min(1, value)))
            let fillHeight = clamped * geo.size.height
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: innerRadius, style: .continuous)
                    .fill(Color.primary.opacity(isActive ? 0.12 : 0.06))

                RoundedRectangle(cornerRadius: innerRadius, style: .continuous)
                    .fill(tint.opacity(isActive ? 0.85 : 0.52))
                    .frame(height: fillHeight)

                // Subtle 16-pip macOS notch markers
                VStack(spacing: 0) {
                    ForEach(0..<16, id: \.self) { _ in
                        Spacer()
                        Rectangle()
                            .fill(Color.primary.opacity(0.08))
                            .frame(height: 1)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .opacity(isActive ? 0.8 : 0.3)

                VStack {
                    Text("\(Int(round(value * 100)))%")
                        .font(.system(size: 11, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                        .padding(.top, 9)
                    Spacer()
                    Image(systemName: icon)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(isActive ? .white : .primary)
                        .padding(.bottom, 11)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: innerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: innerRadius, style: .continuous)
                    .strokeBorder(isActive ? tint.opacity(0.8) : Color.primary.opacity(0.11), lineWidth: 1)
            )
            .animation(.easeOut(duration: 0.06), value: value)
        }
        .frame(width: 58)
    }

    private var centerCanvasPreview: some View {
        ZStack {
            RoundedRectangle(cornerRadius: innerRadius, style: .continuous)
                .fill(Color.primary.opacity(state.activeZone == .drawCanvas ? 0.08 : 0.04))
                .overlay(
                    RoundedRectangle(cornerRadius: innerRadius, style: .continuous)
                        .strokeBorder(
                            state.activeZone == .drawCanvas
                                ? settings.inkColor.color.opacity(0.48)
                                : Color.primary.opacity(0.10),
                            lineWidth: 1
                        )
                )

            // Mirrored live screen strokes inside the HUD pad
            GeometryReader { geo in
                ForEach(state.screenStrokes) { stroke in
                    mirroredPath(points: stroke.points, size: geo.size)
                        .stroke(
                            stroke.color.color.opacity(stroke.opacity * (stroke.mode == .highlighter ? 0.45 : 0.9)),
                            style: StrokeStyle(lineWidth: stroke.mode == .highlighter ? 8 : 2.5, lineCap: .round, lineJoin: .round)
                        )
                }
                if !state.activeCanvasStroke.isEmpty {
                    mirroredPath(points: state.activeCanvasStroke, size: geo.size)
                        .stroke(
                            settings.inkColor.color,
                            style: StrokeStyle(lineWidth: settings.inkMode == .highlighter ? 8 : 3.0, lineCap: .round, lineJoin: .round)
                        )
                }
            }
            .padding(10)

            // Progressive disclosure: shape match pill appears ONLY while actively drawing a match
            if let preview = state.liveShapePreview, settings.enableShapeActions {
                let targetAction = settings.action(for: preview)
                if targetAction != .none {
                    VStack {
                        Spacer()
                        HStack(spacing: 6) {
                            Text(preview.glyph)
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(settings.inkColor.color)
                            Text(targetAction.title)
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(.primary)
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5)
                        .background(
                            VisualEffectBackground(material: .popover, blendingMode: .withinWindow)
                                .clipShape(Capsule())
                        )
                        .overlay(Capsule().strokeBorder(settings.inkColor.color.opacity(0.45), lineWidth: 1))
                        .padding(.bottom, 10)
                    }
                    .allowsHitTesting(false)
                }
            }

            // Minimal idle state — zero clutter, zero static glyph lists, zero micro-badges
            if state.activeCanvasStroke.isEmpty && state.screenStrokes.isEmpty && state.toastText == nil {
                VStack(spacing: 7) {
                    Image(systemName: settings.drawOnScreen ? settings.inkMode.symbolName : "scribble.variable")
                        .font(.system(size: 24, weight: .light))
                        .foregroundStyle(.secondary)
                    Text(settings.drawOnScreen ? settings.inkMode.shortName : "Gesture Pad")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func mirroredPath(points: [CGPoint], size: CGSize) -> Path {
        Path { path in
            let mapped = points.map { CGPoint(x: $0.x * size.width, y: (1.0 - $0.y) * size.height) }
            guard let first = mapped.first else { return }
            path.move(to: first)
            for p in mapped.dropFirst() {
                path.addLine(to: p)
            }
        }
    }
}

struct MiniToastView: View {
    @ObservedObject var state: TrackpadState

    var body: some View {
        if let text = state.toastText, let symbol = state.toastSymbol {
            HStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Color.accentColor)
                Text(text)
                    .font(.system(size: 13, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
            .background(
                VisualEffectBackground(material: .hudWindow, blendingMode: .behindWindow)
                    .clipShape(Capsule())
            )
            .overlay(Capsule().strokeBorder(Color.primary.opacity(0.18), lineWidth: 1))
            .shadow(color: Color.black.opacity(0.24), radius: 12, y: 5)
        } else {
            EmptyView()
        }
    }
}
