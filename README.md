# WireGuide

California electrician reference. SwiftUI app for wire size, ampacity, EMT conduit fill, and amp lookup (iOS 17+, dark mode).

## Contents

- `WireGuide/WireData.swift` — hardcoded copper THHN ampacity (NEC 2023 Table 310.16) and quick-match list
- `WireGuide/ConduitFillData.swift` — EMT fill tables and the Chapter 9 calculation
- `WireGuide/ContentView.swift` — ampacity table, quick match, and disclaimer
- `WireGuide/ConduitFillView.swift` — mixed-wire EMT fill calculator
- `WireGuide/AmpLookupData.swift` — amp-to-wire, watts conversion, EGC, dwelling, and fill lookup
- `WireGuide/AmpLookupView.swift` — single-lookup amp and watt calculator
- `WireGuideTests/ConduitFillTests.swift` — fill-limit, Note 7, and mixed-fill tests
- `WireGuideTests/AmpLookupTests.swift` — 240.4(D), 310.16, 310.12, 250.122, and fill tests
- `WireGuide/WireGuideApp.swift` — app entry, forced dark mode
- `project.yml` — XcodeGen project (bundle id `com.wireguide.app`)

## Build (macOS)

```bash
brew install xcodegen
xcodegen generate
open WireGuide.xcodeproj
```

Or build from the CLI:

```bash
xcodegen generate
xcodebuild -project WireGuide.xcodeproj -scheme WireGuide \
  -destination 'platform=iOS Simulator,name=iPhone 16' build
```

## CI

`.github/workflows/simulator.yml` runs on `macos-latest` for pull requests, pushes to `main`/`master`, and `workflow_dispatch`. It generates the Xcode project with XcodeGen, runs the unit tests, builds for an available iOS 17+ iPhone simulator, launches the app, and uploads the simulator screenshots as the `simulator-screenshot` artifact.

## Shipping to TestFlight

`.github/workflows/testflight.yml` archives an unsigned Release build, signs the App Store IPA with the App Store Connect API key, and uploads it to TestFlight. It runs on `macos-latest` when you start it from the Actions tab, and when a `v*` tag is pushed. Marketing version is 1.0. The build number is the GitHub Actions run number. No Mac is required.

Add these repository secrets under **Settings → Secrets and variables → Actions**:

- `ASC_KEY_ID` — App Store Connect API key ID
- `ASC_ISSUER_ID` — App Store Connect issuer ID
- `ASC_KEY_P8` — the full contents of the API key `.p8` file
- `APPLE_TEAM_ID` — the 10-character Apple Developer Team ID

The API key needs permission to manage certificates, provisioning profiles, and uploads (Admin or App Manager).

To run it: open the **Actions** tab, select **TestFlight**, choose **Run workflow**, pick this branch, and start the run. A tag such as `v1.0.0` starts the same workflow.

## Disclaimer

For reference only. Verify with the 2025 CEC and your local building department.
