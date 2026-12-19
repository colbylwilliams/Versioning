import Foundation
import Testing

@testable import Versioning

struct VersioningTests {
    @Test func firstLaunchCallbacksAndRepeatLaunch() {
        let defaults = UserDefaults.standard
        let identifier = Bundle.main.bundleIdentifier ?? ProcessInfo.processInfo.processName
        let trailKey = "\(identifier).version.trail"
        let original = defaults.object(forKey: trailKey)
        defer { defaults.set(original, forKey: trailKey) }
        defaults.removeObject(forKey: trailKey)

        Version.track()
        #expect(Version.firstLaunchEver)
        #expect(Version.previousVersion == nil)
        #expect(Version.previousBuild == nil)
        let trail = defaults.dictionary(forKey: trailKey) as? [String: [String]]
        #expect(trail?["\(identifier).versions"] == [Version.currentVersion])
        #expect(trail?["\(identifier).builds"] == [Version.currentBuild])

        var calls: [String] = []
        Version.onFirstLaunch(forVersion: Version.currentVersion) {
            calls.append("version")
            #expect(Version.firstInstalledVersion == Version.currentVersion)
        }
        Version.onFirstLaunch(forBuild: Version.currentBuild) { calls.append("build") }
        Version.onFirstLaunch(forBuild: Version.currentBuild + "-other") { calls.append("other") }

        Version.track()
        Version.onFirstLaunch(forVersion: Version.currentVersion) { calls.append("repeat") }
        #expect(calls == ["version", "build"])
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
