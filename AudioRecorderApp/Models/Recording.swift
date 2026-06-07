//
//  Recording.swift
//  AudioRecorderApp
//
//  Created by Akash S Arjun on 31/05/26.
//
import Foundation

struct Recording: Identifiable, Codable, Hashable {
    let id: UUID
    let title: String
    let url: URL
    let duration: TimeInterval
    let createdAt: Date

    var formattedDuration: String {
        let minutes = Int(duration) / 60
        let seconds = Int(duration) % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }

    var formattedDate: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: createdAt)
    }
}

