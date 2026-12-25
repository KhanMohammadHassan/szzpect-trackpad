import SwiftUI

struct OverlayView: View {
    @ObservedObject var state: TrackpadState
    @ObservedObject var settings: AppSettings

    private let cornerRadius: CGFloat = 28

    var body: some View {
        ZStack {
            // Translucent dark-glass trackpad surface
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color.black.opacity(0.56), Color.black.opacity(0.42)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.34), Color.white.opacity(0.08)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.2
                        )
                )

            // Main layout: generous upper button bar + left brightness / full canvas / right volume
            VStack(spacing: 12) {
                topButtonsRow
                HStack(spacing: 10) {
                    verticalSlider(
                        value: state.brightness,
                        icon: "sun.max.fill",
                        color: Color(red: 1.0, green: 0.80, blue: 0.25),
                        isActive: state.activeZone == .brightness
                    )
                    centerCanvasPreview
                    verticalSlider(
                        value: state.isMuted ? 0 : state.volume,
                        icon: state.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill",
                        color: Color(red: 0.25, green: 0.84, blue: 1.0),
                        isActive: state.activeZone == .volume
                    )
                }
            }
            .padding(14)

            // Live finger dot across the full normalized trackpad space
            GeometryReader { geo in
                if let pos = state.currentTouch {
                    let dotColor = state.activeZone == .drawCanvas ? settings.inkColor.color : Color.cyan
                    ZStack {
                        Circle()
                            .fill(dotColor.opacity(0.28))
                            .frame(width: 28, height: 28)
                        Circle()
                            .fill(Color.white)
                            .frame(width: 12, height: 12)
                            .shadow(color: dotColor.opacity(0.95), radius: 10)
                    }
                    .position(
                        x: pos.x * geo.size.width,
                        y: (1.0 - pos.y) * geo.size.height
                    )
                }
            }
            .allowsHitTesting(false)

            // Action toast pill
            if let text = state.toastText, let symbol = state.toastSymbol {
                HStack(spacing: 8) {
                    Image(systemName: symbol)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(settings.inkColor.color)
                    Text(text)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 15)
                .padding(.vertical, 8)
                .background(
                    Capsule()
                        .fill(Color.black.opacity(0.82))
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.22), lineWidth: 1))
                )
                .shadow(color: .black.opacity(0.4), radius: 12, y: 4)
                .transition(.scale(scale: 0.92).combined(with: .opacity))
            }
        }
        .frame(width: 520, height: 320)
        .opacity(settings.overlayOpacity)
        .shadow(color: Color.black.opacity(0.48), radius: 30, y: 14)
        .animation(.spring(response: 0.22, dampingFraction: 0.85), value: state.activeZone)
        .animation(.easeOut(duration: 0.16), value: state.toastText)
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
            fgColor = .black
        } else if action == .none {
            fgColor = .white.opacity(0.32)
        } else {
            fgColor = .white.opacity(0.95)
        }

        let bgFill: Color
        if isPressed {
            bgFill = .white
        } else if isMuteLit {
            bgFill = Color(red: 1.0, green: 0.32, blue: 0.36).opacity(0.42)
        } else if isInkOffLit {
            bgFill = Color.orange.opacity(0.28)
        } else {
            bgFill = Color.white.opacity(0.10)
        }

        let borderColor: Color
        if isPressed {
            borderColor = .white.opacity(0.95)
        } else if isMuteLit {
            borderColor = Color(red: 1.0, green: 0.45, blue: 0.48).opacity(0.85)
        } else {
            borderColor = .white.opacity(0.16)
        }

        return HStack(spacing: 6) {
            if action == .cycleInkColor {
                Circle()
                    .fill(settings.inkColor.color)
                    .frame(width: 11, height: 11)
                    .overlay(Circle().strokeBorder(Color.black.opacity(0.25), lineWidth: 0.6))
            } else {
                Image(systemName: action.symbolName)
                    .font(.system(size: 13, weight: .semibold))
            }
            Text(displayTitle)
                .font(.system(size: 12, weight: .semibold))
                .lineLimit(1)
        }
        .foregroundStyle(fgColor)
        .frame(maxWidth: .infinity)
        .frame(height: 58)
        .background(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(bgFill)
                .overlay(
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .strokeBorder(borderColor, lineWidth: (isPressed || isMuteLit) ? 1.6 : 1)
                )
        )
        .scaleEffect(isPressed ? 0.95 : 1.0)
        .animation(.spring(response: 0.15, dampingFraction: 0.72), value: isPressed)
    }

    private func verticalSlider(value: Float, icon: String, color: Color, isActive: Bool) -> some View {
        GeometryReader { geo in
            let clamped = CGFloat(max(0, min(1, value)))
            let fillHeight = clamped * geo.size.height
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(Color.white.opacity(isActive ? 0.14 : 0.06))

                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [color.opacity(isActive ? 0.92 : 0.65), color.opacity(isActive ? 0.65 : 0.38)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(height: fillHeight)
                    .shadow(color: isActive ? color.opacity(0.55) : .clear, radius: 10)

                VStack(spacing: 0) {
                    ForEach(0..<16, id: \.self) { _ in
                        Spacer()
                        Rectangle()
                            .fill(Color.black.opacity(0.18))
                            .frame(height: 1)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .opacity(isActive ? 0.65 : 0.25)

                VStack {
                    Text("\(Int(round(value * 100)))%")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.95))
                        .padding(.top, 9)
                    Spacer()
                    Image(systemName: icon)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.bottom, 11)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .strokeBorder(isActive ? color.opacity(0.95) : Color.white.opacity(0.14), lineWidth: isActive ? 1.6 : 1)
            )
            .animation(.easeOut(duration: 0.06), value: value)
        }
        .frame(width: 58)
    }

    private var centerCanvasPreview: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.white.opacity(state.activeZone == .drawCanvas ? 0.08 : 0.035))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(
                            state.activeZone == .drawCanvas
                                ? settings.inkColor.color.opacity(0.55)
                                : Color.white.opacity(0.12),
                            style: StrokeStyle(lineWidth: 1, dash: [5, 5])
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
                        .shadow(color: settings.inkColor.color.opacity(0.8), radius: 5)
                }
            }
            .padding(10)

            // Live shape recognition pill while drawing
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
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color.black.opacity(0.75)))
                        .overlay(Capsule().strokeBorder(settings.inkColor.color.opacity(0.55), lineWidth: 1))
                        .padding(.bottom, 10)
                    }
                    .allowsHitTesting(false)
                }
            }

            if state.activeCanvasStroke.isEmpty && state.screenStrokes.isEmpty && state.toastText == nil {
                VStack(spacing: 8) {
                    Image(systemName: settings.drawOnScreen ? settings.inkMode.symbolName : "scribble.variable")
                        .font(.system(size: 24, weight: .light))
                        .foregroundStyle(settings.inkColor.color.opacity(0.85))
                    Text(settings.drawOnScreen ? "Live Screen \(settings.inkMode.shortName)" : "Shapes Only (Screen Ink Off)")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.75))
                    if settings.enableShapeActions {
                        Text("○  □  →  ←  ↑  ↓  ∨  ∧  Z  L")
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(0.45))
                    }
                    HStack(spacing: 6) {
                        badge(state.isPreviewMode ? "PREVIEW" : "HOLD \(settings.triggerKey.shortBadge)")
                        if settings.drawOnScreen {
                            badge(settings.persistMarks ? "PERSIST" : String(format: "FADE %.2fs", settings.strokeFadeDuration))
                        } else {
                            badge("NO INK")
                        }
                        badge(settings.writingSoundStyle == .off ? "NO SOUND" : settings.writingSoundStyle.rawValue.uppercased())
                    }
                    .padding(.top, 2)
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

    private func badge(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 8.5, weight: .bold, design: .rounded))
            .tracking(0.8)
            .foregroundStyle(.white.opacity(0.58))
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(
                Capsule()
                    .fill(Color.white.opacity(0.08))
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 0.6))
            )
    }
}

struct MiniToastView: View {
    @ObservedObject var state: TrackpadState

    var body: some View {
        if let text = state.toastText, let symbol = state.toastSymbol {
            HStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.cyan)
                Text(text)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
            .background(
                Capsule()
                    .fill(.ultraThinMaterial)
                    .overlay(Capsule().fill(Color.black.opacity(0.55)))
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.24), lineWidth: 1))
            )
            .shadow(color: .black.opacity(0.35), radius: 14, y: 6)
        } else {
            EmptyView()
        }
    }
}
