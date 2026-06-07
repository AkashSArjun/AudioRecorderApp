//
//  RecordingStore.swift
//  AudioRecorderApp
//
//  Created by Akash S Arjun on 31/05/26.
//

import Foundation
import os.log

// MARK: - RecordingStore

@Observable
final class RecordingStore {

    // MARK: - Private Logger
    private let log = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "com.app.audiorecorder",
        category:  "RecordingStore"
    )

    // MARK: - Observable State
    /// All persisted recordings, newest first.
    var recordings: [Recording] = []

    // MARK: - Private Constants
    private let indexURL: URL = {
        FileManager.default
            .urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("recordings.json")
    }()


    init() {
        load()
    }

    // MARK: - Public API

    /// Inserts a recording at position 0 (newest first) and persists.
    func add(recording: Recording) {
        log.info("Adding recording: \(recording.title)")
        recordings.insert(recording, at: 0)
        persistInBackground()
    }

    func delete(at offsets: IndexSet) {
        offsets.forEach { index in
            let recording = recordings[index]
            log.info("Deleting recording: \(recording.title) — \(recording.url.lastPathComponent)")
            try? FileManager.default.removeItem(at: recording.url)
        }
        recordings.remove(atOffsets: offsets)
        persistInBackground()
    }

    // MARK: - Persistence
    func persistInBackground() {
        let snapshot = recordings
        let url      = indexURL
        let log      = self.log

        Task.detached(priority: .utility) {
            do {
                let data = try JSONEncoder().encode(snapshot)
                try data.write(to: url, options: .atomic)
                log.info("Recordings persisted — count: \(snapshot.count)")
            } catch {
                log.error("Persist failed: \(error.localizedDescription)")
            }
        }
    }

    /// Synchronously reads and decodes `recordings.json`.
    private func load() {
        guard
            let data  = try? Data(contentsOf: indexURL),
            let saved = try? JSONDecoder().decode([Recording].self, from: data)
        else {
            log.info("No existing recordings found — starting fresh")
            return
        }
        recordings = saved
        log.info("Loaded \(saved.count) recording(s) from disk")
    }
}
