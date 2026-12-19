import Foundation
import Testing

@testable import Versioning

struct VersioningTests {
    @Test func firstLaunchCallbacksAndRepeatLaunch() {
        let defaults = UserDefaults.standard
        let identifier = Bundle.main.bundleIdentifier ?? ProcessInfo.processInfo.processName
        let trailKey = "\(identifier).version.trail"
        let matchesKey = "\(identifier).version.matches"
        let original = defaults.object(forKey: trailKey)
        let originalMatches = defaults.object(forKey: matchesKey)
        defer {
            defaults.set(original, forKey: trailKey)
            defaults.set(originalMatches, forKey: matchesKey)
        }
        defaults.removeObject(forKey: trailKey)
        defaults.removeObject(forKey: matchesKey)

        Version.track()
        #expect(Version.firstLaunchEver)
        #expect(Version.previousVersion == nil)
        #expect(Version.previousBuild == nil)
        let trail = defaults.dictionary(forKey: trailKey) as? [String: [String]]
        #expect(trail?["\(identifier).versions"] == [Version.currentVersion])
        #expect(trail?["\(identifier).builds"] == [Version.currentBuild])

        var calls: [String] = []
        for _ in 0..<2 {
            #expect(Version.firstLaunch(forVersion: Version.currentVersion))
            #expect(Version.firstLaunch(forBuild: Version.currentBuild))
            Version.onFirstLaunch(forVersion: Version.currentVersion) {
                calls.append("version")
                #expect(Version.firstInstalledVersion == Version.currentVersion)
            }
            Version.onFirstLaunch(forBuild: Version.currentBuild) { calls.append("build") }
        }
        Version.onFirstLaunch(forBuild: Version.currentBuild + "-other") { calls.append("other") }
        Version.onFirstLaunch(greaterThanVersion: "0", inclusive: true, includingFreshInstall: false) {
            calls.append("upgrade")
        }

        Version.track()
        Version.onFirstLaunch(forVersion: Version.currentVersion) { calls.append("repeat") }
        Version.onFirstLaunch(greaterThanBuild: "0") { calls.append("repeat build") }
        #expect(calls == ["version", "build", "version", "build"])
        #expect(defaults.object(forKey: matchesKey) == nil)
        #expect(!Version.firstLaunchEver)
        #expect(!Version.firstLaunchForBuild)
        #expect(Version.versionHistory == [Version.currentVersion])
        #expect(Version.buildHistory == [Version.currentBuild])

        #if DEBUG
        Version.reset()
        Version.track()
        #expect(Version.firstLaunchEver)
        #endif
    }

    @Test func thresholdsDistinguishEqualityAndFreshInstalls() throws {
        try withDefaults { defaults in
            let tracker = VersionTracker(defaults: defaults)
            tracker.track(version: "2.0.0", build: "10")
            #expect(tracker.firstLaunch(of: .version, greaterThan: "2.0", inclusive: true))
            #expect(!tracker.firstLaunch(of: .version, greaterThan: "2.0"))
            #expect(!tracker.firstLaunch(of: .version, greaterThan: "1.9", includingFreshInstall: false))
            #expect(tracker.firstLaunch(of: .build, greaterThan: "9"))
            #expect(!tracker.firstLaunch(of: .build, greaterThan: "9", includingFreshInstall: false))
            #expect(!tracker.firstLaunch(of: .build, greaterThan: "11", inclusive: true))
            #expect(!tracker.firstLaunch(of: .version, greaterThan: "1..9"))

            tracker.track(version: "2.0.1", build: "11")
            #expect(tracker.firstLaunch(of: .version, greaterThan: "2.0", includingFreshInstall: false))
            #expect(!tracker.firstLaunch(of: .version, greaterThan: "2.0", inclusive: true))
            #expect(!tracker.firstLaunch(of: .build, greaterThan: "9", includingFreshInstall: false))
        }
    }

    @Test func skippedThresholdsMatchOnlyOnTheFirstQualifyingLaunch() throws {
        try withDefaults { defaults in
            let tracker = VersionTracker(defaults: defaults)
            tracker.track(version: "1.9", build: "9")
            tracker.track(version: "1.11", build: "11")
            #expect(tracker.firstLaunch(of: .version, greaterThan: "1.10", inclusive: true))
            #expect(tracker.firstLaunch(of: .build, greaterThan: "10", includingFreshInstall: false))

            tracker.track(version: "1.11", build: "12")
            #expect(!tracker.firstLaunch(of: .version, greaterThan: "1.10", inclusive: true))
            #expect(tracker.firstLaunch(of: .build, greaterThan: "12", inclusive: true))

            tracker.track(version: "1.8", build: "8")
            tracker.track(version: "1.12", build: "13")
            #expect(!tracker.firstLaunch(of: .version, greaterThan: "1.10", inclusive: true))
            #expect(!tracker.firstLaunch(of: .build, greaterThan: "10"))
        }
    }

    @Test func thresholdMatchesKeepTheActualVersionAndBuildAcrossLaunches() throws {
        try withDefaults { defaults in
            let key = "org.example.app.version.matches"
            let tracker = VersionTracker(defaults: defaults, bundleIdentifier: "org.example.app")
            tracker.track(version: "1.0", build: "9")
            tracker.track(version: "2.0", build: "10")
            tracker.track(version: "1.0", build: "11")
            #expect(!tracker.firstLaunch(of: .build, greaterThan: "11"))
            #expect(defaults.object(forKey: key) == nil)
            for threshold in ["10", "10", "10.0"] {
                #expect(tracker.firstLaunch(of: .build, greaterThan: threshold))
            }

            let relaunched = VersionTracker(defaults: defaults, bundleIdentifier: "org.example.app")
            relaunched.track(version: "3.0", build: "9")
            #expect(relaunched.firstLaunch(of: .version, greaterThan: "2.5", includingFreshInstall: false))
            #expect(relaunched.firstLaunch(of: .version, greaterThan: "3.0", inclusive: true))
            #expect(relaunched.firstLaunch(of: .version, greaterThan: "2.5", includingFreshInstall: false))

            relaunched.track(version: "4.0", build: "12")
            #expect(!relaunched.firstLaunch(of: .build, greaterThan: "10"))
            #expect(!relaunched.firstLaunch(of: .version, greaterThan: "3", inclusive: true))

            let records = defaults.dictionary(forKey: key) as? [String: [String: String]]
            #expect(
                records == [
                    "build:gt:10:all": ["version": "1.0", "build": "11"],
                    "version:gt:2.5:upgrades": ["version": "3.0", "build": "9"],
                    "version:gte:3:all": ["version": "3.0", "build": "9"],
                ])
            #if DEBUG
            relaunched.reset()
            #expect(defaults.object(forKey: key) == nil)
            #endif
        }
    }

    @Test func leavesLegacyHistoryUntouched() throws {
        try withDefaults { defaults in
            let legacyKey = "com.colbylwilliams.version.version.trail"
            let legacy = [
                "com.colbylwilliams.version.versions": ["1.0", "1.1"],
                "com.colbylwilliams.version.builds": ["1", "2"],
            ]
            defaults.set(legacy, forKey: legacyKey)
            let tracker = VersionTracker(defaults: defaults, bundleIdentifier: "org.example.app")
            tracker.track(version: "1.1", build: "2")

            let launch = tracker.snapshot
            #expect(launch.firstLaunchEver)
            #expect(launch.versions == ["1.1"])
            #expect(launch.builds == ["2"])
            #if DEBUG
            tracker.reset()
            #expect(defaults.object(forKey: "org.example.app.version.trail") == nil)
            #endif
            #expect(defaults.dictionary(forKey: legacyKey) as? [String: [String]] == legacy)
        }
    }

    @Test func tracksVersionsAndBuildsIndependentlyWithinEachBundle() throws {
        try withDefaults { defaults in
            defaults.set(
                ["org.example.app.versions": ["1.0", "1.1"], "org.example.app.builds": ["1", "2"]],
                forKey: "org.example.app.version.trail"
            )
            let tracker = VersionTracker(defaults: defaults, bundleIdentifier: "org.example.app")
            tracker.track(version: "1.1", build: "3")
            let build = tracker.snapshot
            #expect(!build.firstLaunchEver)
            #expect(!build.firstLaunchForVersion)
            #expect(build.firstLaunchForBuild)
            #expect(build.previousVersion == "1.0")
            #expect(build.previousBuild == "2")

            let other = VersionTracker(defaults: defaults, bundleIdentifier: "org.example.other")
            other.track(version: "1.1", build: "3")
            #expect(other.snapshot.firstLaunchEver)

            let relaunched = VersionTracker(defaults: defaults, bundleIdentifier: "org.example.app")
            relaunched.track(version: "2.0", build: "3")
            let version = relaunched.snapshot
            #expect(version.firstLaunchForVersion)
            #expect(!version.firstLaunchForBuild)
            #expect(version.previousVersion == "1.1")
            #expect(version.versions == ["1.0", "1.1", "2.0"])
            #expect(version.builds == ["1", "2", "3"])
        }
    }

    @Test func concurrentLaunchesDoNotLoseHistory() throws {
        try withDefaults { defaults in
            let tracker = VersionTracker(defaults: defaults)
            let builds = (1...20).map(String.init)
            DispatchQueue.concurrentPerform(iterations: builds.count) { index in
                tracker.track(version: "1.0", build: builds[index])
            }

            let launch = tracker.snapshot
            #expect(launch.versions == ["1.0"])
            #expect(launch.builds.sorted() == builds.sorted())
        }
    }

    private func withDefaults(_ test: (UserDefaults) -> Void) throws {
        let suite = "VersioningTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        test(defaults)
    }
}
