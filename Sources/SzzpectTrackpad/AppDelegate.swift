import AppKit
import Combine
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = AppSettings()
    private lazy var state = TrackpadState(settings: settings)
    private lazy var multitouch = MultitouchManager()
    private lazy var eventTap = EventTapManager(settings: settings, state: state)
    private lazy var overlayWindow = OverlayWindow(state: state, settings: settings)
    private lazy var miniToastWindow = MiniToastWindow(state: state)
    private lazy var annotationWindow = ScreenAnnotationWindow(state: state, settings: settings)

    private var settingsWindow: NSWindow?
    private var onboardingWindow: NSWindow?
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var cancellables = Set<AnyCancellable>()
    private var trustPollTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        setupMenuBar()
        setupPipelines()
        observeSystemWake()
        startTrustPolling()

        // Welcome beginners cleanly without stacking a competing system alert on top of OnboardingView;
        // the native Accessibility prompt fires when the user clicks "Grant Accessibility Permission".
        let trusted = EventTapManager.isAccessibilityTrusted(prompt: false)
        state.accessibilityGranted = trusted
        if !trusted || !settings.hasCompletedOnboarding {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
                self?.openOnboardingWindow()
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        trustPollTimer?.invalidate()
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        WritingSoundEngine.shared.stop()
        multitouch.stop()
        eventTap.stop()
    }

    private func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            let image = NSImage(
                systemSymbolName: "rectangle.and.hand.point.up.left.filled",
                accessibilityDescription: "szzpect trackpad"
            )
            image?.isTemplate = true
            button.image = image
            button.action = #selector(togglePopover)
            button.target = self
        }

        let menuView = MenuBarView(
            settings: settings,
            state: state,
            onRequestAccessibility: { [weak self] in
                self?.requestAccessibilityPermission()
            },
            onTogglePreview: { [weak self] in
                guard let self else { return }
                self.state.setPreviewMode(!self.state.isPreviewMode)
            },
            onOpenSettings: { [weak self] in
                self?.openSettingsWindow()
            },
            onQuit: {
                NSApp.terminate(nil)
            }
        )

        popover = NSPopover()
        popover.contentSize = NSSize(width: 280, height: 260)
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(rootView: menuView)
    }

    private func setupPipelines() {
        multitouch.onTouches = { [weak self] touches in
            self?.state.handleTouches(touches)
        }
        multitouch.start()
        state.multitouchAvailable = multitouch.isAvailable
        state.actuatorReady = HapticEngine.shared.isHardwareActuatorReady

        eventTap.onTriggerChanged = { [weak self] held in
            self?.state.setTriggerActive(held)
        }
        eventTap.start()

        state.$isOverlayVisible
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { [weak self] visible in
                if visible {
                    self?.overlayWindow.showHUD()
                } else {
                    self?.overlayWindow.hideHUD()
                }
            }
            .store(in: &cancellables)

        state.$miniToastVisible
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { [weak self] visible in
                if visible {
                    self?.miniToastWindow.showToast()
                } else {
                    self?.miniToastWindow.hideToast()
                }
            }
            .store(in: &cancellables)

        // Show/hide transparent full-screen annotation canvas only while drawing or strokes remain
        Publishers.CombineLatest4(
            state.$isDrawingOnScreen,
            state.$activeCanvasStroke.map(\.isEmpty),
            state.$screenStrokes.map(\.isEmpty),
            settings.$drawOnScreen
        )
        .map { drawing, activeEmpty, strokesEmpty, enabled in
            enabled && (drawing || !activeEmpty || !strokesEmpty)
        }
        .removeDuplicates()
        .receive(on: RunLoop.main)
        .sink { [weak self] shouldShow in
            self?.eventTap.setHasActiveStrokes(shouldShow)
            if shouldShow {
                self?.annotationWindow.show()
            } else {
                self?.annotationWindow.hide()
            }
        }
        .store(in: &cancellables)

        settings.$showOverlayOnTrigger
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.state.syncOverlayVisibilityWithSetting()
            }
            .store(in: &cancellables)

        settings.$persistMarks
            .dropFirst()
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.state.handlePersistSettingChanged()
            }
            .store(in: &cancellables)

        settings.$drawOnScreen
            .dropFirst()
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.state.handleDrawOnScreenChanged()
            }
            .store(in: &cancellables)

        Publishers.CombineLatest3(
            settings.$isEnabled,
            settings.$lockCursorWhenActive,
            settings.$triggerKey
        )
        .receive(on: RunLoop.main)
        .sink { [weak self] _, _, _ in
            self?.eventTap.syncSettingsSnapshot()
        }
        .store(in: &cancellables)

        Publishers.CombineLatest3(
            state.$isTriggerHeld,
            settings.$lockCursorWhenActive,
            settings.$isEnabled
        )
        .dropFirst()
        .receive(on: RunLoop.main)
        .sink { [weak self] held, lockEnabled, appEnabled in
            self?.eventTap.updateCursorLock(shouldLock: held && lockEnabled && appEnabled)
        }
        .store(in: &cancellables)

        settings.$hudPosition
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                if self?.state.isOverlayVisible == true {
                    self?.overlayWindow.reposition()
                }
            }
            .store(in: &cancellables)
    }

    private func observeSystemWake() {
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.willSleepNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.eventTap.unlockCursor()
            self?.state.setTriggerActive(false)
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            self.eventTap.unlockCursor()
            self.multitouch.start()
            self.state.multitouchAvailable = self.multitouch.isAvailable
            self.state.actuatorReady = HapticEngine.shared.isHardwareActuatorReady
            self.eventTap.start()
        }
    }

    private func startTrustPolling() {
        trustPollTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            let trusted = EventTapManager.isAccessibilityTrusted(prompt: false)
            if trusted != self.state.accessibilityGranted {
                self.state.accessibilityGranted = trusted
                if trusted {
                    self.eventTap.start()
                }
            }
        }
    }

    private func requestAccessibilityPermission() {
        _ = EventTapManager.isAccessibilityTrusted(prompt: true)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    private func openOnboardingWindow() {
        if onboardingWindow == nil {
            let view = OnboardingView(
                state: state,
                settings: settings,
                onGrantAccessibility: { [weak self] in
                    self?.requestAccessibilityPermission()
                },
                onRevealInFinder: {
                    NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
                },
                onFinish: { [weak self] in
                    guard let self else { return }
                    self.settings.hasCompletedOnboarding = true
                    self.onboardingWindow?.close()
                    if self.state.accessibilityGranted {
                        self.state.setPreviewMode(true)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
                            self?.state.setPreviewMode(false)
                        }
                    }
                }
            )
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 460, height: 492),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            window.title = "szzpect trackpad Setup"
            window.center()
            window.isReleasedWhenClosed = false
            window.contentViewController = NSHostingController(rootView: view)
            onboardingWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        onboardingWindow?.makeKeyAndOrderFront(nil)
    }

    private func openSettingsWindow() {
        popover.performClose(nil)
        if settingsWindow == nil {
            let view = SettingsView(settings: settings, state: state)
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 620, height: 620),
                styleMask: [.titled, .closable, .miniaturizable],
                backing: .buffered,
                defer: false
            )
            window.title = "szzpect trackpad Settings"
            window.center()
            window.isReleasedWhenClosed = false
            window.contentViewController = NSHostingController(rootView: view)
            settingsWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    @objc private func togglePopover() {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            state.accessibilityGranted = EventTapManager.isAccessibilityTrusted(prompt: false)
            state.actuatorReady = HapticEngine.shared.isHardwareActuatorReady
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        }
    }
}
