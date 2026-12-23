# JetBatu — App Store Metadata (English, v1.0)

All copy below is final English text for App Store Connect. Character limits are stated next to each field and are
enforced by `Scripts/audit_gates.py` (gate 16).

## App Information

| Field | Value | Limit | Length |
| --- | --- | --- | --- |
| Name | `JetBatu` | 30 | 7 |
| Subtitle | `Where Focus Takes Flight` | 30 | 25 |
| Primary category | Productivity | — | — |
| Secondary category | Health & Fitness | — | — |
| Age rating | 4+ | — | — |
| Price | Free (no in-app purchases, no subscriptions, no ads) | — | — |
| Bundle ID (iOS/iPadOS/macOS) | `com.jetbatu.app` | — | — |
| Version | `1.0` (build `1`) | — | — |

## Promotional Text (170 characters)

Turn a focus session into a flight: pick a route, tear the boarding pass, watch the map, land, and collect a passport
stamp. Free, ad-free, no account, no tracking, English only.

## Description (4000 characters)

JetBatu turns deep work into a flight you actually want to finish.

Choose how long you want to focus, and JetBatu finds real destinations that are a plausible flight away. Tear the
boarding pass, and the cockpit opens: a live route on the map, a countdown that survives screen locks and app
switches, and a calm cabin soundscape you can mix yourself. When the timer lands, your flight is stamped into a
passport and a logbook, and your statistics grow flight by flight.

WHAT YOU GET

- A planner that works both ways: city to duration, or duration to city, with real great-circle distances and a
  routing factor, so a 45 minute focus session is genuinely a short hop and a 6 hour session is long haul.
- 670 airports across six continents, built from the public-domain OurAirports dataset. Search is diacritic
  insensitive, so "Zurich" finds Zürich and "Sao Paulo" finds São Paulo.
- A live cockpit with a full-route map, a follow-the-aircraft mode, and an honest strict mode that counts a screen
  lock past your grace period as a diversion.
- A passport that fills with procedurally generated stamps, one per landed flight.
- A logbook and Swift Charts statistics: hours flown, routes taken, diversions, streaks.
- Six cockpit themes, five passport covers, four stamp inks, four aircraft silhouettes and four app icons, on iPhone,
  iPad, Mac and Apple Watch.
- Widgets and Live Activities so the remaining time is visible without opening the app, and a Watch app for a quick
  departure from your wrist.
- A four-channel procedural sound mixer: cabin hum, rain on the fuselage, high-altitude wind and soft cockpit static.
- Full accessibility: VoiceOver, Dynamic Type up to AX5, Reduce Motion, Reduce Transparency, Increased Contrast,
  Differentiate Without Color and 44 pt hit targets everywhere.

WHAT JETBATU IS NOT

- Not a real aviation tool. Distances, durations, altitudes and routes are productivity approximations and must never
  be used for real flight planning, navigation or safety-of-life decisions.
- Not a subscription. There is nothing to buy, no ads, no analytics SDK and no developer server. Your flights live on
  your device and, if you are signed in to iCloud, in your own private CloudKit database.
- Not a social network. There is no account to create, no feed and no sharing.

PRIVACY IN ONE SENTENCE

JetBatu collects no data: no third-party analytics, no tracking, no advertising identifiers, and no developer-hosted
backend. Everything syncs through your private iCloud database using Apple's CloudKit, and you can export or delete
all of it from Settings, Legal & Compliance, Data & iCloud Transparency.

## Keywords (100 characters, comma separated, no spaces after commas)

focus timer,deep work,pomodoro,study timer,flight,aviation,productivity,passport,logbook,watch

## Support and Marketing URLs

| Field | Value |
| --- | --- |
| Support URL | `https://github.com/JetBatu/jetbatu/blob/main/Docs/legal/about.html` |
| Marketing URL | `https://github.com/JetBatu/jetbatu` |
| Privacy Policy URL | `https://github.com/JetBatu/jetbatu/blob/main/Docs/legal/privacy.html` |

The three URLs above point at the checked-in legal suite in `Docs/legal/`. Before submission, publish that folder on a
hosted origin (for example a GitHub Pages site built from `Docs/`) and replace these three URLs with the hosted ones;
App Store Connect rejects `blob` URLs for the privacy policy field.

## What's New in 1.0

First release: the full focus flight loop on iPhone, iPad, Mac and Apple Watch, with passports, logbooks,
statistics, themes, sound mixing, widgets, Live Activities and a complete in-app legal suite.
