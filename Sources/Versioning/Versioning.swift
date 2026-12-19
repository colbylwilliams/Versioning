//
//  Versioning.swift
//  Versioning
//
//  Created by Colby L Williams on 10/7/19.
//  Copyright © 2019 Colby L Williams. All rights reserved.
//

import Foundation

public struct Version {
    private static let tracker = VersionTracker(defaults: .standard)

    public static let currentBuild = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "unknown"
    public static let currentVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "unknown"

    /// Call once at app launch, before reading launch flags or history.
    public static func track() {
        tracker.track(version: currentVersion, build: currentBuild)
    }

    #if DEBUG
    public static func reset() {
        tracker.reset()
    }
    #endif

    public static var firstLaunchEver: Bool {
        get { tracker.snapshot.firstLaunchEver }
        set { tracker.set(\.firstLaunchEver, to: newValue) }
    }

    public static var firstLaunchForVersion: Bool {
        get { tracker.snapshot.firstLaunchForVersion }
        set { tracker.set(\.firstLaunchForVersion, to: newValue) }
    }

    public static var firstLaunchForBuild: Bool {
        get { tracker.snapshot.firstLaunchForBuild }
        set { tracker.set(\.firstLaunchForBuild, to: newValue) }
    }

    public static var previousBuild: String? { tracker.snapshot.previousBuild }
    public static var previousVersion: String? { tracker.snapshot.previousVersion }
    public static var firstInstalledBuild: String? { buildHistory.first }
    public static var firstInstalledVersion: String? { versionHistory.first }
    public static var buildHistory: [String] { tracker.snapshot.builds }
    public static var versionHistory: [String] { tracker.snapshot.versions }

    public static func firstLaunch(forBuild build: String) -> Bool {
        firstLaunchForBuild && currentBuild == build
    }

    public static func firstLaunch(forVersion version: String) -> Bool {
        firstLaunchForVersion && currentVersion == version
    }

    public static func onFirstLaunch(forBuild build: String, _ callback: () -> Void) {
        if firstLaunch(forBuild: build) {
            callback()
        }
    }

    public static func onFirstLaunch(forVersion version: String, _ callback: () -> Void) {
        if firstLaunch(forVersion: version) {
            callback()
        }
    }

    public static var info: String {
        let launch = tracker.snapshot
        return """
                Version:
                    firstLaunchEver:        \(launch.firstLaunchEver)
                    firstLaunchForVersion:  \(launch.firstLaunchForVersion)
                    firstLaunchForBuild:    \(launch.firstLaunchForBuild)
                    currentBuild:           \(currentBuild)
                    currentVersion:         \(currentVersion)
                    previousBuild:          \(launch.previousBuild ?? "none")
                    previousVersion:        \(launch.previousVersion ?? "none")
                    firstInstalledBuild:    \(launch.builds.first ?? "unknown")
                    firstInstalledVersion:  \(launch.versions.first ?? "unknown")
                    buildHistory:           [ \(launch.builds.joined(separator: ", ")) ]
                    versionHistory:         [ \(launch.versions.joined(separator: ", ")) ]
            """
    }
}

// The lock protects both the snapshot and the entire defaults read-modify-write.
// Defaults observers can synchronously read the snapshot during a write.
final class VersionTracker: @unchecked Sendable {
    struct Launch: Sendable {
        var firstLaunchEver = false
        var firstLaunchForVersion = false
        var firstLaunchForBuild = false
        var versions: [String] = []
        var builds: [String] = []

        var previousVersion: String? { versions.dropLast().last }
        var previousBuild: String? { builds.dropLast().last }
    }

    private let trailKey: String
    private let versionsKey: String
    private let buildsKey: String
    private let defaults: UserDefaults
    private let lock = NSRecursiveLock()
    private var launch = Launch()

    init(defaults: UserDefaults, bundleIdentifier: String? = Bundle.main.bundleIdentifier) {
        self.defaults = defaults
        let prefix = bundleIdentifier ?? ProcessInfo.processInfo.processName
        trailKey = "\(prefix).version.trail"
        versionsKey = "\(prefix).versions"
        buildsKey = "\(prefix).builds"
    }

    var snapshot: Launch {
        lock.withLock {
            assert(!launch.versions.isEmpty, "You must call Version.track() before accessing this property")
            return launch
        }
    }

    func set(_ flag: WritableKeyPath<Launch, Bool>, to value: Bool) {
        lock.withLock { launch[keyPath: flag] = value }
    }

    func track(version: String, build: String) {
        lock.withLock {
            var next = Launch()
            if let trail = defaults.dictionary(forKey: trailKey) as? [String: [String]],
                let versions = trail[versionsKey], let builds = trail[buildsKey]
            {
                next.versions = versions
                next.builds = builds
            } else {
                next.firstLaunchEver = true
            }

            next.firstLaunchForVersion = !next.versions.contains(version)
            if next.firstLaunchForVersion {
                next.versions.append(version)
            }
            next.firstLaunchForBuild = !next.builds.contains(build)
            if next.firstLaunchForBuild {
                next.builds.append(build)
            }

            launch = next
            if next.firstLaunchForVersion || next.firstLaunchForBuild {
                defaults.set([versionsKey: next.versions, buildsKey: next.builds], forKey: trailKey)
            }
        }
    }

    #if DEBUG
    func reset() {
        lock.withLock { defaults.removeObject(forKey: trailKey) }
    }
    #endif
}
