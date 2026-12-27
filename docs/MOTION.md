# Pass 2 interaction plan

Feel: taut and quiet. Springs are critically damped or close to it, there is no
overshoot, and no UI element makes a sound. Haptics mark deliberate snaps, ticks
and state locks only. The Night Screen has no haptics at all.

| Screen | Element | Trigger | Motion | Haptic |
|---|---|---|---|---|
| Any | Buttons | Press | Scale to 0.97, spring back | none |
| Onboarding | Hero, copy, controls | First mount | Three layers rise 12 pt and fade in, once | none |
| Onboarding | Progress bar | Step change | Width grows with `calmLayout` | none |
| Welcome | Living Wave | Idle | Slow ripple breathing | none |
| Headphones | Ear confirmed | Correct answer | Symbol replaces `ear` with `checkmark` | none |
| Beep check | "I hear it" | Tap | Press scale | light impact (intentional answer) |
| Cards | Card | Rating chosen | Symbol replace | `cardRate` |
| Cards | Breather | Halfway | Crossfade | none |
| Dial | Knob | Drag or step | Follows finger; release settles with `snappyControl` | `dialTick` per detent |
| Dial | Knob | Passes the starting note | none | `anchorSnap` |
| Reveal | Living Wave | Appear | Line carves the dip over 1.1 s (`livingNotch`) | `lockIn` |
| Calibration | Volume warning | Volume drifts | Short horizontal shake | `safetyPause` warning |
| Calibration | Headphone warning | Unplugged | Fade in | error |
| Studio | Category chip | Tap | Selected pill glides (`matchedGeometryEffect`) | none |
| Studio | Play button | Tap | `play`/`pause` symbol replace | none |
| Studio | Now playing | Music loading | Mark loader draws, then crossfades to artwork | none |
| Studio | Balance, scrolling | Drag | System only | none |
| Quiet Reset | Countdown | Each second | `numericText` | none |
| Night Screen | Clock, fade picker | Change | `numericText`, crossfade | off |
| Paywall | Purchase button | Idle, Preparing, Unlocked | Label morphs at fixed width | none |
| Paywall | Price before load | Store loading | Redacted skeleton with shimmer | none |

With Reduce Motion on, travel, shake, shimmer, breathing and the carve sweep all
become plain opacity crossfades. Haptics stay, because they carry meaning.

## Real-iPhone checklist (the Simulator cannot show these)

1. Dial: one tick per step, no ticks queued up after a fast spin, a firmer
   snap as it passes the starting note.
2. Reveal: the carve runs smoothly at 120 Hz on a ProMotion phone, and the
   success tap lands as the dip finishes.
3. Unplug wired headphones, and separately take AirPods out, during the beep
   check and during playback: silence is immediate and nothing comes from the
   speaker.
4. Press volume up during the card step: the screen shakes once, warns, and
   stays paused until the volume is back on the mark.
5. Night Screen: no haptics, and the fade reaches silence without a click.
6. Lock the phone while playing: audio continues; the Live Activity stop works.
7. Take a call and hang up: playback pauses, then resumes.
8. Turn on Reduce Motion and repeat 2 and 4.
