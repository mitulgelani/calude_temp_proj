# LUMORA: Liquid Light Sort

A premium liquid-sort puzzle for Android and the web, built with **Flutter + Flame**.
Every pixel, sound and level is generated in code. The repo contains no image, audio or model files (the store icons in `branding/` are rendered by the game's own shaders).

Built by Mitul Gelani.

## What's interesting for a graphics reader

| Technique | Where |
|---|---|
| **Analytic soft-glass vial** in one fragment shader per vial: SDF tube + hemispherical base, frosted glass with Fresnel edges, crisp outline and rim ellipse, layered glass highlights, glossy candy liquid with sheen and gloss line | `shaders/vial.frag` |
| **Gravity-correct liquid**: the CPU solves, per layer, the surface offset that conserves each liquid's area at the current tilt (polygon clip + bisection), so layers stay level while the glass rotates during a pour. The shader only compares `dot(p - B, up)` against four offsets | `lib/game/vial_geom.dart`, `shaders/vial.frag` |
| **Pour choreography**: the tilt angle is solved from the same geometry (the exact angle where liquid reaches the lip), and the vial is positioned so that its rotated lip sits over the target mouth | `LumoraGame._startPour`, `VialGeom.spillAngle` |
| **Meniscus + curved interfaces**: a slightly-from-above camera makes each interface an ellipse; the front arc offsets the layer test by `ell * nz` | `shaders/vial.frag` |
| **Slosh**: a damped spring driven by the glass's own acceleration tilts the free surface | `LumoraGame.update` |
| **Liquid shading**: Beer–Lambert-style core/edge falloff, subsurface rim glow, layer seams, gloss strip, animated bubbles, "mystery ink" with drifting sparkles | `shaders/vial.frag` |
| **Jelly cap** that drops in when a vial is completed (tinted by the liquid, glossy) plus a light sweep across finished vials | `shaders/vial.frag` |
| **Living backdrop**: animated mesh gradient (four drifting colour fields blended in linear light, domain-warped), soft key-light bloom, out-of-focus bubbles, film grain against banding. Each world's palette is a uniform | `shaders/background.frag` |
| **Reflections** on glass shelves: the same vial shader drawn through a mirrored transform with a reflection fade | `LumoraGame.render` |
| **One-draw particles**: a single glow sprite built at start-up; all sparks, droplets, motes and back-lights go through one `drawAtlas` call with additive blending | `lib/game/fx.dart` |
| **Adaptive quality**: sustained slow frames switch the backdrop to its cheap path | `LumoraGame.update` |

## Levels
`tools/levelgen.mjs` generates 400 seeded levels. Each candidate is solved with weighted A*, and its "trap-ness" is measured with a greedy DFS. Candidates are then picked along a **saw-tooth difficulty curve** (every 10th level is a HARD peak, followed by relief). Mystery-ink and one-empty-vial levels are mixed in as the game goes on. `tools/verify.mjs` independently re-solves every level, and `test/puzzle_test.dart` plays the first 40 levels using only the in-game hint solver.

```
node tools/levelgen.mjs 400 > assets/levels.json
node tools/verify.mjs
```

## Audio
`lib/core/synth.dart` synthesises everything at start-up into in-memory WAVs: inharmonic glass "tinks", noise + bubble pours, bell-partial chimes pitched per colour, a reveal sweep, a fanfare, and a 24 s seamless ambient loop (wavetable pad + celesta + circular echo).

## Run
```
flutter create --platforms=android,web --org com.mitulgelani --project-name lumora .
python3 tools/configure_platforms.py
flutter run
```
The `android/` and `web/` folders are generated, then branded by the script (icons, name, portrait lock, release signing via `android/key.properties`).

## CI / release
`.github/workflows/build.yml` analyzes, tests, builds web + APK + AAB, publishes the web build to the `web-build` branch (Vercel deploys it) and attaches the APK/AAB to a GitHub release. Add these repo secrets to sign for Play: `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_PASSWORD`, `ANDROID_KEY_ALIAS`.

Store listing, data-safety answers and the release checklist are in `docs/store-listing.md`. The privacy policy is `docs/privacy.html`.
