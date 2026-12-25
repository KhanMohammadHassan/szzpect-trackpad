import AppKit
import SwiftUI

final class OverlayWindow: NSPanel {
    private let settings: AppSettings

    init(state: TrackpadState, settings: AppSettings) {
        self.settings = settings
        let frame = NSRect(x: 0, y: 0, width: 540, height: 340)
        super.init(
            contentRect: frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        isFloatingPanel = true
        level = .floating
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]

        let rootView = OverlayView(state: state, settings: settings)
            .padding(10)
        let hostingView = NSHostingView(rootView: rootView)
        hostingView.frame = frame
        contentView = hostingView
    }

    private func activeCursorScreen() -> NSScreen? {
        let mouse = NSEvent.mouseLocation
        return NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) })
            ?? NSScreen.main
            ?? NSScreen.screens.first
    }

    func reposition() {
        guard let screen = activeCursorScreen() else { return }
        let vf = screen.visibleFrame
        let x = vf.midX - frame.width / 2
        let y: CGFloat
        switch settings.hudPosition {
        case .bottomCenter:
            y = vf.minY + max(52, vf.height * 0.12)
        case .center:
            y = vf.midY - frame.height / 2
        case .topCenter:
            y = vf.maxY - frame.height - max(42, vf.height * 0.08)
        }
        setFrameOrigin(NSPoint(x: x, y: y))
    }

    func showHUD() {
        reposition()
        alphaValue = 0
        orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.13
            animator().alphaValue = 1
        }
    }

    func hideHUD() {
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.11
            animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            self?.orderOut(nil)
        })
    }
}

final class MiniToastWindow: NSPanel {
    init(state: TrackpadState) {
        let frame = NSRect(x: 0, y: 0, width: 260, height: 52)
        super.init(
            contentRect: frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        isFloatingPanel = true
        level = .floating
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]

        let rootView = MiniToastView(state: state)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        let hostingView = NSHostingView(rootView: rootView)
        hostingView.frame = frame
        contentView = hostingView
    }

    func showToast() {
        let mouse = NSEvent.mouseLocation
        let target = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) })
            ?? NSScreen.main
            ?? NSScreen.screens.first
        if let screen = target {
            let vf = screen.visibleFrame
            setFrameOrigin(NSPoint(x: vf.midX - frame.width / 2, y: vf.minY + 68))
        }
        orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.12
            animator().alphaValue = 1
        }
    }

    func hideToast() {
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.18
            animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            self?.orderOut(nil)
        })
    }
}
