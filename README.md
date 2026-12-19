# Versioning

Track which versions and builds of an iOS app a user has launched. Versioning requires Swift 6.0 or later.

## API Usage

Call `Version.track()` once per app launch, in your SwiftUI app's `init()` or UIKit's `application(_:didFinishLaunchingWithOptions:)`.

```swift
import Versioning

Version.track()
```

You can then read the results synchronously from any thread. For example, on the first launch of version 1.0.11, build 18:

```swift
Version.firstLaunchEver        // false
Version.firstLaunchForVersion  // true
Version.firstLaunchForBuild    // true

Version.currentVersion         // 1.0.11
Version.previousVersion        // 1.0.10
Version.firstInstalledVersion  // 1.0.0
Version.versionHistory         // [ 1.0.0, 1.0.1, 1.0.2, 1.0.3, 1.0.10, 1.0.11 ]

Version.currentBuild           // 18
Version.previousBuild          // 15
Version.firstInstalledBuild    // 1
Version.buildHistory           // [ 1, 2, 3, 4, 5, 8, 9, 10, 11, 13, 15, 18 ]

Version.displayString          // "1.0.11 (18)"
Version.tagString              // "1.0.11.18"
```

`displayString` and `tagString` are also available before `track()`.

Run an action on the first launch of a specific version or build:

```swift
Version.onFirstLaunch(forBuild: "18") { print("First time Build 18 launched!") }
Version.onFirstLaunch(forVersion: "1.0.11") { print("First time Version 1.0.11 launched!") }
```

To handle users who skip releases, use `greaterThanVersion:` or `greaterThanBuild:`. Both `firstLaunch` and `onFirstLaunch` check for the first launch **above** the given number. Set `inclusive: true` to count the number itself.

```swift
Version.firstLaunch(greaterThanBuild: "16")                   // true: the user went from 15 to 18
Version.firstLaunch(greaterThanBuild: "18")                   // false: 18 itself doesn't count
Version.firstLaunch(greaterThanBuild: "18", inclusive: true)  // true

Version.onFirstLaunch(greaterThanVersion: "1.0.10", includingFreshInstall: false) {
    print("Welcome back! Here's what's new.")
}
```

Fresh installs count by default. Pass `includingFreshInstall: false` for upgrades only. The checks use the entire history, so a downgrade and subsequent upgrade won't trigger the same threshold again. They compare dotted numbers component by component: `1.10` follows `1.9`, and `2.0` equals `2.0.0`. Nonnumeric values don't match.

**Every matching `firstLaunch` check stays `true` throughout that launch.** Each matching `onFirstLaunch` call runs its callback immediately without consuming the result.

For threshold checks only, Versioning saves the actual version and build together on the first match. Repeated checks and later `false` results leave the saved pair unchanged.

The two histories record distinct values in first-launch order. Calling `track()` again for the same version and build clears the first-launch flags without adding duplicates. In debug builds, call `Version.reset()` before `track()` to simulate a fresh install.

Versioning stores history in `UserDefaults` under `<bundle-id>.version.trail` and threshold matches under `<bundle-id>.version.matches`. Processes without a bundle ID use their process name instead. History under the old fixed prefix is ignored and left untouched.

## Development

Run `swift test` or open `Package.swift` in Xcode and test the **Versioning** scheme.

### Xcode MCP

The repository's [`.mcp.json`](.mcp.json) starts the [`xcode` server](.github/scripts/xcode-mcp) for this checkout. Headless mode requires Xcode 27.2 or later selected with `xcode-select` and `jq`.

1. Check `xcrun mcp-server status`. If headless mode is off, enable it once with `sudo xcrun mcp-server enable`, or open `Package.swift` in GUI Xcode instead.
2. Trust the repository's `xcode` MCP server in your client. If Xcode reports that the client isn't approved, use `XcodeOpenWorkspace` once with the absolute path to `.swiftpm/xcode/package.xcworkspace`. Review the client and folder request in Xcode's menu bar.
3. Use `XcodeListWorkspaces` to find **Versioning**. In headless mode, the `workspaceIdentifier` is the absolute package directory (`pwd -P` at the repository root), not the internal `.xcworkspace` path.

Copilot opens the package when a session starts if headless mode is enabled. To reopen it manually, run `.github/scripts/xcode-mcp --open`.

## Contributors

Made with ❤️ by  [Colby Williams](https://github.com/colbylwilliams)
  
 _Originally inspired by [GBVersionTracking](https://github.com/lmirosevic/GBVersionTracking), which I wrote a [Xamarin version](https://github.com/colbylwilliams/VersionTrackingPlugin) for, and ported that to Swift_


#### License
The MIT License (MIT)
Copyright © 2019 Colby Williams
