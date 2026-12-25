import AVFoundation
import Foundation
import os.lock

final class WritingSoundEngine {
    static let shared = WritingSoundEngine()

    private let engine = AVAudioEngine()
    private var sourceNode: AVAudioSourceNode?
    private var isRunning = false

    private var lock = os_unfair_lock_s()
    private var targetGain: Float = 0.0
    private var targetFreqNorm: Float = 0.45
    private var targetPan: Float = 0.0 // -1 (left) .. +1 (right)
    private var currentGain: Float = 0.0
    private var currentPan: Float = 0.0
    private var currentStyle: WritingSoundStyle = .pencil
    private var volumeScale: Float = 0.55
    private var nibImpulseRemaining: Int = 0

    // Audio-thread filter state
    private var rngState: UInt64 = 0x9E3779B97F4A7C15
    private var lp1: Float = 0
    private var lp2: Float = 0
    private var hp1: Float = 0
    private var prevRaw: Float = 0
    private var grainPhase: Float = 0

    private var silenceTimer: Timer?
    private var configObserver: NSObjectProtocol?
    private var lastUpdateTime: CFTimeInterval = 0

    private init() {
        setupAudioGraph()
        configObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange,
            object: engine,
            queue: .main
        ) { [weak self] _ in
            self?.handleAudioConfigChange()
        }
    }

    deinit {
        if let configObserver {
            NotificationCenter.default.removeObserver(configObserver)
        }
        stop()
    }

    private func handleAudioConfigChange() {
        silence()
        let wasRunning = engine.isRunning
        if let node = sourceNode {
            engine.detach(node)
            sourceNode = nil
        }
        engine.stop()
        isRunning = false
        setupAudioGraph()
        if wasRunning {
            ensureStarted()
        }
    }

    private func setupAudioGraph() {
        let outFormat = engine.outputNode.outputFormat(forBus: 0)
        let sampleRate = Float(outFormat.sampleRate > 0 ? outFormat.sampleRate : 48000)
        let stereoFormat = AVAudioFormat(standardFormatWithSampleRate: Double(sampleRate), channels: 2) ?? outFormat

        let node = AVAudioSourceNode(format: stereoFormat) { [weak self] _, _, frameCount, audioBufferList -> OSStatus in
            guard let self else { return noErr }
            let ablPointer = UnsafeMutableAudioBufferListPointer(audioBufferList)

            os_unfair_lock_lock(&self.lock)
            let tGain = self.targetGain
            let tFreq = self.targetFreqNorm
            let tPan = self.targetPan
            let style = self.currentStyle
            let vScale = self.volumeScale
            var impulseLeft = self.nibImpulseRemaining
            self.nibImpulseRemaining = 0
            os_unfair_lock_unlock(&self.lock)

            let attackCoeff: Float = tGain > self.currentGain ? 0.015 : 0.0032

            let (baseCutoff, spanCutoff, hpCoeff, grainRate, grainDepth, levelTrim): (Float, Float, Float, Float, Float, Float)
            switch style {
            case .pencil:
                baseCutoff = 1750; spanCutoff = 3300; hpCoeff = 0.90; grainRate = 215; grainDepth = 0.44; levelTrim = 0.46
            case .marker:
                baseCutoff = 680; spanCutoff = 1350; hpCoeff = 0.72; grainRate = 95; grainDepth = 0.22; levelTrim = 0.48
            case .stylus:
                baseCutoff = 2150; spanCutoff = 1800; hpCoeff = 0.93; grainRate = 130; grainDepth = 0.16; levelTrim = 0.26
            case .off:
                baseCutoff = 1000; spanCutoff = 1000; hpCoeff = 0.9; grainRate = 100; grainDepth = 0; levelTrim = 0
            }

            let cutoffHz = min(sampleRate * 0.42, baseCutoff + tFreq * spanCutoff)
            let rc = 1.0 / (2.0 * Float.pi * cutoffHz)
            let dt = 1.0 / sampleRate
            let alphaLP = dt / (rc + dt)
            let grainStep = (2.0 * Float.pi * (grainRate + tFreq * 140.0)) / sampleRate

            for frame in 0..<Int(frameCount) {
                self.currentGain += (tGain - self.currentGain) * attackCoeff
                self.currentPan += (tPan - self.currentPan) * 0.006

                var mono: Float = 0
                if (self.currentGain > 0.0005 || impulseLeft > 0) && levelTrim > 0 {
                    var x = self.rngState
                    x ^= x << 13
                    x ^= x >> 7
                    x ^= x << 17
                    self.rngState = x
                    let white = (Float(Int64(bitPattern: x) & 0xFFFFFF) / Float(0x800000)) - 1.0

                    self.grainPhase += grainStep
                    if self.grainPhase > 6.2831853 { self.grainPhase -= 6.2831853 }
                    let wobble = 0.5 + 0.5 * sin(self.grainPhase + white * 0.9)
                    let grainMod = (1.0 - grainDepth) + grainDepth * wobble

                    self.hp1 = hpCoeff * (self.hp1 + white - self.prevRaw)
                    self.prevRaw = white
                    self.lp1 += alphaLP * (self.hp1 - self.lp1)
                    self.lp2 += alphaLP * (self.lp1 - self.lp2)

                    let textured = (self.lp2 * 0.72 + self.lp1 * 0.28) * grainMod
                    mono = textured * self.currentGain * levelTrim * vScale

                    // Subtle nib-touch transient on stroke start
                    if impulseLeft > 0 {
                        let env = Float(impulseLeft) / 420.0
                        mono += self.lp1 * env * 0.24 * vScale
                        impulseLeft -= 1
                    }
                    mono = max(-0.85, min(0.85, mono))
                }

                // Equal-power subtle stereo panning
                let leftGain = min(1.0, 1.0 - max(0.0, self.currentPan) * 0.55)
                let rightGain = min(1.0, 1.0 - max(0.0, -self.currentPan) * 0.55)

                if ablPointer.count >= 2 {
                    ablPointer[0].mData?.assumingMemoryBound(to: Float.self)[frame] = mono * leftGain
                    ablPointer[1].mData?.assumingMemoryBound(to: Float.self)[frame] = mono * rightGain
                } else if let buf = ablPointer.first {
                    buf.mData?.assumingMemoryBound(to: Float.self)[frame] = mono
                }
            }
            return noErr
        }

        sourceNode = node
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: stereoFormat)
    }

    private func ensureStarted() {
        guard !isRunning else { return }
        do {
            if !engine.isRunning {
                try engine.start()
            }
            isRunning = true
        } catch {
            isRunning = false
        }
    }

    /// Fires a subtle physical nib-contact transient when a stroke begins.
    func triggerNibTouch(style: WritingSoundStyle, volume: Double, normalizedX: CGFloat = 0.5) {
        guard style != .off, volume > 0.01 else { return }
        ensureStarted()
        guard isRunning else { return }
        os_unfair_lock_lock(&lock)
        currentStyle = style
        volumeScale = Float(max(0, min(1, volume)))
        targetPan = Float((max(0, min(1, normalizedX)) - 0.5) * 0.6)
        nibImpulseRemaining = 420
        os_unfair_lock_unlock(&lock)
        lastUpdateTime = CACurrentMediaTime()
    }

    /// Updates continuous writing sound based on finger speed, contact pressure, and horizontal position.
    func updateStroke(speed: CGFloat, contactSize: Float, normalizedX: CGFloat, style: WritingSoundStyle, volume: Double) {
        guard style != .off, volume > 0.01 else {
            silence()
            return
        }

        ensureStarted()
        guard isRunning else { return }

        let rawSpeed = Float(speed)
        let normSpeed = max(0, min(1, (rawSpeed - 0.03) / 1.45))
        let pressureBoost = max(0.75, min(1.28, contactSize * 0.9))
        let gain = rawSpeed < 0.035 ? 0.0 : pow(normSpeed, 0.72) * pressureBoost
        let clampedGain = min(1.0, gain)
        let freqNorm = max(0.0, min(1.0, normSpeed * 0.85 + (pressureBoost - 0.75) * 0.25))
        let pan = Float((max(0, min(1, normalizedX)) - 0.5) * 0.62)

        os_unfair_lock_lock(&lock)
        currentStyle = style
        volumeScale = Float(max(0, min(1, volume)))
        targetGain = clampedGain
        targetFreqNorm = freqNorm
        targetPan = pan
        os_unfair_lock_unlock(&lock)

        lastUpdateTime = CACurrentMediaTime()

        if silenceTimer == nil {
            silenceTimer = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { [weak self] timer in
                guard let self else {
                    timer.invalidate()
                    return
                }
                let idleFor = CACurrentMediaTime() - self.lastUpdateTime
                if idleFor > 0.06 {
                    self.silence()
                }
                // Pause audio engine after 1.0s of silence so idle CPU drops to 0%
                if idleFor > 1.0 && self.currentGain < 0.001 {
                    timer.invalidate()
                    self.silenceTimer = nil
                    if self.engine.isRunning {
                        self.engine.pause()
                    }
                    self.isRunning = false
                }
            }
        }
    }

    func silence() {
        os_unfair_lock_lock(&lock)
        targetGain = 0.0
        os_unfair_lock_unlock(&lock)
    }

    func stop() {
        silenceTimer?.invalidate()
        silenceTimer = nil
        silence()
        if engine.isRunning {
            engine.stop()
        }
        isRunning = false
    }
}
