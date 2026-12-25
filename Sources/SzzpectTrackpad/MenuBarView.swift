import AppKit
import SwiftUI

/// Minimal Control Center-style menu bar popover containing only the 4-5 essential daily controls.
/// All advanced tuning, remapping, and diagnostics live inside Settings.
struct MenuBarView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var state: TrackpadState
    var onRequestAccessibility: () -> Void
    var onTogglePreview: () -> Void
    var onOpenSettings: () -> Void
    var onQuit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // 1. Active status + Enable/Disable toggle showing current trigger shortcut
            HStack(spacing: 10) {
                Image(systemName: "rectangle.and.hand.point.up.left.filled")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(settings.isEnabled ? Color.accentColor : Color.secondary)
                VStack(alignment: .leading, spacing: 1) {
                    Text("szzpect trackpad")
                        .font(.system(size: 13, weight: .semibold))
                    Text(settings.isEnabled ? "Hold \(settings.triggerKey.displayName)" : "Paused")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("", isOn: $settings.isEnabled)
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .controlSize(.small)
            }

            // 2. Permission warning banner (shown ONLY if Accessibility is missing)
            if !state.accessibilityGranted {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(Color.orange)
                    Text("Accessibility needed for cursor lock")
                        .font(.system(size: 11))
                        .foregroundStyle(.primary)
                    Spacer()
                    Button("Grant") {
                        onRequestAccessibility()
                    }
                    .controlSize(.mini)
                    .buttonStyle(.borderedProminent)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.orange.opacity(0.14))
                )
            }

            Divider()

            // 3. Max 3 quick toggles: Haptics, Screen Annotation, Writing Sound
            VStack(spacing: 8) {
                quickToggleRow(
                    title: "Haptics",
                    icon: "waveform.path",
                    isOn: Binding(
                        get: { settings.hapticStrength != .off },
                        set: { settings.hapticStrength = $0 ? .crisp : .off }
                    )
                )
                quickToggleRow(
                    title: "Screen Annotation",
                    icon: "pencil.tip",
                    isOn: $settings.drawOnScreen
                )
                quickToggleRow(
                    title: "Writing Sound",
                    icon: "speaker.wave.2",
                    isOn: Binding(
                        get: { settings.writingSoundStyle != .off },
                        set: { settings.writingSoundStyle = $0 ? .pencil : .off }
                    )
                )
            }

            // Clear button appears only when persistent strokes are actively sitting on screen
            if !state.screenStrokes.isEmpty {
                Button {
                    state.clearScreenDrawings()
                } label: {
                    HStack {
                        Image(systemName: "trash")
                        Text("Clear Screen Ink (\(state.screenStrokes.count))")
                            .monospacedDigit()
                        Spacer()
                    }
                }
                .controlSize(.small)
                .buttonStyle(.bordered)
            }

            Divider()

            // 4. Footer actions: Preview, Settings... (⌘,), Quit (⌘Q)
            HStack(spacing: 8) {
                Button(state.isPreviewMode ? "Hide HUD" : "Preview") {
                    onTogglePreview()
                }
                .controlSize(.small)

                Spacer()

                Button("Settings…") {
                    onOpenSettings()
                }
                .keyboardShortcut(",", modifiers: .command)
                .controlSize(.small)

                Button("Quit") {
                    onQuit()
                }
                .keyboardShortcut("q", modifiers: .command)
                .controlSize(.small)
            }
        }
        .padding(14)
        .frame(width: 280)
    }

    private func quickToggleRow(title: String, icon: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 18)
            Text(title)
                .font(.system(size: 12.5))
            Spacer()
            Toggle("", isOn: isOn)
                .toggleStyle(.switch)
                .labelsHidden()
                .controlSize(.small)
        }
    }
}
