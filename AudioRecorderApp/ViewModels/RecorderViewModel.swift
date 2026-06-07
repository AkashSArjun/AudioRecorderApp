//
//  RecorderViewModel.swift
//  AudioRecorderApp
//
//  Created by Akash S Arjun on 31/05/26.
//

import Foundation
import os.log

// MARK: - RecorderViewModel

/// Drives the recording screen.
///
/// ### Concurrency model
///```
/// User tap
///   └─ @MainActor action method
///        ├─ 1. Mutate UI state instantly (zero button delay)
///        ├─ 2. Task.detached(priority: .userInitiated) — audio operation
///        └─ 3. Task.detached(priority: .utility)       — file I/O / save
/// ```
///
/// ### Recording lifecycle
/// ```
/// idle ──startRecording──▶ recording ──pauseRecording──▶ paused
///                              ▲                              │
///                              └──────resumeRecording─────────┘
///
/// recording │ paused ──stopAndSave──▶ [saving…] ──▶ idle
///                                                      │
///                           pendingStart? ─────────────┘  (auto-start)
/// ```
///
@Observable
@MainActor
final class RecorderViewModel {

    // MARK: - Private Logger
    private let log = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "com.app.audiorecorder",
        category:  "RecorderViewModel"
    )

    // MARK: - Observable UI State
    /// `true` while `AVAudioRecorder` is actively writing audio.
    var isRecording: Bool = false

    /// `true` from the moment a session starts until `stopAndSave()` fully
    /// resets — covers both the recording and paused sub-states.
    var sessionInProgress: Bool = false

    /// Latest normalised amplitude sample in [0.0 … 1.0]. Drives WaveformView.
    var meteringLevel: Float = 0.0

    /// All persisted recordings, newest first.
    var recordings: [Recording] = []

    /// Human-readable error to surface in an alert.
    var errorMessage: String?

    /// `true` while a background save is running.
    var isSaving: Bool = false
    
    var elapsedSeconds: TimeInterval = 0

    var elapsedTimeFormatted: String {
        let total = Int(elapsedSeconds)
        let m = total / 60
        let s = total % 60
        return String(format: "%02d:%02d", m, s)
    }

    // MARK: - Dependencies
    private let recorderService: AudioRecorderService
    private let recordingStore:  RecordingStore
    private let sessionActor:    AudioSessionActor

    // MARK: - Private State
    /// Set to `true` when the user taps Record while a save is in progress.
    /// The save task checks this flag on completion and auto-starts a new
    /// session.
    private var pendingStart: Bool = false

    private var waveformTask: Task<Void, Never>?


    init(
        recorderService: AudioRecorderService,
        recordingStore:  RecordingStore,
        sessionActor:    AudioSessionActor
    ) {
        self.recorderService = recorderService
        self.recordingStore  = recordingStore
        self.sessionActor    = sessionActor
        self.recordings      = recordingStore.recordings
        log.info("RecorderViewModel initialised")
    }

    // MARK: - Public Actions
    /// Primary toggle called by the Record/Pause button.
    ///
    /// State transitions:
    /// - idle             → `startRecording()`
    /// - recording        → `pauseRecording()`
    /// - paused           → `resumeRecording()`
    /// - saving (isSaving) → sets `pendingStart = true` (queued)
    func toggleRecordPause() {
        log.info("toggleRecordPause() — isRecording: \(self.isRecording), sessionInProgress: \(self.sessionInProgress), isSaving: \(self.isSaving)")

        if isSaving {
            // Queue the start; it fires automatically after the save completes.
            pendingStart = true
            log.info("Save in progress — recording queued (pendingStart = true)")
            return
        }

        if sessionInProgress {
            isRecording ? pauseRecording() : resumeRecording()
        } else {
            startRecording()
        }
    }

    func stopAndSave() {
        log.info("stopAndSave() called")
        stopRecording()
    }

    func deleteRecording(at offsets: IndexSet) {
        log.info("deleteRecording(at:) — count: \(offsets.count)")
        recordingStore.delete(at: offsets)
        recordings = recordingStore.recordings
    }

    // MARK: - Private Recording Flow
    private func startRecording() {
        log.info("startRecording()")

        // ── 1. Claim the actor slot (non-blocking guard) ──────────────────
        Task.detached(priority: .userInitiated) { [weak self] in
            guard let self else { return }
            let granted = await self.sessionActor.beginOperation()
            guard granted else {
                await MainActor.run {
                    self.log.warning("startRecording() aborted — session busy")
                    self.errorMessage = "Audio session is busy. Please try again."
                }
                return
            }

            // ── 2. Activate AVAudioSession ─────────────────────────────────
            do {
                try await self.sessionActor.activateForRecording()
            } catch {
                await self.sessionActor.endOperation()
                await MainActor.run {
                    self.log.error("AVAudioSession activation failed: \(error.localizedDescription)")
                    self.errorMessage = "Could not activate audio session: \(error.localizedDescription)"
                }
                return
            }

            // ── 3. Update UI first, then start the recorder ────────────────
            await MainActor.run {
                self.isRecording      = true
                self.sessionInProgress = true
                self.startWaveformUpdates()
            }

            do {
                _ = try await MainActor.run { try self.recorderService.startRecording() }
                self.log.info("AVAudioRecorder started successfully")
            } catch {
                await self.sessionActor.endOperation()
                await MainActor.run {
                    self.log.error("AVAudioRecorder failed to start: \(error.localizedDescription)")
                    self.isRecording       = false
                    self.sessionInProgress = false
                    self.stopWaveformUpdates()
                    self.errorMessage = "Failed to start recording: \(error.localizedDescription)"
                }
            }
        }
    }

    private func pauseRecording() {
        log.info("pauseRecording()")

        // ── 1. UI first ────────────────────────────────────────────────────
        isRecording   = false
        meteringLevel = 0.0
        stopWaveformUpdates()

        // ── 2. Audio operation on background task ──────────────────────────
        let recorder = recorderService.audioRecorder
        Task.detached(priority: .userInitiated) {
            recorder?.pause()
        }
    }

    
    private func resumeRecording() {
        log.info("resumeRecording()")

        // ── 1. UI first ────────────────────────────────────────────────────
        isRecording = true
        startWaveformUpdates()

        // ── 2. Audio operation on background task ──────────────────────────
        let recorder = recorderService.audioRecorder
        Task.detached(priority: .userInitiated) {
            recorder?.record()
        }
    }

    private func stopRecording() {
        
        elapsedSeconds = 0
        // ── 1. Stop the recorder and capture the result synchronously ──────
        guard let result = recorderService.stopRecording() else {
            log.warning("stopRecording() — no active session to stop")
            return
        }

        // ── 2. Reset UI state immediately on @MainActor ────────────────────
        isRecording       = false
        sessionInProgress = false
        meteringLevel     = 0.0
        isSaving          = true
        stopWaveformUpdates()

        log.info("Recorder stopped — scheduling background save")

        // Capture values for the detached task.
        let url          = result.url
        let duration     = result.duration
        let count        = recordingStore.recordings.count + 1
        let sessionActor = self.sessionActor
        let log          = self.log

        // ── 3. Persist on utility task — never blocks UI ───────────────────
        Task.detached(priority: .utility) { [weak self] in
            guard let self else { return }

            let recording = Recording(
                id:        UUID(),
                title:     "Recording \(count)",
                url:       url,
                duration:  duration,
                createdAt: Date()
            )

            // Add to store (store handles background JSON write internally).
            await MainActor.run {
                self.recordingStore.add(recording: recording)
                self.recordings = self.recordingStore.recordings
            }

            log.info("Recording saved: \(recording.title)")

            // Release the audio session.
            await sessionActor.deactivate()
            await sessionActor.endOperation()

            // ── 4. Check pending start ─────────────────────────────────────
            await MainActor.run {
                self.isSaving = false
                if self.pendingStart {
                    self.pendingStart = false
                    log.info("pendingStart detected — auto-starting new session")
                    self.startRecording()
                }
            }
        }
    }

    // MARK: - Waveform Update Loop
    private func startWaveformUpdates() {
        waveformTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { break }
                self.meteringLevel = self.recorderService.meteringLevel
                if self.isRecording {
                    self.elapsedSeconds += 0.016 // ~60fps tick
                }
                try? await Task.sleep(nanoseconds: 16_666_667)
            }
        }
        log.debug("Waveform update loop started")
    }

    private func stopWaveformUpdates() {
        waveformTask?.cancel()
        waveformTask = nil
        log.debug("Waveform update loop stopped")
    }
}
