# Vision Starter

An iOS computer vision starter app with a complete delivery pipeline:
**SwiftUI + AVFoundation + Vision/Core ML**, linted with **SwiftLint/SwiftFormat**,
versioned with **semantic-release**, shipped with **fastlane** to **TestFlight** and the
**App Store**, kept up to date by **Renovate**.

The app shows the live camera feed and draws **bounding boxes** around the objects it finds,
entirely on-device: Vision's objectness saliency finds regions that stand out, and Apple's
built-in classifier labels each region. You can also pick a photo, which is how it works
in the simulator and during App Review.

## Repository layout

```
project.yml                  XcodeGen spec → generates VisionStarter.xcodeproj (not committed)
App/                         thin app target: entry point + assets
Packages/AppFeature/         all app code and tests (Swift package)
  Package.swift              ← third-party dependencies go here (Renovate reads it)
fastlane/
  Fastfile                   lanes: generate, test, sync_signing, beta, release
  metadata/                  App Store listing as code
scripts/set-version.mjs      semantic-release → MARKETING_VERSION in project.yml
.github/
  actions/setup-ios/         shared Xcode + Ruby + XcodeGen setup
  workflows/ci.yml           PR: commitlint, SwiftLint, SwiftFormat, tests
  workflows/release.yml      main: CI → semantic-release → TestFlight
  workflows/submit.yml       manual + approval: submit to App Store review
renovate.json                dependency updates
```

## How it maps to a TypeScript setup

| TypeScript              | Here                                                      |
| ----------------------- | --------------------------------------------------------- |
| ESLint / Prettier       | SwiftLint / SwiftFormat                                   |
| Jest / Vitest           | Swift Testing (`import Testing`)                          |
| semantic-release        | semantic-release (same), plus `set-version.mjs`           |
| `npm publish`           | `fastlane beta` (TestFlight), then `fastlane release`     |
| husky + commitlint      | same                                                      |
| Renovate                | same, with the `swift`, `bundler` and regex managers      |

## Local development (on a Mac)

```bash
brew install xcodegen swiftlint swiftformat
bundle install && npm install
xcodegen generate && open VisionStarter.xcodeproj
```

Run the same checks as CI:

```bash
swiftlint lint --strict && swiftformat --lint .
bundle exec fastlane test
```

Run `xcodegen generate` again after you add or remove files or change `project.yml`.

## Release flow

```
PR             → commitlint + SwiftLint + SwiftFormat (Linux) → tests + build (macOS)
merge to main  → CI → semantic-release (tag, CHANGELOG, GitHub release, project.yml bump)
               → fastlane beta → TestFlight            (only if a release was cut)
Actions ▸ "Submit to App Store" ▸ version → approval → App Store review
approved       → release manually or by phased rollout in App Store Connect
```

* `feat:` → minor, `fix:` → patch, `feat!:` / `BREAKING CHANGE:` → major.
* Renovate PRs for Swift packages use `fix(deps):`, so they ship as a patch release.
  Tooling updates use `chore(deps):` and never trigger a release.
* The build number is the workflow run number, so it always increases.

## One-time setup checklist

### 1. Make it yours
- [x] Bundle ID set to `com.yayauhqui.visionstarter` (`project.yml`, `fastlane/Appfile`, `fastlane/Matchfile`)
      (or set the `APP_IDENTIFIER` environment variable for fastlane).
- [ ] Set `DEVELOPMENT_TEAM` in `project.yml` so you can run on your own device.
- [ ] Add a 1024×1024 PNG app icon to `App/Assets.xcassets/AppIcon.appiconset/` and reference it
      in that folder's `Contents.json` (`"filename": "icon.png"`). **Uploads fail without an icon.**
- [ ] Edit `fastlane/metadata/` (name, description, keywords, privacy/support URLs, copyright).
- [ ] Pin Xcode in `.github/actions/setup-ios/action.yml` and the macOS runner in the workflows.

### 2. Apple (in App Store Connect, done by hand)
- [ ] Join the Apple Developer Program.
- [ ] Accept the agreements and fill in tax and banking details (required even for free apps).
- [ ] Register the bundle ID and create the app record.
- [ ] Fill in the App Privacy questionnaire. On-device only usually means "Data Not Collected".
- [ ] Complete the age rating questionnaire and the App Review contact details.
- [ ] Users and Access ▸ Integrations ▸ create an **App Store Connect API key** (App Manager role).

### 3. Code signing (fastlane match)
- [ ] Create an empty **private** repo for certificates, e.g. `ios-certificates`.
- [ ] On your Mac, export the variables listed below, then run `bundle exec fastlane sync_signing`.

### 4. GitHub repository settings
Add these under **Secrets and variables ▸ Actions**:

| Secret                          | Value                                                       |
| ------------------------------- | ----------------------------------------------------------- |
| `APPLE_TEAM_ID`                 | 10-character team ID                                        |
| `ASC_KEY_ID`                    | API key ID                                                  |
| `ASC_ISSUER_ID`                 | API issuer ID                                               |
| `ASC_KEY_P8`                    | contents of the `.p8` file (plain or base64)                |
| `MATCH_GIT_URL`                 | HTTPS URL of the certificates repo                          |
| `MATCH_PASSWORD`                | passphrase that encrypts the match repo                     |
| `MATCH_GIT_BASIC_AUTHORIZATION` | `base64("username:token")`; the token needs read access to the certificates repo |

- [ ] **Environments ▸ New environment `app-store`** and add yourself as a required reviewer.
- [ ] If `main` is protected, allow GitHub Actions to push, because semantic-release pushes the
      release commit and tag. Otherwise use a GitHub App token in `release.yml`.
- [ ] Install the [Renovate GitHub App](https://github.com/apps/renovate) on the repo.
- [ ] Enable Dependabot **alerts** (security notifications only; Renovate opens the PRs).

## Dependency maintenance

| What                         | How                                                        |
| ---------------------------- | ---------------------------------------------------------- |
| Swift packages               | Renovate `swift` manager → `Packages/AppFeature/Package.swift` |
| fastlane                     | Renovate `bundler` manager                                 |
| semantic-release, commitlint | Renovate `npm` manager                                     |
| GitHub Actions               | Renovate `github-actions` manager                          |
| SwiftLint, SwiftFormat, XcodeGen | Renovate regex manager (`# renovate:` comments in `.github/`) |
| **Xcode / iOS SDK**          | **By hand, once a year** after the September release. Apple raises the minimum SDK for uploads each spring. |
| Core ML models               | Versioned with your training code. Re-export with current `coremltools` when you upgrade Xcode. |

Never add packages through Xcode's *Add Package Dependencies* menu. Renovate can't see
dependencies stored inside the Xcode project.

## Next steps
- Replace `SaliencyObjectDetector` with a Core ML object detector (`VNCoreMLRequest` → `VNRecognizedObjectObservation`)
  for named classes and tighter boxes: train one in Create ML, or convert a permissively licensed model with coremltools.
  `BoxGeometry` and the overlay already handle drawing any normalized Vision box.
- Generate screenshots automatically with `fastlane snapshot` and UI tests, then set
  `skip_screenshots: false` in the `release` lane.
- Switch `swiftLanguageModes` to `.v6` once the strict-concurrency warnings are fixed.
