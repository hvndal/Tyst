# Tyst

Find the note that matches your ringing, then play calming music and nature
sounds with that exact note gently carved out. Native iOS 18.1+, iPhone only,
no third-party packages, no servers, nothing collected.

## Open it
Open `Tyst.xcodeproj` in Xcode 26, pick your team under Signing for the app and
widget targets, and run. The scheme already uses `Config/Tyst.storekit`, so
purchases work in the simulator.

Unzip the photo pack into `App/Resources/StockArt/` to use photos on the sound
cards (see `docs/ASSETS.md`).

## Layout
| Path | What |
|---|---|
| `Packages/TystDSP` | C: notch filter, limiter, fades, tones, live sound synthesis |
| `Packages/TystCore` | Hearing check, matching, composer, sound catalogue |
| `Packages/TystAudio` | `AVAudioEngine` graph, in-process notch Audio Unit |
| `Packages/TystDesign` | `ThemeTokens.swift`, `Motion.swift`, shared components |
| `Packages/TystHealth`, `TystStore` | HealthKit read, StoreKit 2 |
| `App`, `Widgets`, `Shared` | SwiftUI screens, widgets, Control Center, Live Activity, Siri |
| `Store` | App Store metadata and ASO plan |
| `Tools` | Project, art, sound bank and metadata generators; lint; CI helpers |

## Languages
The app and store pages ship in US, UK, Canadian and Australian English, Spain
and Latin American Spanish, French (France, Canada), German, Italian, Dutch,
Swedish, Portuguese (Brazil, Portugal), Japanese and Korean. Edit the tables in
`Tools/strings/`, then run `python3 Tools/make_strings.py`. Store text lives in
`Tools/store_copy.py`. The lint fails if on-screen text has no translation.

## Checks
```
python3 Tools/lint.py                 # wording, plain English, colour tokens
swift test --package-path Packages    # core and DSP tests (macOS or Linux)
```
CI builds the app on a macOS runner, runs the app tests and sends screenshots.

## Design
Figma: https://www.figma.com/design/JxoKwMAok5SkKk2jBroE4V
Motion and haptics plan, and the real-iPhone checklist: `docs/MOTION.md`.

## Before you ship
1. Run the checklist in `docs/MOTION.md` on a real iPhone with wired and
   Bluetooth headphones. The simulator proves none of the audio behaviour.
2. Listen to every sound and cut the weak ones.
3. Set the App Store id and support email in `App/Support.swift`.
4. Create the four in-app purchases in App Store Connect with the ids in
   `Config/Tyst.storekit`, and turn on Family Sharing for Pro.
5. Register the bundle id, App Group and HealthKit capability.
6. Add a privacy policy URL (required even when nothing is collected).
7. Validate keywords and have the translated metadata checked (`Store/ASO.md`).
8. Re-check the crisis-line numbers in `HelpView.swift`.
