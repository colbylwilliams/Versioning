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

    /// The current version and build for display, such as `1.0.11 (18)`.
    public static var displayString: String { "\(currentVersion) (\(currentBuild))" }

    /// The current version and build joined with a period, such as `1.0.11.18`.
    public static var tagString: String { "\(currentVersion).\(currentBuild)" }

    /// Records the app's current version and build in this bundle's launch history.
    ///
    /// Call this once at app launch, before reading history or checking first-launch
    /// flags. A matching `firstLaunch` check stays `true` throughout the launch,
    /// even after `onFirstLaunch` runs. Calling `track()` again for the same
    /// version and build clears the flags without adding duplicate entries.
    public static func track() {
        tracker.track(version: currentVersion, build: currentBuild)
    }

    #if DEBUG
    /// Clears this bundle's saved launch history and threshold matches in debug builds.
    ///
    /// Call ``track()`` again to simulate a fresh install. Until then, the flags
    /// and history in memory remain unchanged.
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

    /// Checks for the first launch of a specific build, regardless of the app version.
    ///
    /// - Parameter build: The `CFBundleVersion` string to match, such as `"18"`.
    /// - Returns: `true` if `build` matches ``currentBuild`` and ``firstLaunchForBuild`` is `true`.
    /// - Precondition: Call ``track()`` first.
    public static func firstLaunch(forBuild build: String) -> Bool {
        firstLaunchForBuild && currentBuild == build
    }

    /// Checks for the first launch of a specific app version, regardless of the build.
    ///
    /// - Parameter version: The `CFBundleShortVersionString` to match, such as `"1.0.11"`.
    /// - Returns: `true` if `version` matches ``currentVersion`` and ``firstLaunchForVersion`` is `true`.
    /// - Precondition: Call ``track()`` first.
    public static func firstLaunch(forVersion version: String) -> Bool {
        firstLaunchForVersion && currentVersion == version
    }

    /// Returns whether this is the first launch of a build greater than `build`, optionally including equality.
    ///
    /// A match saves the current version and build once. Repeated checks on that launch still return `true`.
    ///
    /// - Parameters:
    ///   - build: The build number to compare numerically, component by component.
    ///   - inclusive: Set to `true` to count `build` itself.
    ///   - includingFreshInstall: Set to `false` to count only upgrades.
    /// - Precondition: Call ``track()`` first.
    public static func firstLaunch(
        greaterThanBuild build: String, inclusive: Bool = false, includingFreshInstall: Bool = true
    ) -> Bool {
        tracker.firstLaunch(
            of: .build, greaterThan: build, inclusive: inclusive, includingFreshInstall: includingFreshInstall
        )
    }

    /// Returns whether this is the first launch of a version greater than `version`, optionally including equality.
    ///
    /// Versions compare numerically by component: `1.10` follows `1.9`, and `2.0` equals `2.0.0`.
    /// A match saves the current version and build once. Repeated checks on that launch still return `true`.
    ///
    /// - Parameters:
    ///   - version: The app version to compare against.
    ///   - inclusive: Set to `true` to count `version` itself.
    ///   - includingFreshInstall: Set to `false` to count only upgrades.
    /// - Precondition: Call ``track()`` first.
    public static func firstLaunch(
        greaterThanVersion version: String, inclusive: Bool = false, includingFreshInstall: Bool = true
    ) -> Bool {
        tracker.firstLaunch(
            of: .version, greaterThan: version, inclusive: inclusive, includingFreshInstall: includingFreshInstall
        )
    }

    /// Runs a closure immediately if this is the first launch of the specified build.
    ///
    /// Each call checks ``firstLaunch(forBuild:)`` independently. The closure
    /// isn't saved for future launches.
    ///
    /// - Parameters:
    ///   - build: The `CFBundleVersion` string to match.
    ///   - callback: The closure to run synchronously on the calling thread.
    /// - Precondition: Call ``track()`` first.
    public static func onFirstLaunch(forBuild build: String, _ callback: () -> Void) {
        if firstLaunch(forBuild: build) {
            callback()
        }
    }

    /// Runs a closure immediately if this is the first launch of the specified version.
    ///
    /// Each call checks ``firstLaunch(forVersion:)`` independently. The closure
    /// isn't saved for future launches.
    ///
    /// - Parameters:
    ///   - version: The `CFBundleShortVersionString` to match.
    ///   - callback: The closure to run synchronously on the calling thread.
    /// - Precondition: Call ``track()`` first.
    public static func onFirstLaunch(forVersion version: String, _ callback: () -> Void) {
        if firstLaunch(forVersion: version) {
            callback()
        }
    }

    /// Runs `callback` synchronously when ``firstLaunch(greaterThanBuild:inclusive:includingFreshInstall:)`` is true.
    public static func onFirstLaunch(
        greaterThanBuild build: String,
        inclusive: Bool = false,
        includingFreshInstall: Bool = true,
        _ callback: () -> Void
    ) {
        if firstLaunch(
            greaterThanBuild: build, inclusive: inclusive, includingFreshInstall: includingFreshInstall
        ) {
            callback()
        }
    }

    /// Runs `callback` synchronously when ``firstLaunch(greaterThanVersion:inclusive:includingFreshInstall:)`` is true.
    public static func onFirstLaunch(
        greaterThanVersion version: String,
        inclusive: Bool = false,
        includingFreshInstall: Bool = true,
        _ callback: () -> Void
    ) {
        if firstLaunch(
            greaterThanVersion: version, inclusive: inclusive, includingFreshInstall: includingFreshInstall
        ) {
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
    enum Field: String { case build, version }

    struct Launch: Sendable {
        var current: (version: String, build: String)?
        var firstLaunchEver = false
        var firstLaunchForVersion = false
        var firstLaunchForBuild = false
        var versions: [String] = []
        var builds: [String] = []

        var previousVersion: String? { versions.dropLast().last }
        var previousBuild: String? { builds.dropLast().last }
    }

    private let trailKey: String
    private let matchesKey: String
    private let versionsKey: String
    private let buildsKey: String
    private let defaults: UserDefaults
    private let lock = NSRecursiveLock()
    private var launch = Launch()

    /// Creates a tracker that stores history in `defaults` under the bundle identifier,
    /// falling back to the process name when `bundleIdentifier` is `nil`.
    init(defaults: UserDefaults, bundleIdentifier: String? = Bundle.main.bundleIdentifier) {
        self.defaults = defaults
        let prefix = bundleIdentifier ?? ProcessInfo.processInfo.processName
        trailKey = "\(prefix).version.trail"
        matchesKey = "\(prefix).version.matches"
        versionsKey = "\(prefix).versions"
        buildsKey = "\(prefix).builds"
    }

    var snapshot: Launch {
        lock.withLock {
            assert(launch.current != nil, "You must call Version.track() before accessing this property")
            return launch
        }
    }

    /// Overrides a first-launch flag in memory without changing the saved history.
    func set(_ flag: WritableKeyPath<Launch, Bool>, to value: Bool) {
        lock.withLock { launch[keyPath: flag] = value }
    }

    /// Records the actual version and build on the first successful check without consuming the match.
    func firstLaunch(
        of field: Field, greaterThan threshold: String, inclusive: Bool = false, includingFreshInstall: Bool = true
    ) -> Bool {
        lock.withLock {
            guard let current = launch.current else {
                preconditionFailure("You must call Version.track() before checking for a first launch")
            }
            guard includingFreshInstall || !launch.firstLaunchEver else { return false }
            let (isNew, value, history) =
                switch field {
                case .build: (launch.firstLaunchForBuild, current.build, launch.builds)
                case .version: (launch.firstLaunchForVersion, current.version, launch.versions)
                }
            guard isNew, let minimum = Self.components(threshold) else { return false }

            func matches(_ value: String) -> Bool {
                guard let number = Self.components(value) else { return false }
                return minimum.lexicographicallyPrecedes(number) || (inclusive && minimum == number)
            }

            // A downgrade can put the previous launch below a threshold that was already crossed.
            guard matches(value), !history.dropLast().contains(where: matches) else { return false }

            let comparison = inclusive ? "gte" : "gt"
            let scope = includingFreshInstall ? "all" : "upgrades"
            let number = minimum.map(String.init).joined(separator: ".")
            let key = "\(field.rawValue):\(comparison):\(number):\(scope)"
            var records = defaults.dictionary(forKey: matchesKey) ?? [:]
            if records[key] == nil {
                records[key] = ["version": current.version, "build": current.build]
                defaults.set(records, forKey: matchesKey)
            }
            return true
        }
    }

    /// Parses dot-separated numbers, treating missing trailing components as zero.
    private static func components(_ value: String) -> [UInt]? {
        var numbers: [UInt] = []
        for part in value.split(separator: ".", omittingEmptySubsequences: false) {
            guard part.allSatisfy(\.isNumber), let number = UInt(part) else { return nil }
            numbers.append(number)
        }
        while numbers.count > 1 && numbers.last == 0 { numbers.removeLast() }
        return numbers
    }

    /// Records unseen versions and builds independently and refreshes the launch snapshot.
    func track(version: String, build: String) {
        lock.withLock {
            var next = Launch(current: (version, build))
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
    /// Removes the saved history and threshold matches without changing the current launch snapshot.
    func reset() {
        lock.withLock {
            defaults.removeObject(forKey: matchesKey)
            defaults.removeObject(forKey: trailKey)
        }
    }
    #endif
}
