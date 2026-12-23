# JetBatu — App Privacy Nutrition Label

Source of truth for the App Store Connect "App Privacy" questionnaire. It must agree with the four shipped
`PrivacyInfo.xcprivacy` manifests (`App/`, `Widgets/`, `Watch/`, `WatchWidgets/`), which gate 12 audits.

## Answer: Data Not Collected

JetBatu does **not** collect data from this app. In App Store Connect, select **"No, we do not collect data from this
app"** and stop there: no data types to tick, no linking, no tracking.

| Question | Answer |
| --- | --- |
| Do you or your third-party partners collect data from this app? | No |
| Is any collected data used for tracking? | No |
| Do you use advertising identifiers (IDFA)? | No |
| Do you include third-party analytics, crash reporting or ad SDKs? | No |
| Do you operate a developer-hosted backend? | No |

## Why "not collected" is accurate

- Flight sessions, stamps, profiles and study subjects are stored with Core Data on the device.
- When the user is signed in to iCloud and entitlements are active, the same records sync to the user's **private**
  CloudKit database (`iCloud.com.jetbatu.app`). The developer cannot read that database: it is the user's own iCloud
  storage, and it never reaches a developer-controlled server.
- The app performs no network requests other than CloudKit sync performed by Apple's frameworks. There is no
  third-party endpoint, no telemetry, no remote configuration.
- Airport data (`airports.json`) is bundled with the app, so search and route planning work fully offline.
- Data a user explicitly exports (JSON/CSV from Settings, Legal & Compliance) leaves the device only through the share
  sheet the user chooses.

## Required-reason APIs (privacy manifests)

| API category | Reason code | Where | Why |
| --- | --- | --- | --- |
| `NSPrivacyAccessedAPICategoryUserDefaults` | `CA92.1` | App, Widgets, Watch, WatchWidgets | Reading and writing the app's own preferences. |
| `NSPrivacyAccessedAPICategoryUserDefaults` | `1C8F.1` | App, Widgets, Watch, WatchWidgets | Shared `UserDefaults` inside the `group.com.jetbatu.shared` App Group used to publish the active flight to widgets, Live Activities and the Watch app. |
| File timestamp / system boot time / disk space | not used | — | The timer uses `ContinuousClock`, never `systemUptime`, so `35F9.1` is deliberately absent. |

## Encryption

`ITSAppUsesNonExemptEncryption = NO` in every target's `Info.plist`. JetBatu uses only Apple-provided transport
security (CloudKit) and no proprietary cryptography, so no export compliance documentation is required.

## Declaration of tracking domains

None. `NSPrivacyTracking` is `false` and `NSPrivacyTrackingDomains` is empty in every manifest.
