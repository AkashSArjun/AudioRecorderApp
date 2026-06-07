//
//  AudioSessionActor.swift
//  AudioRecorderApp
//
//  Created by Akash S Arjun on 31/05/26.
//

import AVFoundation
import os.log

// MARK: - AudioSessionActor

/// Serialises all `AVAudioSession` category and activation calls,
/// eliminating race conditions between concurrent recording and playback
/// operations.
///
/// - Note: All `AVAudioSession` calls are intentionally kept inside the
///   actor so that the session is never touched concurrently.
actor AudioSessionActor {

    // MARK: - Private Logger
    private let log = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "com.app.audiorecorder",
        category:  "AudioSessionActor"
    )

    // MARK: - Private State
    /// `true` while an audio operation is in progress.
    private var operationInProgress: Bool = false

    // MARK: - Public API
    /// Attempts to claim the audio session for exclusive use.
    ///
    /// - Returns: `true` if the caller successfully claimed the session;
    ///   `false` if another operation is already in progress.
    func beginOperation() -> Bool {
        guard !operationInProgress else {
            log.warning("beginOperation() rejected — another operation is in progress")
            return false
        }
        operationInProgress = true
        log.info("Audio session operation begun")
        return true
    }

    /// Releases the audio session so the next operation can proceed.
    func endOperation() {
        operationInProgress = false
        log.info("Audio session operation ended")
    }

    // MARK: - AVAudioSession Helpers
    /// Activates the shared `AVAudioSession` in `.playAndRecord` category.
    ///
    /// - Throws: An `AVFoundation` error if activation fails.
    func activateForRecording() throws {
        log.info("Activating AVAudioSession for recording")
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .default, options: .defaultToSpeaker)
        try session.setActive(true)
        log.info("AVAudioSession activated for recording")
    }

    /// Deactivates the shared `AVAudioSession`, notifying other apps.
    func deactivate() {
        log.info("Deactivating AVAudioSession")
        try? AVAudioSession.sharedInstance().setActive(
            false,
            options: .notifyOthersOnDeactivation
        )
        log.info("AVAudioSession deactivated")
    }

    /// Activates the shared `AVAudioSession` in `.playback` category.
    ///
    /// - Throws: An `AVFoundation` error if activation fails.
    func activateForPlayback() throws {
        log.info("Activating AVAudioSession for playback")
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .default)
        try session.setActive(true)
        log.info("AVAudioSession activated for playback")
    }
}
