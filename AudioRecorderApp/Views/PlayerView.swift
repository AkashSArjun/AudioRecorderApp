//
//  PlayerView.swift
//  AudioRecorderApp
//
//  Created by Akash S Arjun on 31/05/26.
//

import SwiftUI

// MARK: - PlayerView

struct PlayerView: View {

    // MARK: - Dependencies
    @State var viewModel: PlayerViewModel
    @Environment(\.dismiss) private var dismiss

    // MARK: - Body
    var body: some View {
        NavigationStack {
            VStack(spacing: 32) {

                Spacer()

                // ── Header ─────────────────────────────────────────────────
                headerSection

                // ── Scrubber ───────────────────────────────────────────────
                scrubberSection
                    .padding(.horizontal)

                // ── Transport controls ─────────────────────────────────────
                controlsSection

                Spacer()
            }
            .navigationTitle("Now Playing")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        viewModel.stop()
                        dismiss()
                    }
                }
            }
        }
        .onDisappear {
            viewModel.stop()
        }
    }

    // MARK: - Header
    private var headerSection: some View {
        VStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 22)
                    .fill(
                        LinearGradient(
                            colors:     [.orange, .red],
                            startPoint: .topLeading,
                            endPoint:   .bottomTrailing
                        )
                    )
                    .frame(width: 108, height: 108)
                    .shadow(color: Color.red.opacity(0.35), radius: 16, x: 0, y: 6)

                Image(systemName: "waveform")
                    .font(.system(size: 46, weight: .light))
                    .foregroundStyle(.white)
            }

            Text(viewModel.recording.title)
                .font(.title2.bold())
                .lineLimit(1)
                .padding(.horizontal, 28)

            Text(viewModel.recording.formattedDate)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Scrubber
    private var scrubberSection: some View {
        VStack(spacing: 8) {
            Slider(
                value: Binding(
                    get: { viewModel.progress },
                    set: { viewModel.seek(to: $0) }
                ),
                in: 0...1
            )
            .tint(.red)

            HStack {
                Text(formatTime(viewModel.currentTime))
                Spacer()
                Text(formatTime(viewModel.duration))
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
        }
    }

    // MARK: - Transport Controls
    private var controlsSection: some View {
        HStack(spacing: 48) {

            // ── Skip back 10 s ───
            Button {
                let target = max(0, viewModel.progress - 10 / max(1, viewModel.duration))
                viewModel.seek(to: target)
            } label: {
                Image(systemName: "gobackward.10")
                    .font(.title)
                    .foregroundStyle(.primary)
            }
            .accessibilityLabel("Skip back 10 seconds")

            // ── Play / Pause ───
            Button(action: { viewModel.togglePlayPause() }) {
                ZStack {
                    Circle()
                        .fill(Color.red)
                        .frame(width: 70, height: 70)
                        .shadow(color: Color.red.opacity(0.4), radius: 12, x: 0, y: 5)

                    Image(systemName: viewModel.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 30, weight: .semibold))
                        .foregroundStyle(.white)
                        .contentTransition(.symbolEffect(.replace))
                        .offset(x: viewModel.isPlaying ? 0 : 2)
                }
            }
            .scaleEffect(viewModel.isPlaying ? 1.0 : 0.95)
            .animation(.spring(response: 0.3, dampingFraction: 0.65), value: viewModel.isPlaying)
            .accessibilityLabel(viewModel.isPlaying ? "Pause" : "Play")

            // ── Skip forward 10 s ───
            Button {
                let target = min(1, viewModel.progress + 10 / max(1, viewModel.duration))
                viewModel.seek(to: target)
            } label: {
                Image(systemName: "goforward.10")
                    .font(.title)
                    .foregroundStyle(.primary)
            }
            .accessibilityLabel("Skip forward 10 seconds")
        }
    }

    // MARK: - Helpers
    private func formatTime(_ time: TimeInterval) -> String {
        let total   = Int(max(0, time))
        let minutes = total / 60
        let seconds = total % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
}

// MARK: - Preview
#Preview {
    let recording = Recording(
        id:        UUID(),
        title:     "Design review",
        url:       URL(fileURLWithPath: "/tmp/preview.m4a"),
        duration:  203,
        createdAt: Date()
    )
    PlayerView(viewModel: PlayerViewModel(recording: recording))
}
