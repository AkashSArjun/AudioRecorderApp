//
//  RecorderView.swift
//  AudioRecorderApp
//
//  Created by Akash S Arjun on 31/05/26.
//

import SwiftUI
import os.log

// MARK: - RecorderView

/// Root view of the application.
///
/// ### Layout (top → bottom)
/// ```
/// NavigationStack
///   └─ ZStack(alignment: .bottom)
///        ├─ Color(.systemBackground)        — clean white canvas
///        ├─ VStack                           — list + bottom padding
///        │    └─ RecordingsListView
///        └─ BottomRecordingCard             — floating card, always visible
///             ├─ PillRecordButton           — capsule with InlinePillWaveform inside
///             └─ DoneButton                 — green, visible when sessionInProgress
/// ```
///
/// ### Navigation
/// Uses `@Environment(AppRouter.self)` — no local `@State` sheet bindings.
/// Tapping a recording calls `router.present(.player(recording))`.
struct RecorderView: View {

    // MARK: - Dependencies
    @State var viewModel: RecorderViewModel

    /// Shared router injected from `AudioRecorderApp`.
    @Environment(AppRouter.self) private var router

    // MARK: - Body
    var body: some View {
        NavigationStack(path: Bindable(router).path) {
            ZStack(alignment: .bottom) {

                // ── Clean background ───────────────────────────────────────
                Color(.systemBackground).ignoresSafeArea()

                // ── Main content ───────────────────────────────────────────
                VStack(spacing: 0) {
                    RecordingsListView(
                        recordings: viewModel.recordings,
                        onDelete:   { viewModel.deleteRecording(at: $0) },
                        onSelect:   { router.present(.player($0)) }
                    )
                    // Reserve space so list content is never hidden behind
                    // the floating bottom card.
                    .padding(.bottom, viewModel.sessionInProgress ? 180 : 120)
                }

                // ── Floating bottom card ───────────────────────────────────
                BottomRecordingCard(viewModel: viewModel)
            }
            .navigationTitle("Audio Recorder")
            .navigationBarTitleDisplayMode(.large)
            // ── Sheet driven by AppRouter ──────────────────────────────────
            .sheet(item: Bindable(router).presentedSheet) { route in
                switch route {
                case .player(let recording):
                    PlayerView(viewModel: PlayerViewModel(recording: recording))
                        .presentationDetents([.height(460)])
                        .presentationDragIndicator(.visible)
                        .presentationCornerRadius(24)
                }
            }
            // ── Error alert ────────────────────────────────────────────────
            .alert(
                "Error",
                isPresented: Binding(
                    get:  { viewModel.errorMessage != nil },
                    set:  { if !$0 { viewModel.errorMessage = nil } }
                )
            ) {
                Button("OK", role: .cancel) { viewModel.errorMessage = nil }
            } message: {
                Text(viewModel.errorMessage ?? "")
            }
        }
    }
}

// MARK: - BottomRecordingCard
private struct BottomRecordingCard: View {

    let viewModel: RecorderViewModel

    var body: some View {
        VStack(spacing: 12) {

            Spacer().frame(height: 30)

            // ── Saving indicator ───
            if viewModel.isSaving {
                SavingIndicator()
                    .transition(.opacity.combined(with: .scale(scale: 0.9)))
            }

            // ── Pill record button ───
            PillRecordButton(viewModel: viewModel)
                .padding(.horizontal, 16)

            // ── Done button — slides in when a session is active ───
            if viewModel.sessionInProgress {
                DoneButton(action: {
                    withAnimation(.spring(response: 0.2, dampingFraction: 0.8)) {
                        viewModel.stopAndSave()
                    }
                })
                .padding(.horizontal, 16)
                .transition(.asymmetric(
                    insertion: .scale(scale: 0.9).combined(with: .opacity),
                    removal:   .scale(scale: 0.9).combined(with: .opacity)
                ))
            }

            Spacer().frame(height: 16)
        }
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.10), radius: 12, x: 0, y: -4)
                .ignoresSafeArea(edges: .bottom)
        )
        .animation(.spring(response: 0.25, dampingFraction: 0.8), value: viewModel.sessionInProgress)
        .animation(.spring(response: 0.3,  dampingFraction: 0.8), value: viewModel.isSaving)
    }
}

// MARK: - PillRecordButton
private struct PillRecordButton: View {

    let viewModel: RecorderViewModel

    // MARK: Derived helpers

    private var iconName: String {
        guard viewModel.sessionInProgress else { return "mic.fill" }
        return viewModel.isRecording ? "pause.fill" : "mic.fill"
    }

    private var labelText: String {
        guard viewModel.sessionInProgress else {
            return viewModel.isSaving ? "Saving…" : "Tap to Record"
        }
        return viewModel.isRecording ? viewModel.elapsedTimeFormatted : "Paused"
    }

    private var foregroundColor: Color {
        guard viewModel.sessionInProgress else { return Color(.systemGray) }
        return viewModel.isRecording ? .red : .primary
    }

    private var accessibilityLabel: String {
        if viewModel.isSaving && !viewModel.sessionInProgress { return "Queue Recording" }
        if !viewModel.sessionInProgress                       { return "Start Recording" }
        return viewModel.isRecording ? "Pause Recording" : "Resume Recording"
    }

    // MARK: Body

    var body: some View {
        Button(action: { viewModel.toggleRecordPause() }) {
            ZStack {
                // ── 1. Background capsule ───
                Capsule()
                    .fill(Color(.systemGray6))
                    .frame(height: 70)

                // ── 2. Live waveform (clipped to capsule outline) ────
                if viewModel.sessionInProgress {
                    InlinePillWaveform(
                        meteringLevel: viewModel.meteringLevel,
                        isRecording:   viewModel.isRecording
                    )
                    .clipShape(Capsule())
                    .frame(height: 70)
                    .allowsHitTesting(false)
                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
                }

                // ── 3. Orange border when queued behind a save ────
                if viewModel.isSaving && !viewModel.sessionInProgress {
                    Capsule()
                        .strokeBorder(Color.orange.opacity(0.6), lineWidth: 3)
                        .frame(height: 70)
                }

                // ── 4. Icon + label ────
                HStack(spacing: 10) {
                    Image(systemName: iconName)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(foregroundColor)
                        .contentTransition(.symbolEffect(.replace))

                    Text(labelText)
                        .font(.system(size: 18, weight: .semibold, design: .rounded))
                        .foregroundStyle(foregroundColor)
                        .monospacedDigit()
                        .animation(.easeInOut(duration: 0.15), value: labelText)
                }
                .padding(.horizontal, 28)
            }
        }
        .accessibilityLabel(accessibilityLabel)
        .animation(.easeInOut(duration: 0.2), value: viewModel.sessionInProgress)
        .animation(.easeInOut(duration: 0.2), value: viewModel.isRecording)
    }
}

// MARK: - InlinePillWaveform
private struct InlinePillWaveform: View {

    let meteringLevel: Float
    let isRecording:   Bool

    // MARK: - Private State

    /// Phase advances on every `TimelineView` tick to scroll the wave.
    @State private var phase: Double = 0

    // MARK: Body
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
            Canvas { context, size in
                // Target amplitude: active recording drives it up, pause/idle keeps it low.
                let targetAmp  = isRecording
                    ? Double(meteringLevel) * 0.50 + 0.15
                    : 0.05
                let waveAmp    = targetAmp * size.height * 0.45
                let midY       = size.height * 0.60

                // ── Build sine-wave path ────
                let steps = max(2, Int(size.width / 2))
                var path  = Path()

                for i in 0 ... steps {
                    let t     = CGFloat(i) / CGFloat(steps)
                    let x     = t * size.width
                    let angle = t * 4.0 * Double.pi + phase
                    let y     = midY + CGFloat(waveAmp) * sin(angle)

                    if i == 0 {
                        path.move(to: CGPoint(x: x, y: y))
                    } else {
                        path.addLine(to: CGPoint(x: x, y: y))
                    }
                }

                // Close the shape along the bottom edge for a filled area.
                path.addLine(to: CGPoint(x: size.width, y: size.height))
                path.addLine(to: CGPoint(x: 0,          y: size.height))
                path.closeSubpath()

                // ── Gradient fill (steel-blue → periwinkle) ───
                let gradient = Gradient(colors: [
                    Color(red: 0.68, green: 0.77, blue: 0.87).opacity(0.70),
                    Color(red: 0.55, green: 0.65, blue: 0.85).opacity(0.50)
                ])
                context.fill(
                    path,
                    with: .linearGradient(
                        gradient,
                        startPoint: CGPoint(x: 0,          y: 0),
                        endPoint:   CGPoint(x: size.width, y: 0)
                    )
                )
            }
            // Advance phase on every frame so the wave scrolls continuously.
            .onChange(of: timeline.date) { _, _ in
                phase += 0.08
                if phase > Double.pi * 2 { phase -= Double.pi * 2 }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - DoneButton
/// Green rounded-rectangle button that finalises and saves the recording.
private struct DoneButton: View {

    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "checkmark")
                    .font(.system(size: 16, weight: .semibold))
                Text("Done")
                    .font(.system(size: 17, weight: .semibold))
            }
            .foregroundStyle(Color.green)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(Color.green.opacity(0.12))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .accessibilityLabel("Stop and Save Recording")
    }
}

// MARK: - SavingIndicator
/// Small pill shown while a background save is in progress.
private struct SavingIndicator: View {

    var body: some View {
        HStack(spacing: 8) {
            ProgressView()
                .scaleEffect(0.8)
            Text("Saving…")
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(
            Capsule()
                .fill(Color(.systemFill))
        )
    }
}

// MARK: - Preview
#Preview {
    RecorderView(
        viewModel: RecorderViewModel(
            recorderService: AudioRecorderService(),
            recordingStore:  RecordingStore(),
            sessionActor:    AudioSessionActor()
        )
    )
    .environment(AppRouter())
}
