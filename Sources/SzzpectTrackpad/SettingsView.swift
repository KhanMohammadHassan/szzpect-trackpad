import SwiftUI

struct SettingsView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var state: TrackpadState

    private let tabs: [(title: String, icon: String)] = [
        ("General", "gearshape"),
        ("Draw & Sound", "pencil.and.outline"),
        ("Haptics", "waveform.path"),
        ("Buttons", "rectangle.grid.2x2"),
        ("Shapes", "scribble.variable")
    ]

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 4) {
                ForEach(0..<tabs.count, id: \.self) { idx in
                    let isSelected = state.selectedSettingsTab == idx
                    Button {
                        state.selectedSettingsTab = idx
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: tabs[idx].icon)
                                .font(.system(size: 11, weight: .medium))
                            Text(tabs[idx].title)
                                .font(.system(size: 12, weight: .medium))
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(isSelected ? Color.primary.opacity(0.11) : Color.clear)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Color.primary.opacity(0.05))
            )

            Group {
                switch state.selectedSettingsTab {
                case 0: generalTab
                case 1: canvasAndSoundTab
                case 2: hapticsTab
                case 3: buttonsTab
                default: shapesTab
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(16)
        .frame(width: 620, height: 620)
    }

    private var generalTab: some View {
        Form {
            Section("Activation") {
                Toggle("Enable szzpect trackpad", isOn: $settings.isEnabled)
                Picker("Trigger key (hold)", selection: $settings.triggerKey) {
                    ForEach(TriggerKey.allCases) { key in
                        Text(key.displayName).tag(key)
                    }
                }
                Toggle("Lock cursor & scrolling while held", isOn: $settings.lockCursorWhenActive)
                Toggle(
                    "Launch at Login",
                    isOn: Binding(
                        get: { settings.launchAtLogin },
                        set: { settings.launchAtLogin = $0 }
                    )
                )
            }

            Section("Overlay") {
                Toggle("Show overlay when pressing trigger key", isOn: $settings.showOverlayOnTrigger)
                if !settings.showOverlayOnTrigger {
                    Toggle("Show mini confirmation pill instead", isOn: $settings.showMiniToastWhenHidden)
                }
                Picker("Overlay position", selection: $settings.hudPosition) {
                    ForEach(HUDPosition.allCases) { pos in
                        Text(pos.displayName).tag(pos)
                    }
                }
                .disabled(!settings.showOverlayOnTrigger)

                HStack {
                    Text("Overlay opacity")
                    Slider(value: $settings.overlayOpacity, in: 0.4...1.0)
                    Text("\(Int(round(settings.overlayOpacity * 100)))%")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .frame(width: 44, alignment: .trailing)
                }
            }

            Section("Edge Sliders") {
                Picker("Slider behavior", selection: $settings.sliderMode) {
                    ForEach(SliderMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                HStack {
                    Text("Edge zone width")
                    Slider(value: $settings.edgeWidth, in: 0.10...0.22)
                    Text("\(Int(round(settings.edgeWidth * 100)))%")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .frame(width: 44, alignment: .trailing)
                }
                if settings.sliderMode == .relative {
                    HStack {
                        Text("Relative sensitivity")
                        Slider(value: $settings.sliderSensitivity, in: 0.6...2.4)
                        Text(String(format: "%.1fx", settings.sliderSensitivity))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .frame(width: 44, alignment: .trailing)
                    }
                }
            }

            Section("System Status & Diagnostics") {
                LabeledContent("Multitouch") {
                    Text(state.multitouchAvailable ? "Connected" : "Unavailable")
                        .foregroundStyle(state.multitouchAvailable ? Color.green : Color.orange)
                }
                LabeledContent("Accessibility") {
                    Text(state.accessibilityGranted ? "Granted" : "Required for cursor lock")
                        .foregroundStyle(state.accessibilityGranted ? Color.green : Color.orange)
                }
                LabeledContent("Haptic Actuator") {
                    Text(state.actuatorReady ? "Hardware Taptic Engine" : "System Fallback")
                        .foregroundStyle(.secondary)
                }
                DisclosureGroup("Live Input Readout", isExpanded: $state.showDiagnostics) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Key: \(state.lastEventDebug)")
                        Text("Touch (\(state.activeTouchCount)): \(state.lastTouchDebug)")
                    }
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
    }

    private var canvasAndSoundTab: some View {
        Form {
            Section("Live Screen Annotation") {
                Toggle("Draw directly on screen over apps", isOn: $settings.drawOnScreen)
                Toggle("Keep marks on screen (never auto-fade)", isOn: $settings.persistMarks)
                if !settings.persistMarks {
                    HStack {
                        Text("Fade out time")
                        Slider(value: $settings.strokeFadeDuration, in: 0.20...2.0)
                        Text(String(format: "%.2fs", settings.strokeFadeDuration))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .frame(width: 52, alignment: .trailing)
                    }
                }
                Picker("Ink mode", selection: $settings.inkMode) {
                    ForEach(InkMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                HStack {
                    Text("Ink color")
                    Spacer()
                    ForEach(InkColor.allCases) { c in
                        Button {
                            settings.inkColor = c
                        } label: {
                            Circle()
                                .fill(c.color)
                                .frame(width: 22, height: 22)
                                .overlay(
                                    Circle()
                                        .strokeBorder(
                                            settings.inkColor == c ? Color.primary : Color.secondary.opacity(0.35),
                                            lineWidth: settings.inkColor == c ? 2.5 : 1
                                        )
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }

                HStack {
                    Button("Undo Last Stroke") { state.undoLastStroke() }
                    Button("Clear Screen Ink") { state.clearScreenDrawings() }
                }
            }

            Section("Realistic Writing Sound") {
                Picker("Texture", selection: $settings.writingSoundStyle) {
                    ForEach(WritingSoundStyle.allCases) { style in
                        Text(style.displayName).tag(style)
                    }
                }
                HStack {
                    Text("Sound volume")
                    Slider(value: $settings.writingSoundVolume, in: 0.0...1.0)
                    Text("\(Int(round(settings.writingSoundVolume * 100)))%")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .frame(width: 44, alignment: .trailing)
                }
                .disabled(settings.writingSoundStyle == .off)

                Button("Preview Writing Sound") {
                    WritingSoundEngine.shared.updateStroke(
                        speed: 0.85,
                        contactSize: 1.0,
                        normalizedX: 0.5,
                        style: settings.writingSoundStyle == .off ? .pencil : settings.writingSoundStyle,
                        volume: max(0.35, settings.writingSoundVolume)
                    )
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        WritingSoundEngine.shared.silence()
                    }
                }
                .controlSize(.small)
            }
        }
        .formStyle(.grouped)
    }

    private var hapticsTab: some View {
        Form {
            Section("Force Touch Actuator") {
                HStack {
                    Circle()
                        .fill(state.actuatorReady ? Color.green : Color.orange)
                        .frame(width: 8, height: 8)
                    Text(state.actuatorReady ? "Hardware Taptic Engine Connected" : "Using System Haptic Fallback")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }

                Picker("Intensity", selection: $settings.hapticStrength) {
                    ForEach(HapticStrength.allCases) { level in
                        Text(level.displayName).tag(level)
                    }
                }
                .pickerStyle(.segmented)
            }

            Section("Feedback Events") {
                Toggle("Trigger activation & release pulse", isOn: $settings.hapticsOnActivation)
                Toggle("Slider 1/16 notches & 0%/100% bounds", isOn: $settings.hapticsOnSliders)
                Toggle("Top button clicks & tile crossing ticks", isOn: $settings.hapticsOnButtons)
                Toggle("Paper-grain writing texture ticks", isOn: $settings.hapticsOnWriting)
            }
            .disabled(settings.hapticStrength == .off)

            Section("Test Haptics") {
                HStack(spacing: 8) {
                    Button("Activation") { HapticEngine.shared.play(.activation, settings: settings, force: true) }
                    Button("Tick") { HapticEngine.shared.play(.sliderTick, settings: settings, force: true) }
                    Button("Boundary") { HapticEngine.shared.play(.sliderBoundary, settings: settings, force: true) }
                    Button("Button") { HapticEngine.shared.play(.buttonPress, settings: settings, force: true) }
                    Button("Grain") { HapticEngine.shared.play(.paperGrain, settings: settings, force: true) }
                    Button("Shape") { HapticEngine.shared.play(.shapeConfirm, settings: settings, force: true) }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .formStyle(.grouped)
    }

    private var buttonsTab: some View {
        Form {
            Section("Upper Tap Buttons (Top 26% — Press Only, No Drawing)") {
                ForEach(TopButton.allCases) { slot in
                    Picker(
                        "Button \(slot.rawValue + 1)",
                        selection: Binding(
                            get: { settings.action(for: slot) },
                            set: { settings.setAction($0, for: slot) }
                        )
                    ) {
                        ForEach(TrackpadAction.allCases) { action in
                            Text(action.fullName).tag(action)
                        }
                    }
                }
            }

            Section {
                Button("Reset Buttons & Shapes to Defaults") {
                    settings.resetMappingsToDefaults()
                }
            }
        }
        .formStyle(.grouped)
    }

    private var shapesTab: some View {
        Form {
            Section("Shape Actions") {
                Toggle("Trigger customizable actions when drawing shapes", isOn: $settings.enableShapeActions)
                Text("Draw cleanly in the center canvas and lift your finger to run the assigned action. Press Esc while holding the trigger key to clear persistent marks.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            Section("Shape Mappings") {
                ForEach(DrawnShape.allCases) { shape in
                    Picker(
                        shape.displayName,
                        selection: Binding(
                            get: { settings.action(for: shape) },
                            set: { settings.setAction($0, for: shape) }
                        )
                    ) {
                        ForEach(TrackpadAction.allCases) { action in
                            Text(action.fullName).tag(action)
                        }
                    }
                }
            }
            .disabled(!settings.enableShapeActions)

            Section {
                Button("Reset All Mappings to Defaults") {
                    settings.resetMappingsToDefaults()
                }
            }
        }
        .formStyle(.grouped)
    }
}
