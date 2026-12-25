import AppKit
import SwiftUI

struct MenuBarView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var state: TrackpadState
    var onRequestAccessibility: () -> Void
    var onTogglePreview: () -> Void
    var onOpenSettings: () -> Void
    var onQuit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                Image(systemName: "rectangle.and.hand.point.up.left.filled")
                    .foregroundStyle(.cyan)
                Text("szzpect trackpad")
                    .font(.system(size: 14, weight: .bold))
                Spacer()
                Toggle("", isOn: $settings.isEnabled)
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .controlSize(.small)
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("Trigger Key (hold to activate)")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                Picker("Trigger", selection: $settings.triggerKey) {
                    ForEach(TriggerKey.allCases) { key in
                        Text(key.displayName).tag(key)
                    }
                }
                .labelsHidden()
            }

            Toggle("Show overlay on key press", isOn: $settings.showOverlayOnTrigger)
                .font(.system(size: 12))
            Toggle("Lock cursor while active", isOn: $settings.lockCursorWhenActive)
                .font(.system(size: 12))

            VStack(alignment: .leading, spacing: 6) {
                Toggle("Draw on screen", isOn: $settings.drawOnScreen)
                    .font(.system(size: 12, weight: .medium))

                if settings.drawOnScreen {
                    Picker("Ink Mode", selection: $settings.inkMode) {
                        ForEach(InkMode.allCases) { mode in
                            Text(mode.shortName).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .controlSize(.small)

                    HStack(spacing: 8) {
                        Text("Color")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                        ForEach(InkColor.allCases) { c in
                            Button {
                                settings.inkColor = c
                            } label: {
                                Circle()
                                    .fill(c.color)
                                    .frame(width: 14, height: 14)
                                    .overlay(
                                        Circle()
                                            .strokeBorder(
                                                settings.inkColor == c ? Color.primary : Color.gray.opacity(0.45),
                                                lineWidth: settings.inkColor == c ? 2 : 0.7
                                            )
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                        Spacer()
                    }

                    Toggle("Keep marks on screen", isOn: $settings.persistMarks)
                        .font(.system(size: 11))
                    if !settings.persistMarks {
                        HStack {
                            Text("Fade")
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                            Slider(value: $settings.strokeFadeDuration, in: 0.20...2.0)
                                .controlSize(.mini)
                            Text(String(format: "%.2fs", settings.strokeFadeDuration))
                                .font(.system(size: 9, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .frame(width: 34, alignment: .trailing)
                        }
                    }

                    if !state.screenStrokes.isEmpty {
                        HStack(spacing: 6) {
                            Button("Undo") { state.undoLastStroke() }
                            Button("Clear Ink (\(state.screenStrokes.count))") { state.clearScreenDrawings() }
                        }
                        .controlSize(.mini)
                    }
                }

                Toggle("Shape actions (○ □ → ← ↑ ↓ ∨ ∧ Z L)", isOn: $settings.enableShapeActions)
                    .font(.system(size: 11))
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Writing Sound")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Picker("Sound", selection: $settings.writingSoundStyle) {
                        ForEach(WritingSoundStyle.allCases) { s in
                            Text(s.displayName).tag(s)
                        }
                    }
                    .labelsHidden()
                    .controlSize(.mini)
                    .frame(width: 128)
                }

                HStack {
                    Text("Haptics")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    if state.actuatorReady {
                        Text("Taptic Ready")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.green)
                    }
                }
                Picker("Haptics", selection: $settings.hapticStrength) {
                    ForEach(HapticStrength.allCases) { level in
                        Text(level.displayName).tag(level)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .controlSize(.small)
            }

            Divider()

            VStack(alignment: .leading, spacing: 5) {
                statusRow(
                    title: "Multitouch",
                    ok: state.multitouchAvailable,
                    okText: "Connected",
                    badText: "Unavailable"
                )
                statusRow(
                    title: "Accessibility",
                    ok: state.accessibilityGranted,
                    okText: "Granted",
                    badText: "Needed to lock cursor"
                )
                if !state.accessibilityGranted {
                    Button("Open Accessibility Settings") {
                        onRequestAccessibility()
                    }
                    .controlSize(.small)
                }

                DisclosureGroup("Diagnostics", isExpanded: $state.showDiagnostics) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Key: \(state.lastEventDebug)")
                        Text("Touch (\(state.activeTouchCount)): \(state.lastTouchDebug)")
                        Text("Actuator: \(state.actuatorReady ? "Hardware OK" : "Fallback")")
                    }
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .padding(.top, 2)
                }
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
            }

            Divider()

            HStack(spacing: 8) {
                Button(state.isPreviewMode ? "Hide Preview" : "Preview") {
                    onTogglePreview()
                }
                Button("Settings...") {
                    onOpenSettings()
                }
                Spacer()
                Button("Quit") {
                    onQuit()
                }
            }
            .controlSize(.small)
        }
        .padding(14)
        .frame(width: 296)
    }

    private func statusRow(title: String, ok: Bool, okText: String, badText: String) -> some View {
        HStack {
            Circle()
                .fill(ok ? Color.green : Color.orange)
                .frame(width: 7, height: 7)
            Text(title)
                .font(.system(size: 11, weight: .medium))
            Spacer()
            Text(ok ? okText : badText)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
        }
    }
}
