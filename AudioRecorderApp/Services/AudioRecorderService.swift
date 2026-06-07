//
//  AudioRecorderService.swift
//  AudioRecorderApp
//
//  Created by Akash S Arjun on 31/05/26.
//

import AVFoundation
import os.log

// MARK: - AudioRecorderService

@Observable
final class AudioRecorderService: NSObject {

    // MARK: - Private Logger

    private let log = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "com.app.audiorecorder",
        category:  "AudioRecorderService"
    )

    // MARK: - Observable State
    /// `true` while `AVAudioRecorder` is actively writing audio.
    var isRecording: Bool = false

    /// Normalized average-power level in [0.0 … 1.0].
    /// Updated by `CADisplayLink` at the display refresh rate (~60 fps).
    var meteringLevel: Float = 0.0

    // MARK: - Internal State
    /// Exposed `internal` so `RecorderViewModel` can call
    /// `audioRecorder?.pause()` / `audioRecorder?.record()` directly.
    var audioRecorder: AVAudioRecorder?

    // MARK: - Private State
    private var displayLink:    CADisplayLink?
    private var currentFileURL: URL?

    // MARK: - Start Recording
    /// Begins writing audio to a new `.m4a` file in the Documents directory.
    func startRecording() throws -> URL {
        log.info("startRecording() called")

        let fileName = "recording_\(UUID().uuidString).m4a"
        let url = FileManager.default
            .urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(fileName)

        let settings: [String: Any] = [
            AVFormatIDKey:             Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey:           44_100,
            AVNumberOfChannelsKey:     1,
            AVEncoderAudioQualityKey:  AVAudioQuality.high.rawValue
        ]

        audioRecorder = try AVAudioRecorder(url: url, settings: settings)
        audioRecorder?.delegate = self
        audioRecorder?.isMeteringEnabled = true
        audioRecorder?.record()

        currentFileURL = url
        isRecording    = true
        startMetering()

        log.info("Recording started — file: \(fileName)")
        return url
    }

    // MARK: - Stop Recording
    func stopRecording() -> (url: URL, duration: TimeInterval)? {
        guard let recorder = audioRecorder, let url = currentFileURL else {
            log.warning("stopRecording() called with no active session")
            return nil
        }

        let duration = recorder.currentTime
        recorder.stop()
        stopMetering()

        isRecording    = false
        audioRecorder  = nil
        currentFileURL = nil

        log.info("Recording stopped — duration: \(String(format: "%.2f", duration))s")
        return (url, duration)
    }

    // MARK: - CADisplayLink Metering
    private func startMetering() {
        displayLink = CADisplayLink(target: self, selector: #selector(updateMeters))
        displayLink?.preferredFrameRateRange = CAFrameRateRange(
            minimum: 30, maximum: 60, preferred: 60
        )
        displayLink?.add(to: .main, forMode: .common)
        log.debug("CADisplayLink metering started")
    }

    private func stopMetering() {
        displayLink?.invalidate()
        displayLink   = nil
        meteringLevel = 0.0
        log.debug("CADisplayLink metering stopped")
    }

    /// Called at the display refresh rate (~60 fps).
    /// Maps average power from dB range [−60, 0] → linear [0.0, 1.0].
    @objc private func updateMeters() {
        guard let recorder = audioRecorder, recorder.isRecording else { return }
        recorder.updateMeters()
        let db        = recorder.averagePower(forChannel: 0)
        meteringLevel = max(0.0, (db + 60) / 60)
    }
}

// MARK: - AVAudioRecorderDelegate
extension AudioRecorderService: AVAudioRecorderDelegate {

    func audioRecorderDidFinishRecording(
        _ recorder: AVAudioRecorder,
        successfully flag: Bool
    ) {
        if !flag {
            log.error("AVAudioRecorder finished unsuccessfully")
            isRecording = false
            stopMetering()
        }
    }

    func audioRecorderEncodeErrorDidOccur(
        _ recorder: AVAudioRecorder,
        error: Error?
    ) {
        log.error("AVAudioRecorder encode error: \(error?.localizedDescription ?? "unknown")")
        isRecording = false
        stopMetering()
    }
}
