import AppKit
import SwiftUI

struct OnboardingView: View {
    @ObservedObject var state: TrackpadState
    @ObservedObject var settings: AppSettings
    var onGrantAccessibility: () -> Void
    var onRevealInFinder: () -> Void
    var onFinish: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            // App icon + welcome header
            VStack(spacing: 10) {
                if let icon = NSApp.applicationIconImage {
                    Image(nsImage: icon)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 76, height: 76)
                        .shadow(color: .black.opacity(0.28), radius: 10, y: 4)
                }
                Text("Welcome to szzpect trackpad")
                    .font(.system(size: 20, weight: .bold))
                Text("Hold Option (⌥) to turn your MacBook trackpad into a tactile control pad. Release to return to normal.")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 370)
            }
            .padding(.top, 8)

            // Live system & permission checklist
            VStack(spacing: 10) {
                checkRow(
                    title: "Trackpad Multitouch Sensor",
                    detail: state.multitouchAvailable ? "Ready" : "Not detected (connect a trackpad)",
                    ok: state.multitouchAvailable
                )
                checkRow(
                    title: "Force Touch Haptics",
                    detail: state.actuatorReady ? "Hardware Taptic Engine connected" : "Using macOS system haptics",
                    ok: true
                )
                checkRow(
                    title: "Accessibility Permission",
                    detail: state.accessibilityGranted
                        ? "Granted — cursor lock & shortcuts are ready!"
                        : "Required to lock cursor & trigger shortcuts while holding ⌥",
                    ok: state.accessibilityGranted,
                    highlight: !state.accessibilityGranted
                )
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.primary.opacity(0.05))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                    )
            )

            // Clear action guidance
            if !state.accessibilityGranted {
                VStack(spacing: 8) {
                    Text("Click the button below, then turn ON szzpect trackpad in System Settings. This window updates automatically.")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 370)

                    HStack(spacing: 10) {
                        Button {
                            onGrantAccessibility()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "lock.open.fill")
                                Text("Grant Accessibility Permission")
                            }
                            .frame(minWidth: 215)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)

                        Button("Show in Finder") {
                            onRevealInFinder()
                        }
                        .controlSize(.large)
                    }
                }
            } else {
                VStack(spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.seal.fill")
                            .foregroundStyle(.green)
                        Text("You're all set! Try holding Option (⌥) right now.")
                            .font(.system(size: 13, weight: .semibold))
                    }
                    Button {
                        onFinish()
                    } label: {
                        Text("Finish Setup & Preview")
                            .frame(minWidth: 200)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                }
            }

            Divider()

            HStack {
                if !state.accessibilityGranted {
                    Button("Continue without cursor lock") {
                        onFinish()
                    }
                    .buttonStyle(.link)
                    .font(.system(size: 11.5))
                } else {
                    Text("Find szzpect trackpad anytime in the top-right menu bar.")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text("v\(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.6.0")")
                    .font(.system(size: 11, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(22)
        .frame(width: 460, height: 492)
    }

    private func checkRow(title: String, detail: String, ok: Bool, highlight: Bool = false) -> some View {
        HStack(spacing: 12) {
            Image(systemName: ok ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .font(.system(size: 18))
                .foregroundStyle(ok ? Color.green : Color.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold))
                Text(detail)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(highlight ? Color.orange.opacity(0.10) : Color.clear)
        )
    }
}
