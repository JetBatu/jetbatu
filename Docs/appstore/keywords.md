# JetBatu — Keyword Set (v1.0)

App Store Connect accepts **one** keyword field of at most 100 characters, comma separated, with no spaces after the
commas. `Scripts/audit_gates.py` (gate 16) parses the `KEYWORDS:` line below and fails the gate above 100 characters.

KEYWORDS: focus timer,deep work,pomodoro,study timer,flight,aviation,productivity,passport,logbook,watch

Length: 94 of 100 characters.

## Why these words

| Keyword | Reason |
| --- | --- |
| `focus timer` | The literal task the app performs; the highest-intent phrase. |
| `deep work` | The audience the flight metaphor is built for. |
| `pomodoro` | Adjacent search term, without pretending JetBatu is a 25 minute Pomodoro app (durations start at 15 minutes in supersonic mode and 25 minutes in standard mode). |
| `study timer` | Second high-intent audience (students). |
| `flight` | The distinctive metaphor; also how returning users describe the app. |
| `aviation` | Query used by the aviation-curious audience the theme appeals to. |
| `productivity` | Category-level term. |
| `passport` | Signature feature (passport stamps), searched by returning users. |
| `logbook` | Signature feature. |
| `watch` | Cross-device hook; the app ships a watchOS 9+ app and complications. |

Deliberately excluded: `free`, `ad free`, `no ads` (Apple rejects promotional claims in the keyword field), brand names
of competitors, and any term implying the app plans real flights.

## Character budget

The field is 94 characters, leaving 6 for a seasonal swap (for example replacing `watch` with `streak`), which keeps the
set inside the 100 character limit without a full re-optimisation.
