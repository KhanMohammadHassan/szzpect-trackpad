import AppKit
import SwiftUI

final class OverlayWindow: NSPanel {
    private let settings: AppSettings

    init(state: TrackpadState, settings: AppSettings) {
        self.settings = settings
        // Extra 28pt perimeter padding ensures SwiftUI's soft drop shadow never clips at window edges
        let frame = NSRect(x: 0, y: 0, width: 576, height: 376)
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
            .padding(28)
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
            y = vf.minY + max(42, vf.height * 0.10)
        case .center:
            y = vf.midY - frame.height / 2
        case .topCenter:
            y = vf.maxY - frame.height - max(32, vf.height * 0.06)
        }
        setFrameOrigin(NSPoint(x: x, y: y))
    }

    func showHUD() {
        reposition()
        alphaValue = 0
        orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.14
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
        let frame = NSRect(x: 0, y: 0, width: 320, height: 88)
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
            .padding(20)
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
            setFrameOrigin(NSPoint(x: vf.midX - frame.width / 2, y: vf.minY + 56))
        }
        orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.12
            animator().alphaValue = 1
        }
    }

    func hideToast() {
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.16
            animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            self?.orderOut(nil)
        })
    }
}
