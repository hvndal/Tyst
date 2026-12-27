# Assets and licences

| Asset | Source | In git |
|---|---|---|
| Soundscapes | Synthesised live by `Packages/TystDSP` | code only |
| `SoundBank/tyst.sf2` | Synthesised by `Tools/make_soundfont.py` | yes |
| `Art/art-*.jpg`, app icon | Drawn by `Tools/make_art.py` | yes |
| Source Serif 4 | Adobe, SIL Open Font License (`Fonts/SourceSerif4-OFL.md`) | yes |
| `StockArt/photo-*.jpg` | Adobe Stock, licensed on your account | **no** |

**Photos.** A file named `App/Resources/StockArt/photo-<sound id>.jpg` replaces
the drawn art. These are ignored by git on purpose: the repository is public and
committing stock files would redistribute them. If you make the repository
private you can remove that line from `.gitignore`.

**Why not Adobe Fonts or generated sound effects.** Adobe Fonts does not allow
embedding in mobile apps. ElevenLabs' sound-effect terms forbid offering output
as part of a sound library.

**Better recordings later.** Real field recordings will beat synthesis for
birds, frogs and fire. Only use files whose licence allows redistribution inside
a sound library (CC0, or a licence that names apps).
