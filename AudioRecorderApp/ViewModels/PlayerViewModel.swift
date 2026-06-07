//
//  PlayerViewModel.swift
//  AudioRecorderApp
//
//  Created by Akash S Arjun on 31/05/26.
//

import Foundation
import os.log

// MARK: - PlayerViewModel

@Observable
@MainActor
final class PlayerViewModel {

    // MARK: - Private Logger
    private let log = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "com.app.audiorecorder",
        category:  "PlayerViewModel"
    )

    // MARK: - Identity
    /// The recording this view-model was created for.
    let recording: Recording

    // MARK: - Observable State
    /// Whether the player is currently outputting audio.
    var isPlaying: Bool = false

    /// Current playback head position in seconds.
    var currentTime: TimeInterval = 0

    /// Total duration of the loaded file in seconds.
    var duration: TimeInterval = 0

    /// Fractional playback position in [0.0 … 1.0]. Bound to the slider.
    var progress: Double = 0

    // MARK: - Private State
    private let playerService:  AudioPlayerService
    private var progressTask:   Task<Void, Never>?


    init(
        recording:     Recording,
        playerService: AudioPlayerService = AudioPlayerService()
    ) {
        self.recording     = recording
        self.playerService = playerService
        self.duration      = recording.duration
        load()
        log.info("PlayerViewModel initialised for: \(recording.title)")
    }

    func stop() {
        log.info("stop() — releasing audio resources")
        playerService.stop()
        isPlaying   = false
        currentTime = 0
        progress    = 0
        stopProgressUpdates()
    }

    // MARK: - Playback Controls
    /// Toggles between play and pause.
    func togglePlayPause() {
        if isPlaying {
            log.info("togglePlayPause() → pause")
            playerService.pause()
            isPlaying = false
        } else {
            log.info("togglePlayPause() → play")
            playerService.play()
            isPlaying = true
        }
    }

    func seek(to fraction: Double) {
        let clamped = max(0.0, min(1.0, fraction))
        let time    = clamped * duration
        log.info("seek(to: \(String(format: "%.3f", clamped))) → \(String(format: "%.2f", time))s")
        playerService.seek(to: time)
        currentTime = time
        progress    = clamped
    }

    // MARK: - Private Setup
    private func load() {
        log.info("Loading audio for: \(self.recording.url.lastPathComponent)")
        playerService.load(url: recording.url)
        duration = playerService.duration
        startProgressUpdates()
    }

    // MARK: - Progress Update Loop
    private func startProgressUpdates() {
        progressTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { break }
                self.currentTime = self.playerService.currentTime
                self.isPlaying   = self.playerService.isPlaying
                if self.duration > 0 {
                    self.progress = self.currentTime / self.duration
                }
                try? await Task.sleep(nanoseconds: 100_000_000) // 0.1 s
            }
        }
        log.debug("Progress update loop started")
    }

    private func stopProgressUpdates() {
        progressTask?.cancel()
        progressTask = nil
        log.debug("Progress update loop stopped")
    }
}
