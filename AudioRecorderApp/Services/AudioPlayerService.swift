//
//  AudioPlayerService.swift
//  AudioRecorderApp
//
//  Created by Akash S Arjun on 31/05/26.
//

import AVFoundation
import os.log

// MARK: - AudioPlayerService
@Observable
final class AudioPlayerService: NSObject {

    // MARK: - Private Logger
    private let log = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "com.app.audiorecorder",
        category:  "AudioPlayerService"
    )

    // MARK: - Observable State
    /// `true` while audio is actively outputting.
    var isPlaying: Bool = false

    /// Current playback head position in seconds.
    var currentTime: TimeInterval = 0

    /// Total duration of the loaded file in seconds.
    var duration: TimeInterval = 0

    // MARK: - Private State
    private var audioPlayer:   AVAudioPlayer?
    private var progressTimer: Timer?

    // MARK: - Load
    /// Loads an audio file and prepares it for playback.
    func load(url: URL) {
        log.info("Loading audio: \(url.lastPathComponent)")
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)

            audioPlayer = try AVAudioPlayer(contentsOf: url)
            audioPlayer?.delegate = self
            audioPlayer?.prepareToPlay()
            duration    = audioPlayer?.duration ?? 0
            currentTime = 0

            log.info("Audio loaded — duration: \(String(format: "%.2f", self.duration))s")
        } catch {
            log.error("Failed to load \(url.lastPathComponent): \(error.localizedDescription)")
        }
    }

    // MARK: - Playback Controls
    /// Begins playback from the current position.
    func play() {
        log.info("play()")
        audioPlayer?.play()
        isPlaying = true
        startProgressTimer()
    }

    /// Pauses playback, preserving the current position.
    func pause() {
        log.info("pause()")
        audioPlayer?.pause()
        isPlaying = false
        stopProgressTimer()
    }

    /// Seeks to an absolute time position in seconds.
    ///
    /// - Parameter time: Target playback position in seconds.
    func seek(to time: TimeInterval) {
        log.info("seek(to: \(String(format: "%.2f", time)))")
        audioPlayer?.currentTime = time
        currentTime = time
    }

    /// Stops playback entirely and releases all audio resources.
    /// Safe to call repeatedly or when already stopped.
    func stop() {
        log.info("stop()")
        audioPlayer?.stop()
        audioPlayer = nil
        isPlaying   = false
        currentTime = 0
        stopProgressTimer()
    }

    // MARK: - Progress Timer (plain Timer — zero Combine)
    /// Schedules a repeating timer that fires every 0.1 s on the main run
    /// loop to keep `currentTime` in sync with the underlying player.
    private func startProgressTimer() {
        stopProgressTimer()
        progressTimer = Timer.scheduledTimer(
            withTimeInterval: 0.1,
            repeats: true
        ) { [weak self] _ in
            guard let self, let player = self.audioPlayer else { return }
            self.currentTime = player.currentTime
        }
        log.debug("Progress timer started")
    }

    private func stopProgressTimer() {
        progressTimer?.invalidate()
        progressTimer = nil
        log.debug("Progress timer stopped")
    }
}

// MARK: - AVAudioPlayerDelegate

extension AudioPlayerService: AVAudioPlayerDelegate {

    func audioPlayerDidFinishPlaying(
        _ player: AVAudioPlayer,
        successfully flag: Bool
    ) {
        log.info("Playback finished (successfully: \(flag))")
        isPlaying   = false
        currentTime = 0
        stopProgressTimer()
    }

    func audioPlayerDecodeErrorDidOccur(
        _ player: AVAudioPlayer,
        error: Error?
    ) {
        log.error("Decode error: \(error?.localizedDescription ?? "unknown")")
        isPlaying = false
        stopProgressTimer()
    }
}
