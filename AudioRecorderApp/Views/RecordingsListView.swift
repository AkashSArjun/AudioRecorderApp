//
//  RecordingsListView.swift
//  AudioRecorderApp
//
//  Created by Akash S Arjun on 31/05/26.
//

import SwiftUI

// MARK: - RecordingsListView
struct RecordingsListView: View {

    // MARK: - Input

    let recordings: [Recording]
    let onDelete:   (IndexSet) -> Void
    let onSelect:   (Recording) -> Void

    // MARK: - Body

    var body: some View {
        List {
            Section(recordings.isEmpty ? "" : "Recordings") {
                if recordings.isEmpty {
                    Text("No recordings yet. Tap the mic to start.")
                        .foregroundStyle(.secondary)
                        .font(.subheadline)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding()
                } else {
                    ForEach(recordings) { recording in
                        Button(action: { onSelect(recording) }) {
                            RecordingRow(recording: recording)
                        }
                        .buttonStyle(.plain)
                        // ── Swipe-left: red Delete ─────────────────────────
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                                if let index = recordings.firstIndex(of: recording) {
                                    onDelete(IndexSet(integer: index))
                                }
                            } label: {
                                Label("Delete", systemImage: "trash.fill")
                            }
                        }
                    }
                    .onDelete(perform: onDelete)   // Edit-mode delete retained
                }
            }
        }
        .listStyle(.insetGrouped)
    }
}

// MARK: - RecordingRow

private struct RecordingRow: View {

    // MARK: - Input

    let recording: Recording

    // MARK: - Body

    var body: some View {
        HStack(spacing: 12) {

            // ── Icon badge ─────────────────────────────────────────────────
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color.accentColor.opacity(0.12))
                    .frame(width: 46, height: 46)

                Image(systemName: "waveform")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(Color.accentColor)
            }

            // ── Text stack ─────────────────────────────────────────────────
            VStack(alignment: .leading, spacing: 3) {
                Text(recording.title)
                    .font(.headline)
                    .lineLimit(1)
                    .foregroundStyle(.primary)

                Text(recording.formattedDate)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            // ── Duration badge ─────────────────────────────────────────────
            Text(recording.formattedDuration)
                .font(.system(.subheadline, design: .monospaced))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(Capsule().fill(Color(.systemFill)))
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Preview

#Preview {
    RecordingsListView(
        recordings: [
            Recording(
                id:        UUID(),
                title:     "Team standup",
                url:       URL(fileURLWithPath: "/tmp/a.m4a"),
                duration:  187,
                createdAt: Date()
            ),
            Recording(
                id:        UUID(),
                title:     "Grocery list",
                url:       URL(fileURLWithPath: "/tmp/b.m4a"),
                duration:  23,
                createdAt: Date().addingTimeInterval(-86_400)
            )
        ],
        onDelete: { _ in },
        onSelect: { _ in }
    )
}
