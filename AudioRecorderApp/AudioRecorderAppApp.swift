//
//  AudioRecorderAppApp.swift
//  AudioRecorderApp
//
//  Created by Akash S Arjun on 31/05/26.
//

import SwiftUI

// MARK: - AudioRecorderApp

/// Application entry point.
///
/// Constructs the shared dependency graph and injects `AppRouter` into the
/// environment so every descendant view can navigate without coupling to a
/// specific parent.
@main
struct AudioRecorderApp: App {

    // MARK: - Shared State

    /// Single source of truth for navigation across the entire app.
    @State private var router = AppRouter()

    // MARK: - Shared Services

    /// Serialises all AVAudioSession category/activation calls.
    private let sessionActor = AudioSessionActor()

    /// Manages on-disk JSON persistence for recordings.
    private let recordingStore = RecordingStore()

    // MARK: - Scene

    var body: some Scene {
        WindowGroup {
            RecorderView(
                viewModel: RecorderViewModel(
                    recorderService: AudioRecorderService(),
                    recordingStore: recordingStore,
                    sessionActor: sessionActor
                )
            )
            // Inject router so any descendant can read @Environment(AppRouter.self).
            .environment(router)
        }
    }
}
