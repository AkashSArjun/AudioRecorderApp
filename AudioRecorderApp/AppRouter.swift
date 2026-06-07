//
//  AppRouter.swift
//  AudioRecorderApp
//
//  Created by Akash S Arjun on 31/05/26.
//

import SwiftUI
import os.log

// MARK: - Route
enum Route: Hashable, Identifiable {
    var id: Self { self }
    
    case player(Recording)
}

// MARK: - AppRouter
@Observable
@MainActor
final class AppRouter {

    // MARK: - Private Logger

    private let log = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "com.app.audiorecorder",
        category:  "AppRouter"
    )

    // MARK: - Navigation State

    /// Stack used by `NavigationStack` for push-based navigation.
    var path: NavigationPath = NavigationPath()

    /// The route currently presented as a modal sheet, or `nil` when no
    /// sheet is visible.
    var presentedSheet: Route?

    // MARK: - Public Navigation API

    /// Presents the given route as a modal sheet.
    ///
    /// Replaces any existing sheet so only one is shown at a time.
    ///
    /// - Parameter route: The destination to present.
    func present(_ route: Route) {
        log.info("Presenting sheet route: \(String(describing: route))")
        presentedSheet = route
    }

    /// Dismisses the currently presented modal sheet.
    func dismissSheet() {
        log.info("Dismissing sheet")
        presentedSheet = nil
    }

    /// Pushes a route onto the `NavigationStack` path.
    ///
    /// - Parameter route: The destination to push.
    func push(_ route: Route) {
        log.info("Pushing route: \(String(describing: route))")
        path.append(route)
    }

    /// Pops the top-most route from the `NavigationStack` path.
    func pop() {
        guard !path.isEmpty else { return }
        log.info("Popping top route")
        path.removeLast()
    }

    /// Resets the navigation stack to its root.
    func popToRoot() {
        guard !path.isEmpty else { return }
        log.info("Popping to root")
        path.removeLast(path.count)
    }
}
