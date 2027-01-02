utsei/body is the Godot 4 (GDScript) 3D embodiment client for Utsei.
It connects to utsei/core over WebSocket and drives virtual characters
in real time from commands sent by utsei/nerve (MCP).

Structure:
```text
project.godot
scenes/main.tscn
shared/network/relay_client.gd
modules/core/character/character_controller.gd
```

Events:
```text
expression  { "name": "happy", "intensity": 0.8 }
motion      { "name": "wave", "duration": 2.0 }
look_at     { "x": 0.0, "y": 1.6, "z": 1.0 }
speak       { "text": "Hello!", "emotion": "happy" }
```

## Generated movement

Send `motion` with `{"name":"dance","duration":8}` or `{"name":"cry","duration":4}`.
These durations are the defaults. Body generates fresh goals for each beat,
using the model's arm lengths and the supporting foot to place the body.
Use English motion names regardless of the dialogue language. A `sad` expression produces a softer response scaled by intensity.
Use `leg_lift` for alternating forward knee raises, or `left_leg_lift` and
`right_leg_lift` for one leg. Add `high_` for a higher bent-knee raise.
The motion keeps the supporting foot on the floor. Use
`high_straight_right_leg_lift` (or the left variant) for a high forward lift
with the knee nearly straight at the peak.

For custom choreography, add `feet` to keyframes. Each target is an ankle
offset from standing rest in meters, ordered left, up, then forward. Body
solves the hip and knee angles for feet with targets. Other bones remain
available for custom rotations. Omitted targets hold their previous values.

```json
{"name":"custom","plant_feet":true,"keyframes":[
  {"time":0,"feet":{"right":[0,0,0]}},
  {"time":0.8,"feet":{"right":[0,0.43,0.34]}},
  {"time":1.8,"feet":{"right":[0,0,0]}}
]}
```

For conversation, send `speak` without motion or keyframes. Each clip's emotion and punctuation influence posture and palm orientation.
Voice accents trigger independent reaches and pauses let the hands settle.
Body previews mono 16-bit WAV audio by 160 ms and uses live speech levels
for other formats. Explicit poses, motions and animation
keyframes take priority. Use keyframes for a specific sequence of moves.
Body generates motion locally from procedural rules. It does not interpret
free-form choreography descriptions or detect a music beat.

Start [Core with Kokoro](https://github.com/utsei/core#speech-audio), then run
`make run` here to start Body and connect to the local relay. Use
`make editor` to open the Godot project and `make test` to run the headless
animation checks.

`make build` exports Linux x86-64 by default. With matching Godot export
templates installed, override the target and output path as needed:

```sh
make build PRESET="Windows x86_64" EXPORT_PATH=builds/UtseiBody.exe
```

Body plays Kokoro WAV audio from Core for MCP dialogue, voice chat, and
touch interactions. Set `KOKORO_VOICE` on Core to choose the voice or blend.
When Kokoro is unavailable, Body keeps the facial expressions and gestures
but plays no speech audio.

Set `voice_semitones` on SpeechService to adjust brightness (default +0.85,
original pitch 0). Each clip updates facial expression, timing, and lip-sync.
For a mood change try `[scared] Who’s there? [happy] Oh, it’s you!`.
The existing MCP speech tools still accept the same text and emotion
fields. Body starts the audio and lip-sync together and matches mouth
animation duration to the audio. If Core uses a custom API path, set
`tts_url` on the SpeechService node to the full HTTP endpoint.

## MCP with the microphone off

Press **V** in the Body window to toggle the microphone. With the microphone off,
Body still responds to MCP commands and plays TTS.

To start with the microphone off every time, add this to your local `config.cfg`:

```ini
[voice]
enabled=false
```

For one session, launch with `UTSEI_MIC_ENABLED=0 make run`. You can press **V**
to turn listening back on during that session.

## Direct touch & pet interaction

Interact directly with the 3D character using left mouse clicks and strokes:
- **Click head**: playful reaction with varied voice lines and head recoil.
- **Rapid click head (pat-pat)**: head-patting combo with bouncy head/hair physics and flustered responses.
- **Hold & drag on head/cheeks (stroke / pet)**: gentle petting with live head lean, hair sway, and relaxing/cozy voice responses.
- **Click or rub belly / chest**: startled flinch and escalating angry reactions; petting or patting her head calms her down.
- **Click or rub hands / shoulders**: playful hand-holding / greeting reactions.
- **Camera controls**: dragging empty background orbits the camera, while `Shift+Left` / `Right` / `Middle` drag and scroll zoom work anywhere.

Interaction dialogue defaults to English (`"en"`). To use Indonesian lines,
set `[interaction] language="id"` in `config.cfg` or
`UTSEI_INTERACTION_LANG=id`. Pronunciation depends on the language support of
the Kokoro voice configured in Core.

## Models

Body ships with `assets/models/pixiv_vrm1_sample/pixiv_vrm1_sample.vrm` (`"pixiv"`) as the built-in default and fallback model in `scenes/main.tscn`.
To customize your local model, copy the example and edit it:

```sh
cp config.example.cfg config.cfg
```

Set `model` under `[character]` and add or override paths under `[models]`.
The local `config.cfg` is ignored by Git. Run `make import` after adding a
model. `UTSEI_MODEL=faafaa make run` temporarily overrides the file. When no
local settings exist, the Inspector selection applies. Missing or unknown
models fall back to Pixiv. See [assets/models/README.md](assets/models/README.md)
for licensing and compatibility.

Switch models at runtime using:
- **`1`** — `pixiv` (`assets/models/pixiv_vrm1_sample/pixiv_vrm1_sample.vrm`, built-in fallback)
- **`2`** — `faafaa` (`assets/models/faafaa-vrm_free/faa-free.vrm`)
- **`3`** — `shino` (`assets/models/Shino-vrm-v2.1/Shino-v2.1.vrm`)
- **`M`** — cycle to the next installed model

You can also change `DEFAULT_MODEL` in code or `Active Model` on the `CharacterController` node in the Godot Inspector. See [assets/models/README.md](assets/models/README.md) for license terms and compatibility notes.

License: MIT

## Desktop releases

[Body checks](.github/workflows/checks.yml) run the headless animation tests
for pull requests targeting `main`. Pushes to `main` run those checks before
the [desktop workflow](.github/workflows/desktop.yml) publishes standalone
Windows and Linux executables plus separate macOS disk images for Apple
Silicon and Intel. Download them from
[GitHub Releases](https://github.com/utsei/body/releases).

On Linux, mark the download executable with
`chmod +x utsei-body-linux-x86_64`. On macOS, open the DMG and copy the app
to Applications. The macOS apps are signed ad hoc and lack Apple notarization.

Releases use semantic version tags such as `v1.0.0`. Before merging to
`main`, bump the version in `VERSION` for a new release. Use the patch
number for fixes, the minor number for compatible features, and the major
number for breaking changes. The release workflow skips versions that are
already tagged.
