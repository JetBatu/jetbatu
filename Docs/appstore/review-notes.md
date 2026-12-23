# JetBatu — App Review Notes (paste into "Notes for Review")

JetBatu is a free focus timer that frames a work session as a flight. No account is required, nothing is sold, and the
app links no third-party SDK.

## How to run a full flight in under a minute (no iCloud needed)

1. Launch the app. The five scene "Pre-Flight Check-In" onboarding runs once: callsign, home base, theme, study tags,
   notification permission, then a tearable welcome boarding pass. `Skip` is available on every scene.
2. The planner shows a duration in the middle (`45` minutes by default) and destination cities around it. Tap any
   suggested city to open the boarding pass.
3. Tap the pass to tear it. The cockpit opens with the live route map and countdown.
4. Tap `Land` and confirm. The landing debrief offers `Stamp`; tapping it draws a procedural passport stamp and opens
   the logbook.
5. The logbook lists the flight; `Statistics` shows Swift Charts totals for the same data.

Any review device works: create the flight on iPhone, iPad, Mac or Apple Watch.

## Behaviours a reviewer may want explained

- **Eight hour Live Activity cap.** iOS ends Live Activities after eight hours by design. For flights longer than eight
  hours (for example Tokyo to Los Angeles at 600 minutes) the Live Activity renders the countdown with
  `Text(timerInterval:)` and `ProgressView(timerInterval:)`, then shows the banner "Long-Haul Active — Open JetBatu to
  refresh cockpit". The flight itself keeps running and the scheduled local arrival notification closes the loop. This
  is expected behaviour, not a stuck timer.
- **`UIBackgroundModes: audio`.** The cabin soundscape (four procedurally synthesised channels) must keep playing while
  the screen is locked in a Standard focus session, which is exactly the descriptive use the audio background mode
  allows. No audio is recorded, decoded from a bundled file, or streamed; the four channels are generated at runtime
  with `AVAudioEngine` + `AVAudioSourceNode`. Silent playback is possible: the mix level of every channel can be set to
  zero, and the audio session uses `.playback` with `.mixWithOthers`.
- **Strict Mode is honest.** Public APIs cannot distinguish a locked screen from an app switch on every device, so
  leaving the app *or* locking the screen for longer than the chosen grace period (15/20/30 seconds) counts as a
  diversion. The toggle explains this in the UI and offers "Keep Screen Awake (OLED Focus-Dim)" right beside it.
- **CloudKit is the user's own private database.** The app writes to `iCloud.com.jetbatu.app` with
  `NSPersistentCloudKitContainer`. There is no developer server, no shared database in v1.0 (crew flights are deferred
  to 1.1 and documented in `ROADMAP_v1.1.md`), and the developer cannot read user containers.
- **No data collection.** The App Privacy questionnaire is answered "Data Not Collected"; the four targets each ship a
  `PrivacyInfo.xcprivacy` declaring `CA92.1` and `1C8F.1` for `UserDefaults`, and no tracking domains.
- **Aviation Safety Disclaimer.** Shown in `Settings > Legal & Compliance > Terms of Use & Aviation Safety Disclaimer`
  and in `Docs/legal/terms.html`: durations, routes and altitudes are productivity approximations and must never be used
  for real flight planning, navigation or safety-of-life decisions.
- **Accessibility.** VoiceOver labels and a named `Board Flight` action on the boarding pass, Dynamic Type to AX5,
  Reduce Motion, Reduce Transparency, Increased Contrast, Differentiate Without Color, and 44 pt hit targets.

## Demo account

Not applicable: JetBatu has no accounts, no sign-in and no paywall. iCloud is optional; without it the app runs in a
local-only mode and says so on the status line.

## Localisation

English only by design (single `en` locale). Airport and city proper nouns keep their native diacritics
(`Zürich`, `São Paulo`).
