import AppKit
import SwiftUI

struct ScreenStroke: Identifiable {
    let id = UUID()
    var points: [CGPoint] // Normalized [0, 1] x [0, 1] in screen coords (origin bottom-left)
    var color: InkColor
    var mode: InkMode
    var opacity: Double = 1.0
    var createdAt: Date = Date()
}

struct ScreenAnnotationView: View {
    @ObservedObject var state: TrackpadState
    @ObservedObject var settings: AppSettings

    var body: some View {
        GeometryReader { geo in
            ZStack {
                // Committed strokes (permanent ink, highlighter, or fading laser)
                ForEach(state.screenStrokes) { stroke in
                    renderStroke(stroke, in: geo.size)
                }

                // Active stroke being drawn right now
                if !state.activeCanvasStroke.isEmpty {
                    let live = ScreenStroke(
                        points: state.activeCanvasStroke,
                        color: settings.inkColor,
                        mode: settings.inkMode,
                        opacity: 1.0
                    )
                    renderStroke(live, in: geo.size)
                }

                // Live subtle pointer/nib dot while drawing on screen
                if let pos = state.activeCanvasCursor, state.isDrawingOnScreen {
                    let nibColor = settings.inkColor.color
                    ZStack {
                        Circle()
                            .fill(nibColor.opacity(0.28))
                            .frame(width: settings.inkMode == .highlighter ? 34 : 20,
                                   height: settings.inkMode == .highlighter ? 34 : 20)
                        Circle()
                            .fill(Color.white)
                            .frame(width: 7, height: 7)
                            .shadow(color: nibColor, radius: 6)
                    }
                    .position(
                        x: pos.x * geo.size.width,
                        y: (1.0 - pos.y) * geo.size.height
                    )
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func renderStroke(_ stroke: ScreenStroke, in size: CGSize) -> some View {
        let path = smoothPath(points: stroke.points, size: size)
        switch stroke.mode {
        case .laser:
            ZStack {
                path.stroke(
                    stroke.color.color.opacity(0.55 * stroke.opacity),
                    style: StrokeStyle(lineWidth: 11, lineCap: .round, lineJoin: .round)
                )
                .blur(radius: 5)
                path.stroke(
                    Color.white.opacity(0.95 * stroke.opacity),
                    style: StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round)
                )
            }
        case .pen:
            path.stroke(
                stroke.color.color.opacity(stroke.opacity),
                style: StrokeStyle(lineWidth: 4.0, lineCap: .round, lineJoin: .round)
            )
            .shadow(color: stroke.color.color.opacity(0.35 * stroke.opacity), radius: 3)
        case .highlighter:
            path.stroke(
                stroke.color.color.opacity(0.36 * stroke.opacity),
                style: StrokeStyle(lineWidth: 22.0, lineCap: .round, lineJoin: .round)
            )
        }
    }

    private func smoothPath(points: [CGPoint], size: CGSize) -> Path {
        Path { path in
            let mapped = points.map { pt in
                CGPoint(x: pt.x * size.width, y: (1.0 - pt.y) * size.height)
            }
            guard let first = mapped.first else { return }
            if mapped.count == 1 {
                path.addEllipse(in: CGRect(x: first.x - 1.5, y: first.y - 1.5, width: 3, height: 3))
                return
            }
            path.move(to: first)
            if mapped.count == 2 {
                path.addLine(to: mapped[1])
                return
            }
            for i in 1..<(mapped.count - 1) {
                let mid = CGPoint(
                    x: (mapped[i].x + mapped[i + 1].x) * 0.5,
                    y: (mapped[i].y + mapped[i + 1].y) * 0.5
                )
                path.addQuadCurve(to: mid, control: mapped[i])
            }
            if let last = mapped.last {
                path.addLine(to: last)
            }
        }
    }
}

final class ScreenAnnotationWindow: NSPanel {
    init(state: TrackpadState, settings: AppSettings) {
        let screenFrame = (NSScreen.main ?? NSScreen.screens.first)?.frame
            ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        super.init(
            contentRect: screenFrame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        isFloatingPanel = true
        level = .screenSaver // Above normal windows & floating HUD
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]

        let rootView = ScreenAnnotationView(state: state, settings: settings)
        let hostingView = NSHostingView(rootView: rootView)
        hostingView.frame = screenFrame
        contentView = hostingView
    }

    func syncFrameToMainScreen() {
        let mouse = NSEvent.mouseLocation
        let target = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) })
            ?? NSScreen.main
            ?? NSScreen.screens.first
        guard let screen = target else { return }
        if frame != screen.frame {
            setFrame(screen.frame, display: true)
            contentView?.frame = NSRect(origin: .zero, size: screen.frame.size)
        }
    }

    func show() {
        syncFrameToMainScreen()
        orderFrontRegardless()
    }

    func hide() {
        orderOut(nil)
    }
}
