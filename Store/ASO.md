# Tyst: App Store pack

Filled from the "Per-App iOS ASO & Launch Audit Template" and the "iOS ASO
Playbook & Gap Tracker". Locale metadata is in `metadata/`, rebuilt and checked
by `python3 Tools/make_metadata.py`.

## Snapshot
| Field | Value |
|---|---|
| Core job | Play calming sound with your ringing note carved out |
| Intent | Multi-intent: ringing ears, sleep sounds, focus noise (CPP candidate) |
| Portfolio role | Tier B scout first; flagship candidate if ringing keywords rank |
| Model | Free + one-time Pro (7.99 USD), optional tips |
| Privacy | Data Not Collected |

## Not done yet (needs you)
- Validate every keyword in Astro or AppTweak. These are drafts, not researched volumes.
- Native-speaker check of all non-English metadata. The app itself is English only for now.
- Set the real App Store id and support email in `App/Support.swift`.
- Age-rating questionnaire (the playbook gives 12 January 2027).
- Apple Ads: the playbook wants AdServices attribution first. That sends data off
  the device and conflicts with "Data Not Collected", so it is not wired.

## Screenshots (one idea each, headline on top, real UI large)
1. "Rain for ringing ears" over the studio screen
2. "Find your ringing note" over the match cards
3. "40+ calm sounds" over the sound grid
4. "Hear the cutout" over the wave
5. "Sleep with a soft fade" over the night screen
6. "No accounts. No tracking." over settings

## Custom product pages (keywords are mutually exclusive)
| Page | Keywords (from the 100-character field) | Slot 1 | Deep link |
|---|---|---|---|
| Sleep | sleep, night | Night screen | tyst://night |
| Focus | focus, brown | Play Under Other Apps | tyst://play/brown |
| Match | notched, buzz | Match cards | tyst://match |

## In-app events (name 30 / short 50 / long 120)
| Name | Short | Long | Link |
|---|---|---|---|
| New Year Quiet Week | Find your note and start the year calmer | Match your ringing in a minute, then try rain and nature sounds with that note gently carved out. | tyst://match |
| Spring Rain Sounds | Six rains, shaped to your ears | Drizzle to downpour and rain on a tent, each with your own note carved out. Listen tonight. | tyst://play/tent |

## In-app promotion and reviews
- Promoted purchase: `com.hvndal.tyst.pro` is handled in-app (`PurchaseIntent`).
- Review reminder: after the 3rd, 8th and 20th good moment (a quiet reset or ten
  minutes of listening), once per version, never in onboarding or on the paywall.
- Manual "Rate Tyst on the App Store" button in Settings.
